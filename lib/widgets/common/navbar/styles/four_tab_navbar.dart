import 'package:anymex/constants/app_look.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/common/navbar.dart';
import 'package:anymex/widgets/common/navbar/navbar_registry.dart';
import 'package:flutter/material.dart';

/// Black floating bar with a label under every icon and a soft blue light
/// behind the open tab.
class FourTabNavBarStyle extends NavBarStyleDef {
  @override
  String get id => 'fourTab';

  @override
  String get displayName => 'AnymeX bar';

  @override
  String get description => 'Icons with labels and a soft light on the tab';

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
          borderRadius: BorderRadius.circular(30),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = Theme.of(context).colorScheme.surface;

    return Stack(
      children: [
        // Only a fade: taps and scrolling go through to the page below.
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    surface.withValues(alpha: 0),
                    surface.withValues(alpha: 0.92),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(21, 22, 21, bottom),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                height: 60,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF030303) : Colors.white,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: context.lookLine),
                ),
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
    final foreground = selected ? colors.onSurface : context.lookMuted;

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
            Positioned(
              top: 0,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: selected ? 1 : 0,
                  duration: const Duration(milliseconds: 250),
                  child: Container(
                    width: 56,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        radius: 0.62,
                        colors: [
                          AppLook.glow.withValues(alpha: 0.55),
                          AppLook.glow.withValues(alpha: 0.18),
                          AppLook.glow.withValues(alpha: 0),
                        ],
                        stops: const [0, 0.55, 1],
                      ),
                    ),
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
                          size: 21,
                          color: foreground,
                        ),
                  ),
                ),
                const SizedBox(height: 4),
                AnymeXText(
                  item.label,
                  size: 10,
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
