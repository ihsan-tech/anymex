import 'package:anymex/utils/video_options.dart';
import 'package:anymex/widgets/common/look_panel.dart';
import 'package:anymex/controllers/settings/settings.dart';
import 'package:anymex/database/data_keys/keys.dart';
import 'package:anymex/screens/anime/watch/controller/player_controller.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/episodes_pane.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/speed_popup.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/watch_settings_pane.dart';
import 'package:anymex/screens/settings/sub_settings/player/settings_player_controls.dart';
import 'package:anymex/screens/settings/sub_settings/player/settings_player_engine.dart';
import 'package:anymex/screens/settings/sub_settings/player/settings_player_shaders.dart';
import 'package:anymex/screens/settings/sub_settings/player/settings_player_subtitles.dart';
import 'package:anymex/widgets/non_widgets/reusable_checkmark.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:anymex/l10n/l10n_extension.dart';

/// How much of the video is kept ahead, for slow or uneven internet.
void pickVideoBuffer(VoidCallback onDone) {
  showSelectionDialog<String>(
    title: 'Load ahead',
    items: VideoBuffer.names.keys.toList(),
    selectedItem: VideoBuffer.choice.obs,
    getTitle: (key) => VideoBuffer.names[key]!,
    onItemSelected: (key) {
      VideoBuffer.choice = key;
      if (Get.isRegistered<PlayerController>()) {
        Get.find<PlayerController>().applyVideoBuffer();
      }
      onDone();
    },
    leadingIcon: Icons.downloading_rounded,
  );
}

class PlayerSettingsPane extends StatefulWidget {
  final PlayerController controller;

  const PlayerSettingsPane({
    super.key,
    required this.controller,
  });

  /// Opens the pane on one of its pages, such as "subtitles".
  static final RxString openAt = ''.obs;

  @override
  State<PlayerSettingsPane> createState() => _PlayerSettingsPaneState();
}

class _PlayerSettingsPaneState extends State<PlayerSettingsPane> {
  final settings = Get.find<Settings>();
  late bool _useExternalPlayer;

  @override
  void initState() {
    super.initState();
    _useExternalPlayer = PlayerKeys.useExternalPlayer.get<bool>(false);
  }

  void _closePane() {
    widget.controller.isSettingsPaneOpened.value = false;
    PlayerSettingsPane.openAt.value = '';
  }

  void _showDefaultOrientationDialog() {
    final orientations = {
      'landscape': context.l10n.orientationAutoLandscape,
      'auto_full': context.l10n.orientationAutoFull,
      'landscape_left': context.l10n.orientationLandscapeLeft,
      'landscape_right': context.l10n.orientationLandscapeRight,
      'portrait': context.l10n.orientationPortrait,
    };
    showSelectionDialog<String>(
      title: context.l10n.defaultOrientation,
      items: orientations.keys.toList(),
      selectedItem: settings.defaultOrientation.obs,
      getTitle: (value) =>
          orientations[value] ?? context.l10n.orientationAutoLandscape,
      onItemSelected: (value) {
        settings.defaultOrientation = value;
        settings.defaultPortraitMode = value == 'portrait';
        if (Get.isRegistered<PlayerController>()) {
          Get.find<PlayerController>().applyDefaultOrientation();
        }
        setState(() {});
      },
      leadingIcon: Icons.screen_rotation_rounded,
    );
  }

  void _showPlaybackSpeedDialog() {
    final speeds = loadPlaybackSpeedPresets();
    showSelectionDialog<double>(
      title: context.l10n.playbackSpeed,
      items: speeds,
      selectedItem: settings.speed.obs,
      getTitle: (s) => '${s}x',
      onItemSelected: (s) {
        settings.speed = s;
        if (!widget.controller.isClosed) {
          widget.controller.setRate(s);
        }
        setState(() {});
      },
      leadingIcon: Icons.speed_rounded,
    );
  }

  void _showResizeModeDialog() {
    const modes = ['contain', 'cover', 'fill', 'fitWidth', 'fitHeight'];
    showSelectionDialog<String>(
      title: 'Picture size',
      items: modes,
      selectedItem: settings.resizeMode.obs,
      getTitle: (m) => _sizeName(m),
      onItemSelected: (m) {
        settings.resizeMode = m;
        if (!widget.controller.isClosed) {
          widget.controller.applyConfiguredResizeMode();
        }
        setState(() {});
      },
      leadingIcon: Icons.aspect_ratio_rounded,
    );
  }

  static String _sizeName(String mode) => _sizes.entries
      .firstWhere((e) => e.key.toLowerCase() == mode.toLowerCase(),
          orElse: () => MapEntry(mode, mode))
      .value;

  static const _sizes = {
    'contain': 'Fit',
    'cover': 'Fill and cut',
    'fill': 'Stretch',
    'fitWidth': 'Full width',
    'fitHeight': 'Full height',
  };

  Widget _main(BuildContext context) {
    final l10n = context.l10n;
    final speed = settings.speed;
    void open(String page) => PlayerSettingsPane.openAt.value = page;
    return Column(
      children: [
        LookGroup(children: [
          LookRow(
            title: 'Rotation',
            value: {
                  'landscape': l10n.orientationAutoLandscape,
                  'auto_full': l10n.orientationAutoFull,
                  'landscape_left': l10n.orientationLandscapeLeft,
                  'landscape_right': l10n.orientationLandscapeRight,
                  'portrait': l10n.orientationPortrait,
                }[settings.defaultOrientation] ??
                l10n.orientationAutoLandscape,
            chevron: true,
            onTap: _showDefaultOrientationDialog,
          ),
          LookRow(
            title: 'Picture size',
            value: _sizeName(settings.resizeMode),
            chevron: true,
            onTap: _showResizeModeDialog,
          ),
          LookRow(
            title: 'Speed',
            value: '${speed == speed.roundToDouble() ? speed.toInt() : speed}×',
            chevron: true,
            onTap: _showPlaybackSpeedDialog,
          ),
        ]),
        LookGroup(children: [
          Obx(() => LookRow(
                title: 'Ambient light',
                onTap: () =>
                    settings.setAmbientMode(!settings.ambientMode.value),
                trailing: Switch(
                  value: settings.ambientMode.value,
                  onChanged: settings.setAmbientMode,
                ),
              )),
          LookRow(
            title: 'Load ahead',
            value: VideoBuffer.names[VideoBuffer.choice],
            chevron: true,
            onTap: () => pickVideoBuffer(() => setState(() {})),
          ),
          LookRow(
            title: 'Open in another player',
            onTap: () => _setExternal(!_useExternalPlayer),
            trailing:
                Switch(value: _useExternalPlayer, onChanged: _setExternal),
          ),
        ]),
        LookGroup(margin: EdgeInsets.zero, children: [
          for (final page in _pages.entries)
            LookRow(
              title: page.value.$1,
              chevron: true,
              enabled:
                  page.key != 'shaders' || !widget.controller.isNativePlayer,
              subtitle: page.key == 'shaders' && widget.controller.isNativePlayer
                  ? 'Needs the MediaKit engine'
                  : null,
              onTap: () => open(page.key),
            ),
        ]),
      ],
    );
  }

  void _setExternal(bool on) {
    setState(() => _useExternalPlayer = on);
    PlayerKeys.useExternalPlayer.set<bool>(on);
  }

  static const _pages = <String, (String, Widget)>{
    'controls': (
      'Controls and gestures',
      SettingsPlayerControls(isEmbedded: true)
    ),
    'subtitles': ('Subtitles', SettingsPlayerSubtitles(isEmbedded: true)),
    'shaders': ('Sharper video', SettingsPlayerShaders(isEmbedded: true)),
    'engine': ('Video engine', SettingsPlayerEngine(isEmbedded: true)),
  };

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final page = _pages[PlayerSettingsPane.openAt.value];
      return EpisodeSidePane(
        isVisible: widget.controller.isSettingsPaneOpened.value,
        onOverlayTap: _closePane,
        child: WatchSettingsPane(
          title: page?.$1 ?? 'Player settings',
          onClose: _closePane,
          onBack: page == null
              ? null
              : () => PlayerSettingsPane.openAt.value = '',
          child: SingleChildScrollView(
            key: ValueKey(PlayerSettingsPane.openAt.value),
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 18),
            child: page?.$2 ?? _main(context),
          ),
        ),
      );
    });
  }
}
