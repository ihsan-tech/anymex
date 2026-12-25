import 'package:flutter/material.dart';

/// Keeps the clock readable: rows fade out before they pass behind it.
/// Shows only once the page has been moved.
class TopFade extends StatelessWidget {
  final ScrollController scroll;

  const TopFade({super.key, required this.scroll});

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    final top = MediaQuery.paddingOf(context).top;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: top + 26,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: scroll,
          builder: (context, child) {
            final moved = scroll.hasClients ? scroll.offset : 0.0;
            return Opacity(
              opacity: (moved / 120).clamp(0.0, 1.0),
              child: child,
            );
          },
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  surface.withValues(alpha: 0.96),
                  surface.withValues(alpha: 0.8),
                  surface.withValues(alpha: 0),
                ],
                stops: const [0, 0.55, 1],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
