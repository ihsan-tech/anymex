import 'package:anymex/constants/app_look.dart';
import 'package:anymex/database/isar_models/episode.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'package:anymex/models/Media/media.dart';
import 'package:anymex/utils/function.dart';
import 'package:anymex/utils/theme_extensions.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_border.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_image.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:flutter/material.dart';

String resolveEpisodeNumber(Episode episode) =>
    formatEpisodeNumberLabel(episode.number, title: episode.title);

String resolveEpisodeTitle(Episode episode, Media? media) {
  final epNum = resolveEpisodeNumber(episode);
  final raw = episode.title?.trim();
  final isGeneric = raw == null ||
      raw.isEmpty ||
      raw.toLowerCase() == 'movie' ||
      raw.toLowerCase() == 'full movie';
  if (isGeneric && media?.title != null && media!.title.trim().isNotEmpty) {
    return media.title.trim();
  }
  return (raw != null && raw.isNotEmpty) ? raw : 'Episode $epNum';
}

String resolveEpisodeFallbackImage(Media? media) {
  if (media == null) return '';
  return (media.cover?.isNotEmpty ?? false) ? media.cover! : media.poster;
}

String resolveEpisodeImage(Episode episode, Media? media) {
  final fallback = resolveEpisodeFallbackImage(media);
  return (episode.thumbnail?.isNotEmpty ?? false)
      ? episode.thumbnail!
      : fallback;
}

String? formatEpisodeDuration(Episode episode) {
  final mins = episode.runtimeMinutes;
  if (mins != null && mins > 0) return '${mins}m';
  final ms = episode.durationInMilliseconds;
  if (ms != null && ms > 0) {
    final totalMins = (ms / 60000).round();
    if (totalMins > 0) return '${totalMins}m';
  }
  return null;
}

String? formatEpisodeReleaseDate(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;

  DateTime? parsed;
  final epoch = int.tryParse(trimmed);
  if (epoch != null && epoch > 0) {
    if (trimmed.length == 10) {
      parsed = DateTime.fromMillisecondsSinceEpoch(epoch * 1000);
    } else if (trimmed.length == 13) {
      parsed = DateTime.fromMillisecondsSinceEpoch(epoch);
    } else if (trimmed.length == 16) {
      parsed = DateTime.fromMillisecondsSinceEpoch(epoch ~/ 1000);
    } else if (epoch > 9999999999) {
      parsed = DateTime.fromMillisecondsSinceEpoch(epoch);
    } else {
      parsed = DateTime.fromMillisecondsSinceEpoch(epoch * 1000);
    }
  } else {
    parsed = DateTime.tryParse(trimmed);
  }

  if (parsed != null) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[parsed.month - 1]} ${parsed.day}, ${parsed.year}';
  }
  return trimmed;
}

Color resolveEpisodeBackgroundColor(
  BuildContext context, {
  required bool isSelected,
  required bool isFiller,
  required double normalOpacity,
  double fillerOpacity = 0.15,
  bool usePrimaryContainerOnSelected = false,
  bool useSurfaceContainerHighest = false,
}) {
  // Rows sit straight on the page; only the open one gets a card.
  return isSelected ? context.lookCard : Colors.transparent;
}

Widget buildEpisodeCardContainer(
  BuildContext context, {
  required Color color,
  required double radius,
  required EdgeInsetsGeometry padding,
  required Widget child,
}) {
  return Container(
    clipBehavior: Clip.antiAlias,
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
    ),
    child: child,
  );
}

Widget buildEpisodeStatChip(
  BuildContext context, {
  required Widget child,
  Color? color,
  double radius = 8,
  EdgeInsetsGeometry padding =
      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
}) {
  final colors = context.colors;
  return Container(
    clipBehavior: Clip.antiAlias,
    padding: padding,
    decoration: AnymeXBorder.decoration(
      context,
      color: color ??
          colors.secondaryContainer.opaque(0.3, iReallyMeanIt: true),
      radius: radius,
      width: 0.75,
    ),
    child: child,
  );
}

Widget buildEpisodeThumbnail(
  BuildContext context, {
  required Episode episode,
  required double progress,
  required Media? media,
  double width = 160.0,
  double height = 96.0,
  double progressBarHeight = 3.5,
  bool showPlay = true,
}) {
  final imageUrl = resolveEpisodeImage(episode, media);
  final fallbackUrl = resolveEpisodeFallbackImage(media);
  final hasProgress = progress > 0.0 && progress <= 1.0;

  return SizedBox(
    width: width,
    height: height,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnymeXImage(
            imageUrl: imageUrl,
            width: width,
            height: height,
            radius: 0,
            errorImage: fallbackUrl,
          ),
          ColoredBox(color: Colors.black.withValues(alpha: 0.2)),
          if (showPlay)
          const Center(
            child: Icon(Icons.play_arrow_rounded, size: 30, color: Colors.white),
          ),
          if (hasProgress)
            Positioned(
              bottom: 5,
              left: 6,
              right: 6,
              child: Container(
                height: progressBarHeight,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: progress.clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppLook.progress,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// One quiet line: 25m • 8.4 • Dec 2, 2026, with Filler and Recap in color.
Widget buildEpisodeMetaRow(
  BuildContext context,
  Episode episode, {
  bool showBadges = true,
  bool singleLine = false,
  bool showNumber = true,
  double fontSize = 11,
}) {
  final colors = context.colors;
  final rating = episode.rating;
  final duration = formatEpisodeDuration(episode);
  final released = formatEpisodeReleaseDate(episode.dateUpload);
  final hasRating = rating != null && rating > 0;
  final isFiller = showBadges && (episode.filler ?? false);
  final isRecap = showBadges && (episode.isRecap ?? false);

  final details = <InlineSpan>[
    if (duration != null) TextSpan(text: duration),
    if (hasRating)
      TextSpan(children: [
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Icon(Icons.star_rounded,
              size: fontSize + 2, color: context.lookMuted),
        ),
        TextSpan(text: ' ${rating.toStringAsFixed(1)}'),
      ]),
    if (released != null) TextSpan(text: released),
    if (isFiller)
      TextSpan(
          text: context.l10n.filler, style: TextStyle(color: colors.error)),
    if (isRecap)
      TextSpan(text: 'Recap', style: TextStyle(color: colors.tertiary)),
  ];

  final style = TextStyle(
    fontFamily: 'GoogleSans',
    fontSize: fontSize,
    height: 1.35,
    color: context.lookMuted,
  );

  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (showNumber)
        Text('Episode ${resolveEpisodeNumber(episode)}',
            maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
      if (details.isNotEmpty) ...[
        if (showNumber) const SizedBox(height: 4),
        Text.rich(
          TextSpan(children: [
            for (var i = 0; i < details.length; i++) ...[
              if (i > 0) const TextSpan(text: ' • '),
              details[i],
            ],
          ]),
          maxLines: singleLine ? 1 : 2,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ],
    ],
  );
}
