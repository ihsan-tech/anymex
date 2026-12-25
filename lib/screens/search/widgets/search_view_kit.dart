import 'package:anymex/widgets/common/look_section.dart';
import 'package:get/get.dart';
import 'package:anymex/widgets/common/cloudflare_webview.dart';
import 'package:anymex/utils/plain_error.dart';
import 'package:anymex/controllers/network/cloudflare_watch.dart';
import 'package:anymex/constants/app_look.dart';
import 'package:anymex/controllers/service_handler/service_handler.dart';
import 'package:anymex/utils/function.dart';
import 'package:anymex/utils/theme_extensions.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_image.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_popup_menu.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_tabbar.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/common/reusable_carousel.dart';
import 'package:anymex_extension_runtime_bridge/Models/Source.dart';
import 'package:anymex_extension_runtime_bridge/anymex_extension_runtime_bridge.dart';
import 'package:flutter/material.dart';

/// Small button inside the search box: where to look for titles.
class SearchServiceButton extends StatelessWidget {
  final ItemType itemType;
  final ServicesType serviceType;
  final ValueChanged<ServicesType> onServiceChanged;

  const SearchServiceButton({
    super.key,
    required this.itemType,
    required this.serviceType,
    required this.onServiceChanged,
  });

  bool _isServiceAllowed(ServicesType type) {
    return switch (itemType) {
      ItemType.anime => type.supportsAnime,
      ItemType.manga => type.supportsManga,
      ItemType.novel => type.supportsNovel,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AnymeXPopupMenuButton<ServicesType>(
            tooltip: _serviceLabel(serviceType),
            title: 'Search Service',
            onSelected: (nextService) {
              if (nextService != null && nextService != serviceType) {
                onServiceChanged(nextService);
              }
            },
            items: [
              AnymeXMenuItem<ServicesType>(
                value: ServicesType.anilist,
                title: 'AniList',
                enabled: _isServiceAllowed(ServicesType.anilist),
                leading: _buildServiceIcon(
                  ServicesType.anilist,
                  serviceType == ServicesType.anilist
                      ? colors.primary
                      : colors.onSurface,
                  size: 16,
                ),
                trailingIcon: serviceType == ServicesType.anilist
                    ? Icons.check_rounded
                    : null,
                color:
                    serviceType == ServicesType.anilist ? colors.primary : null,
              ),
              AnymeXMenuItem<ServicesType>(
                value: ServicesType.mal,
                title: 'MyAnimeList',
                enabled: _isServiceAllowed(ServicesType.mal),
                leading: _buildServiceIcon(
                  ServicesType.mal,
                  serviceType == ServicesType.mal
                      ? colors.primary
                      : colors.onSurface,
                  size: 16,
                ),
                trailingIcon: serviceType == ServicesType.mal
                    ? Icons.check_rounded
                    : null,
                color: serviceType == ServicesType.mal ? colors.primary : null,
              ),
              AnymeXMenuItem<ServicesType>(
                value: ServicesType.simkl,
                title: 'Simkl',
                enabled: _isServiceAllowed(ServicesType.simkl),
                leading: _buildServiceIcon(
                  ServicesType.simkl,
                  serviceType == ServicesType.simkl
                      ? colors.primary
                      : colors.onSurface,
                  size: 16,
                ),
                trailingIcon: serviceType == ServicesType.simkl
                    ? Icons.check_rounded
                    : null,
                color:
                    serviceType == ServicesType.simkl ? colors.primary : null,
              ),
              AnymeXMenuItem<ServicesType>(
                value: ServicesType.trakt,
                title: 'Trakt',
                enabled: _isServiceAllowed(ServicesType.trakt),
                leading: _buildServiceIcon(
                  ServicesType.trakt,
                  serviceType == ServicesType.trakt
                      ? colors.primary
                      : colors.onSurface,
                  size: 16,
                ),
                trailingIcon: serviceType == ServicesType.trakt
                    ? Icons.check_rounded
                    : null,
                color:
                    serviceType == ServicesType.trakt ? colors.primary : null,
              ),
              AnymeXMenuItem<ServicesType>(
                value: ServicesType.mangabaka,
                title: 'MangaBaka',
                enabled: _isServiceAllowed(ServicesType.mangabaka),
                leading: _buildServiceIcon(
                  ServicesType.mangabaka,
                  serviceType == ServicesType.mangabaka
                      ? colors.primary
                      : colors.onSurface,
                  size: 16,
                ),
                trailingIcon: serviceType == ServicesType.mangabaka
                    ? Icons.check_rounded
                    : null,
                color: serviceType == ServicesType.mangabaka
                    ? colors.primary
                    : null,
              ),
              AnymeXMenuItem<ServicesType>(
                value: ServicesType.mangaupdates,
                title: 'MangaUpdates',
                enabled: _isServiceAllowed(ServicesType.mangaupdates),
                leading: _buildServiceIcon(
                  ServicesType.mangaupdates,
                  serviceType == ServicesType.mangaupdates
                      ? colors.primary
                      : colors.onSurface,
                  size: 16,
                ),
                trailingIcon: serviceType == ServicesType.mangaupdates
                    ? Icons.check_rounded
                    : null,
                color: serviceType == ServicesType.mangaupdates
                    ? colors.primary
                    : null,
              ),
              AnymeXMenuItem<ServicesType>(
                value: ServicesType.kitsu,
                title: 'Kitsu',
                enabled: _isServiceAllowed(ServicesType.kitsu),
                leading: _buildServiceIcon(
                  ServicesType.kitsu,
                  serviceType == ServicesType.kitsu
                      ? colors.primary
                      : colors.onSurface,
                  size: 16,
                ),
                trailingIcon: serviceType == ServicesType.kitsu
                    ? Icons.check_rounded
                    : null,
                color:
                    serviceType == ServicesType.kitsu ? colors.primary : null,
              ),
              AnymeXMenuItem<ServicesType>(
                value: ServicesType.extensions,
                title: 'Extensions',
                enabled: _isServiceAllowed(ServicesType.extensions),
                leading: _buildServiceIcon(
                  ServicesType.extensions,
                  serviceType == ServicesType.extensions
                      ? colors.primary
                      : colors.onSurface,
                  size: 16,
                ),
                trailingIcon: serviceType == ServicesType.extensions
                    ? Icons.check_rounded
                    : null,
                color: serviceType == ServicesType.extensions
                    ? colors.primary
                    : null,
              ),
            ],
            child: Container(
              width: 58,
              height: 38,
              decoration: BoxDecoration(
                color: context.lookRaised,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildServiceIcon(serviceType, colors.onSurface, size: 19),
                  const SizedBox(width: 1),
                  Icon(Icons.keyboard_arrow_down_rounded,
                      size: 19, color: colors.onSurface),
                ],
              ),
            ),
    );
  }

  String _serviceLabel(ServicesType type) => type.displayName;

  Widget _buildServiceIcon(
    ServicesType type,
    Color color, {
    double size = 20,
  }) {
    final asset = type.iconAsset;
    if (asset == null) {
      return Icon(
        type == ServicesType.offline
            ? Icons.folder_copy_outlined
            : Icons.extension_rounded,
        size: size,
        color: color,
      );
    }
    return Image.asset(
      asset,
      width: size,
      height: size,
      color: type.tintIcon ? color : null,
    );
  }
}

Widget buildSearchCardSkeleton(BuildContext context, {bool isList = false}) {
  return _BlinkingSkeletonCard(isList: isList);
}

class _BlinkingSkeletonCard extends StatefulWidget {
  final bool isList;

  const _BlinkingSkeletonCard({required this.isList});

  @override
  State<_BlinkingSkeletonCard> createState() => _BlinkingSkeletonCardState();
}

class _BlinkingSkeletonCardState extends State<_BlinkingSkeletonCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final blockColor = colors.surfaceContainerHighest
        .opaque(isDark ? 0.34 : 0.45, iReallyMeanIt: true);

    return FadeTransition(
      opacity: Tween<double>(begin: 0.35, end: 0.85).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
      ),
      child: widget.isList
          ? Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: blockColor.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Container(
                    width: 72,
                    height: double.infinity,
                    decoration: BoxDecoration(
                      color: blockColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 28),
                          child: Container(
                            height: 12,
                            decoration: BoxDecoration(
                              color: blockColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          height: 10,
                          width: 96,
                          decoration: BoxDecoration(
                            color: blockColor,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: blockColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(right: 24),
                  child: Container(
                    height: 11,
                    decoration: BoxDecoration(
                      color: blockColor,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class SourceSearchCarousel extends StatefulWidget {
  final Source source;
  final Future<List<dynamic>> future;
  final ItemType type;
  final Future<List<dynamic>> Function()? onRetry;
  final bool isInitiallyResolved;
  final List<dynamic>? initialData;
  final Object? initialError;
  final void Function(List<dynamic>? data, Object? error)? onResolved;
  final void Function(dynamic item)? onItemTap;

  /// Popular titles, and not the answer to a search.
  final bool isFeed;
  final String? emptyText;

  /// Opens this extension on a page of its own.
  final VoidCallback? onOpen;

  const SourceSearchCarousel({
    super.key,
    required this.source,
    required this.future,
    required this.type,
    this.onRetry,
    this.isInitiallyResolved = false,
    this.initialData,
    this.initialError,
    this.onResolved,
    this.onItemTap,
    this.isFeed = false,
    this.emptyText,
    this.onOpen,
  });

  @override
  State<SourceSearchCarousel> createState() => _SourceSearchCarouselState();
}

class _SourceSearchCarouselState extends State<SourceSearchCarousel> {
  late Future<List<dynamic>> _future;
  bool _resolved = false;
  List<dynamic>? _data;
  Object? _error;

  void _attachFuture(Future<List<dynamic>> future) {
    _future = future;
    future.then(
      (result) {
        if (!identical(_future, future)) return;
        _resolved = true;
        _data = result;
        _error = null;
        widget.onResolved?.call(result, null);
        if (mounted) setState(() {});
      },
      onError: (Object err) {
        if (!identical(_future, future)) return;
        _resolved = true;
        _data = null;
        _error = err;
        widget.onResolved?.call(null, err);
        if (mounted) setState(() {});
      },
    );
  }

  @override
  void initState() {
    super.initState();
    if (widget.isInitiallyResolved) {
      _future = widget.future;
      _resolved = true;
      _data = widget.initialData;
      _error = widget.initialError;
    } else {
      _attachFuture(widget.future);
    }
  }

  @override
  void didUpdateWidget(covariant SourceSearchCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.future != widget.future ||
        oldWidget.isInitiallyResolved != widget.isInitiallyResolved ||
        oldWidget.initialData != widget.initialData ||
        oldWidget.initialError != widget.initialError) {
      if (widget.isInitiallyResolved) {
        _future = widget.future;
        _resolved = true;
        _data = widget.initialData;
        _error = widget.initialError;
      } else {
        _resolved = false;
        _data = null;
        _error = null;
        _attachFuture(widget.future);
      }
    }
  }

  void _retry() {
    final retry = widget.onRetry;
    if (retry == null) return;
    setState(() {
      _resolved = false;
      _data = null;
      _error = null;
      _attachFuture(retry());
    });
  }

  /// Opens the site so the person can pass its check, then asks again.
  Future<void> _verify() async {
    final address = widget.source.baseUrl;
    if (address == null || address.isEmpty) return;
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => CloudflareBypassWebView(url: address)),
    );
    if (done == true && mounted) _retry();
  }

  /// A quiet card with what went wrong and one button.
  Widget _notice(BuildContext context, String text, String button,
      IconData icon, VoidCallback onTap) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        decoration: BoxDecoration(
          color: context.lookCard,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: context.lookMuted),
            const SizedBox(width: 10),
            Expanded(child: AnymeXText(text, size: 13.5, maxLines: 3)),
            const SizedBox(width: 10),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Container(
                height: 34,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: AppLook.action,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: AnymeXText.semiBold(
                  button,
                  size: 13.5,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isWaiting = !_resolved;
    final hasError = _resolved && _error != null;
    final data = _data ?? const [];

    return Builder(
      builder: (context) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              button: widget.onOpen != null,
              child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onOpen,
              child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: (widget.source.iconUrl?.isNotEmpty ?? false)
                            ? AnymeXImage(
                                imageUrl: widget.source.iconUrl!,
                                width: 30,
                                height: 30,
                                fit: BoxFit.cover,
                              )
                            : Container(
                                width: 30,
                                height: 30,
                                color: colors.surfaceContainerHighest,
                                child: Icon(
                                  Icons.extension_rounded,
                                  size: 15,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                      ),
                      if (widget.source.managerIcon.isNotEmpty)
                        Positioned(
                          bottom: -3,
                          right: -3,
                          child: Container(
                            padding: const EdgeInsets.all(1.5),
                            decoration: BoxDecoration(
                              color: colors.surface,
                              shape: BoxShape.circle,
                            ),
                            child: ClipOval(
                              child: AnymeXImage(
                                imageUrl: widget.source.managerIcon,
                                width: 11,
                                height: 11,
                                radius: 5.5,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AnymeXText.bold(
                      widget.source.name ?? 'Unknown',
                      size: 19,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (isWaiting)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 11,
                          height: 11,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.8,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 6),
                        AnymeXText.regular(
                          widget.isFeed ? 'Loading...' : 'Searching...',
                          size: 13,
                          color: context.lookMuted,
                        ),
                      ],
                    )
                  else if (!hasError && !widget.isFeed)
                    AnymeXText.regular(
                      data.length == 1 ? '1 result' : '${data.length} results',
                      size: 13,
                      color: context.lookMuted,
                    ),
                  if (!isWaiting && widget.onOpen != null && data.isNotEmpty)
                    LookSeeAll(
                      onTap: widget.onOpen!,
                      of: widget.source.name ?? '',
                    ),
                ],
              ),
            ),
              ),
            ),
            if (isWaiting)
              SizedBox(
                height: 236,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: 4,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (context, _) => SizedBox(
                    width: 126,
                    child: buildSearchCardSkeleton(context),
                  ),
                ),
              )
            else if (hasError || data.isEmpty)
              Obx(() {
                if (CloudflareWatch.isBlocked(widget.source.baseUrl)) {
                  return _notice(
                    context,
                    'This site wants to check that you are a person',
                    'Verify',
                    Icons.shield_outlined,
                    _verify,
                  );
                }
                if (hasError) {
                  return _notice(context, plainError(_error), 'Retry',
                      Icons.error_outline_rounded, _retry);
                }
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                  child: AnymeXText.regular(
                    widget.emptyText ??
                        (widget.isFeed
                            ? 'Nothing to show here'
                            : 'No results found'),
                    size: 14,
                    color: context.lookMuted,
                  ),
                );
              })
            else
              ReusableCarousel(
                data: data,
                title: '',
                type: widget.type,
                variant: DataVariant.extension,
                isLoading: false,
                source: widget.source,
                onItemTap: widget.onItemTap,
                isCompact: true,
              ),
          ],
        );
      },
    );
  }
}
