import 'dart:io';

import 'package:anymex/database/isar_models/episode.dart';
import 'package:anymex/utils/logger.dart';
import 'package:anymex_extension_runtime_bridge/anymex_extension_runtime_bridge.dart'
    as d;

class _Ready {
  final d.Source source;
  final String token;
  final Future<List<d.Video>> videos;
  final DateTime startedAt = DateTime.now();
  bool done = false;

  _Ready(this.source, this.token, this.videos);

  // Many sites hand out links that stop working after a while.
  bool get stale =>
      DateTime.now().difference(startedAt) > const Duration(minutes: 5);
}

/// Asks the extension for the links of the episode that is most likely watched
/// next, so they are there (or nearly there) when the person taps it.
class VideoPrefetch {
  VideoPrefetch._();

  static final Map<String, _Ready> _ready = {};

  static String _key(d.Source source, Episode ep) =>
      '${source.managerId}|${source.id}|${ep.link}|${ep.sortMap}';

  static Future<List<d.Video>> _ask(d.Source source, Episode ep,
          {String? token}) =>
      source.methods.getVideoList(
        d.XEpisode(
          episodeNumber: ep.number.toString(),
          url: ep.link,
          sortMap: ep.sortMap.isEmpty ? null : ep.sortMap,
        ),
        parameters: token == null ? null : d.SourceParams(cancelToken: token),
      );

  static void start(d.Source? source, Episode? ep) {
    if (!Platform.isIOS || source == null || ep == null) return;
    if (ep.link == null || ep.link!.isEmpty || ep.source == 'local') return;
    _ready.removeWhere((_, r) => r.stale);
    final key = _key(source, ep);
    if (_ready.containsKey(key)) return;

    final token = 'ready_${DateTime.now().microsecondsSinceEpoch}';
    late final _Ready entry;
    final videos = _ask(source, ep, token: token).then((v) {
      entry.done = true;
      if (v.isEmpty && identical(_ready[key], entry)) _ready.remove(key);
      return v;
    }, onError: (Object e) {
      entry.done = true;
      if (identical(_ready[key], entry)) _ready.remove(key);
      Logger.i('Getting the episode ready did not work: $e');
      return <d.Video>[];
    });
    entry = _Ready(source, token, videos);
    _ready[key] = entry;
  }

  /// The links asked for earlier, or null if this episode wasn't asked for.
  static Future<List<d.Video>>? take(d.Source source, Episode ep) {
    final key = _key(source, ep);
    final entry = _ready[key];
    if (entry == null) return null;
    if (entry.stale) {
      _ready.remove(key);
      return null;
    }
    return entry.videos;
  }

  /// Stops what is still running for other episodes, so it doesn't slow down
  /// the one that was tapped.
  static void stopOthers(d.Source source, Episode ep) {
    final key = _key(source, ep);
    final others =
        _ready.entries.where((e) => e.key != key && !e.value.done).toList();
    for (final other in others) {
      _ready.remove(other.key);
      try {
        other.value.source.methods
            .cancelRequest(other.value.token)
            .catchError((_) {});
      } catch (_) {
        // Some extension types can't stop a request.
      }
    }
  }

  static void drop(d.Source source, Episode ep) =>
      _ready.remove(_key(source, ep));

  static Future<List<d.Video>> load(d.Source source, Episode ep) async {
    stopOthers(source, ep);
    final early = take(source, ep);
    if (early != null) {
      final videos = await early;
      if (videos.isNotEmpty) return videos;
    }
    return _ask(source, ep);
  }
}
