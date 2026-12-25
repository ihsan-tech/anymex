import 'dart:ui';

import 'package:anymex/constants/app_look.dart';
import 'package:flutter/material.dart';

/// 44 pt round button. [onImage] gives it a glass look over a picture.
class RoundButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String? label;
  final double size;
  final double iconSize;
  final bool onImage;

  const RoundButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.label,
    this.size = AppLook.touch,
    this.iconSize = 19,
    this.onImage = false,
  });

  @override
  Widget build(BuildContext context) {
    final circle = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: onImage
            ? Colors.black.withValues(alpha: 0.42)
            : context.lookRaised,
      ),
      child: Icon(
        icon,
        size: iconSize,
        color:
            onImage ? Colors.white : Theme.of(context).colorScheme.onSurface,
      ),
    );

    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: onImage
            ? ClipOval(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                  child: circle,
                ),
              )
            : circle,
      ),
    );
  }
}

class RoundBackButton extends StatelessWidget {
  final bool onImage;

  const RoundBackButton({super.key, this.onImage = false});

  @override
  Widget build(BuildContext context) {
    return Align(
      widthFactor: 1,
      heightFactor: 1,
      child: RoundButton(
        icon: Icons.arrow_back_ios_new_rounded,
        iconSize: 17,
        label: MaterialLocalizations.of(context).backButtonTooltip,
        onImage: onImage,
        onTap: () => Navigator.of(context).maybePop(),
      ),
    );
  }
}
