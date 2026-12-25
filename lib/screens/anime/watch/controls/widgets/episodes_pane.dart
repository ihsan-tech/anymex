import 'package:anymex/widgets/anymex_widgets/anymex_popup_menu.dart';
import 'package:anymex/screens/anime/widgets/episode/episode_tile_helpers.dart';
import 'package:anymex/widgets/common/look_panel.dart';
import 'package:anymex/constants/app_look.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'dart:io' show Platform;
import 'package:anymex/controllers/services/torrent/torrent_service.dart';
import 'package:anymex/database/isar_models/episode.dart';
import 'package:anymex_extension_runtime_bridge/Engines/TorrentEngine/Models/TorrentInfo.dart';
import 'package:anymex/screens/anime/watch/controller/player_controller.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/watch_settings_pane.dart';
import 'package:anymex/screens/anime/widgets/episode/episode_style_registry.dart';
import 'package:anymex/utils/string_extensions.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_titlebar.dart';
import 'package:anymex/widgets/helper/platform_builder.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;

class EpisodeSidePane extends StatefulWidget {
  final Widget child;
  final Duration animationDuration;
  final Curve animationCurve;
  final Color? backgroundColor;
  final Color? shadowColor;
  final bool isVisible;
  final VoidCallback? onOverlayTap;

  const EpisodeSidePane({
    super.key,
    required this.child,
    required this.isVisible,
    this.animationDuration = const Duration(milliseconds: 300),
    this.animationCurve = Curves.easeOutCubic,
    this.backgroundColor,
    this.shadowColor,
    this.onOverlayTap,
  });

  @override
  State<EpisodeSidePane> createState() => _EpisodeSidePaneState();
}

class _EpisodeSidePaneState extends State<EpisodeSidePane>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _slideAnimation;
  late Animation<double> _fadeAnimation;
  late Animation<double> _overlayAnimation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: widget.animationDuration,
      vsync: this,
    );

    _slideAnimation = Tween<double>(begin: 1, end: 0).animate(CurvedAnimation(
      parent: _controller,
      curve: widget.animationCurve,
    ));

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    ));

    _overlayAnimation = Tween<double>(
      begin: 0.0,
      end: 0.18,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    ));

    if (widget.isVisible) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(EpisodeSidePane oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.isVisible != oldWidget.isVisible) {
      if (widget.isVisible) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final insets = MediaQuery.paddingOf(context);
    final isDesktop = !Platform.isAndroid && !Platform.isIOS;
    // On the right of a turned phone, so the video stays in view. From the
    // bottom of an upright one.
    final isWide = size.width > size.height;
    final radius = isWide ? 30.0 : AppLook.panelRadius;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        if (_controller.isDismissed && !widget.isVisible) {
          return const SizedBox.shrink();
        }
        final panel = FractionalTranslation(
          translation: isWide
              ? Offset(_slideAnimation.value * 1.1, 0)
              : Offset(0, _slideAnimation.value * 1.1),
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: LookGlass(
              color: widget.backgroundColor,
              opacity: 0.78,
              blur: _controller.isCompleted,
              borderRadius: BorderRadius.circular(radius),
              // The panel has its own edges, so the space that is kept for
              // the camera must not be added again inside.
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                removeBottom: true,
                removeLeft: true,
                removeRight: true,
                child: LookPanelTheme(child: widget.child),
              ),
            ),
          ),
        );
        return Stack(
          children: [
            GestureDetector(
              onTap: widget.onOverlayTap,
              child: ColoredBox(
                color: Colors.black.withValues(alpha: _overlayAnimation.value),
                child: const SizedBox.expand(),
              ),
            ),
            ValueListenableBuilder<bool>(
              valueListenable: AnymeXTitleBar.isFullScreen,
              builder: (context, isFullScreen, child) {
                final titleBar = (isDesktop && !isFullScreen) ? 40.0 : 0.0;
                if (isWide) {
                  return Positioned(
                    top: 12 + titleBar,
                    bottom: 12,
                    right: insets.right > 0 ? 50 : 12,
                    width: (size.width * 0.42).clamp(330.0, 400.0),
                    child: child!,
                  );
                }
                return Positioned(
                  left: 8,
                  right: 8,
                  bottom: 8,
                  height: size.height * 0.62 - titleBar,
                  child: child!,
                );
              },
              child: panel,
            ),
          ],
        );
      },
    );
  }
}

class EpisodesPane extends StatelessWidget {
  final PlayerController controller;

  const EpisodesPane({
    super.key,
    required this.controller,
  });

  void _closePane() {
    controller.isEpisodePaneOpened.value = false;
  }

  String _formatFileSize(int bytes) {
    if (bytes <= 0) return '';
    const suffixes = ['B', 'KB', 'MB', 'GB', 'TB'];
    var i = 0;
    var size = bytes.toDouble();
    while (size >= 1024 && i < suffixes.length - 1) {
      size /= 1024;
      i++;
    }
    return '${size.toStringAsFixed(1)} ${suffixes[i]}';
  }

  Widget _buildTorrentFileTile(
    BuildContext context,
    TorrentFileStat file,
    int index,
    int? activeFileId,
  ) {
    final currentStyle = EpisodeStyleRegistry.activeStyle;
    final isSelected = activeFileId == file.id;
    final sizeLabel = _formatFileSize(file.length);
    final episode = Episode(
      number: '${index + 1}',
      title: p.basenameWithoutExtension(file.path),
      link: file.path,
      source: 'torrent',
      desc: sizeLabel.isNotEmpty ? sizeLabel : null,
    );

    return currentStyle.builder(
      context,
      episode,
      isSelected,
      false,
      0.0,
      controller.anilistData,
      () => controller.switchTorrentFile(file),
      null,
    );
  }

  Widget _buildTorrentFileCollection(
    BuildContext context,
    List<TorrentFileStat> files,
    int? activeFileId, {
    required bool nested,
  }) {
    final currentStyle = EpisodeStyleRegistry.activeStyle;
    if (currentStyle.isGrid) {
      final crossAxisCount = getResponsiveCrossAxisCount(
        context,
        baseColumns: 1,
        maxColumns: 2,
        mobileItemWidth: 200,
        tabletItemWidth: 200,
        desktopItemWidth: 200,
      );
      final extent = currentStyle.id == 'minimal' ? 65.0 : 100.0;
      if (nested) {
        final rows = <Widget>[];
        for (var i = 0; i < files.length; i += crossAxisCount) {
          final children = <Widget>[];
          for (var j = 0; j < crossAxisCount; j++) {
            final idx = i + j;
            if (j > 0) {
              children.add(const SizedBox(width: 10));
            }
            children.add(
              Expanded(
                child: idx < files.length
                    ? SizedBox(
                        height: extent,
                        child: _buildTorrentFileTile(
                          context,
                          files[idx],
                          idx,
                          activeFileId,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            );
          }
          rows.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: children),
            ),
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: rows,
        );
      }

      return GridView.builder(
        key: const PageStorageKey<String>('torrent_files_grid'),
        padding: const EdgeInsets.all(16),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          mainAxisExtent: extent,
        ),
        itemCount: files.length,
        itemBuilder: (context, index) => _buildTorrentFileTile(
          context,
          files[index],
          index,
          activeFileId,
        ),
      );
    }

    if (nested) {
      return Column(
        children: List.generate(
          files.length,
          (index) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildTorrentFileTile(
              context,
              files[index],
              index,
              activeFileId,
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      key: const PageStorageKey<String>('torrent_files_list'),
      padding: const EdgeInsets.all(16),
      itemCount: files.length,
      itemBuilder: (context, index) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _buildTorrentFileTile(
          context,
          files[index],
          index,
          activeFileId,
        ),
      ),
    );
  }

  Widget _buildTorrentFolderList(
    BuildContext context,
    List<TorrentFileStat> torrentFiles,
  ) {
    final colors = context.theme.colorScheme;
    final activeFileId = controller.currentTorrentFile.value?.id;
    final splitPaths = torrentFiles
        .map((f) => f.path
            .split(RegExp(r'[/\\]'))
            .where((part) => part.isNotEmpty)
            .toList())
        .toList();

    var commonPrefixLength = 0;
    if (splitPaths.isNotEmpty && splitPaths.every((parts) => parts.length > 1)) {
      final first = splitPaths.first;
      while (commonPrefixLength < first.length - 1) {
        final segment = first[commonPrefixLength];
        final allMatch = splitPaths.every(
          (parts) =>
              parts.length - 1 > commonPrefixLength &&
              parts[commonPrefixLength] == segment,
        );
        if (!allMatch) break;
        commonPrefixLength++;
      }
    }

    final folders = <String, List<TorrentFileStat>>{};
    final rootFiles = <TorrentFileStat>[];

    for (var i = 0; i < torrentFiles.length; i++) {
      final file = torrentFiles[i];
      final relativeParts = splitPaths[i].sublist(commonPrefixLength);
      if (relativeParts.length <= 1) {
        rootFiles.add(file);
      } else {
        final folderName =
            relativeParts.sublist(0, relativeParts.length - 1).join(' / ');
        folders.putIfAbsent(folderName, () => []).add(file);
      }
    }

    if (folders.isEmpty) {
      return _buildTorrentFileCollection(
        context,
        torrentFiles,
        activeFileId,
        nested: false,
      );
    }

    final entries = <Widget>[
      ...folders.entries.map((entry) {
        final folderFiles = entry.value;
        final containsActive =
            folderFiles.any((file) => file.id == activeFileId);
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Theme(
              data: Theme.of(context).copyWith(
                dividerColor: Colors.transparent,
              ),
              child: ExpansionTile(
                key: PageStorageKey<String>('torrent_folder_${entry.key}'),
                initiallyExpanded: containsActive,
                maintainState: false,
                backgroundColor:
                    context.lookCard,
                collapsedBackgroundColor:
                    context.lookCard,
                tilePadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                childrenPadding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
                leading: Icon(
                  containsActive
                      ? Icons.folder_open_rounded
                      : Icons.folder_rounded,
                  color: containsActive
                      ? colors.primary
                      : colors.onSurfaceVariant,
                ),
                title: AnymeXText(
                  entry.key,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  variant: TextVariant.semiBold,
                  size: 14,
                  color: containsActive ? colors.primary : colors.onSurface,
                ),
                subtitle: AnymeXText(
                  '${folderFiles.length} ${folderFiles.length == 1 ? 'file' : 'files'}',
                  size: 12,
                  color: colors.onSurfaceVariant,
                ),
                children: [
                  _buildTorrentFileCollection(
                    context,
                    folderFiles,
                    activeFileId,
                    nested: true,
                  ),
                ],
              ),
            ),
          ),
        );
      }),
      if (rootFiles.isNotEmpty)
        _buildTorrentFileCollection(
          context,
          rootFiles,
          activeFileId,
          nested: true,
        ),
    ];

    return ListView(
      key: const PageStorageKey<String>('torrent_folders_list'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: entries,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() => EpisodeSidePane(
          isVisible: controller.isEpisodePaneOpened.value,
          onOverlayTap: _closePane,
          child: Obx(() {
            final torrentFiles = TorrentService.instance.activeTorrentFiles;
            final isTorrentPlaylist =
                controller.currentTorrentFile.value != null &&
                    controller.episodeList.length <= 1 &&
                    torrentFiles.length > 1;
            if (isTorrentPlaylist) {
              return WatchSettingsPane(
                title: context.l10n.episodes,
                onClose: _closePane,
                child: _buildTorrentFolderList(context, torrentFiles),
              );
            }
            return _EpisodeRows(controller: controller, onClose: _closePane);
          }),
        ));
  }
}

/// All episodes, opened at the one that is playing.
class _EpisodeRows extends StatefulWidget {
  final PlayerController controller;
  final VoidCallback onClose;

  const _EpisodeRows({required this.controller, required this.onClose});

  @override
  State<_EpisodeRows> createState() => _EpisodeRowsState();
}

class _EpisodeRowsState extends State<_EpisodeRows> {
  static const double _rowHeight = 84;
  static const int _step = 50;

  late final ScrollController _scroll =
      ScrollController(initialScrollOffset: _startOffset());

  PlayerController get controller => widget.controller;

  double _offsetOf(int index) => (index * _rowHeight).toDouble();

  double _startOffset() {
    final end = _offsetOf(controller.episodeList.length) - 250;
    return _offsetOf(_playingIndex()).clamp(0.0, end < 0 ? 0.0 : end);
  }

  bool _isPlaying(Episode episode) => controller.isOffline.value
      ? episode.link == controller.selectedVideo.value?.url
      : episode.isSameEpisode(controller.currentEpisode.value);

  int _playingIndex() {
    final episodes = controller.episodeList;
    if (episodes.isEmpty) return 0;
    final index = episodes.indexWhere(_isPlaying);
    if (index >= 0) return index;
    if (controller.isOffline.value) return 0;
    return (controller.currentEpisode.value.number.toInt() - 1)
        .clamp(0, episodes.length - 1);
  }

  void _jumpTo(int index) {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      _offsetOf(index).clamp(0, _scroll.position.maxScrollExtent),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final episodes = controller.episodeList.toList();
      controller.currentEpisode.value;
      controller.selectedVideo.value;
      final watched = controller.offlineStorage
              .getAnimeById(controller.anilistData.id)
              ?.watchedEpisodes ??
          const <Episode>[];

      return WatchSettingsPane(
        title: context.l10n.episodes,
        onClose: widget.onClose,
        actions: [
          if (episodes.length > _step) _parts(context, episodes),
        ],
        child: ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 14),
          itemExtent: _rowHeight,
          itemCount: episodes.length,
          itemBuilder: (context, index) {
            final episode = episodes[index];
            final seen =
                watched.firstWhereOrNull((e) => e.isSameEpisode(episode));
            final length = seen?.durationInMilliseconds ?? 0;
            return _row(
              context,
              episode,
              playing: _isPlaying(episode),
              seen: seen != null,
              progress: length > 0
                  ? (seen!.timeStampInMilliseconds ?? 0) / length
                  : 0,
            );
          },
        ),
      );
    });
  }

  /// Long shows: jump to a part of the list.
  Widget _parts(BuildContext context, List<Episode> episodes) {
    String name(int from) {
      final to = (from + _step).clamp(0, episodes.length);
      return '${episodes[from].number}–${episodes[to - 1].number}';
    }

    final now = (_playingIndex() ~/ _step) * _step;
    return AnymeXPopupMenuButton<int>(
      tooltip: 'Jump to',
      title: 'Jump to',
      onSelected: (from) {
        if (from != null) _jumpTo(from);
      },
      items: [
        for (var from = 0; from < episodes.length; from += _step)
          AnymeXMenuItem<int>(value: from, title: name(from)),
      ],
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            AnymeXText.semiBold(name(now), size: 14),
            const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    Episode episode, {
    required bool playing,
    required bool seen,
    required double progress,
  }) {
    final colors = Theme.of(context).colorScheme;
    final media = controller.anilistData;
    final number = 'Episode ${episode.number}';
    final title = resolveEpisodeTitle(episode, media).trim();
    final hasName = title.isNotEmpty &&
        title.toLowerCase() != number.toLowerCase() &&
        title != episode.number;
    final length = formatEpisodeDuration(episode);
    final facts = [
      if (hasName) number,
      if (seen && !playing) 'Watched' else if (length != null) length,
      if (episode.filler ?? false) context.l10n.filler,
    ].join(' • ');

    return Semantics(
      button: true,
      selected: playing,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => controller.changeEpisode(episode),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 2),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: colors.onSurface.withValues(alpha: playing ? 0.13 : 0),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              buildEpisodeThumbnail(
                context,
                episode: episode,
                progress: progress.clamp(0.0, 1.0),
                media: media,
                width: 116,
                height: 65,
                showPlay: false,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnymeXText.semiBold(hasName ? title : number,
                        size: 15, maxLines: 2),
                    const SizedBox(height: 2),
                    if (playing)
                      Row(
                        children: [
                          Icon(Icons.equalizer_rounded,
                              size: 17, color: colors.secondary),
                          const SizedBox(width: 4),
                          Flexible(
                            child: AnymeXText('Playing',
                                size: 13,
                                maxLines: 1,
                                color: colors.secondary),
                          ),
                        ],
                      )
                    else if (facts.isNotEmpty)
                      AnymeXText(facts,
                          size: 13, maxLines: 1, color: context.lookMuted),
                  ],
                ),
              ),
              if (seen && !playing) ...[
                const SizedBox(width: 8),
                Icon(Icons.check_rounded, size: 21, color: colors.secondary),
              ],
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}
