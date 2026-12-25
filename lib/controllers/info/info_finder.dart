import 'package:anymex/controllers/service_handler/params.dart';
import 'package:anymex/controllers/service_handler/service_handler.dart';
import 'package:anymex/controllers/services/anilist/anilist_data.dart';
import 'package:anymex/database/data_keys/keys.dart';
import 'package:anymex/models/Media/media.dart';
import 'package:anymex/utils/logger.dart';
import 'package:anymex_extension_runtime_bridge/anymex_extension_runtime_bridge.dart';
import 'package:fuzzywuzzy/fuzzywuzzy.dart';
import 'package:get/get.dart';

/// Finds the same title on AniList for something that was opened from an
/// extension, and fills in what the extension doesn't know: score, year,
/// format, studio, cast, relations and so on. Episodes, chapters, name and
/// id stay those of the extension.
class InfoFinder {
  InfoFinder._();

  /// Saved in place of an id when the person wants no info from AniList.
  static const String none = 'none';

  static String _key(Media media) =>
      '${media.mediaType.name}-${media.id}';

  static String? savedChoice(Media media) =>
      DynamicKeys.linkedInfoId.get<String?>(_key(media), null);

  static void saveChoice(Media media, String id) =>
      DynamicKeys.linkedInfoId.set<String>(_key(media), id);

  static bool isKnown(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return false;
    final lower = v.toLowerCase();
    return v != '?' &&
        v != '??' &&
        lower != 'unknown' &&
        lower != 'null' &&
        !lower.contains('probably?');
  }

  static bool _isScore(String? value) =>
      isKnown(value) && (double.tryParse(value!.trim()) ?? 0) > 0;

  static bool _isCount(String? value) =>
      isKnown(value) && (int.tryParse(value!.trim()) ?? 0) > 0;

  // ---------------------------------------------------------------- names

  static final RegExp _brackets = RegExp(r'[\(\[\{][^\)\]\}]*[\)\]\}]');
  static final RegExp _extras = RegExp(
    r'\b(dub|dubbed|sub|subbed|uncensored|censored|uncut|raw|official|'
    r'colou?red|full colou?r|hd|fhd|bd|blu-?ray|multi audio|dual audio|'
    r'hindi|english|tamil|telugu)\b',
    caseSensitive: false,
  );

  /// "One Piece (Dub) [1080p]" is looked up as "One Piece".
  static String clean(String title) {
    var out = title.replaceAll(_brackets, ' ');
    final shorter = out.replaceAll(_extras, ' ');
    if (shorter.trim().length >= 2) out = shorter;
    out = out
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[\s\-–|:,.]+|[\s\-–|:,]+$'), '')
        .trim();
    return out.isEmpty ? title.trim() : out;
  }

  static String _plain(String title) => title
      .toLowerCase()
      .replaceAll('&', ' and ')
      .replaceAll(RegExp(r"['’`]"), '')
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .trim();

  static final List<RegExp> _seasonPatterns = [
    RegExp(r'\bseason (\d+)\b'),
    RegExp(r'\b(\d+)(?:st|nd|rd|th) season\b'),
    RegExp(r'\bs(\d+)\b'),
    RegExp(r'\bpart (\d+)\b'),
  ];

  static int _season(String plain) {
    for (final pattern in _seasonPatterns) {
      final match = pattern.firstMatch(plain);
      if (match != null) return int.tryParse(match.group(1)!) ?? 1;
    }
    final roman = RegExp(r' (ii|iii|iv|v|vi)$').firstMatch(plain);
    if (roman != null) {
      return const {'ii': 2, 'iii': 3, 'iv': 4, 'v': 5, 'vi': 6}[
          roman.group(1)]!;
    }
    final number = RegExp(r'[^\d] (\d)$').firstMatch(plain);
    if (number != null) return int.parse(number.group(1)!);
    return 1;
  }

  /// How sure we are that both names mean the same title, from 0 to 1.
  static double likeness(String wanted, String found) {
    final a = _plain(clean(wanted));
    final b = _plain(found);
    if (a.isEmpty || b.isEmpty) return 0;
    if (a == b) return 1;
    final close = ratio(a, b) / 100;
    var score = close;
    // "Demon Slayer" and "Demon Slayer: Kimetsu no Yaiba".
    if (a.length >= 4 && b.length >= 4) {
      if (b.startsWith('$a ') || a.startsWith('$b ')) {
        score = 0.8 + close * 0.15;
      } else if (tokenSortRatio(a, b) >= 95) {
        score = 0.95;
      }
    }
    if (_season(a) != _season(b)) score -= 0.25;
    return score.clamp(0.0, 0.99);
  }

  static double _best(List<String> names, Media result) {
    var best = 0.0;
    for (final name in names) {
      for (final other in [
        result.title,
        result.romajiTitle,
        result.englishTitle,
        result.nativeTitle,
      ]) {
        if (!isKnown(other)) continue;
        final score = likeness(name, other!);
        if (score > best) best = score;
      }
    }
    return best;
  }

  // --------------------------------------------------------------- lookup

  static Future<List<Media>> search(
    String query,
    ItemType type, {
    bool adult = false,
  }) {
    return AnilistData.anilistSearch(
      isManga: type != ItemType.anime,
      query: query,
      isAdult: adult,
      filters: {
        'sort': ['POPULARITY_DESC'],
        if (type == ItemType.novel) 'format': ['NOVEL'],
        if (type == ItemType.manga) 'format': ['MANGA', 'ONE_SHOT'],
      },
    );
  }

  /// The AniList id of [media], or null when nothing is close enough.
  static Future<String?> find(Media media) async {
    final names = <String>[
      for (final name in [
        media.title,
        media.englishTitle,
        media.romajiTitle,
        ...media.synonyms.take(4),
      ])
        if (isKnown(name)) name!.trim(),
    ].toSet().toList();
    if (names.isEmpty) return null;

    final queries = <String>[];
    void add(String value) {
      final query = value.trim();
      if (query.length >= 2 && !queries.contains(query)) queries.add(query);
    }

    add(clean(names.first));
    // Without the part behind a colon or dash, for long names.
    add(clean(names.first).split(RegExp(r'\s*[:|–]\s*|\s+-\s+')).first);
    for (final name in names.skip(1)) {
      add(clean(name));
    }

    Media? best;
    var bestScore = 0.0;
    for (final query in queries.take(4)) {
      final results = await search(
        query,
        media.mediaType,
        adult: media.isAdult == true,
      );
      for (final result in results) {
        final score = _best(names, result);
        if (score > bestScore) {
          bestScore = score;
          best = result;
        }
      }
      if (bestScore >= 0.9) break;
    }
    return bestScore >= 0.78 ? best?.id : null;
  }

  static Future<Media?> load(String id, ItemType type) async {
    final service = Get.find<AnilistData>();
    final full =
        await service.fetchDetails(FetchDetailsParams(id: id, type: type));
    if (full.serviceType != ServicesType.anilist || full.id != id) return null;
    try {
      await service.fetchSecondaryDetails(id, full);
    } catch (e) {
      Logger.i('Cast and relations could not be loaded: $e');
    }
    return full;
  }

  // ---------------------------------------------------------------- merge

  /// Puts what [info] knows into the empty places of [target] and returns
  /// the steps that take it out again.
  static List<void Function()> fill(
    Media target,
    Media info, {
    required String noDescription,
  }) {
    final undo = <void Function()>[];

    void put<T>(T Function() read, void Function(T) write, T value) {
      final before = read();
      write(value);
      undo.add(() {
        if (identical(read(), value) || read() == value) write(before);
      });
    }

    void text(String Function() read, void Function(String) write,
        String? value, bool Function(String?) known) {
      if (!known(read()) && known(value)) put<String>(read, write, value!);
    }

    void list<E>(List<E>? Function() read, void Function(List<E>) write,
        List<E>? value) {
      if ((read() ?? <E>[]).isEmpty && (value ?? <E>[]).isNotEmpty) {
        final before = read() ?? <E>[];
        write(value!);
        undo.add(() {
          if (identical(read(), value)) write(before);
        });
      }
    }

    bool described(String? v) => isKnown(v) && v!.trim() != noDescription;

    text(() => target.description, (v) => target.description = v,
        info.description, described);
    text(() => target.poster, (v) => target.poster = v, info.poster, isKnown);
    text(() => target.largePoster, (v) => target.largePoster = v,
        isKnown(info.largePoster) ? info.largePoster : info.poster, isKnown);
    text(() => target.rating, (v) => target.rating = v, info.rating, _isScore);
    text(() => target.popularity, (v) => target.popularity = v,
        info.popularity, isKnown);
    text(() => target.format, (v) => target.format = v, info.format, isKnown);
    text(() => target.type, (v) => target.type = v, info.type, isKnown);
    text(() => target.season, (v) => target.season = v, info.season, isKnown);
    text(() => target.premiered, (v) => target.premiered = v, info.premiered,
        isKnown);
    text(() => target.duration, (v) => target.duration = v, info.duration,
        isKnown);
    text(() => target.status, (v) => target.status = v, info.status, isKnown);
    text(() => target.aired, (v) => target.aired = v, info.aired, isKnown);
    text(() => target.idMal, (v) => target.idMal = v, info.idMal, _isCount);
    text(() => target.totalEpisodes, (v) => target.totalEpisodes = v,
        info.totalEpisodes, _isCount);
    text(() => target.color, (v) => target.color = v, info.color, isKnown);

    // An extension without a wide picture repeats its poster there.
    final cover = target.cover;
    if ((!isKnown(cover) || cover == target.poster) && isKnown(info.cover)) {
      put<String?>(
          () => target.cover, (v) => target.cover = v, info.cover);
    }
    if (!isKnown(target.nativeTitle) && isKnown(info.nativeTitle)) {
      put<String?>(() => target.nativeTitle, (v) => target.nativeTitle = v,
          info.nativeTitle);
    }
    if (!isKnown(target.sourceMaterial) && isKnown(info.sourceMaterial)) {
      put<String?>(() => target.sourceMaterial,
          (v) => target.sourceMaterial = v, info.sourceMaterial);
    }
    if (!isKnown(target.countryOfOrigin) && isKnown(info.countryOfOrigin)) {
      put<String?>(() => target.countryOfOrigin,
          (v) => target.countryOfOrigin = v, info.countryOfOrigin);
    }
    if (target.seasonYear == null && info.seasonYear != null) {
      put<int?>(() => target.seasonYear, (v) => target.seasonYear = v,
          info.seasonYear);
    }
    if (target.nextAiringEpisode == null && info.nextAiringEpisode != null) {
      put<NextAiringEpisode?>(() => target.nextAiringEpisode,
          (v) => target.nextAiringEpisode = v, info.nextAiringEpisode);
    }
    if (target.trailer == null && info.trailer != null) {
      put<MediaTrailer?>(() => target.trailer, (v) => target.trailer = v,
          info.trailer);
    }
    if (target.mediaIds == null && info.mediaIds != null) {
      final before = target.mediaIds;
      target.mediaIds = info.mediaIds;
      undo.add(() => target.mediaIds = before);
    }

    list(() => target.genres, (v) => target.genres = v, info.genres);
    list(() => target.studios, (v) => target.studios = v, info.studios);
    list(() => target.characters, (v) => target.characters = v,
        info.characters);
    list(() => target.staff, (v) => target.staff = v, info.staff);
    list(() => target.relations, (v) => target.relations = v, info.relations);
    list(() => target.recommendations, (v) => target.recommendations = v,
        info.recommendations);
    list(() => target.rankings, (v) => target.rankings = v, info.rankings);
    list(() => target.synonyms, (v) => target.synonyms = v, info.synonyms);
    list(() => target.tags, (v) => target.tags = v, info.tags);
    list(() => target.externalLinks, (v) => target.externalLinks = v,
        info.externalLinks);
    return undo;
  }
}
