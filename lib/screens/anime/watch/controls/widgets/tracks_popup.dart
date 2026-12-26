import 'package:anymex/services/anime_ids.dart';
import 'package:anymex/utils/auto_subtitle.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/player_settings_pane.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/delay_row.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/audio_popup.dart';
import 'package:anymex/widgets/common/app_segmented.dart';
import 'package:anymex/widgets/common/look_panel.dart';
import 'package:anymex/constants/app_look.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'package:anymex/screens/anime/watch/controller/player_controller.dart';
import 'package:anymex/database/isar_models/track.dart' as model;
import 'package:anymex/screens/anime/watch/controls/widgets/episodes_pane.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/watch_settings_pane.dart';
import 'package:anymex/utils/online_subtitles.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_search_bar.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_tile_builder.dart';
import 'package:anymex/screens/anime/watch/player/base_player.dart';
import 'package:anymex/utils/language.dart';
import 'package:anymex/utils/theme_extensions.dart';
import 'package:anymex/widgets/common/anymex_pills.dart';
import 'package:anymex/widgets/helper/tv_wrapper.dart';
import 'package:anymex/widgets/non_widgets/snackbar.dart';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';

enum _SubtitleTab { source, embedded, online }

/// Subtitles and audio in one panel with two tabs.
class TracksPopup extends StatefulWidget {
  final PlayerController controller;

  const TracksPopup({super.key, required this.controller});

  @override
  State<TracksPopup> createState() => _TracksPopupState();
}

class _TracksPopupState extends State<TracksPopup> {
  /// Kept while the panel slides away, so it doesn't change on the way out.
  bool _audio = false;

  void _close() {
    widget.controller.isTracksPaneOpened.value = false;
    widget.controller.isAudioPaneOpened.value = false;
  }

  void _open(int tab) {
    widget.controller.isAudioPaneOpened.value = tab == 1;
    widget.controller.isTracksPaneOpened.value = tab == 0;
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final subtitles = widget.controller.isTracksPaneOpened.value;
      final audio = widget.controller.isAudioPaneOpened.value;
      if (subtitles || audio) _audio = audio && !subtitles;
      return EpisodeSidePane(
        isVisible: subtitles || audio,
        onOverlayTap: _close,
        child: WatchSettingsPane(
          title: 'Subtitles and audio',
          onClose: _close,
          tabBar: Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: AppSegmented(
              labels: const ['Subtitles', 'Audio'],
              selectedIndex: _audio ? 1 : 0,
              onChanged: _open,
            ),
          ),
          child: _audio
              ? AudioPaneBody(controller: widget.controller)
              : _TracksPopupContent(
                  controller: widget.controller,
                  onClose: _close,
                ),
        ),
      );
    });
  }
}

class _TracksPopupContent extends StatefulWidget {
  final PlayerController controller;
  final VoidCallback onClose;

  const _TracksPopupContent({
    required this.controller,
    required this.onClose,
  });

  @override
  State<_TracksPopupContent> createState() => _TracksPopupContentState();
}

class _TracksPopupContentState extends State<_TracksPopupContent> {
  _SubtitleTab _currentTab = _SubtitleTab.source;
  final RxBool _showAllStreams = false.obs;

  late final TextEditingController _onlineSearchController;
  final RxString _selectedLanguageCode = 'eng'.obs;
  final RxList<OnlineSubtitle> _onlineResults = <OnlineSubtitle>[].obs;
  final RxBool _isSearchingOnline = false.obs;
  final RxString _downloadingSubtitleId = ''.obs;
  final RxnString _activeOnlineSubtitleId = RxnString();

  @override
  void initState() {
    super.initState();
    final animeName =
        widget.controller.itemName ?? widget.controller.anilistData.title;
    final ep = widget.controller.currentEpisode.value.number;
    _onlineSearchController = TextEditingController(
      text: _isMovie ? animeName : '$animeName $ep'.trim(),
    );
  }

  @override
  void dispose() {
    _onlineSearchController.dispose();
    super.dispose();
  }

  bool get _isMovie => widget.controller.anilistData.format
      .toUpperCase()
      .contains('MOVIE');

  Future<void> _performOnlineSearch() async {
    final term = _onlineSearchController.text.trim();
    if (term.isEmpty) return;
    _isSearchingOnline.value = true;
    try {
      final media = widget.controller.anilistData;
      final name = widget.controller.itemName ?? media.title;
      final epNum = int.tryParse(widget.controller.currentEpisode.value.number);
      // Another name was typed, so the search is for something else.
      final own = term.toLowerCase().startsWith(name.toLowerCase());
      final title = own ? name : term.replaceFirst(RegExp(r'\s+\d+$'), '');
      final list = await searchOnlineSubtitles(
        query: term,
        language: _selectedLanguageCode.value,
        episode: _isMovie ? null : epNum,
        imdbTitle: AutoSubtitle.baseTitle(title),
        imdb: own && _isMovie ? (await AnimeIds.of(media))?.imdb : null,
        year: own && _isMovie ? media.seasonYear : null,
        season: AutoSubtitle.seasonOf(title),
        movie: _isMovie,
      );
      _onlineResults.value = list;
    } catch (e) {
      debugPrint('Online subtitle search error: $e');
      _onlineResults.clear();
    } finally {
      _isSearchingOnline.value = false;
    }
  }

  Future<void> _selectOnlineSubtitle(OnlineSubtitle sub) async {
    _downloadingSubtitleId.value = sub.id;
    try {
      final filePath = await downloadOnlineSubtitle(sub);
      widget.controller.setSubtitleTrack(
        SubtitleTrack.uri(filePath, title: sub.name),
      );
      _activeOnlineSubtitleId.value = sub.id;
      snackBar(Get.context!.l10n.loadedSubtitle(sub.name.toString()));
    } catch (e) {
      errorSnackBar(Get.context!.l10n.failedToDownloadSubtitle(e.toString()));
    } finally {
      _downloadingSubtitleId.value = '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final cs = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTabBar(cs, theme),
        Expanded(
          child: switch (_currentTab) {
            _SubtitleTab.source => _buildSourceSubtitles(cs, theme),
            _SubtitleTab.embedded => _buildEmbeddedSubtitles(cs, theme),
            _SubtitleTab.online => _buildOnlineSubtitles(cs, theme),
          },
        ),
      ],
    );
  }

  /// Under the list on every tab.
  List<Widget> _extras() => [
        Obx(() => DelayRow(
              label: 'Delay',
              delay: widget.controller.subtitleDelay.value,
              onChange: widget.controller.setSubtitleDelay,
            )),
        LookRow(
          title: 'Size and style',
          chevron: true,
          onTap: () {
            widget.onClose();
            PlayerSettingsPane.openAt.value = 'subtitles';
            widget.controller.isSettingsPaneOpened.value = true;
          },
        ),
      ];

  Widget _buildTabBar(ColorScheme cs, ThemeData theme) {
    final tabs = [
      context.l10n.source,
      context.l10n.tabEmbedded,
      context.l10n.online,
    ];
    final activeIndex = switch (_currentTab) {
      _SubtitleTab.source => 0,
      _SubtitleTab.embedded => 1,
      _SubtitleTab.online => 2,
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: LookSmallTabs(
        labels: tabs,
        selectedIndex: activeIndex,
        onChanged: (index) {
          setState(() {
            _currentTab = switch (index) {
              0 => _SubtitleTab.source,
              1 => _SubtitleTab.embedded,
              _ => _SubtitleTab.online,
            };
          });
        },
      ),
    );
  }

  Widget _buildSourceSubtitles(ColorScheme cs, ThemeData theme) {
    return Obx(() {
      final allMode = _showAllStreams.value;
      final tracks = allMode
          ? widget.controller.getAllStreamSubtitleOptions()
          : widget.controller.getCurrentStreamSubtitleOptions();
      final selectedFile = widget.controller.selectedExternalSub.value.file;
      final localSubs = widget.controller.localSubtitles;

      final List<model.Track?> items = [null];
      for (final local in localSubs) {
        if (!tracks.any((t) => t.file == local.file)) {
          items.add(local);
        }
      }
      items.addAll(tracks);

      final selectedItem = (selectedFile == null || selectedFile.isEmpty)
          ? null
          : items.firstWhereOrNull((t) => t?.file == selectedFile);

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: AnymeXTileBuilder<model.Track?>(
          items: items,
          selectedItem: selectedItem,
          footerChildren: [
            ..._extras(),
            LookRow(
              title: context.l10n.importLocalSubtitle,
              chevron: true,
              onTap: () {
                widget.controller.pickLocalSubtitle();
                widget.onClose();
              },
            ),
            LookRow(
              title: context.l10n.showAllStreams,
              trailing: Switch(
                value: allMode,
                onChanged: (val) {
                  _showAllStreams.value = val;
                  widget.controller.showAllStreamSubtitles.value = val;
                },
              ),
            ),
          ],
          getTitle: (item) => item == null
              ? 'Off'
              : (item.label ?? context.l10n.noTitle),
          getSubtitle: (item) {
            if (item == null) return '';
            final isLocal = !tracks.any((t) => t.file == item.file);
            if (isLocal) return context.l10n.localSubtitleFile;
            return '';
          },
          getIcon: (item) =>
              item == null ? Icons.subtitles_off : Icons.subtitles,
          onItemPressed: (item) => widget.controller.setExternalSub(item),
          lazy: true,
        ),
      );
    });
  }

  Widget _buildEmbeddedSubtitles(ColorScheme cs, ThemeData theme) {
    return Obx(() {
      final tracks = widget.controller.embeddedSubs.value;
      final selectedTrack = widget.controller.selectedSubsTrack.value;

      final subtitleTrackItems = [SubtitleTrack.no(), ...tracks];
      final selectedItem = selectedTrack ?? subtitleTrackItems.first;

      if (tracks.isEmpty) {
        return _buildEmpty(cs, theme, Icons.closed_caption_rounded,
            context.l10n.noEmbeddedSubtitles);
      }

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: AnymeXTileBuilder<SubtitleTrack>(
          items: subtitleTrackItems,
          selectedItem: selectedItem,
          getTitle: (t) => t.id == 'no'
              ? 'Off'
              : completeSubtitleLanguageName(t.language ?? ''),
          getIcon: (t) =>
              t.id == 'no' ? Icons.subtitles_off : Icons.closed_caption_rounded,
          onItemPressed: (t) => widget.controller.setSubtitleTrack(t),
          footerChildren: _extras(),
          lazy: true,
        ),
      );
    });
  }

  Widget _buildOnlineSubtitles(ColorScheme cs, ThemeData theme) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
          child: Row(
            children: [
              Expanded(
                child: AnymeXSearchBar(
                  controller: _onlineSearchController,
                  hintText: context.l10n.searchAnimeEpisode,
                  onSubmitted: (_) => _performOnlineSearch(),
                ),
              ),
              const SizedBox(width: 8),
              AnymexOnTap(
                onTap: _performOnlineSearch,
                child: Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: context.lookRaised,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: cs.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
        Obx(() {
          final selectedLang = _selectedLanguageCode.value;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AnymeXPills(
              items: subtitleLanguages.map((lang) {
                final isSelected = selectedLang == lang.code;
                return PillItem(
                  label: lang.name,
                  isSelected: isSelected,
                  onTap: () {
                    _selectedLanguageCode.value = lang.code;
                    _performOnlineSearch();
                  },
                );
              }).toList(),
            ),
          );
        }),
        const SizedBox(height: 8),
        Expanded(
          child: Obx(() {
            if (_isSearchingOnline.value) {
              return const Center(child: CircularProgressIndicator());
            }
            if (_onlineResults.isEmpty) {
              return _buildEmpty(
                cs,
                theme,
                Icons.language_rounded,
                context.l10n.noSubtitlesFoundSearchHint,
              );
            }
            final selectedOnline = _onlineResults.firstWhereOrNull(
              (s) => s.id == _activeOnlineSubtitleId.value,
            );
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: AnymeXTileBuilder<OnlineSubtitle>(
                items: _onlineResults,
                selectedItem: selectedOnline,
                getTitle: (sub) => sub.name,
                getSubtitleWidget: (sub) {
                  final subtitleText =
                      '${sub.format.toUpperCase()} • ${sub.provider}${sub.downloads > 0 ? context.l10n.subtitleDownloadsSuffix('${sub.downloads}') : ""}';
                  final isDownloading = _downloadingSubtitleId.value == sub.id;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: AnymeXText(
                          subtitleText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                      if (isDownloading) ...[
                        const SizedBox(width: 8),
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ],
                    ],
                  );
                },
                getIcon: (sub) => sub.hearingImpaired
                    ? Icons.hearing_disabled_rounded
                    : Icons.subtitles_rounded,
                onItemPressed: (sub) => _selectOnlineSubtitle(sub),
                lazy: true,
              ),
            );
          }),
        ),
      ],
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
