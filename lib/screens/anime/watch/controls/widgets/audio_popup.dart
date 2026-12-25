import 'package:anymex/widgets/common/look_panel.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'package:anymex/screens/anime/watch/controller/player_controller.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/delay_row.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_tile_builder.dart';
import 'package:anymex/screens/anime/watch/player/base_player.dart';
import 'package:anymex/utils/language.dart';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';

enum _AudioTab { source, inbuilt }

/// Sound tracks. Shown on the second tab of "Subtitles and audio".
class AudioPaneBody extends StatefulWidget {
  final PlayerController controller;

  const AudioPaneBody({super.key, required this.controller});

  @override
  State<AudioPaneBody> createState() => _AudioPaneBodyState();
}

class _AudioPaneBodyState extends State<AudioPaneBody> {
  _AudioTab _currentTab = _AudioTab.source;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final cs = theme.colorScheme;

    return Obx(() {
      final externalAudios =
          widget.controller.selectedVideo.value?.audios ?? [];

      final seenIds = <String>{};
      final embeddedAudios = widget.controller.embeddedAudioTracks.value
          .where((t) => seenIds.add(t.id))
          .toList();

      final realTracks =
          embeddedAudios.where((t) => t.id != 'no' && t.id != 'auto').toList();

      final hasSource = externalAudios.isNotEmpty;
      final hasInbuilt = realTracks.isNotEmpty;

      if (_currentTab == _AudioTab.source && !hasSource && hasInbuilt) {
        _currentTab = _AudioTab.inbuilt;
      } else if (_currentTab == _AudioTab.inbuilt && !hasInbuilt && hasSource) {
        _currentTab = _AudioTab.source;
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasSource && hasInbuilt)
            _buildTabBar(cs, theme,
                hasSource: hasSource, hasInbuilt: hasInbuilt),
          Expanded(
            child: switch (_currentTab) {
              _AudioTab.source => _buildSourceAudio(cs, theme, externalAudios),
              _AudioTab.inbuilt =>
                _buildInbuiltAudio(cs, theme, embeddedAudios),
            },
          ),
        ],
      );
    });
  }

  /// Sound earlier or later than the picture.
  List<Widget>? _delay() => widget.controller.isNativePlayer
      ? null
      : [
          Obx(() => DelayRow(
                label: 'Delay',
                delay: widget.controller.audioDelay.value,
                onChange: widget.controller.setAudioDelay,
              )),
        ];

  Widget _buildTabBar(ColorScheme cs, ThemeData theme,
      {required bool hasSource, required bool hasInbuilt}) {
    final tabs = [
      if (hasSource) context.l10n.source,
      if (hasInbuilt) context.l10n.tabInbuilt,
    ];
    if (tabs.isEmpty) return const SizedBox.shrink();

    final activeIndex = switch (_currentTab) {
      _AudioTab.source => tabs.indexOf(context.l10n.source),
      _AudioTab.inbuilt => tabs.indexOf(context.l10n.tabInbuilt),
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: LookSmallTabs(
        labels: tabs,
        selectedIndex: activeIndex.clamp(0, tabs.length - 1),
        onChanged: (index) {
          setState(() {
            final selectedTabName = tabs[index];
            _currentTab = selectedTabName == context.l10n.source
                ? _AudioTab.source
                : _AudioTab.inbuilt;
          });
        },
      ),
    );
  }

  Widget _buildSourceAudio(
      ColorScheme cs, ThemeData theme, List<dynamic> externalAudios) {
    if (externalAudios.isEmpty) {
      return _buildEmpty(cs, theme, Icons.cloud_off_rounded,
          context.l10n.noSourceAudioTracks);
    }

    final selectedFile = widget.controller.selectedExternalAudio.value?.file;
    final items = [null, ...externalAudios];
    final selectedItem = (selectedFile == null || selectedFile.isEmpty)
        ? null
        : externalAudios.firstWhereOrNull((a) => a.file == selectedFile);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: AnymeXTileBuilder(
        items: items,
        selectedItem: selectedItem,
        getTitle: (track) =>
            track == null ? 'Default' : (track.label ?? 'Track'),
        getIcon: (track) => Icons.audiotrack_rounded,
        onItemPressed: (track) => widget.controller.setExternalAudio(track),
        footerChildren: _delay(),
        lazy: true,
      ),
    );
  }

  Widget _buildInbuiltAudio(
      ColorScheme cs, ThemeData theme, List<AudioTrack> embeddedTracks) {
    final seenIds = <String>{};
    final audioTrackItems =
        embeddedTracks.where((t) => seenIds.add(t.id)).toList();

    final realTracks =
        audioTrackItems.where((t) => t.id != 'no' && t.id != 'auto').toList();
    if (realTracks.isEmpty) {
      return _buildEmpty(
          cs, theme, Icons.music_off_rounded, context.l10n.noInbuiltAudioTracks);
    }

    final selected = widget.controller.selectedAudioTrack.value;
    final selectedLayout = widget.controller.selectedAudioChannelLayout.value;

    final layouts = [
      ('mono', context.l10n.audioMono, context.l10n.channelsCount(1)),
      ('stereo', context.l10n.audioStereo, context.l10n.channelsCount(2)),
      ('5.1', context.l10n.audio51Surround, context.l10n.channelsCount(6)),
      ('7.1', context.l10n.audio71Surround, context.l10n.channelsCount(8)),
    ];

    AudioTrack? selectedAudioTrackItem = selected;
    if (selected == null ||
        selected.id == 'auto' ||
        (!audioTrackItems.any((t) => t.id == selected.id) &&
            selected.id != 'no')) {
      selectedAudioTrackItem =
          audioTrackItems.firstWhereOrNull((t) => t.id == 'auto');
    } else if (selected.id == 'no') {
      selectedAudioTrackItem =
          audioTrackItems.firstWhereOrNull((t) => t.id == 'no');
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnymeXTileBuilder<AudioTrack>(
              items: audioTrackItems,
              selectedItem: selectedAudioTrackItem,
              getTitle: (t) {
                if (t.id == 'no') return 'Off';
                if (t.id == 'auto') return 'Auto';
                if (t.language != null && t.title != null) {
                  return '${completeSubtitleLanguageName(t.language!)} ${(t.title?.isNotEmpty ?? false) ? '- ${t.title}' : ''}';
                } else if (t.language != null) {
                  return completeSubtitleLanguageName(t.language!);
                } else if (t.title != null) {
                  return t.title!;
                }
                return 'Audio Track';
              },
              getIcon: (t) => t.id == 'no'
                  ? Icons.music_off_rounded
                  : Icons.music_note_rounded,
              onItemPressed: (t) {
                widget.controller.setAudioTrack(t);
                widget.controller.selectedAudioTrack.value = t;
              },
            ),
            const SizedBox(height: 14),
            if (!widget.controller.isNativePlayer) ...[
              LookGroup(children: _delay()!),
              LookGroupTitle(context.l10n.audioChannelsLayout),
              AnymeXTileBuilder<(String, String, String)>(
                items: layouts,
                selectedItem:
                    layouts.firstWhereOrNull((l) => l.$1 == selectedLayout),
                getTitle: (l) => l.$2,
                getSubtitle: (l) => l.$3,
                getIcon: (l) => Icons.speaker_group_rounded,
                onItemPressed: (l) {
                  widget.controller.setAudioChannelLayout(l.$1);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmpty(
      ColorScheme cs, ThemeData theme, IconData icon, String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 48, color: cs.onSurface.withOpacity(0.3)),
          const SizedBox(height: 16),
          AnymeXText(
            message,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: cs.onSurface.withOpacity(0.5),
            ),
          ),
        ],
      ),
    );
  }
}
