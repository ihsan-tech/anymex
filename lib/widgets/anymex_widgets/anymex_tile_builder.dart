import 'package:anymex/widgets/common/look_panel.dart';
import 'package:anymex/constants/app_look.dart';
import 'package:anymex/controllers/settings/settings.dart';
import 'package:anymex/utils/theme_extensions.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_section_builder.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_tile.dart';
import 'package:flutter/material.dart';
import 'package:material_3_expressive/material_3_expressive.dart';

class AnymeXTileBuilder<T> extends StatelessWidget {
  final List<T> items;
  final T? selectedItem;
  final List<T>? selectedItems;
  final bool Function(T)? isSelected;
  final String Function(T) getTitle;
  final String Function(T)? getSubtitle;
  final Widget Function(T)? getSubtitleWidget;
  final IconData Function(T)? getIcon;
  final Widget Function(T)? getLeading;
  final Widget Function(T)? getTrailing;
  final Function(T) onItemPressed;
  final bool isRadio;
  final bool isSelection;
  final bool Function(T)? showChevron;
  final TextStyle Function(T)? getTitleStyle;
  final TextStyle Function(T)? getSubtitleStyle;
  final bool Function(T)? isEnabled;
  final int? maxLines;
  final bool autoResize;
  final bool lazy;
  final TileStyle? style;
  final M3EShapeKind? iconShape;
  final Color? selectedBackgroundColor;
  final Color? selectedForegroundColor;
  final Color? selectedSubtitleColor;

  final List<Widget>? headerChildren;
  final List<Widget>? children;

  final List<Widget>? footerChildren;

  const AnymeXTileBuilder({
    super.key,
    required this.items,
    this.selectedItem,
    this.selectedItems,
    this.isSelected,
    required this.getTitle,
    this.getSubtitle,
    this.getSubtitleWidget,
    this.getIcon,
    this.getLeading,
    this.getTrailing,
    required this.onItemPressed,
    this.isRadio = true,
    this.isSelection = true,
    this.showChevron,
    this.isEnabled,
    this.maxLines = 4,
    this.autoResize = true,
    this.getTitleStyle,
    this.getSubtitleStyle,
    this.lazy = false,
    this.style,
    this.iconShape,
    this.selectedBackgroundColor,
    this.selectedForegroundColor,
    this.selectedSubtitleColor,
    this.headerChildren,
    this.children,
    this.footerChildren,
  });

  bool _isItemChecked(T item) {
    if (isSelected != null) return isSelected!(item);
    if (selectedItems != null) return selectedItems!.contains(item);
    return item == selectedItem;
  }

  @override
  Widget build(BuildContext context) {
    final hasIcons = getIcon != null || getLeading != null;
    final separatorIndent = hasIcons ? 66.0 : 16.0;
    final colors = context.colors;
    final resolvedHeaderChildren = headerChildren ?? children ?? [];
    final footerItems = footerChildren ?? [];
    final effectiveStyle = style ??
        (settingsController.tileStyle == 1
            ? TileStyle.modern
            : TileStyle.classic);
    final isModern = effectiveStyle == TileStyle.modern;
    final effectiveIconShape =
        iconShape ?? AnymeXTileScope.of(context)?.iconShape;

    if (LookPanelScope.of(context)) {
      return _buildInPanel(context, resolvedHeaderChildren, footerItems);
    }

    if (isSelection &&
        resolvedHeaderChildren.isEmpty &&
        footerItems.isEmpty) {
      final states = [for (final item in items) _isItemChecked(item)];

      Widget buildSelectionTile(int i) {
        final item = items[i];
        final on = states[i];
        final margin = EdgeInsets.only(top: i == 0 ? 0.0 : 4.0);

        final bg = on
            ? (selectedBackgroundColor ?? context.lookRaised)
            : Colors.transparent;
        final fg = on
            ? (selectedForegroundColor ?? colors.primary)
            : colors.onSurface;
        final subFg = on
            ? (selectedSubtitleColor ??
                (selectedForegroundColor != null
                    ? selectedForegroundColor!
                        .opaque(0.82, iReallyMeanIt: true)
                    : colors.onSurfaceVariant))
            : colors.onSurfaceVariant;
        final subtitle = getSubtitle?.call(item);
        final subtitleWidget = getSubtitleWidget?.call(item);
        final icon = getIcon?.call(item);
        final leadingWidget = getLeading?.call(item);
        final hasPrefix = icon != null || leadingWidget != null;
        final tileRadius = BorderRadius.circular(10);
        final enabled = isEnabled?.call(item) ?? true;

        return MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: enabled ? () => onItemPressed(item) : null,
            child: AnimatedContainer(
              duration: Duration(milliseconds: isRadio ? 350 : 300),
              curve: Curves.easeOutCubic,
              margin: margin,
              padding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical:
                    (subtitle != null || subtitleWidget != null) ? 11 : 14,
              ),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: tileRadius,
              ),
              child: Row(
                  children: [
                    if (hasPrefix) ...[
                      SizedBox(
                        width: 26,
                        height: 26,
                        child: Center(
                          child: leadingWidget ??
                              Icon(
                                icon,
                                size: 20,
                                color: on
                                    ? (selectedForegroundColor ??
                                        colors.primary)
                                    : colors.onSurface,
                              ),
                        ),
                      ),
                      const SizedBox(width: 14),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnymeXText.semiBold(
                            getTitle(item),
                            size: 14.5,
                            color: fg,
                            maxLines: maxLines ?? 2,
                            autoResize: autoResize,
                          ),
                          if (subtitleWidget != null) ...[
                            const SizedBox(height: 2),
                            subtitleWidget,
                          ] else if (subtitle != null &&
                              subtitle.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            AnymeXText(
                              subtitle,
                              size: 12,
                              color: subFg,
                              maxLines: maxLines ?? 2,
                              autoResize: autoResize,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    if (isRadio)
                      AnimatedOpacity(
                        opacity: on ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 300),
                        curve: const Cubic(0.34, 1.6, 0.64, 1),
                        child: AnimatedScale(
                          scale: on ? 1.0 : 0.3,
                          duration: const Duration(milliseconds: 300),
                          curve: const Cubic(0.34, 1.6, 0.64, 1),
                          child: Icon(
                            Icons.check_rounded,
                            size: 20,
                            color: colors.primary,
                          ),
                        ),
                      )
                    else
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: on
                              ? (selectedForegroundColor ?? colors.primary)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            width: 2,
                            color: on
                                ? (selectedForegroundColor ?? colors.primary)
                                : colors.outline,
                          ),
                        ),
                        child: Center(
                          child: AnimatedOpacity(
                            opacity: on ? 1.0 : 0.0,
                            duration: const Duration(milliseconds: 300),
                            curve: const Cubic(0.34, 1.7, 0.64, 1),
                            child: AnimatedScale(
                              scale: on ? 1.0 : 0.0,
                              duration: const Duration(milliseconds: 300),
                              curve: const Cubic(0.34, 1.7, 0.64, 1),
                              child: Icon(
                                Icons.check_rounded,
                                size: 18,
                                color: selectedBackgroundColor ??
                                    colors.onPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
      }

      if (lazy) {
        return ListView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const BouncingScrollPhysics(),
          itemCount: items.length,
          itemBuilder: (context, index) => buildSelectionTile(index),
        );
      }

      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < items.length; i++) buildSelectionTile(i),
        ],
      );
    }

    if (lazy) {
      final totalCount =
          resolvedHeaderChildren.length + items.length + footerItems.length;

      final listView = ListView.separated(
        padding: EdgeInsets.zero,
        shrinkWrap: true,
        physics: const BouncingScrollPhysics(),
        itemCount: totalCount,
        separatorBuilder: (context, index) => isModern
            ? const SizedBox(height: 2.0)
            : Divider(
                height: 1,
                thickness: 0.6,
                indent: separatorIndent,
                endIndent: 16,
                color: colors.onSurface.opaque(0.08, iReallyMeanIt: true),
              ),
        itemBuilder: (context, index) {
          BorderRadius radius;
          if (isModern) {
            if (totalCount == 1) {
              radius = BorderRadius.circular(10);
            } else if (index == 0) {
              radius = const BorderRadius.vertical(
                top: Radius.circular(10),
                bottom: Radius.circular(4.0),
              );
            } else if (index == totalCount - 1) {
              radius = const BorderRadius.vertical(
                top: Radius.circular(4.0),
                bottom: Radius.circular(10),
              );
            } else {
              radius = BorderRadius.circular(4.0);
            }
          } else {
            if (totalCount == 1) {
              radius = BorderRadius.circular(10);
            } else if (index == 0) {
              radius = const BorderRadius.vertical(top: Radius.circular(10));
            } else if (index == totalCount - 1) {
              radius =
                  const BorderRadius.vertical(bottom: Radius.circular(10));
            } else {
              radius = BorderRadius.zero;
            }
          }

          if (index < resolvedHeaderChildren.length) {
            final child = resolvedHeaderChildren[index];
            return AnymeXTileScope(
              borderRadius: radius,
              backgroundColor: isModern
                  ? colors.surfaceContainer.opaque(0.45, iReallyMeanIt: true)
                  : null,
              style: effectiveStyle,
              iconShape: effectiveIconShape,
              child: ClipRRect(
                borderRadius: radius,
                child: child,
              ),
            );
          }

          final footerStartIndex =
              resolvedHeaderChildren.length + items.length;
          if (index >= footerStartIndex) {
            final child = footerItems[index - footerStartIndex];
            return AnymeXTileScope(
              borderRadius: radius,
              backgroundColor: isModern
                  ? colors.surfaceContainer.opaque(0.45, iReallyMeanIt: true)
                  : null,
              style: effectiveStyle,
              iconShape: effectiveIconShape,
              child: ClipRRect(
                borderRadius: radius,
                child: child,
              ),
            );
          }

          final itemIndex = index - resolvedHeaderChildren.length;
          final item = items[itemIndex];

          if (!isSelection) {
            return AnymeXTile(
              title: getTitle(item),
              subtitle: getSubtitle?.call(item),
              subtitleWidget: getSubtitleWidget?.call(item),
              icon: getIcon?.call(item),
              leading: getLeading?.call(item),
              trailing: getTrailing?.call(item),
              onTap: () => onItemPressed(item),
              enabled: isEnabled?.call(item) ?? true,
              showChevron: showChevron?.call(item) ?? false,
              maxLines: maxLines,
              autoResize: autoResize,
              titleStyle: getTitleStyle?.call(item),
              subtitleStyle: getSubtitleStyle?.call(item),
              borderRadius: radius,
              style: effectiveStyle,
              iconShape: effectiveIconShape,
            );
          }

          final checked = isSelected != null
              ? isSelected!(item)
              : (selectedItems != null
                  ? selectedItems!.contains(item)
                  : item == selectedItem);

          if (isRadio) {
            return AnymeXTile.radio(
              title: getTitle(item),
              subtitle: getSubtitle?.call(item),
              subtitleWidget: getSubtitleWidget?.call(item),
              icon: getIcon?.call(item),
              leading: getLeading?.call(item),
              selected: checked,
              onTap: () => onItemPressed(item),
              titleStyle: getTitleStyle?.call(item),
              subtitleStyle: getSubtitleStyle?.call(item),
              borderRadius: radius,
              style: effectiveStyle,
              iconShape: effectiveIconShape,
            );
          } else {
            return AnymeXTile.checkbox(
              title: getTitle(item),
              subtitle: getSubtitle?.call(item),
              icon: getIcon?.call(item),
              leading: getLeading?.call(item),
              value: checked,
              onChanged: (_) => onItemPressed(item),
              titleStyle: getTitleStyle?.call(item),
              subtitleStyle: getSubtitleStyle?.call(item),
              borderRadius: radius,
              style: effectiveStyle,
            );
          }
        },
      );

      if (isModern) {
        return listView;
      }

      return Material(
        color: context.lookCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        clipBehavior: Clip.antiAlias,
        child: listView,
      );
    }

    final itemWidgets = items.map((item) {
      if (!isSelection) {
        return AnymeXTile(
          title: getTitle(item),
          subtitle: getSubtitle?.call(item),
          subtitleWidget: getSubtitleWidget?.call(item),
          icon: getIcon?.call(item),
          leading: getLeading?.call(item),
          trailing: getTrailing?.call(item),
          onTap: () => onItemPressed(item),
          enabled: isEnabled?.call(item) ?? true,
          showChevron: showChevron?.call(item) ?? false,
          maxLines: maxLines,
          autoResize: autoResize,
          titleStyle: getTitleStyle?.call(item),
          subtitleStyle: getSubtitleStyle?.call(item),
          style: effectiveStyle,
          iconShape: effectiveIconShape,
        ) as Widget;
      }

      final checked = isSelected != null
          ? isSelected!(item)
          : (selectedItems != null
              ? selectedItems!.contains(item)
              : item == selectedItem);

      if (isRadio) {
        return AnymeXTile.radio(
          title: getTitle(item),
          subtitle: getSubtitle?.call(item),
          subtitleWidget: getSubtitleWidget?.call(item),
          icon: getIcon?.call(item),
          leading: getLeading?.call(item),
          selected: checked,
          onTap: () => onItemPressed(item),
          titleStyle: getTitleStyle?.call(item),
          subtitleStyle: getSubtitleStyle?.call(item),
          style: effectiveStyle,
          iconShape: effectiveIconShape,
        ) as Widget;
      } else {
        return AnymeXTile.checkbox(
          title: getTitle(item),
          subtitle: getSubtitle?.call(item),
          icon: getIcon?.call(item),
          value: checked,
          onChanged: (_) => onItemPressed(item),
          titleStyle: getTitleStyle?.call(item),
          subtitleStyle: getSubtitleStyle?.call(item),
          style: effectiveStyle,
        ) as Widget;
      }
    }).toList();

    return AnymeXSectionBuilder(
      margin: EdgeInsets.zero,
      separatorIndent: separatorIndent,
      style: effectiveStyle,
      iconShape: effectiveIconShape,
      children: [
        ...resolvedHeaderChildren,
        ...itemWidgets,
        ...footerItems,
      ],
    );
  }

  /// Groups of plain rows, the chosen one with a tick.
  Widget _buildInPanel(
      BuildContext context, List<Widget> header, List<Widget> footer) {
    Widget row(int i) {
      final item = items[i];
      final own = getSubtitleWidget?.call(item);
      final chosen = isSelection && _isItemChecked(item);
      final icon = getIcon?.call(item);
      final radius = BorderRadius.vertical(
        top: Radius.circular(i == 0 ? 20 : 0),
        bottom: Radius.circular(i == items.length - 1 ? 20 : 0),
      );
      return Material(
        color: LookGroup.fill(context),
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (i > 0) LookGroup.line(context),
            LookRow(
              title: getTitle(item),
              subtitle: own == null ? getSubtitle?.call(item) : null,
              leading: getLeading?.call(item) ??
                  // Choices that are only told apart by a picture keep it.
                  (!isSelection && icon != null
                      ? Icon(icon,
                          size: 21, color: context.colors.onSurface)
                      : null),
              trailing: own ?? getTrailing?.call(item),
              chevron: !isSelection && (showChevron?.call(item) ?? false),
              selected: chosen,
              enabled: isEnabled?.call(item) ?? true,
              onTap: () => onItemPressed(item),
            ),
          ],
        ),
      );
    }

    final before = header.isEmpty ? 0 : 1;
    final after = footer.isEmpty ? 0 : 1;
    final count = before + items.length + after;
    Widget at(int index) {
      if (index < before) return LookGroup(children: header);
      if (index >= before + items.length) {
        return LookGroup(
          margin: const EdgeInsets.only(top: 14),
          children: footer,
        );
      }
      return row(index - before);
    }

    if (lazy) {
      return ListView.builder(
        padding: const EdgeInsets.only(bottom: 14),
        shrinkWrap: true,
        physics: const BouncingScrollPhysics(),
        itemCount: count,
        itemBuilder: (context, index) => at(index),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [for (var i = 0; i < count; i++) at(i)],
    );
  }
}
