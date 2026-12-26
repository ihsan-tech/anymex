import 'package:anymex/controllers/services/storage/anymex_cache_manager.dart';
import 'package:anymex/models/Media/media.dart';
import 'package:anymex/services/banner_art.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Lies over the ordinary cover of a banner and fades in once a sharper
/// picture has arrived. Shows nothing when there is none.
class SharpBannerPicture extends StatefulWidget {
  final Media media;
  final bool wide;

  /// The cover that is already on screen.
  final String cover;

  const SharpBannerPicture({
    super.key,
    required this.media,
    required this.wide,
    required this.cover,
  });

  static final Map<String, Future<ImageProvider?>> _ready = {};

  /// Gets the picture ahead of time, for the banner that comes next.
  static Future<ImageProvider?> prepare(
      BuildContext context, Media media, bool wide, String cover) {
    final key = '${media.serviceType.name}_${media.uniqueId}_$wide';
    return _ready[key] ??= _load(context, media, wide, cover).then((image) {
      if (image == null) _ready.remove(key);
      return image;
    });
  }

  static Future<ImageProvider?> _load(
      BuildContext context, Media media, bool wide, String cover) async {
    final art = await BannerArt.of(media);
    final links = [
      ...(wide ? art.wide : art.tall),
      // The backup list only names the small size of a cover.
      if (!wide && cover.contains('/cover/medium/'))
        cover.replaceFirst('/cover/medium/', '/cover/large/'),
    ];
    for (final link in links) {
      if (!context.mounted) return null;
      final image = ResizeImage(
        CachedNetworkImageProvider(link,
            cacheManager: AnymeXCacheManager.instance),
        width: wide ? 1920 : 1290,
        policy: ResizeImagePolicy.fit,
      );
      var works = true;
      try {
        await precacheImage(image, context, onError: (_, __) => works = false)
            .timeout(const Duration(seconds: 25));
      } catch (_) {
        works = false;
      }
      if (works) return image;
    }
    return null;
  }

  @override
  State<SharpBannerPicture> createState() => _SharpBannerPictureState();
}

class _SharpBannerPictureState extends State<SharpBannerPicture> {
  ImageProvider? _image;

  @override
  void initState() {
    super.initState();
    // Needs the page to be there for the size of the screen.
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void didUpdateWidget(SharpBannerPicture old) {
    super.didUpdateWidget(old);
    if (old.media.uniqueId != widget.media.uniqueId ||
        old.media.serviceType != widget.media.serviceType ||
        old.wide != widget.wide) {
      _image = null;
      _load();
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    final media = widget.media;
    final wide = widget.wide;
    final image = await SharpBannerPicture.prepare(
        context, media, wide, widget.cover);
    if (!mounted || image == null) return;
    if (media.uniqueId != widget.media.uniqueId || wide != widget.wide) return;
    setState(() => _image = image);
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      layoutBuilder: (current, previous) => Stack(
        fit: StackFit.expand,
        children: [...previous, if (current != null) current],
      ),
      child: image == null
          ? const SizedBox.expand()
          : Image(
              key: ValueKey(widget.media.uniqueId),
              image: image,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              filterQuality: FilterQuality.medium,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const SizedBox.expand(),
            ),
    );
  }
}
