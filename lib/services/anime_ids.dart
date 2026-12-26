import 'dart:convert';

import 'package:anymex/controllers/network/network_manager.dart';
import 'package:anymex/controllers/service_handler/service_handler.dart';
import 'package:anymex/models/Media/media.dart';
import 'package:anymex/utils/logger.dart';
import 'package:anymex_extension_runtime_bridge/anymex_extension_runtime_bridge.dart';

/// The numbers other sites use for the same anime, and the artwork that comes
/// along with them.
class AnimeIds {
  final String type;
  final String? tmdb;
  final String? imdb;
  final String? poster;
  final String? background;

  const AnimeIds({
    required this.type,
    this.tmdb,
    this.imdb,
    this.poster,
    this.background,
  });

  static final Map<String, Future<AnimeIds?>> _asked = {};

  static Future<AnimeIds?> of(Media media) {
    if (media.mediaType != ItemType.anime) return Future.value(null);
    final name = switch (media.serviceType) {
      ServicesType.anilist => 'anilist_id',
      ServicesType.mal => 'mal_id',
      ServicesType.kitsu => 'kitsu_id',
      _ => null,
    };
    final id = int.tryParse(media.uniqueId);
    if (name == null || id == null || id == 0) return Future.value(null);
    final question = '$name=$id';
    return _asked[question] ??= _ask(question).then((ids) {
      // Asked again next time when there was no answer.
      if (ids == null) _asked.remove(question);
      return ids;
    });
  }

  static Future<AnimeIds?> _ask(String question) async {
    try {
      final response = await NetworkManager.instance.compatibleClient
          .get(Uri.parse('https://api.ani.zip/mappings?$question'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      final json = jsonDecode(response.body);
      return json is Map ? AnimeIds.read(json) : null;
    } catch (e) {
      Logger.i('ani.zip did not answer: $e');
      return null;
    }
  }

  static AnimeIds read(Map json) {
    final ids = json['mappings'] is Map ? json['mappings'] as Map : const {};
    String? clean(dynamic value) {
      final text = value?.toString().trim() ?? '';
      return text.isEmpty || text == 'null' || text == '0' ? null : text;
    }

    String? art(String kind) {
      final images = json['images'];
      if (images is! List) return null;
      for (final image in images) {
        if (image is Map && image['coverType'] == kind) {
          return clean(image['url']);
        }
      }
      return null;
    }

    return AnimeIds(
      type: (clean(ids['type']) ?? '').toUpperCase(),
      tmdb: clean(ids['themoviedb_id']),
      imdb: clean(ids['imdb_id']),
      poster: art('Poster'),
      background: art('Fanart'),
    );
  }
}
