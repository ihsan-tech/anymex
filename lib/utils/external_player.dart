import 'dart:io';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// Another video app on the iPhone that can be given a link.
class PlayerApp {
  final String name;
  final String scheme;
  final bool takesSubtitles;
  final String Function(String url, String? subtitle) link;

  const PlayerApp(this.name, this.scheme, this.link,
      {this.takesSubtitles = false});
}

class ExternalPlayer {
  static const MethodChannel _channel = MethodChannel('com.ryan.anymex/utils');

  static String _more(String? subtitle) =>
      subtitle == null ? '' : '&sub=${Uri.encodeComponent(subtitle)}';

  static final List<PlayerApp> iosApps = [
    PlayerApp(
      'VLC',
      'vlc-x-callback',
      (url, sub) => 'vlc-x-callback://x-callback-url/stream'
          '?url=${Uri.encodeComponent(url)}${_more(sub)}',
      takesSubtitles: true,
    ),
    PlayerApp(
      'Infuse',
      'infuse',
      (url, sub) => 'infuse://x-callback-url/play'
          '?url=${Uri.encodeComponent(url)}${_more(sub)}',
      takesSubtitles: true,
    ),
    PlayerApp('Outplayer', 'outplayer', (url, _) => 'outplayer://$url'),
    PlayerApp('nPlayer', 'nplayer-http', (url, _) => 'nplayer-$url'),
  ];

  static Future<List<PlayerApp>> installedApps() async {
    if (!Platform.isIOS) return const [];
    final found = <PlayerApp>[];
    for (final app in iosApps) {
      try {
        if (await canLaunchUrlString('${app.scheme}://')) found.add(app);
      } catch (_) {}
    }
    return found;
  }

  /// Subtitles can only be passed on as a web link.
  static String? webLink(String? address) {
    final link = address?.trim() ?? '';
    return link.startsWith('http://') || link.startsWith('https://')
        ? link
        : null;
  }

  static Future<bool> launchApp(PlayerApp app, String url,
      {String? subtitle}) async {
    try {
      return await launchUrlString(app.link(url, webLink(subtitle)),
          mode: LaunchMode.externalApplication);
    } catch (e) {
      print("ExternalPlayer ${app.name} failed: $e");
      return false;
    }
  }

  static Future<bool> launch(String url, {Map<String, String>? headers}) async {
    if (Platform.isAndroid) {
      try {
        final String mimeType = _getMimeType(url);
        final bool success = await _channel.invokeMethod('openWithMime', {
          'url': url,
          'mimeType': mimeType,
          if (headers != null) 'headers': headers,
        });
        return success;
      } on PlatformException catch (e) {
        print("ExternalPlayer failed: $e");
        return false;
      }
    } else {
      try {
        if (await canLaunchUrlString(url)) {
          return await launchUrlString(url, mode: LaunchMode.externalApplication);
        }
        return false;
      } catch (e) {
        print("ExternalPlayer url_launcher failed: $e");
        return false;
      }
    }
  }

  static String _getMimeType(String url) {
    final lowerUrl = url.toLowerCase();
    if (lowerUrl.contains('.m3u8')) {
      return 'application/x-mpegURL';
    } else if (lowerUrl.contains('.mpd')) {
      return 'application/dash+xml';
    } else if (lowerUrl.contains('.mp4')) {
      return 'video/mp4';
    } else if (lowerUrl.contains('.mkv')) {
      return 'video/x-matroska';
    } else if (lowerUrl.contains('.webm')) {
      return 'video/webm';
    } else if (lowerUrl.contains('.ogg')) {
      return 'video/ogg';
    } else if (lowerUrl.contains('.3gp')) {
      return 'video/3gpp';
    }
    return 'video/*';
  }
}
