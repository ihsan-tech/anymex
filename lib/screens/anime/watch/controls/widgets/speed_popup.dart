import 'package:flutter/foundation.dart';
import 'package:anymex/widgets/common/look_panel.dart';
import 'package:anymex/constants/app_look.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'package:anymex/database/kv_helper.dart';
import 'package:anymex/screens/anime/watch/controller/player_controller.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/episodes_pane.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/watch_settings_pane.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_dialog.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_selectable_grid.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/common/anymex_slider_m3.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

class SpeedPopup extends StatelessWidget {
  final PlayerController controller;

  const SpeedPopup({super.key, required this.controller});

  void _closePane() {
    controller.isSpeedPaneOpened.value = false;
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() => EpisodeSidePane(
          isVisible: controller.isSpeedPaneOpened.value,
          onOverlayTap: _closePane,
          child: controller.isSpeedPaneOpened.value
              ? _SpeedPopupContent(
                  controller: controller,
                  onClose: _closePane,
                )
              : const SizedBox.shrink(),
        ));
  }
}

class _SpeedPopupContent extends StatefulWidget {
  final PlayerController controller;
  final VoidCallback onClose;

  const _SpeedPopupContent({
    required this.controller,
    required this.onClose,
  });

  @override
  State<_SpeedPopupContent> createState() => _SpeedPopupContentState();
}

const List<double> defaultPlaybackSpeedPresets = [
  0.25,
  0.5,
  0.75,
  1.0,
  1.25,
  1.5,
  1.75,
  2.0,
];

List<double> loadPlaybackSpeedPresets() {
  final saved =
      KvHelper.get<List<dynamic>>('custom_playback_speeds', defaultVal: []);
  if (saved.isNotEmpty) {
    final speeds = saved.map((e) => (e as num).toDouble()).toSet().toList()
      ..sort();
    return speeds;
  }
  return List<double>.from(defaultPlaybackSpeedPresets);
}

class _SpeedPopupContentState extends State<_SpeedPopupContent> {
  static const List<double> _defaultSpeeds = defaultPlaybackSpeedPresets;

  late List<double> _speedChips;
  late double _currentSpeed;

  @override
  void initState() {
    super.initState();
    _currentSpeed = widget.controller.playbackSpeed.value;
    _speedChips = loadPlaybackSpeedPresets();
    if (!_speedChips.contains(_currentSpeed)) {
      _speedChips.add(_currentSpeed);
      _speedChips.sort();
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  bool get _isCurrentDefault =>
      (widget.controller.settings.speed - _currentSpeed).abs() < 0.001;

  void _setSpeed(double v) {
    final rounded = (v * 100).round() / 100.0;
    setState(() => _currentSpeed = rounded);
    widget.controller.setRate(rounded);
    HapticFeedback.selectionClick();
  }

  void _removeChip(double speed) {
    if (_speedChips.length <= 1) return;
    setState(() {
      _speedChips.remove(speed);
      if (!_speedChips.contains(_currentSpeed)) {
        _currentSpeed = _speedChips.first;
      }
    });
    KvHelper.set('custom_playback_speeds', _speedChips);
    widget.controller.setRate(_currentSpeed);
    HapticFeedback.lightImpact();
  }

  void _addChip() async {
    final newSpeed = await _showAddSpeedDialog();
    if (newSpeed == null) return;
    if (_speedChips.contains(newSpeed)) {
      _setSpeed(newSpeed);
      return;
    }
    setState(() {
      _speedChips.add(newSpeed);
      _speedChips.sort();
    });
    KvHelper.set('custom_playback_speeds', _speedChips);
    _setSpeed(newSpeed);
  }

  void _restoreChips() {
    setState(() {
      _speedChips = List<double>.from(_defaultSpeeds);
      if (!_speedChips.contains(_currentSpeed)) {
        _currentSpeed = 1.0;
      }
    });
    KvHelper.set('custom_playback_speeds', _speedChips);
    widget.controller.setRate(_currentSpeed);
    HapticFeedback.mediumImpact();
  }

  String _fmt(double v) {
    if (v == 1.0) return '1×';
    final s = v.toStringAsFixed(2);
    return '${s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '')}×';
  }

  Future<double?> _showAddSpeedDialog() async {
    double value = 2.5;
    double? confirmedSpeed;
    final quickPicks = [0.33, 1.33, 1.6, 2.25, 2.5, 3.0, 5.0, 10.0, 20.0, 50.0];

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSt) {
            final colors = ctx.theme.colorScheme;
            return AnymeXDialog(
              title: context.l10n.addSpeed,
              confirmText: context.l10n.add,
              cancelText: context.l10n.actionCancel,
              onConfirm: () {
                confirmedSpeed = value;
              },
              confirmResultGetter: () => value,
              contentWidget: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: context.lookRaised,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: AnymeXText.semiBold(
                      _fmt(value),
                      style: TextStyle(
                        fontSize: 32,
                        fontFamily: 'GoogleSans',
                        color: colors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  AnymeXSliderM3(
                    min: 0.05,
                    max: 50.0,
                    divisions: 999,
                    value: value.clamp(0.05, 50.0),
                    onChanged: (v) {
                      setSt(() {
                        if (v <= 2.0) {
                          value = (v * 20).round() / 20.0;
                        } else if (v <= 10.0) {
                          value = (v * 4).round() / 4.0;
                        } else {
                          value = (v * 2).round() / 2.0;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: quickPicks.map((qp) {
                      final isSel = (value - qp).abs() < 0.01;
                      return InkWell(
                        onTap: () => setSt(() => value = qp),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isSel
                                ? colors.primary
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                      color: isSel
                          ? colors.primary
                          : context.lookOutline),
                          ),
                          child: AnymeXText.semiBold(
                            _fmt(qp),
                            style: TextStyle(
                              fontSize: 12,
                              color: isSel
                                  ? colors.onPrimary
                                  : colors.onSurface,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    return confirmedSpeed;
  }

  @override
  Widget build(BuildContext context) {
    const least = 0.25;
    const most = 4.0;
    final colors = context.theme.colorScheme;

    Widget step(IconData icon, String label, double by) => Semantics(
          button: true,
          label: label,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _setSpeed((_currentSpeed + by).clamp(0.05, 50.0)),
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(icon, size: 24, color: colors.onSurface),
            ),
          ),
        );

    return WatchSettingsPane(
      title: 'Speed',
      onClose: widget.onClose,
      actions: [
        if ((_currentSpeed - 1).abs() > 0.001)
          LookTextAction(
              label: context.l10n.actionReset, onTap: () => _setSpeed(1)),
      ],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        children: [
          Center(
            child: Semantics(
              liveRegion: true,
              child: AnymeXText.bold(_fmt(_currentSpeed), size: 50),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              step(Icons.remove_rounded, 'Slower', -0.05),
              Expanded(
                child: Slider(
                  value: _currentSpeed.clamp(least, most),
                  min: least,
                  max: most,
                  divisions: 75,
                  onChanged: (v) => _setSpeed((v * 20).round() / 20),
                ),
              ),
              step(Icons.add_rounded, 'Faster', 0.05),
            ],
          ),
          const SizedBox(height: 12),
          AnymeXSelectableGrid<double>(
            columns: 4,
            itemHeight: 48,
            selectedValue: _speedChips.firstWhereOrNull(
                    (s) => (_currentSpeed - s).abs() < 0.001) ??
                -2,
            onSelected: (v) => v < 0 ? _addChip() : _setSpeed(v),
            items: [
              for (final speed in _speedChips)
                AnymeXGridItem<double>(
                  value: speed,
                  label: _fmt(speed),
                  onLongPress:
                      _speedChips.length > 1 ? () => _removeChip(speed) : null,
                ),
              const AnymeXGridItem<double>(value: -1, label: 'Add'),
            ],
          ),
          const SizedBox(height: 16),
          LookGroup(
            children: [
              LookRow(
                title: 'Always start at ${_fmt(_currentSpeed)}',
                onTap: () => _setDefault(!_isCurrentDefault),
                trailing: Switch(
                  value: _isCurrentDefault,
                  onChanged: _setDefault,
                ),
              ),
              if (!listEquals(_speedChips, _defaultSpeeds))
                LookRow(
                  title: context.l10n.restoreDefaults,
                  chevron: true,
                  onTap: _restoreChips,
                ),
            ],
          ),
          AnymeXText(
            'Hold a speed to remove it.',
            size: 13,
            textAlign: TextAlign.center,
            color: context.lookMuted,
          ),
        ],
      ),
    );
  }

  void _setDefault(bool on) {
    widget.controller.settings.speed = on ? _currentSpeed : 1.0;
    setState(() {});
    HapticFeedback.lightImpact();
  }
}
