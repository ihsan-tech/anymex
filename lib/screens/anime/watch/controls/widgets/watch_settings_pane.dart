import 'package:anymex/widgets/common/look_panel.dart';
import 'package:flutter/material.dart';

/// Inside of a player panel: name, small actions, close button, content.
class WatchSettingsPane extends StatelessWidget {
  final String title;
  final Widget? subtitle;
  final VoidCallback onClose;
  final VoidCallback? onBack;
  final Widget? tabBar;
  final List<Widget>? actions;
  final Widget child;

  const WatchSettingsPane({
    super.key,
    required this.title,
    this.subtitle,
    required this.onClose,
    this.onBack,
    this.tabBar,
    this.actions,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 16, 6),
          child: LookPanelHeader(
            title: title,
            subtitle: subtitle,
            size: 20,
            actions: actions ?? const [],
            onClose: onClose,
            onBack: onBack,
          ),
        ),
        if (tabBar != null) tabBar!,
        Expanded(child: child),
      ],
    );
  }
}
