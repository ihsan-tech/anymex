import 'dart:async';

import 'package:anymex/controllers/source/source_controller.dart';
import 'package:anymex/database/data_keys/keys.dart';
import 'package:anymex/database/isar_models/chapter.dart';
import 'package:anymex/database/isar_models/episode.dart';
import 'package:anymex/database/isar_models/video.dart' as hive;
import 'package:anymex/models/Media/media.dart';
import 'package:anymex/utils/function.dart';
import 'package:anymex/utils/logger.dart';
import 'package:anymex_extension_runtime_bridge/anymex_extension_runtime_bridge.dart'
    as d;
import 'package:anymex_extension_runtime_bridge/Services/Aniyomi/Models/Source.dart'
    show ASource;
import 'package:fuzzywuzzy/fuzzywuzzy.dart';
import 'package:get/get.dart';

/// Says whether a search that was started is still needed.
class OtherSearch {
  bool cancelled = false;
}

class OtherVideos {
  final d.Source source;
  final List<hive.Video> videos;

  const OtherVideos(this.source, this.videos);
}

class OtherPages {
  final d.Source source;
  final List<d.PageUrl> pages;

  const OtherPages(this.source, this.pages);
}

class OtherTitle {
  final d.Source source;
  final d.XMedia media;

  const OtherTitle(this.source, this.media);
}

/// Looks for the same title in the other installed extensions when the chosen
/// one fails. Only takes a title, season and episode that clearly match.
class OtherExtensions {
  OtherExtensions._();

  /// How many extensions are asked before giving up.
  static const _most = 3;

  static final Map<String, DateTime> _down = {};

  static String _downKey(d.Source? source, Media media) =>
      '${source?.id}|${media.id}';

  /// How long to wait for the chosen extension before others are asked. Short
  /// when it just failed for this title.
  static int patience(d.Source? source, Media media, int usual) {
    final since = _down[_downKey(source, media)];
    final fresh = since != null &&
        DateTime.now().difference(since) < const Duration(minutes: 15);
    return fresh ? 10 : usual;
  }

  static bool get enabled => General.tryOtherExtensions.get<bool>(true);

  static SourceController get _sources => Get.find<SourceController>();

  static bool _anyLanguage(String? lang) =>
      const ['', 'all', 'multi', 'null'].contains((lang ?? '').toLowerCase());

  static bool _sameLanguage(d.Source a, d.Source b) =>
      _anyLanguage(a.lang) ||
      _anyLanguage(b.lang) ||
      a.lang!.toLowerCase().split('-').first ==
          b.lang!.toLowerCase().split('-').first;

  /// The other extensions, in the order set on the Extensions page.
  static List<d.Source> candidates(d.ItemType type, d.Source? failed) {
    final out = <d.Source>[];
    for (final source in _sources.getInstalledExtensions(type)) {
      if (failed != null) {
        if (source.id == failed.id || source.name == failed.name) continue;
        if ((source.isNsfw ?? false) && !(failed.isNsfw ?? false)) continue;
      }
      var pick = source;
      if (source is ASource && (source.langs?.isNotEmpty ?? false)) {
        final langs = source.langs!;
        if (langs.any((l) => l.id == failed?.id)) continue;
        pick = langs.firstWhereOrNull(
                (l) => failed == null || _sameLanguage(l, failed)) ??
            langs.first;
      }
      if (failed != null && !_sameLanguage(pick, failed)) continue;
      out.add(pick);
      if (out.length == _most) break;
    }
    return out;
  }

  static final _tags = RegExp(
      r'[\(\[]\s*(tv|dub|sub|dubbed|subbed|uncensored|uncut|official|english|eng|english dub|english sub)\s*[\)\]]',
      caseSensitive: false);
  static final _dub = RegExp(r'\bdub(bed)?\b', caseSensitive: false);
  static const _numerals = {'II': 2, 'III': 3, 'IV': 4, 'V': 5, 'VI': 6};

  /// The words of a title and the numbers in it, with every way to write a
  /// season ("2nd Season", "Season 2", "S2", "II") made the same.
  static (String, String) shape(String title) {
    var s = title
        .replaceAll(_tags, ' ')
        .replaceAll(_dub, ' ')
        .replaceAllMapped(RegExp(r'\s(II|III|IV|V|VI)(?=\s|:|$)'),
            (m) => ' season ${_numerals[m.group(1)]} ')
        .toLowerCase()
        .replaceAllMapped(RegExp(r'\b(\d+)(st|nd|rd|th)\s+season\b'),
            (m) => ' season ${m.group(1)} ')
        .replaceAll(RegExp(r"['’`]"), '')
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .replaceAllMapped(RegExp(r'\bs(\d{1,2})\b'), (m) => 'season ${m.group(1)}')
        .replaceAll(RegExp(r'\bseason 0*1\b'), ' ')
        .replaceAll(RegExp(r'\bseason (?=\d)'), ' ');
    final numbers = RegExp(r'\b\d+\b')
        .allMatches(s)
        .map((m) => int.parse(m.group(0)!))
        .join(' ');
    s = s
        .replaceAll(RegExp(r'\b\d+\b'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return (s, numbers);
  }

  static bool sameTitle(Iterable<String> wanted, String found) {
    final (words, numbers) = shape(found);
    for (final title in wanted) {
      if (title.trim().toLowerCase() == found.trim().toLowerCase()) return true;
      final (w, n) = shape(title);
      if (n != numbers || w.length < 2 || words.length < 2) continue;
      if (w == words) return true;
      if (w.length > 7 && ratio(w, words) >= 93) return true;
    }
    return false;
  }

  static List<String> _titles(Media media) {
    final out = <String>[];
    for (final raw in [
      media.englishTitle,
      media.title,
      media.romajiTitle,
      ...media.synonyms.take(4),
    ]) {
      final title = (raw ?? '').split('*').first.trim();
      if (title.length < 2 || title.startsWith('?')) continue;
      if (!out.any((t) => t.toLowerCase() == title.toLowerCase())) {
        out.add(title);
      }
    }
    return out;
  }

  static Future<T> _ask<T>(d.Source source, int seconds,
      Future<T> Function(d.SourceParams params) work) {
    final token = 'other_${DateTime.now().microsecondsSinceEpoch}';
    return work(d.SourceParams(cancelToken: token))
        .timeout(Duration(seconds: seconds), onTimeout: () {
      try {
        source.methods.cancelRequest(token).catchError((_) {});
      } catch (_) {}
      throw TimeoutException('${source.name} did not answer');
    });
  }

  static Future<d.XMedia?> _search(
      d.Source source, Media media, bool dub, OtherSearch search) async {
    final titles = _titles(media);
    final asked = <String>{};
    for (final title in titles.take(3)) {
      // Long names with punctuation often find nothing, so without it too.
      for (final query in [
        title,
        title.replaceAll(RegExp(r'[^\w\s]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim(),
      ]) {
        if (query.length < 2 || !asked.add(query.toLowerCase())) continue;
        if (search.cancelled) return null;
        final results = await _ask(source, 20,
            (p) => source.methods.search(query, 1, [], parameters: p));
        final same = results.list
            .where((r) => (r.url ?? '').isNotEmpty)
            .where((r) => sameTitle(titles, r.title ?? ''))
            .toList();
        if (same.isEmpty) continue;
        return same.firstWhereOrNull(
                (r) => _dub.hasMatch(r.title ?? '') == dub) ??
            same.first;
      }
    }
    return null;
  }

  static final Map<String, List<Episode>> _episodes = {};
  static final Map<String, List<Chapter>> _chapters = {};

  /// The title in the first other extension that has it with something in it.
  static Future<OtherTitle?> findTitle(
    Media media, {
    required d.Source? failed,
    required OtherSearch search,
    void Function(d.Source source)? onTry,
  }) async {
    if (!enabled) return null;
    for (final source in candidates(media.mediaType, failed)) {
      if (search.cancelled) return null;
      onTry?.call(source);
      try {
        final found = await _search(source, media, false, search);
        if (found == null || search.cancelled) continue;
        final detail = await _ask(source, 25,
            (p) => source.methods.getDetail(found, parameters: p));
        if ((detail.episodes?.isEmpty ?? true) &&
            (detail.seasons?.isEmpty ?? true)) {
          continue;
        }
        return OtherTitle(source, found);
      } catch (e) {
        Logger.i('${source.name} did not work either: $e');
      }
    }
    return null;
  }

  static double? _number(String? value) => double.tryParse((value ?? '').trim());

  static Future<List<Episode>> _episodesOf(
      d.Source source, Media media, bool dub, OtherSearch search) async {
    final key = '${source.id}|${media.id}|$dub';
    final known = _episodes[key];
    if (known != null) return known;
    final found = await _search(source, media, dub, search);
    if (found == null || search.cancelled) return const [];
    final detail = await _ask(source, 25,
        (p) => source.methods.getDetail(found, parameters: p));
    var list = detail.episodes ?? const <d.XEpisode>[];
    final seasons = detail.seasons ?? const <d.XSeason>[];
    if (list.isEmpty && seasons.length == 1) {
      list = await source.methods
          .getSeasonEpisodes(seasons.first)
          .timeout(const Duration(seconds: 20));
    }
    final episodes = list.map((e) {
      final episode = XEpisodeToEpisode(e);
      final info = parseEpisodeInfo(episode.number, episode.title);
      if (info.number.isNotEmpty) episode.number = info.number;
      return episode;
    }).toList();
    if (episodes.isNotEmpty) _episodes[key] = episodes;
    return episodes;
  }

  static Episode? _pick(List<Episode> episodes, String number, bool dub) {
    final wanted = _number(number);
    if (wanted == null) return null;
    final same = episodes
        .where((e) => (e.link ?? '').isNotEmpty && _number(e.number) == wanted)
        .toList();
    if (same.length < 2) return same.firstOrNull;
    // Several seasons in one list: the number alone doesn't say which one.
    final seasons = same
        .map((e) => e.sortMap['season'] ?? e.sortMap['Season'])
        .whereType<String>()
        .toSet();
    if (seasons.length > 1) return null;
    return same.firstWhereOrNull(
            (e) => _dub.hasMatch(e.sortMap.values.join(' ')) == dub) ??
        same.first;
  }

  static Future<OtherVideos?> findVideos({
    required Media media,
    required Episode episode,
    required d.Source? failed,
    required bool dub,
    required OtherSearch search,
    void Function(d.Source source)? onTry,
  }) async {
    if (!enabled) return null;
    for (final source in candidates(d.ItemType.anime, failed)) {
      if (search.cancelled) return null;
      onTry?.call(source);
      try {
        final episodes = await _episodesOf(source, media, dub, search);
        final match = _pick(episodes, episode.number, dub);
        if (match == null || search.cancelled) continue;
        final videos = (await _ask(
          source,
          35,
          (p) => source.methods.getVideoList(
            d.XEpisode(
              episodeNumber: match.number,
              url: match.link,
              sortMap: match.sortMap.isEmpty ? null : match.sortMap,
            ),
            parameters: p,
          ),
        ))
            .map((v) => hive.Video.fromVideo(v))
            .where((v) => (v.url ?? '').isNotEmpty)
            .toList();
        final right = videos.where((v) => v.isDub == dub).toList();
        // Someone watching with subtitles must not suddenly get a dub. For a
        // dub, many extensions leave the word out, so all are kept.
        final usable = right.isNotEmpty ? right : (dub ? videos : right);
        if (usable.isNotEmpty) {
          _down[_downKey(failed, media)] = DateTime.now();
          return OtherVideos(source, usable);
        }
      } catch (e) {
        Logger.i('${source.name} has no video either: $e');
      }
    }
    return null;
  }

  static Future<OtherPages?> findPages({
    required Media media,
    required Chapter chapter,
    required d.Source? failed,
    required OtherSearch search,
    void Function(d.Source source)? onTry,
  }) async {
    final wanted = chapter.number;
    if (!enabled || wanted == null) return null;
    for (final source in candidates(d.ItemType.manga, failed)) {
      if (search.cancelled) return null;
      onTry?.call(source);
      try {
        final key = '${source.id}|${media.id}';
        var chapters = _chapters[key];
        if (chapters == null) {
          final found = await _search(source, media, false, search);
          if (found == null || search.cancelled) continue;
          final detail = await _ask(source, 25,
              (p) => source.methods.getDetail(found, parameters: p));
          chapters = Media.fromDManga(detail, d.ItemType.manga)
                  .altMediaContent
                  ?.toList() ??
              const [];
          if (chapters.isNotEmpty) _chapters[key] = chapters;
        }
        final match = chapters.firstWhereOrNull(
            (c) => c.number == wanted && (c.link ?? '').isNotEmpty);
        if (match == null || search.cancelled) continue;
        final pages = await _ask(
          source,
          35,
          (p) => source.methods.getPageList(
              d.XEpisode(episodeNumber: '1', url: match.link!),
              parameters: p),
        );
        if (pages.isEmpty) continue;
        // The reader would otherwise name the extension that failed.
        final home = source.baseUrl ?? '';
        return OtherPages(source, [
          for (final page in pages)
            (page.headers?.isNotEmpty ?? false) || !home.startsWith('http')
                ? page
                : d.PageUrl(page.url,
                    headers: {'Referer': '$home/'}, musicKey: page.musicKey),
        ]);
      } catch (e) {
        Logger.i('${source.name} has no pages either: $e');
      }
    }
    return null;
  }
}
