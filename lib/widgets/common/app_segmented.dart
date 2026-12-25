import 'package:anymex/constants/app_look.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Equal-width switch, such as Anime / Manga / Novel.
/// With many labels it scrolls sideways instead of squeezing the text.
class AppSegmented extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final double height;
  final double fontSize;

  /// Pill shape, for bars that float over a page.
  final bool rounded;
  final List<Widget Function(Color color, double size)?>? iconBuilders;

  const AppSegmented({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.height = 44,
    this.fontSize = 14,
    this.iconBuilders,
    this.rounded = false,
  });

  @override
  Widget build(BuildContext context) {
    final fits = labels.length <= 4;
    // Four labels of very different lengths don't fit in four equal parts.
    final byLength = labels.length == 4 &&
        labels.any((label) => label.length > 9);

    final row = Row(
      mainAxisSize: fits ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < labels.length; i++)
          if (fits)
            Expanded(
              flex: byLength ? labels[i].length + 2 : 1,
              child: _segment(context, i, scrolls: false, tight: byLength),
            )
          else
            _segment(context, i, scrolls: true),
      ],
    );

    return Container(
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: context.lookCard,
        borderRadius: BorderRadius.circular(rounded ? height / 2 : 15),
      ),
      child: fits
          ? row
          : ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: row,
              ),
            ),
    );
  }

  Widget _segment(BuildContext context, int index,
      {required bool scrolls, bool tight = false}) {
    final colors = Theme.of(context).colorScheme;
    final selected = index == selectedIndex;
    final foreground = selected ? colors.onSurface : context.lookMuted;
    final builders = iconBuilders;
    final icon =
        builders != null && index < builders.length ? builders[index] : null;

    return Builder(
      builder: (segmentContext) => Semantics(
        button: true,
        selected: selected,
        label: labels[index],
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (selected) return;
            HapticFeedback.selectionClick();
            onChanged(index);
            if (scrolls) {
              Scrollable.ensureVisible(
                segmentContext,
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                alignment: 0.5,
              );
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(
                horizontal: scrolls ? 16 : (tight ? 2 : 6)),
            decoration: BoxDecoration(
              color: selected
                  ? context.lookRaised
                  : context.lookRaised.withValues(alpha: 0),
              borderRadius:
                  BorderRadius.circular(rounded ? height / 2 - 3 : 12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  icon(foreground, fontSize + 4),
                  const SizedBox(width: 7),
                ],
                Flexible(
                  child: AnymeXText(
                    labels[index],
                    size: tight ? fontSize - 0.5 : fontSize,
                    maxLines: 1,
                    variant: TextVariant.semiBold,
                    color: foreground,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
