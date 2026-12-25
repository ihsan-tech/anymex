import 'dart:ui';

import 'package:flutter/material.dart';

class AnimatedAppBar extends StatelessWidget {
  final bool isVisible;
  final Duration animationDuration;
  final Curve animationCurve;
  final Widget content;
  final double? height;
  final Color? backgroundColor;
  final double topPadding;
  final double bottomPadding;
  final double offset;
  final bool isAtTop; // New parameter to control transparency/blur
  final double blurSigma; // Blur intensity
  final double backgroundOpacity; // Background opacity when not at top

  const AnimatedAppBar({
    super.key,
    this.height,
    required this.isVisible,
    this.animationDuration = const Duration(milliseconds: 450),
    this.animationCurve = Curves.easeInOut,
    required this.content,
    this.backgroundColor,
    this.topPadding = 0,
    this.bottomPadding = 0,
    this.offset = 0,
    this.isAtTop = true,
    this.blurSigma = 10.0,
    this.backgroundOpacity = 0.8,
  });

  @override
  Widget build(BuildContext context) {
    final statusBarHeight = MediaQuery.paddingOf(context).top;
    final appBarHeight = height ?? 260.0;
    final appBarContentHeight = appBarHeight + topPadding + bottomPadding;

    return AnimatedPositioned(
      duration: animationDuration,
      curve: animationCurve,
      top: isVisible ? 0 : -(appBarContentHeight + statusBarHeight + offset),
      left: 0,
      right: 0,
      child: _ScrolledBackground(
        show: !isAtTop,
        color: backgroundColor ?? Theme.of(context).colorScheme.surface,
        opacity: backgroundOpacity,
        blurSigma: blurSigma,
        child: Material(
          color: Colors.transparent,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: statusBarHeight),
              if (topPadding > 0) SizedBox(height: topPadding),
              if (height != null)
                SizedBox(
                  height: height,
                  child: content,
                )
              else
                content,
              if (bottomPadding > 0) SizedBox(height: bottomPadding),
            ],
          ),
        ),
      ),
    );
  }
}

/// See-through at the top of the page, dark glass once the page has moved.
class _ScrolledBackground extends StatelessWidget {
  final bool show;
  final Color color;
  final double opacity;
  final double blurSigma;
  final Widget child;

  const _ScrolledBackground({
    required this.show,
    required this.color,
    required this.opacity,
    required this.blurSigma,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        if (show)
          Positioned.fill(
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                child: ColoredBox(color: color.withValues(alpha: opacity)),
              ),
            ),
          ),
        child,
      ],
    );
  }
}
