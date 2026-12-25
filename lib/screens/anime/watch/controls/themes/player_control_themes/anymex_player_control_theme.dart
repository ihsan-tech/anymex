import 'dart:io';
import 'dart:ui' as ui;

import 'package:anymex/l10n/l10n_extension.dart';
import 'package:anymex/screens/anime/watch/controller/player_controller.dart';
import 'package:anymex/screens/anime/watch/controls/themes/setup/player_control_theme.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/bottom_sheet.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/decoder_quick_button.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/progress_slider.dart';
import 'package:anymex/services/cast/widgets/cast_device_dialog.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_bottomsheet.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_section_builder.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_tile.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Title in the middle, large play button, outlined pills under the bar.
/// Less used actions sit in the "more" sheet so the picture stays clear.
class AnymeXPlayerControlTheme extends PlayerControlTheme {
  AnymeXPlayerControlTheme();

  static const String themeId = 'anymex';

  @override
  String get id => themeId;

  @override
  String get name => 'AnymeX';

  @override
  Widget buildTopControls(BuildContext context, PlayerController controller) {
    return Obx(() {
      final visible = controller.showControls.value;

      if (controller.isLocked.value) {
        if (!visible) return const SizedBox.shrink();
        return SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Align(
              alignment: Alignment.topRight,
              child: _RoundControl(
                icon: CupertinoIcons.lock_open,
                label: context.l10n.lockControls,
                onTap: () => controller.isLocked.value = false,
              ),
            ),
          ),
        );
      }

      final title = _showTitle(controller);
      final episode = _episodeTitle(controller);

      return IgnorePointer(
        ignoring: !visible,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: controller.overlayAnimationDuration(240),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: SizedBox(
                height: 46,
                child: NavigationToolbar(
                  centerMiddle: true,
                  middleSpacing: 12,
                  leading: Align(
                    widthFactor: 1,
                    child: _RoundControl(
                      icon: CupertinoIcons.back,
                      label: context.l10n.back,
                      onTap: () => Get.back(),
                    ),
                  ),
                  middle: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnymeXText.semiBold(
                        title,
                        size: 16,
                        maxLines: 1,
                        color: Colors.white,
                      ),
                      if (episode != title)
                        AnymeXText(
                          episode,
                          size: 12,
                          maxLines: 1,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _RoundControl(
                        icon: CupertinoIcons.lock,
                        label: context.l10n.lockControls,
                        onTap: () => controller.isLocked.value = true,
                      ),
                      const SizedBox(width: 8),
                      _castButton(context, controller),
                      const SizedBox(width: 8),
                      _RoundControl(
                        icon: CupertinoIcons.ellipsis,
                        label: context.l10n.playerSettings,
                        onTap: () => _showMore(context, controller),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _castButton(BuildContext context, PlayerController controller) {
    return Obx(() {
      final available = controller.isAirplayAvailable.value;
      final airPlay =
          Platform.isIOS && controller.isNativePlayer && available;
      return _RoundControl(
        icon: airPlay ? Icons.airplay_rounded : CupertinoIcons.tv,
        label: airPlay
            ? controller.airPlayDeviceName.value ?? 'AirPlay'
            : context.l10n.castToDevice,
        onTap: () => airPlay
            ? controller.showAirPlayPicker()
            : CastDeviceDialog.show(context, controller),
      );
    });
  }

  @override
  Widget buildCenterControls(
      BuildContext context, PlayerController controller) {
    return Obx(() {
      if (controller.isLocked.value) return const SizedBox.shrink();
      final visible = controller.showControls.value;
      final step = controller.seekDuration.value;

      return IgnorePointer(
        ignoring: !visible,
        child: Center(
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: controller.overlayAnimationDuration(220),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _SeekControl(
                  seconds: step,
                  forward: false,
                  onTap: () => controller.megaSeek(-step),
                ),
                const SizedBox(width: 52),
                SizedBox(
                  width: 72,
                  height: 72,
                  child: controller.isBuffering.value
                      ? const Center(
                          child: SizedBox(
                            width: 40,
                            height: 40,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              color: Colors.white,
                            ),
                          ),
                        )
                      : Semantics(
                          button: true,
                          label: context.l10n.playerPlay,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: controller.togglePlayPause,
                            child: Icon(
                              controller.isPlaying.value
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 62,
                              color: Colors.white,
                              shadows: _softShadow,
                            ),
                          ),
                        ),
                ),
                const SizedBox(width: 52),
                _SeekControl(
                  seconds: step,
                  forward: true,
                  onTap: () => controller.megaSeek(step),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  @override
  Widget buildBottomControls(
      BuildContext context, PlayerController controller) {
    return Obx(() {
      final visible = controller.showControls.value;
      if (controller.isLocked.value) return const SizedBox.shrink();

      // Only the skip button stays when an intro or ending is on screen.
      if (!visible) {
        if (controller.currentSkipInterval.value == null) {
          return const SizedBox.shrink();
        }
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Align(
              alignment: Alignment.bottomRight,
              heightFactor: 1,
              child: _skipPill(controller),
            ),
          ),
        );
      }

      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: controller.toggleTimestampMode,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      AnymeXText.semiBold(
                        controller.formattedPlaybackTime,
                        size: 12,
                        color: Colors.white,
                      ),
                      AnymeXText.semiBold(
                        controller.formattedEpisodeDuration,
                        size: 12,
                        color: Colors.white,
                      ),
                    ],
                  ),
                ),
              ),
              const ProgressSlider(style: SliderStyle.ios),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: constraints.maxWidth),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _PillControl(
                              icon: CupertinoIcons.speedometer,
                              label: '${_speed(controller)}x',
                              onTap: () => _togglePane(
                                  controller, controller.isSpeedPaneOpened),
                            ),
                            const SizedBox(width: 10),
                            _PillControl(
                              icon: Icons.subtitles_outlined,
                              label: context.l10n.tracks,
                              onTap: () => _togglePane(
                                  controller, controller.isTracksPaneOpened),
                            ),
                          ],
                        ),
                        const SizedBox(width: 10),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _skipPill(controller),
                            const SizedBox(width: 10),
                            _PillControl(
                              icon: CupertinoIcons.layers_alt,
                              label: context.l10n.episodes,
                              filled: true,
                              onTap: () => _togglePane(
                                  controller, controller.isEpisodePaneOpened),
                            ),
                            if (controller.canGoBackward.value) ...[
                              const SizedBox(width: 10),
                              _RoundControl(
                                icon: Icons.skip_previous_rounded,
                                label: context.l10n.previousEpisode,
                                filled: true,
                                onTap: () => controller.navigator(false),
                              ),
                            ],
                            if (controller.canGoForward.value) ...[
                              const SizedBox(width: 10),
                              _RoundControl(
                                icon: Icons.skip_next_rounded,
                                label: context.l10n.nextEpisode,
                                filled: true,
                                onTap: () => controller.navigator(true),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _skipPill(PlayerController controller) {
    return Obx(() {
      final counting = controller.isAutoSkipCountdownActive;
      return _PillControl(
        icon: counting ? CupertinoIcons.xmark : CupertinoIcons.forward,
        label: controller.skipButtonLabel,
        onTap: controller.performSkipAction,
      );
    });
  }

  void _togglePane(PlayerController controller, Rx<bool> pane) {
    final open = !pane.value;
    controller.isEpisodePaneOpened.value = false;
    controller.isTracksPaneOpened.value = false;
    controller.isSpeedPaneOpened.value = false;
    controller.isSyncSubsPaneOpened.value = false;
    controller.isSourcePaneOpened.value = false;
    pane.value = open;
  }

  void _showMore(BuildContext context, PlayerController controller) {
    Widget row(IconData icon, String title, VoidCallback action) {
      return Builder(
        builder: (sheetContext) => AnymeXTile(
          icon: icon,
          title: title,
          showChevron: false,
          onTap: () {
            Navigator.of(sheetContext).pop();
            action();
          },
        ),
      );
    }

    AnymeXSheet(
      showDragHandle: true,
      customWidget: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!controller.isOffline.value)
            AnymeXSectionBuilder(
              children: [
                row(
                    CupertinoIcons.cloud,
                    context.l10n.servers,
                    () => PlayerBottomSheets.showVideoServers(
                        context, controller)),
                row(
                    Icons.high_quality_outlined,
                    context.l10n.quality,
                    () => PlayerBottomSheets.showVideoQuality(
                        context, controller)),
              ],
            ),
          AnymeXSectionBuilder(
            children: [
              row(
                  CupertinoIcons.speaker_2,
                  context.l10n.audioTracks,
                  () =>
                      PlayerBottomSheets.showAudioTracks(context, controller)),
              if (!controller.isNativePlayer)
                row(
                    CupertinoIcons.timer,
                    context.l10n.syncSubtitles,
                    () => _togglePane(
                        controller, controller.isSyncSubsPaneOpened)),
              row(Icons.fit_screen_outlined, context.l10n.aspectRatio,
                  () => controller.toggleVideoFit()),
              row(
                  Icons.screen_rotation_rounded,
                  controller.isOrientationLocked.value
                      ? context.l10n.unlockOrientation
                      : context.l10n.lockOrientation,
                  () => controller.toggleOrientation()),
              if (!controller.isNativePlayer)
                row(
                    CupertinoIcons.slider_horizontal_3,
                    context.l10n.shadersColors,
                    () => controller.openColorProfileBottomSheet(context)),
            ],
          ),
          AnymeXSectionBuilder(
            children: [
              if (Platform.isAndroid || Platform.isIOS)
                row(CupertinoIcons.square_on_square,
                    context.l10n.pictureInPicture, () => controller.enterPip()),
              row(CupertinoIcons.tv, context.l10n.castToDevice,
                  () => CastDeviceDialog.show(context, controller)),
              row(
                  CupertinoIcons.arrow_up_right_square,
                  context.l10n.externalPlayer,
                  () => controller.launchExternalPlayer()),
              if (!(Platform.isAndroid || Platform.isIOS))
                row(CupertinoIcons.fullscreen, context.l10n.fullscreen,
                    () => controller.toggleFullScreen()),
              row(
                  CupertinoIcons.gear_alt,
                  context.l10n.playerSettings,
                  () => controller.isSettingsPaneOpened.value =
                      !controller.isSettingsPaneOpened.value),
            ],
          ),
          DecoderQuickButton.ios26(
              isMobile: Platform.isAndroid || Platform.isIOS),
        ],
      ),
    ).show(context);
  }

  String _speed(PlayerController controller) {
    final value = controller.playbackSpeed.value;
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
  }

  String _showTitle(PlayerController controller) {
    final title = controller.anilistData.title == '?'
        ? controller.folderName
        : controller.anilistData.title;
    if (title != null && title.isNotEmpty) return title;
    return _episodeTitle(controller);
  }

  String _episodeTitle(PlayerController controller) {
    final episode = controller.currentEpisode.value;
    final title = episode.title;
    if (title != null && title.isNotEmpty) return title;
    final itemName = controller.itemName;
    if (itemName != null && itemName.isNotEmpty) return itemName;
    return episode.number == 'Offline'
        ? 'Offline'
        : 'Episode ${episode.number}';
  }
}

const List<Shadow> _softShadow = [
  Shadow(color: Colors.black54, blurRadius: 14),
];

class _RoundControl extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;

  const _RoundControl({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: _Glass(
          filled: filled,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 19, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _PillControl extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;

  const _PillControl({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: _Glass(
          filled: filled,
          child: SizedBox(
            height: 44,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 18, color: Colors.white),
                  const SizedBox(width: 9),
                  AnymeXText.semiBold(
                    label,
                    size: 13,
                    maxLines: 1,
                    color: Colors.white,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Glass extends StatelessWidget {
  final bool filled;
  final Widget child;

  const _Glass({required this.filled, required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: filled
                ? Colors.white.withValues(alpha: 0.2)
                : Colors.black.withValues(alpha: 0.28),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: Colors.white.withValues(alpha: filled ? 0.06 : 0.24),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _SeekControl extends StatelessWidget {
  final int seconds;
  final bool forward;
  final VoidCallback onTap;

  const _SeekControl({
    required this.seconds,
    required this.forward,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${forward ? '+' : '-'}$seconds',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 56,
          height: 56,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.flip(
                flipX: forward,
                child: const Icon(Icons.replay_rounded,
                    size: 42, color: Colors.white, shadows: _softShadow),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: AnymeXText.semiBold(
                  '$seconds',
                  size: 11,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
