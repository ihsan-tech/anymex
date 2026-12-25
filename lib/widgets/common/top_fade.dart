import 'package:flutter/foundation.dart' show Listenable;
import 'package:flutter/material.dart';

/// Keeps the clock readable: rows fade out before they pass behind it.
/// Shows only once the page has been moved.
class TopFade extends StatelessWidget {
  final ScrollController scroll;

  const TopFade({super.key, required this.scroll});

  @override
  Widget build(BuildContext context) => _Fade(
        moved: scroll,
        offset: () => scroll.hasClients ? scroll.offset : 0.0,
      );
}

/// The same fade for any page that scrolls up and down inside [child].
class ScrollFade extends StatefulWidget {
  final Widget child;

  const ScrollFade({super.key, required this.child});

  @override
  State<ScrollFade> createState() => _ScrollFadeState();
}

class _ScrollFadeState extends State<ScrollFade> {
  final _offset = ValueNotifier<double>(0);

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: NotificationListener<ScrollUpdateNotification>(
            onNotification: (n) {
              if (n.metrics.axis == Axis.vertical && n.depth == 0) {
                _offset.value = n.metrics.pixels;
              }
              return false;
            },
            child: widget.child,
          ),
        ),
        _Fade(moved: _offset, offset: () => _offset.value),
      ],
    );
  }
}

class _Fade extends StatelessWidget {
  final Listenable moved;
  final double Function() offset;

  const _Fade({required this.moved, required this.offset});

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
          animation: moved,
          builder: (context, child) => Opacity(
            opacity: (offset() / 120).clamp(0.0, 1.0),
            child: child,
          ),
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
