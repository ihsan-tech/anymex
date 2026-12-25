import 'package:anymex/constants/app_look.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/common/round_button.dart';
import 'package:flutter/material.dart';

/// Inside of a player sheet: handle, centred title, close button, content.
class WatchSettingsPane extends StatelessWidget {
  final String title;
  final Widget? subtitle;
  final VoidCallback onClose;
  final Widget? tabBar;
  final List<Widget>? actions;
  final Widget child;

  const WatchSettingsPane({
    super.key,
    required this.title,
    this.subtitle,
    required this.onClose,
    this.tabBar,
    this.actions,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);

    return Padding(
      padding: EdgeInsets.only(
        left: insets.left * 0.6,
        right: insets.right * 0.6,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          Center(
            child: Container(
              width: 58,
              height: 4,
              decoration: BoxDecoration(
                color: context.lookMuted.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 96),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnymeXText.semiBold(
                        title,
                        size: 18,
                        maxLines: 1,
                        textAlign: TextAlign.center,
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        subtitle!,
                      ],
                    ],
                  ),
                ),
                Row(
                  children: [
                    ...?actions,
                    const Spacer(),
                    RoundButton(
                      size: 36,
                      iconSize: 18,
                      icon: Icons.close_rounded,
                      label: MaterialLocalizations.of(context)
                          .closeButtonTooltip,
                      onTap: onClose,
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (tabBar != null) tabBar!,
          Expanded(child: child),
        ],
      ),
    );
  }
}
