import 'package:anymex/widgets/common/look_panel.dart';
import 'package:flutter/material.dart';

class DelayRow extends StatelessWidget {
  final String label;
  final Duration delay;
  final ValueChanged<Duration> onChange;

  const DelayRow({
    super.key,
    required this.label,
    required this.delay,
    required this.onChange,
  });

  String _formatSeconds(double seconds) {
    if (seconds == 0) return '0.0 s';
    final prefix = seconds > 0 ? '+' : '';
    return '$prefix${seconds.toStringAsFixed(1)} s';
  }

  @override
  Widget build(BuildContext context) {
    final seconds = delay.inMicroseconds / 1000000.0;
    void change(int by) =>
        onChange(Duration(microseconds: delay.inMicroseconds + by));
    return LookRow(
      title: label,
      trailing: LookStepper(
        text: _formatSeconds(seconds),
        textWidth: 66,
        onLess: () => change(-100000),
        onMore: () => change(100000),
        // Back to zero with one tap on the number.
        onTapText: () => onChange(Duration.zero),
      ),
    );
  }
}
