import 'package:anymex/database/isar_models/episode.dart';
import 'package:anymex/models/Media/media.dart';
import 'package:anymex/screens/anime/widgets/episode/episode_tile_helpers.dart';
import 'package:anymex/utils/theme_extensions.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:flutter/material.dart';

class DetailedEpisodeWidget extends StatelessWidget {
  final Episode episode;
  final bool isSelected;
  final bool isWatched;
  final double progress;
  final Media? media;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget? downloadButton;

  const DetailedEpisodeWidget({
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
    final isFiller = episode.filler ?? false;
    final bgColor = resolveEpisodeBackgroundColor(
      context,
      isSelected: isSelected,
      isFiller: isFiller,
      normalOpacity: 0.5,
    );
    final metaRow = buildEpisodeMetaRow(context, episode, fontSize: 11.5);
    final description = episode.desc?.trim();
    final displayText = (description == null || description.isEmpty)
        ? 'No Description Available'
        : description;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Opacity(
        opacity: isWatched ? 0.5 : 1.0,
        child: buildEpisodeCardContainer(
          context,
          color: bgColor,
          radius: 10,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  buildEpisodeThumbnail(
                    context,
                    episode: episode,
                    progress: progress,
                    media: media,
                    width: 146,
                    height: 82,
                    progressBarHeight: 3,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnymeXText(
                          resolveEpisodeTitle(episode, media),
                          variant: TextVariant.semiBold,
                          size: 14,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          isMarquee: true,
                        ),
                        if (metaRow is! SizedBox) ...[
                          const SizedBox(height: 3),
                          metaRow,
                        ],
                      ],
                    ),
                  ),
                  if (downloadButton != null) ...[
                    const SizedBox(width: 4),
                    downloadButton!,
                  ],
                ],
              ),
              const SizedBox(height: 9),
              AnymeXText(
                displayText,
                variant: TextVariant.regular,
                size: 12.5,
                maxLines: 2,
                color: colors.onSurface.opaque(0.6, iReallyMeanIt: true),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget buildDetailedEpisodeStyle(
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
  return DetailedEpisodeWidget(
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
