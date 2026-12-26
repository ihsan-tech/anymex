import 'dart:io';
import 'dart:ui';

import 'package:anymex/database/data_keys/keys.dart';

/// How much of a video is loaded ahead.
class VideoBuffer {
  VideoBuffer._();

  static const names = {
    'normal': 'Normal',
    'large': 'Large',
    'extra': 'Extra large',
  };
  static const _sizes = {'normal': 64, 'large': 128, 'extra': 256};

  static String get choice {
    final saved = PlayerKeys.videoBuffer.get<String>('');
    if (_sizes.containsKey(saved)) return saved;
    return Platform.isIOS ? 'large' : 'normal';
  }

  static set choice(String value) => PlayerKeys.videoBuffer.set(value);

  static int get megabytes => _sizes[choice]!;
}

/// Real enlarging of small videos with Anime4K. Off until it is turned on,
/// because it takes a lot of battery.
class Anime4kUpscale {
  Anime4kUpscale._();

  static bool get isOn => PlayerKeys.anime4kUpscale.get<bool>(false);

  static set isOn(bool value) => PlayerKeys.anime4kUpscale.set(value);

  /// The size to draw a video at, or null to leave it at its own size.
  static Size? drawSize({
    required Size video,
    required Size screen,
    required bool wanted,
  }) {
    if (!wanted || video.isEmpty || screen.isEmpty) return null;
    // 1080p is already about as big as the screen of a phone.
    if (video.shortestSide > 800) return null;
    final long = screen.longestSide;
    final short = screen.shortestSide;
    final wide = video.width >= video.height;
    final fitWidth = (wide ? long : short) / video.width;
    final fitHeight = (wide ? short : long) / video.height;
    var scale = fitWidth < fitHeight ? fitWidth : fitHeight;
    if (scale > 2) scale = 2;
    // Anime4K itself does nothing below 1.2.
    if (scale <= 1.25) return null;
    double even(double v) => (v / 2).round() * 2.0;
    return Size(even(video.width * scale), even(video.height * scale));
  }
}
