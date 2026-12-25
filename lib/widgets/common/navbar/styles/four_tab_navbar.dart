import 'package:anymex/widgets/common/look_panel.dart';
import 'package:anymex/constants/app_look.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/common/navbar.dart';
import 'package:anymex/widgets/common/navbar/navbar_registry.dart';
import 'package:flutter/material.dart';

/// Glass bar that floats over the page. The open tab sits on a lighter
/// capsule.
class FourTabNavBarStyle extends NavBarStyleDef {
  @override
  String get id => 'fourTab';

  @override
  String get displayName => 'AnymeX bar';

  @override
  String get description => 'Glass bar with a label under every icon';

  @override
  Widget buildNavBar(BuildContext context, NavBarProps props) {
    return _FourTabNavBar(props: props);
  }
}

class _FourTabNavBar extends StatelessWidget {
  final NavBarProps props;

  const _FourTabNavBar({required this.props});

  @override
  Widget build(BuildContext context) {
    final items = props.items.cast<NavItem>();

    if (props.isDesktop) {
      return Container(
        margin: props.margin,
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: context.lookCard,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              SizedBox(
                height: 64,
                child: _FourTabItem(
                  item: items[i],
                  selected: i == props.currentIndex,
                  onTap: () => items[i].onTap(i),
                ),
              ),
              if (i == props.currentIndex && items[i].subWidget != null)
                items[i].subWidget!,
            ],
          ],
        ),
      );
    }

    // On iPhones with a home indicator the bar sits right above it.
    final homeIndicator = MediaQuery.paddingOf(context).bottom;
    final bottom = (homeIndicator > 0 ? homeIndicator : 14.0) +
        (props.margin?.bottom ?? 0);
    final surface = Theme.of(context).colorScheme.surface;

    return Stack(
      children: [
        // Only a fade: taps and scrolling go through to the page below.
        // On a turned phone the bar is narrow, so its fade would show edges.
        if (MediaQuery.sizeOf(context).width <= 600)
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    surface.withValues(alpha: 0),
                    surface.withValues(alpha: 0.88),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 26, 16, bottom),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: LookGlass(
                borderRadius: BorderRadius.circular(34),
                opacity: 0.74,
                child: SizedBox(
                  height: 66,
                  child: Padding(
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    for (var i = 0; i < items.length; i++)
                      Expanded(
                        child: _FourTabItem(
                          item: items[i],
                          selected: i == props.currentIndex,
                          onTap: () => items[i].onTap(i),
                        ),
                      ),
                  ],
                ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FourTabItem extends StatelessWidget {
  final NavItem item;
  final bool selected;
  final VoidCallback onTap;

  const _FourTabItem({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = selected
        ? colors.onSurface
        : colors.onSurface.withValues(alpha: 0.78);

    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: AnimatedOpacity(
                opacity: selected ? 1 : 0,
                duration: const Duration(milliseconds: 220),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.onSurface.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 24,
                  child: Center(
                    child: item.altIcon ??
                        Icon(
                          selected ? item.selectedIcon : item.unselectedIcon,
                          size: 23,
                          color: foreground,
                        ),
                  ),
                ),
                const SizedBox(height: 3),
                AnymeXText.semiBold(
                  item.label,
                  size: 11,
                  maxLines: 1,
                  color: foreground,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
