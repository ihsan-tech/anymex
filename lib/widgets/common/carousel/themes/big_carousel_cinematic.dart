import 'package:anymex/widgets/common/carousel/themes/banner_picture.dart';
import 'package:anymex/widgets/common/look_panel.dart';
import 'package:anymex/screens/anime/widgets/custom_list_dialog.dart';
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

/// Large poster with the name, a few facts and the buttons on it.
class BigCarouselCinematic extends BaseBigCarousel {
  /// Keeps picture transitions apart when two pages show the same title.
  final String tagPrefix;
  final ValueChanged<Media>? onActiveChanged;

  /// From edge to edge and up behind the clock, for the top of Home.
  final bool fullBleed;

  const BigCarouselCinematic({
    super.key,
    required super.data,
    super.carouselType = CarouselType.anime,
    this.tagPrefix = 'big',
    this.onActiveChanged,
    this.fullBleed = false,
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
    final fraction = widget.fullBleed
        ? 1.0
        : (width - AppLook.gutter * 2 + _gap) / width;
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
        final height = widget.fullBleed
            ? (wide
                ? (screenHeight * 0.88).clamp(270.0, 520.0)
                : (width * 1.44).clamp(
                    400.0, (screenHeight * 0.7).clamp(400.0, 720.0)))
            : wide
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
                      _prepareNext(items, index, wide);
                    },
                    itemBuilder: (context, index) => Padding(
                      padding:
                          EdgeInsets.symmetric(
                              horizontal: widget.fullBleed ? 0 : _gap / 2),
                      child: _card(context, items[index], index, wide),
                    ),
                  ),
                ),
              ),
              if (items.length > 1) ...[
                SizedBox(height: widget.fullBleed ? 16 : 14),
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppLook.gutter),
                  child: Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.only(right: 6),
                          width: i == active ? 32 : 14,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: i == active ? 1 : 0.28),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  String _cover(Media media, bool wide) {
    final banner = media.cover ?? '';
    return wide && banner.isNotEmpty && banner != '?'
        ? banner
        : media.largePoster.isNotEmpty && media.largePoster != '?'
            ? media.largePoster
            : media.poster;
  }

  /// So the sharp picture of the next page is there before it slides in.
  void _prepareNext(List<Media> items, int index, bool wide) {
    if (items.length < 2) return;
    final next = items[(index + 1) % items.length];
    SharpBannerPicture.prepare(context, next, wide, _cover(next, wide));
  }

  Widget _card(BuildContext context, Media media, int index, bool wide) {
    final tag = '${widget.tagPrefix}-${widget.carouselType.name}'
        '-cinematic-${media.id}-$index';
    final image = _cover(media, wide);
    final surface = Theme.of(context).colorScheme.surface;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ground = widget.fullBleed && isDark ? surface : Colors.black;

    return GestureDetector(
      onTap: () => _open(media, tag, 'overview'),
      onLongPress: () {
        if (media.userStatus == null || media.userStatus!.isEmpty) {
          MediaPeekPopup.show(context, media,
              _isManga ? ItemType.manga : ItemType.anime, tag);
        }
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.fullBleed ? 0 : 16),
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
                alignment: Alignment.topCenter,
                width: double.infinity,
                height: double.infinity,
                radius: 0,
              ),
            ),
            SharpBannerPicture(media: media, wide: wide, cover: image),
            // Dark behind the clock and the header.
            if (widget.fullBleed)
              Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  height: MediaQuery.paddingOf(context).top + 90,
                  width: double.infinity,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.7),
                          Colors.black.withValues(alpha: 0.35),
                          Colors.black.withValues(alpha: 0),
                        ],
                        stops: const [0, 0.55, 1],
                      ),
                    ),
                  ),
                ),
              ),
            if (wide)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                    stops: const [0.2, 0.65, 1],
                    colors: [
                      ground.withValues(alpha: 0),
                      ground.withValues(alpha: 0.6),
                      ground.withValues(alpha: 0.9),
                    ],
                  ),
                ),
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.4, 0.74, 1],
                  colors: [
                    ground.withValues(alpha: 0),
                    ground.withValues(alpha: 0.66),
                    ground,
                  ],
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: wide ? null : 16,
              width: wide ? 400 : null,
              bottom: widget.fullBleed ? 6 : 18,
              child: _details(context, media, tag),
            ),
          ],
        ),
      ),
    );
  }

  Widget _details(BuildContext context, Media media, String tag) {
    final title = media.displayTitle;
    final facts = _facts(context, media);
    final muted = Colors.white.withValues(alpha: 0.82);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnymeXText.bold(
          title,
          // Long names get a smaller size, so two lines are enough.
          size: title.length <= 14
              ? 38
              : title.length <= 30
                  ? 31
                  : 25,
          maxLines: 2,
          color: Colors.white,
        ),
        if (facts.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              if (_score(media) != null) ...[
                const Icon(Icons.star_rounded, size: 17, color: Colors.white),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: AnymeXText(
                  facts.join('  •  '),
                  size: 14,
                  maxLines: 1,
                  color: muted,
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: LookMainButton(
                height: 50,
                radius: 14,
                icon: _isManga
                    ? Icons.menu_book_rounded
                    : Icons.play_arrow_rounded,
                label:
                    _isManga ? context.l10n.read : context.l10n.playerPlay,
                onTap: () => _open(media, tag, 'content'),
              ),
            ),
            const SizedBox(width: 10),
            _square(
              icon: Icons.add_rounded,
              label: context.l10n.addToList,
              onTap: () => showDialog<void>(
                context: context,
                builder: (_) => CustomListDialog(original: media),
              ),
            ),
            const SizedBox(width: 10),
            _square(
              icon: Icons.info_outline_rounded,
              label: context.l10n.info,
              onTap: () => _open(media, tag, 'overview'),
            ),
          ],
        ),
      ],
    );
  }

  static bool _known(String? value) {
    final v = (value ?? '').trim();
    return v.isNotEmpty &&
        v != '?' &&
        v != '??' &&
        v != '0' &&
        v != '0.0' &&
        v.toLowerCase() != 'null' &&
        v.toLowerCase() != 'unknown';
  }

  String? _score(Media media) {
    if (!_known(media.rating)) return null;
    final value = double.tryParse(media.rating);
    return value == null ? null : value.toStringAsFixed(1);
  }

  List<String> _facts(BuildContext context, Media media) {
    final year = media.seasonYear?.toString() ??
        RegExp(r'(19|20)\d\d')
            .firstMatch('${media.aired} ${media.premiered}')
            ?.group(0);
    final count = _isManga ? media.totalChapters : media.totalEpisodes;
    final genres =
        media.genres.where((g) => g.trim().isNotEmpty && g != '?').toList();
    return [
      if (_score(media) != null) _score(media)!,
      if (year != null) year,
      if (_known(count))
        '$count ${_isManga ? 'chapters' : count == '1' ? 'episode' : 'episodes'}',
      if (genres.isNotEmpty) genres.first,
    ];
  }

  Widget _square({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, size: 24, color: Colors.white),
        ),
      ),
    );
  }
}
