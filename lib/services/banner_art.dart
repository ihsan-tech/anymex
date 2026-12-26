import 'dart:convert';

import 'package:anymex/controllers/network/network_manager.dart';
import 'package:anymex/controllers/service_handler/service_handler.dart';
import 'package:anymex/controllers/services/anilist/anilist_cache.dart';
import 'package:anymex/models/Media/media.dart';
import 'package:anymex/screens/local_source/controller/tmdb_api.dart';
import 'package:anymex/services/anime_ids.dart';
import 'package:anymex/utils/auto_subtitle.dart';
import 'package:anymex/utils/logger.dart';
import 'package:anymex_extension_runtime_bridge/anymex_extension_runtime_bridge.dart';

/// Pictures big enough to fill the banner, sharpest first. The covers of the
/// list sites are at most 460 pixels wide.
class BannerArt {
  /// For a phone held upright.
  final List<String> tall;

  /// For a turned phone.
  final List<String> wide;

  const BannerArt({this.tall = const [], this.wide = const []});

  static const none = BannerArt();
  bool get isEmpty => tall.isEmpty && wide.isEmpty;

  static final Map<String, Future<BannerArt>> _found = {};

  static Future<BannerArt> of(Media media) {
    final key = 'banner_art_${media.serviceType.name}_${media.uniqueId}';
    return _found[key] ??= _load(key, media).then((art) {
      if (art.isEmpty) _found.remove(key);
      return art;
    });
  }

  static Future<BannerArt> _load(String key, Media media) async {
    try {
      final saved = await AnilistCache.instance.get(key);
      if (saved != null) {
        return BannerArt(
          tall: List<String>.from(saved['tall'] ?? const []),
          wide: List<String>.from(saved['wide'] ?? const []),
        );
      }
      final (art, complete) = await _find(media);
      if (complete && !art.isEmpty) {
        await AnilistCache.instance.put(
          key,
          {'tall': art.tall, 'wide': art.wide},
          ttl: const Duration(days: 14),
          persist: true,
        );
      }
      return art;
    } catch (e) {
      Logger.i('No banner picture for ${media.title}: $e');
      return none;
    }
  }

  static Future<(BannerArt, bool)> _find(Media media) async {
    if (media.mediaType != ItemType.anime) return (none, true);

    if (media.serviceType == ServicesType.simkl ||
        media.serviceType == ServicesType.trakt) {
      final movie = isMovie(media);
      final id = await _searchTmdb(media, movie);
      final json = id == null ? null : await _tmdb(movie, id);
      return (json == null ? none : pick(json), json != null);
    }

    final ids = await AnimeIds.of(media);
    if (ids == null) return (none, false);
    final movie = ids.type == 'MOVIE';
    // These belong to the whole series, which would be wrong for a film.
    String? own(String? link) =>
        movie && (link ?? '').contains('/series/') ? null : link;
    final poster = own(ids.poster);
    final background = movie ? null : ids.background;
    final spare = BannerArt(
      tall: [if (poster != null) poster],
      wide: [if (background != null) background],
    );
    if (ids.tmdb == null) return (spare, true);

    final json = await _tmdb(movie, ids.tmdb!);
    if (json == null) return (spare, false);
    // The number alone doesn't say whether it is a film or a series. For
    // specials the name has to agree.
    if (!movie && ids.type != 'TV' && !sameName(media, json)) {
      return (spare, true);
    }
    final best = pick(json);
    return (
      BannerArt(
        tall: [...best.tall, ...spare.tall],
        wide: [...best.wide, ...spare.wide],
      ),
      true
    );
  }

  static bool isMovie(Media media) =>
      '${media.format} ${media.type}'.toUpperCase().contains('MOVIE');

  static Future<Map?> _ask(String path) async {
    try {
      final response = await NetworkManager.instance.compatibleClient
          .get(Uri.parse('https://api.themoviedb.org/3/$path'))
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return null;
      final json = jsonDecode(response.body);
      return json is Map ? json : null;
    } catch (e) {
      Logger.i('TMDB did not answer: $e');
      return null;
    }
  }

  static Future<Map?> _tmdb(bool movie, String id) =>
      _ask('${movie ? 'movie' : 'tv'}/$id?${TmdbApi.apiKey}'
          '&append_to_response=images&include_image_language=null,en,ja');

  static Future<String?> _searchTmdb(Media media, bool movie) async {
    final json = await _ask('search/${movie ? 'movie' : 'tv'}?${TmdbApi.apiKey}'
        '&query=${Uri.encodeQueryComponent(media.title)}');
    final rows = json?['results'];
    if (rows is! List) return null;
    final year = media.seasonYear?.toString() ??
        RegExp(r'(19|20)\d\d')
            .firstMatch('${media.aired} ${media.premiered}')
            ?.group(0);
    for (final row in rows) {
      if (row is! Map || !sameName(media, row)) continue;
      final date = '${row['release_date'] ?? row['first_air_date'] ?? ''}';
      if (year != null && date.length >= 4 && !date.startsWith(year)) continue;
      return '${row['id']}';
    }
    return null;
  }

  static String _plain(String? name) => (name ?? '')
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '');

  static bool sameName(Media media, Map row) {
    final theirs = {
      for (final k in ['name', 'title', 'original_name', 'original_title'])
        _plain(row[k]?.toString()),
    }..remove('');
    final ours = [
      media.title,
      media.englishTitle,
      media.romajiTitle,
      media.nativeTitle,
    ].whereType<String>().where((t) => !t.startsWith('?'));
    return ours.any((t) =>
        theirs.contains(_plain(t)) ||
        theirs.contains(_plain(AutoSubtitle.baseTitle(t))));
  }

  /// Pictures without writing first, since the banner shows the name itself.
  static BannerArt pick(Map json) {
    final images = json['images'];
    if (images is! Map) return none;

    List<Map> rows(String kind, int width) => [
          for (final row in images[kind] is List ? images[kind] as List : [])
            if (row is Map &&
                row['file_path'] != null &&
                ((row['width'] as num?) ?? 0) >= width)
              row,
        ];

    final posters = [
      ...rows('posters', 1000),
      ...rows('posters', 750).where((p) => (p['width'] as num) < 1000),
    ];
    final poster = posters.where((p) => p['iso_639_1'] == null).firstOrNull ??
        posters.where((p) => p['iso_639_1'] == 'en').firstOrNull ??
        posters.firstOrNull;
    final backdrop = rows('backdrops', 1280)
        .where((p) => p['iso_639_1'] == null)
        .firstOrNull;

    String link(Map row, String size) =>
        'https://image.tmdb.org/t/p/$size${row['file_path']}';
    return BannerArt(
      tall: [
        if (poster != null) ...[
          link(poster, 'w1280'),
          link(poster, 'original'),
        ],
      ],
      wide: [
        if (backdrop != null) link(backdrop, 'original'),
      ],
    );
  }
}
