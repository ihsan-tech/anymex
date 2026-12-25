import 'package:anymex/constants/app_look.dart';
import 'package:flutter/material.dart';

/// Thin flat progress line, with an optional second value behind the first.
class AnymeXLinearIndicator extends StatelessWidget {
  final double? value;
  final double? secondaryValue;
  final double? minHeight;
  final Color? backgroundColor;
  final Color? color;
  final Color? secondaryColor;
  // Kept so callers don't change; the line is flat in this design.
  final double? waveAmplitude;
  final double? wavelength;
  final double? waveSpeed;

  const AnymeXLinearIndicator({
    super.key,
    this.value,
    this.secondaryValue,
    this.minHeight,
    this.backgroundColor,
    this.color,
    this.secondaryColor,
    this.waveAmplitude,
    this.wavelength,
    this.waveSpeed,
  });

  @override
  Widget build(BuildContext context) {
    final height = (minHeight ?? 3).clamp(2.0, 5.0);
    final active = color ?? Theme.of(context).colorScheme.primary;
    final track = backgroundColor ?? context.lookOutline;
    final second = secondaryValue?.clamp(0.0, 1.0);

    Widget line(double? value, Color color, Color background) =>
        LinearProgressIndicator(
          value: value,
          minHeight: height,
          color: color,
          backgroundColor: background,
        );

    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            if (second != null && second > 0) ...[
              line(second, secondaryColor ?? active.withValues(alpha: 0.35),
                  track),
              line(value?.clamp(0.0, 1.0), active, Colors.transparent),
            ] else
              line(value?.clamp(0.0, 1.0), active, track),
          ],
        ),
      ),
    );
  }
}
