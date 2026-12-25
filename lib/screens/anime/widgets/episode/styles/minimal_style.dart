import 'package:anymex/constants/app_look.dart';
import 'package:anymex/database/isar_models/episode.dart';
import 'package:anymex/models/Media/media.dart';
import 'package:anymex/screens/anime/widgets/episode/episode_tile_helpers.dart';
import 'package:anymex/utils/theme_extensions.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:flutter/material.dart';

class MinimalEpisodeWidget extends StatelessWidget {
  final Episode episode;
  final bool isSelected;
  final bool isWatched;
  final double progress;
  final Media? media;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget? downloadButton;

  const MinimalEpisodeWidget({
    super.key,
    required this.episode,
    required this.isSelected,
    required this.isWatched,
    required this.progress,
    this.media,
    this.onTap,
    this.onLongPress,
    this.downloadButton,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final epNum = resolveEpisodeNumber(episode);
    final metaRow = buildEpisodeMetaRow(
      context,
      episode,
      singleLine: true,
      showNumber: false,
      fontSize: 11,
    );

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Opacity(
        opacity: isWatched ? 0.5 : 1.0,
        child: buildEpisodeCardContainer(
          context,
          color: context.lookCard,
          radius: 10,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? colors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                border: Border.all(
                      color: isSelected
                          ? colors.primary
                          : context.lookOutline),),
                child: AnymeXText.semiBold(
                  epNum,
                  size: 14,
                  maxLines: 1,
                  color: isSelected ? colors.onPrimary : colors.onSurface,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnymeXText(
                      resolveEpisodeTitle(episode, media),
                      size: 14,
                      variant: TextVariant.semiBold,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (metaRow is! SizedBox) ...[
                      const SizedBox(height: 2),
                      metaRow,
                    ],
                  ],
                ),
              ),
              if (progress > 0 && progress < 0.9) ...[
                const SizedBox(width: 10),
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 2.0,
                    backgroundColor: colors.primary.opaque(0.15, iReallyMeanIt: true),
                    color: colors.primary,
                  ),
                ),
              ] else if (isWatched || progress >= 0.9) ...[
                const SizedBox(width: 10),
                Icon(
                  Icons.check_rounded,
                  size: 19,
                  color: colors.tertiary,
                ),
              ],
              if (downloadButton != null) ...[
                const SizedBox(width: 6),
                downloadButton!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Widget buildMinimalEpisodeStyle(
  BuildContext context,
  Episode episode,
  bool isSelected,
  bool isWatched,
  double progress,
  Media? media,
  VoidCallback? onTap,
  VoidCallback? onLongPress, {
  Widget? downloadButton,
}) {
  return MinimalEpisodeWidget(
    episode: episode,
    isSelected: isSelected,
    isWatched: isWatched,
    progress: progress,
    media: media,
    onTap: onTap,
    onLongPress: onLongPress,
    downloadButton: downloadButton,
  );
}
