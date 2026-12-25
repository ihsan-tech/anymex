import 'dart:async';

import 'package:anymex/constants/app_look.dart';
import 'package:anymex/controllers/settings/settings.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'package:anymex/models/Media/media.dart';
import 'package:anymex/screens/anime/details_page.dart';
import 'package:anymex/screens/manga/details_page.dart';
import 'package:anymex/utils/function.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_image.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/common/carousel/carousel_types.dart';
import 'package:anymex/widgets/common/carousel/themes/base_big_carousel.dart';
import 'package:anymex/widgets/media_items/media_peek_popup.dart';
import 'package:anymex_extension_runtime_bridge/anymex_extension_runtime_bridge.dart';
import 'package:flutter/material.dart';

/// Large poster with the name, genres and two buttons on it.
class BigCarouselCinematic extends BaseBigCarousel {
  /// Keeps picture transitions apart when two pages show the same title.
  final String tagPrefix;
  final ValueChanged<Media>? onActiveChanged;

  const BigCarouselCinematic({
    super.key,
    required super.data,
    super.carouselType = CarouselType.anime,
    this.tagPrefix = 'big',
    this.onActiveChanged,
  });

  @override
  State<BigCarouselCinematic> createState() => _BigCarouselCinematicState();
}

class _BigCarouselCinematicState
    extends BaseBigCarouselState<BigCarouselCinematic> {
  static const double _gap = 12;

  PageController? _pages;
  double _fraction = 0;
  Timer? _timer;
  bool _touching = false;

  List<Media> get _items => widget.data
      .where((m) =>
          (m.largePoster.isNotEmpty && m.largePoster != '?') ||
          (m.poster.isNotEmpty && m.poster != '?'))
      .take(8)
      .toList();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 7), (_) => _next());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final items = _items;
      if (items.isNotEmpty) widget.onActiveChanged?.call(items.first);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pages?.dispose();
    super.dispose();
  }

  void _next() {
    final pages = _pages;
    final count = _items.length;
    if (!mounted || _touching || pages == null || count < 2) return;
    if (!pages.hasClients || !TickerMode.of(context)) return;
    if (ModalRoute.of(context)?.isCurrent == false) return;
    pages.animateToPage(
      (activeIndex + 1) % count,
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeInOutCubic,
    );
  }

  PageController _controllerFor(double width) {
    final fraction = (width - AppLook.gutter * 2 + _gap) / width;
    final current = _pages;
    if (current != null && (fraction - _fraction).abs() < 0.0001) {
      return current;
    }
    _fraction = fraction;
    final next = PageController(
      viewportFraction: fraction,
      initialPage: activeIndex,
    );
    _pages = next;
    if (current != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => current.dispose());
    }
    return next;
  }

  bool get _isManga => widget.carouselType == CarouselType.manga;

  void _open(Media media, String tag, String tabId) {
    if (_isManga && media.mediaType == ItemType.novel) {
      navigateToDetailsPage(media, tag);
      return;
    }
    final tab = settingsController.enabledDetailsTabs.indexOf(tabId);
    final initialTab = tab < 0 ? null : tab;
    if (_isManga) {
      navigate(() => MangaDetailsPage(
          media: media, tag: tag, initialTabIndex: initialTab));
    } else {
      navigate(() => AnimeDetailsPage(
          media: media, tag: tag, initialTabIndex: initialTab));
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    if (items.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final screenHeight = MediaQuery.sizeOf(context).height;
        // Wide and low on a turned phone, tall otherwise.
        final wide = width > 600;
        final height = wide
            ? (screenHeight * 0.62).clamp(230.0, 420.0)
            : ((width - AppLook.gutter * 2) * 1.35)
                .clamp(320.0, (screenHeight * 0.58).clamp(320.0, 640.0));
        final active = activeIndex.clamp(0, items.length - 1);

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            children: [
              SizedBox(
                height: height,
                child: Listener(
                  onPointerDown: (_) => _touching = true,
                  onPointerUp: (_) => _touching = false,
                  onPointerCancel: (_) => _touching = false,
                  child: PageView.builder(
                    controller: _controllerFor(width),
                    itemCount: items.length,
                    onPageChanged: (index) {
                      setState(() => activeIndex = index);
                      widget.onActiveChanged?.call(items[index]);
                    },
                    itemBuilder: (context, index) => Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: _gap / 2),
                      child: _card(context, items[index], index, wide),
                    ),
                  ),
                ),
              ),
              if (items.length > 1) ...[
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < items.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == active ? 24 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: i == active ? 0.8 : 0.28),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _card(BuildContext context, Media media, int index, bool wide) {
    final tag = '${widget.tagPrefix}-${widget.carouselType.name}'
        '-cinematic-${media.id}-$index';
    final banner = media.cover ?? '';
    final image = wide && banner.isNotEmpty && banner != '?'
        ? banner
        : media.largePoster.isNotEmpty && media.largePoster != '?'
            ? media.largePoster
            : media.poster;
    final align = wide ? TextAlign.left : TextAlign.center;
    final genres = media.genres
        .where((g) => g.trim().isNotEmpty && g != '?')
        .take(3)
        .toList();

    return GestureDetector(
      onTap: () => _open(media, tag, 'overview'),
      onLongPress: () {
        if (media.userStatus == null || media.userStatus!.isEmpty) {
          MediaPeekPopup.show(context, media,
              _isManga ? ItemType.manga : ItemType.anime, tag);
        }
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Hero(
              tag: tag,
              transitionOnUserGestures: true,
              flightShuttleBuilder: AnymeXImage.heroFlightShuttleBuilder,
              child: AnymeXImage(
                imageUrl: image,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                radius: 0,
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: wide ? Alignment.centerRight : Alignment.topCenter,
                  end: wide ? Alignment.centerLeft : Alignment.bottomCenter,
                  stops: wide ? const [0.1, 0.6, 1] : const [0.42, 0.72, 1],
                  colors: const [
                    Color(0x000A0A0A),
                    Color(0xC70A0A0A),
                    Color(0xFF0A0A0A),
                  ],
                ),
              ),
            ),
            Positioned(
              left: wide ? 20 : 16,
              right: wide ? null : 16,
              width: wide ? 340 : null,
              bottom: 20,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: wide
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.center,
                children: [
                  AnymeXText.semiBold(
                    media.displayTitle,
                    size: 23,
                    maxLines: 2,
                    textAlign: align,
                    color: Colors.white,
                  ),
                  if (genres.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      alignment:
                          wide ? WrapAlignment.start : WrapAlignment.center,
                      spacing: 6,
                      runSpacing: 6,
                      children: [for (final genre in genres) _genre(genre)],
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _button(
                          icon: _isManga
                              ? Icons.menu_book_rounded
                              : Icons.play_arrow_rounded,
                          label: _isManga
                              ? context.l10n.read
                              : context.l10n.playerPlay,
                          filled: true,
                          onTap: () => _open(media, tag, 'content'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _button(
                          icon: Icons.info_outline_rounded,
                          label: context.l10n.info,
                          filled: false,
                          onTap: () => _open(media, tag, 'overview'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _genre(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: AnymeXText(label, size: 11, maxLines: 1, color: Colors.white),
    );
  }

  Widget _button({
    required IconData icon,
    required String label,
    required bool filled,
    required VoidCallback onTap,
  }) {
    final foreground = filled ? AppLook.background : Colors.white;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            color: filled ? Colors.white : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(24),
            border: filled
                ? null
                : Border.all(color: Colors.white.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 21, color: foreground),
              const SizedBox(width: 8),
              Flexible(
                child: AnymeXText.semiBold(
                  label,
                  size: 14.5,
                  maxLines: 1,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
