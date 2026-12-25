import 'package:anymex/constants/app_look.dart';
import 'package:anymex/widgets/common/round_button.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'dart:ui';
import 'package:anymex/utils/theme_extensions.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_iconly/flutter_iconly.dart';

class AnymeXHeader extends StatefulWidget {
  final String title;
  final String? subtitle;
  final Widget? action;
  final Widget? bottom;
  final bool disablePrefix;
  final bool enableSearch;
  final TextEditingController? searchController;
  final ValueChanged<String>? onSearchChanged;
  final ValueChanged<String>? onSearchSubmitted;
  final VoidCallback? onSearchClear;
  final String? searchHint;

  const AnymeXHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
    this.bottom,
    this.disablePrefix = false,
    this.enableSearch = false,
    this.searchController,
    this.onSearchChanged,
    this.onSearchSubmitted,
    this.onSearchClear,
    this.searchHint,
  });

  @override
  State<AnymeXHeader> createState() => AnymeXHeaderState();
}

class AnymeXHeaderState extends State<AnymeXHeader> {
  bool _isSearching = false;

  bool get isSearching => _isSearching;

  bool onScrollNotification(ScrollNotification notification) {
    return false;
  }

  void _toggleSearch() {
    setState(() {
      _isSearching = !_isSearching;
      if (!_isSearching) {
        widget.searchController?.clear();
        widget.onSearchClear?.call();
      }
    });
  }

  Widget _buildPill(
    BuildContext context, {
    required Widget child,
    EdgeInsetsGeometry? padding,
    VoidCallback? onTap,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(10.0);

    final pillContent = Container(
      padding:
          padding ?? const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer
            .withValues(alpha: isDark ? 0.55 : 0.80),
        borderRadius: radius,
        border: Border.all(
          color: theme.colorScheme.onSurface
              .withValues(alpha: isDark ? 0.08 : 0.12),
          width: 0.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.08 : 0.05),
            blurRadius: 24,
            spreadRadius: 0,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );

    final Widget content = pillContent;

    if (onTap != null) {
      return GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: content,
        ),
      );
    }

    return content;
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width > 600;
    final h = isDesktop ? 24.0 : 16.0;

    final mainRow = AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child:
          _isSearching ? _buildSearchRow(context) : _buildSplitRow(context),
    );

    final colors = Theme.of(context).colorScheme;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: ColoredBox(
          color: colors.surface.withValues(alpha: 0.86),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: h),
                    child: mainRow,
                  ),
                  if (widget.bottom != null) ...[
                    const SizedBox(height: 8),
                    widget.bottom!,
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSplitRow(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final canPop = !widget.disablePrefix &&
        (ModalRoute.of(context)?.canPop == true) &&
        !(ModalRoute.of(context)?.isFirst ?? true);
    final subtitle = widget.subtitle;

    return SizedBox(
      key: const ValueKey('split'),
      height: 48,
      child: NavigationToolbar(
        centerMiddle: true,
        middleSpacing: 10,
        leading: canPop ? const RoundBackButton() : null,
        middle: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnymeXText(
              widget.title,
              variant: TextVariant.semiBold,
              size: 19,
              color: colors.onSurface,
              maxLines: 1,
            ),
            if (subtitle != null && subtitle.isNotEmpty)
              AnymeXText(
                subtitle,
                size: 11.5,
                color: context.lookMuted,
                maxLines: 1,
              ),
          ],
        ),
        trailing: (widget.action == null && !widget.enableSearch)
            ? null
            : ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.42,
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.enableSearch)
                        IconButton(
                          onPressed: _toggleSearch,
                          icon: Icon(
                            IconlyLight.search,
                            color: colors.onSurface,
                            size: 21,
                          ),
                        ),
                      if (widget.action != null) widget.action!,
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildSearchRow(BuildContext context) {
    final theme = Theme.of(context);

    return _buildPill(
      context,
      child: Row(
        key: const ValueKey('search'),
        children: [
          IconButton(
            onPressed: _toggleSearch,
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: theme.colorScheme.primary,
              size: 18,
            ),
            style: IconButton.styleFrom(
              backgroundColor: theme.colorScheme.surfaceContainerHighest
                  .opaque(0.4, iReallyMeanIt: true),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: widget.searchController,
              onChanged: widget.onSearchChanged,
              onSubmitted: widget.onSearchSubmitted,
              autofocus: true,
              style: TextStyle(
                fontSize: 14,
                fontFamily: 'GoogleSans',
                color: theme.colorScheme.onSurface,
              ),
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.transparent,
                hintText: widget.searchHint ?? context.l10n.searchEllipsis,
                hintStyle: TextStyle(
                  color: theme.colorScheme.onSurface.opaque(0.45),
                  fontSize: 13.5,
                  fontFamily: 'GoogleSans',
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
          if (widget.searchController != null &&
              widget.searchController!.text.isNotEmpty)
            IconButton(
              onPressed: () {
                widget.searchController?.clear();
                widget.onSearchChanged?.call('');
              },
              icon: Icon(
                Icons.cancel_rounded,
                color: theme.colorScheme.onSurface.opaque(0.4),
                size: 18,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            ),
        ],
      ),
    );
  }
}
