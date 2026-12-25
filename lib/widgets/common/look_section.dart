import 'package:anymex/constants/app_look.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_image_button.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:flutter/material.dart';

/// Bold name of a row, with an optional "See all" on the right.
class LookSectionTitle extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;
  final EdgeInsetsGeometry padding;

  const LookSectionTitle({
    super.key,
    required this.title,
    this.onSeeAll,
    this.padding = const EdgeInsets.symmetric(horizontal: AppLook.gutter),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: SizedBox(
        height: 32,
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: AnymeXText.bold(title, size: 21, maxLines: 1),
              ),
            ),
            if (onSeeAll != null) LookSeeAll(onTap: onSeeAll!, of: title),
          ],
        ),
      ),
    );
  }
}

class LookSeeAll extends StatelessWidget {
  final VoidCallback onTap;

  /// What is opened, for people who use VoiceOver.
  final String of;

  const LookSeeAll({super.key, required this.onTap, required this.of});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.secondary;
    return Semantics(
      button: true,
      label: 'See all, $of',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Row(
            children: [
              AnymeXText.semiBold('See all', size: 14, color: color),
              const SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded, size: 20, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

/// The person's lists as equal tiles in one row: icon, name and how many.
class HomeListTiles extends StatelessWidget {
  final List<Widget> children;

  const HomeListTiles({super.key, required this.children});

  static ImageButton? _button(Widget widget) {
    if (widget is ImageButton) return widget;
    if (widget is Padding && widget.child != null) {
      return _button(widget.child!);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final buttons = children.map(_button).nonNulls.toList();
    if (buttons.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppLook.gutter, 10, AppLook.gutter, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const LookSectionTitle(title: 'My lists', padding: EdgeInsets.zero),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < buttons.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: _tile(context, buttons[i], buttons.length)),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, ImageButton button, int count) {
    var name = ImageButton.nameOf(button.buttonText);
    if (name.toLowerCase().endsWith(' list')) {
      name = name.substring(0, name.length - 5);
    }
    final sub = (button.subText ?? '').replaceAll(RegExp(r' items$'), ' titles');
    return Semantics(
      button: true,
      label: sub.isEmpty ? name : '$name, $sub',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: button.onPressed,
        onLongPress: button.onLongPress,
        child: Container(
          height: 88,
          padding: EdgeInsets.fromLTRB(count > 3 ? 10 : 12, 12, 6, 10),
          decoration: BoxDecoration(
            color: context.lookCard,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(button.tagIcon ?? Icons.auto_awesome_outlined,
                  size: 20, color: Theme.of(context).colorScheme.secondary),
              const Spacer(),
              AnymeXText.semiBold(name, size: 14, maxLines: 1),
              if (sub.isNotEmpty)
                AnymeXText(sub,
                    size: 12, maxLines: 1, color: context.lookMuted),
            ],
          ),
        ),
      ),
    );
  }
}
