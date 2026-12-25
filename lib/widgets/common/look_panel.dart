import 'dart:ui';

import 'package:anymex/constants/app_look.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:flutter/material.dart';

/// Colours of a floating panel: cards inside it are lighter than on a page.
class LookPanelTheme extends StatelessWidget {
  final Widget child;

  const LookPanelTheme({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness == Brightness.light) {
      return LookPanelScope(child: child);
    }
    final base = context.lookSheet;
    return LookPanelScope(
      child: Theme(
        data: theme.copyWith(
          colorScheme: theme.colorScheme.copyWith(surface: base),
        ),
        child: child,
      ),
    );
  }
}

/// Rows below this are drawn the way panels show them: a name on the left
/// and the choice on the right, without icons and long descriptions.
class LookPanelScope extends InheritedWidget {
  const LookPanelScope({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LookPanelScope>() != null;

  @override
  bool updateShouldNotify(LookPanelScope oldWidget) => false;
}

/// Rounded glass that a panel sits on.
class LookGlass extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final double opacity;
  final bool blur;
  final Color? color;

  const LookGlass({
    super.key,
    required this.child,
    this.borderRadius =
        const BorderRadius.all(Radius.circular(AppLook.panelRadius)),
    this.opacity = 0.8,
    this.blur = true,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final base = color ?? context.lookSheet;
    final line = Theme.of(context).colorScheme.onSurface;
    final content = DecoratedBox(
      decoration: BoxDecoration(
        color: base.withValues(alpha: blur ? opacity : 1),
        borderRadius: borderRadius,
        border: Border.all(color: line.withValues(alpha: 0.1)),
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
    return ClipRRect(
      borderRadius: borderRadius,
      child: blur
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
              child: content,
            )
          : content,
    );
  }
}

class LookHandle extends StatelessWidget {
  const LookHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 38,
          height: 5,
          decoration: BoxDecoration(
            color: Theme.of(context)
                .colorScheme
                .onSurface
                .withValues(alpha: 0.32),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      );
}

/// Bold name on the left, small actions and the close button on the right.
class LookPanelHeader extends StatelessWidget {
  final String title;
  final Widget? subtitle;
  final List<Widget> actions;
  final VoidCallback? onClose;

  /// Shown in front of the name on a page inside the panel.
  final VoidCallback? onBack;
  final double size;

  const LookPanelHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.onClose,
    this.onBack,
    this.size = 22,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        children: [
          if (onBack != null)
            Semantics(
              button: true,
              label: MaterialLocalizations.of(context).backButtonTooltip,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onBack,
                child: const SizedBox(
                  width: 34,
                  height: 44,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                  ),
                ),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                AnymeXText.bold(title, size: size, maxLines: 1),
                if (subtitle != null) ...[
                  const SizedBox(height: 1),
                  subtitle!,
                ],
              ],
            ),
          ),
          for (final action in actions) ...[
            const SizedBox(width: 6),
            action,
          ],
          if (onClose != null) LookCloseButton(onTap: onClose!),
        ],
      ),
    );
  }
}

class LookCloseButton extends StatelessWidget {
  final VoidCallback onTap;

  const LookCloseButton({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    return Semantics(
      button: true,
      label: MaterialLocalizations.of(context).closeButtonTooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Align(
            alignment: Alignment.centerRight,
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.close_rounded, size: 18, color: color),
            ),
          ),
        ),
      ),
    );
  }
}

/// Text that works as a button, such as "Reset".
class LookTextAction extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;

  const LookTextAction({super.key, required this.label, this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.secondary;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 5),
              ],
              AnymeXText.semiBold(label, size: 15, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

/// The main button of a panel or page.
class LookMainButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final double height;
  final double radius;

  const LookMainButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.height = 54,
    this.radius = 22,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: AppLook.action,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 24, color: Colors.white),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: AnymeXText.bold(label,
                  size: 16, maxLines: 1, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small heading above chips or a group.
class LookGroupTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const LookGroupTitle(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
        child: Row(
          children: [
            Expanded(
              child: AnymeXText.semiBold(title, size: 15.5, maxLines: 1),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

/// Rows that belong together, with thin lines between them.
class LookGroup extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsetsGeometry margin;

  const LookGroup({
    super.key,
    required this.children,
    this.margin = const EdgeInsets.only(bottom: 14),
  });

  static Color fill(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.07);

  static Widget line(BuildContext context) => Divider(
        height: 1,
        thickness: 1,
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08),
      );

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: margin,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: fill(context),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) line(context),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// One row: name, and on the right what is chosen or a control.
class LookRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? value;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool chevron;
  final bool selected;
  final bool enabled;

  const LookRow({
    super.key,
    required this.title,
    this.subtitle,
    this.value,
    this.leading,
    this.trailing,
    this.onTap,
    this.chevron = false,
    this.selected = false,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final sub = subtitle ?? '';
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.45,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 7, 14, 7),
              child: Row(
                children: [
                  if (leading != null) ...[
                    leading!,
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnymeXText(title, size: 16, maxLines: 2),
                        if (sub.isNotEmpty) ...[
                          const SizedBox(height: 1),
                          AnymeXText(sub,
                              size: 13,
                              maxLines: 2,
                              color: context.lookMuted),
                        ],
                      ],
                    ),
                  ),
                  if ((value ?? '').isNotEmpty) ...[
                    const SizedBox(width: 10),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * 0.42),
                      child: AnymeXText(
                        value!,
                        size: 15,
                        maxLines: 1,
                        textAlign: TextAlign.end,
                        color: context.lookMuted,
                      ),
                    ),
                  ],
                  if (trailing != null) ...[
                    const SizedBox(width: 10),
                    trailing!,
                  ],
                  if (selected) ...[
                    const SizedBox(width: 10),
                    Icon(Icons.check_rounded,
                        size: 22, color: colors.secondary),
                  ],
                  if (chevron) ...[
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right_rounded,
                        size: 22,
                        color: colors.onSurface.withValues(alpha: 0.5)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A row that opens to show its choices below.
class LookExpandRow extends StatefulWidget {
  final String title;
  final String? value;
  final Widget child;
  final bool open;

  const LookExpandRow({
    super.key,
    required this.title,
    this.value,
    required this.child,
    this.open = false,
  });

  @override
  State<LookExpandRow> createState() => _LookExpandRowState();
}

class _LookExpandRowState extends State<LookExpandRow> {
  late bool _open = widget.open;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LookRow(
          title: widget.title,
          value: widget.value,
          onTap: () => setState(() => _open = !_open),
          trailing: AnimatedRotation(
            turns: _open ? 0.25 : 0,
            duration: const Duration(milliseconds: 200),
            child: Icon(
              Icons.chevron_right_rounded,
              size: 22,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.5),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _open
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(12, 2, 12, 14),
                  child: widget.child,
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// Minus, the number and plus.
class LookStepper extends StatelessWidget {
  final String text;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  /// Typing the number in place of tapping many times.
  final VoidCallback? onTapText;
  final double textWidth;

  const LookStepper({
    super.key,
    required this.text,
    this.onLess,
    this.onMore,
    this.onTapText,
    this.textWidth = 76,
  });

  Widget _button(BuildContext context, IconData icon, String label,
      VoidCallback? onTap) {
    final color = Theme.of(context).colorScheme.onSurface;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 42,
          height: 44,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: onTap == null ? 0.06 : 0.16),
              ),
              child: Icon(icon,
                  size: 20,
                  color: color.withValues(alpha: onTap == null ? 0.35 : 1)),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _button(context, Icons.remove_rounded, 'Less', onLess),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTapText,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: textWidth, minHeight: 44),
            child: Center(
              widthFactor: 1,
              child: AnymeXText.bold(text, size: 16, maxLines: 1),
            ),
          ),
        ),
        _button(context, Icons.add_rounded, 'More', onMore),
      ],
    );
  }
}

/// A second, quieter row of tabs below a segmented switch.
class LookSmallTabs extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const LookSmallTabs({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Semantics(
              button: true,
              selected: i == selectedIndex,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: Container(
                  height: 36,
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: i == selectedIndex ? 1 : 0.1),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: AnymeXText.semiBold(
                    labels[i],
                    size: 14,
                    color: i == selectedIndex
                        ? Theme.of(context).colorScheme.onPrimary
                        : color,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
