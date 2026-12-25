// ignore_for_file: deprecated_member_use

import 'package:anymex/constants/app_look.dart';
import 'package:anymex/controllers/settings/methods.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'package:anymex/screens/library/widgets/history_model.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_expansion_tile.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_image.dart';
import 'package:anymex/widgets/helper/platform_builder.dart';
import 'package:anymex/widgets/helper/tv_wrapper.dart';
import 'package:blur/blur.dart';
import 'package:flutter/material.dart';
import 'package:anymex/utils/theme_extensions.dart';

class UnifiedHistoryCard extends StatelessWidget {
  final HistoryModel media;

  const UnifiedHistoryCard({super.key, required this.media});

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colors;
    final gradientColors = [
      context.colors.surface.opaque(0.3, iReallyMeanIt: true),
      context.colors.primaryContainer.opaque(0.3, iReallyMeanIt: true),
      context.colors.primaryContainer.opaque(0.8, iReallyMeanIt: true),
    ];

    return AnymeXCard(
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10)),
      color: context.lookCard,
      child: AnymexOnTap(
        onTap: media.onTap,
        child: SizedBox(
          height: getResponsiveSize(context, mobileSize: 140, desktopSize: 180),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Stack(children: [
              Positioned.fill(
                child: AnymeXImage(
                  imageUrl: media.cover,
                  radius: 0,
                  width: double.infinity,
                ),
              ),
              Positioned.fill(
                child: Blur(
                  blur: 4,
                  blurColor: Colors.transparent,
                  child: Container(),
                ),
              ),
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                      gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: gradientColors)),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: getResponsiveSize(context,
                        mobileSize: 100, desktopSize: 130),
                    height: double.infinity,
                    child: AnymexOnTap(
                      onTap: media.onCoverTap ?? media.onTap,
                      child: ClipRRect(
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(10),
                          bottomLeft: Radius.circular(10),
                        ),
                        child: AnymeXImage(
                          imageUrl: media.poster,
                          width: double.infinity,
                          height: double.infinity,
                          radius: 0,
                        ),
                      ),
                    ),
                  ),
                  // Content
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AnymexOnTap(
                            onTap: media.onTap,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                borderRadius:
                                    BorderRadius.circular(8.multiplyRadius()),
                                color: colorScheme.primary,
                              ),
                              child: AnymeXText(media.formattedEpisodeTitle.toString(),
                                size: 12,
                                variant: TextVariant.semiBold,
                                color: colorScheme.onPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          // Episode title
                          AnymeXText(media.progressTitle ?? media.title!,
                            size: 15,
                            maxLines: getResponsiveValue(context,
                                mobileValue: 1, desktopValue: 2),
                            variant: TextVariant.semiBold,
                            overflow: TextOverflow.ellipsis,
                            isMarquee: true,
                          ),
                          const SizedBox(height: 4),
                          if (media.title != null &&
                              media.title != media.progressTitle)
                            AnymeXText(media.title!,
                              size: 14,
                              maxLines: 1,
                              variant: TextVariant.regular,
                              color: colorScheme.onSurface.opaque(0.7, iReallyMeanIt: true),
                              overflow: TextOverflow.ellipsis,
                              isMarquee: true,
                            ),
                          const Spacer(),
                          AnymexOnTap(
                            onTap: media.onTap,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    AnymeXText(media.date!,
                                      size: 12,
                                      color:
                                          colorScheme.onSurface.opaque(0.7, iReallyMeanIt: true),
                                    ),
                                    AnymeXText(media.progressText ?? '??',
                                      size: 12,
                                      color: colorScheme.primary,
                                      variant: TextVariant.semiBold,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: media.calculatedProgress,
                                    backgroundColor: context.lookOutline,
                                    color: colorScheme.primary,
                                    minHeight: 3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class UnifiedHistoryCardV3 extends StatelessWidget {
  final HistoryModel media;

  const UnifiedHistoryCardV3({super.key, required this.media});

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colors;
    return AnymeXCard(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.multiplyRadius()),
      ),
      color: context.lookCard,
      child: AnymexOnTap(
        onTap: media.onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnymexOnTap(
              onTap: media.onCoverTap ?? media.onTap,
              child: ClipRRect(
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(16.multiplyRadius()),
                  topRight: Radius.circular(16.multiplyRadius()),
                ),
                child: AnymeXImage(
                  imageUrl: media.cover.isEmpty ? media.poster : media.cover,
                  width: double.infinity,
                  height: 160,
                  radius: 0,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      AnymexOnTap(
                        onTap: media.onTap,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            borderRadius:
                                BorderRadius.circular(8.multiplyRadius()),
                            color: colorScheme.primary,
                          ),
                          child: AnymeXText(media.formattedEpisodeTitle ?? '',
                            size: 12,
                            variant: TextVariant.bold,
                            color: colorScheme.onPrimary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          borderRadius:
                              BorderRadius.circular(8.multiplyRadius()),
                          color: colorScheme.surfaceVariant,
                        ),
                        child: AnymeXText(media.date!,
                          size: 12,
                          variant: TextVariant.regular,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AnymeXText(media.progressTitle ?? media.title!,
                    size: 15,
                    maxLines: 1,
                    variant: TextVariant.bold,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  if (media.title != null && media.title != media.progressTitle)
                    AnymeXText(media.title!,
                      size: 13,
                      maxLines: 1,
                      variant: TextVariant.regular,
                      color: colorScheme.onSurface.opaque(0.7, iReallyMeanIt: true),
                      overflow: TextOverflow.ellipsis,
                    ),
                  const SizedBox(height: 12),
                  AnymexOnTap(
                    onTap: media.onTap,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          flex: 3,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: media.calculatedProgress,
                              backgroundColor: context.lookOutline,
                              color: colorScheme.primary,
                              minHeight: 3,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        AnymeXText(media.progressText!,
                          size: 12,
                          color: colorScheme.primary,
                          variant: TextVariant.bold,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class UnifiedHistoryCardV2 extends StatelessWidget {
  final HistoryModel media;

  const UnifiedHistoryCardV2({super.key, required this.media});

  @override
  Widget build(BuildContext context) {
    final muted = context.lookMuted;
    final progress = (media.calculatedProgress ?? 0).clamp(0.0, 1.0);

    return AnymexOnTap(
      onTap: media.onTap,
      child: SizedBox(
        height: 82,
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 138,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnymeXImage(
                      imageUrl:
                          media.cover.isEmpty ? media.poster : media.cover,
                      width: double.infinity,
                      height: double.infinity,
                      radius: 0,
                      fit: BoxFit.cover,
                      errorImage: media.poster,
                    ),
                    ColoredBox(color: Colors.black.withValues(alpha: 0.18)),
                    Icon(
                      media.isManga == true
                          ? Icons.menu_book_rounded
                          : Icons.play_arrow_rounded,
                      size: 24,
                      color: Colors.white,
                    ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 3,
                        color: Colors.white,
                        backgroundColor: Colors.white.withValues(alpha: 0.28),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnymeXText.semiBold(
                    media.title ?? media.progressTitle ?? '',
                    size: 14.5,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  AnymeXText(
                    [
                      media.formattedEpisodeTitle,
                      if (media.progressTitle != media.title)
                        media.progressTitle,
                    ]
                        .whereType<String>()
                        .where((t) => t.trim().isNotEmpty)
                        .join(' • '),
                    size: 12,
                    color: muted,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  AnymeXText(
                    [media.progressText, media.date]
                        .whereType<String>()
                        .where((t) => t.trim().isNotEmpty)
                        .join(' • '),
                    size: 12,
                    color: muted,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            // Opens the title page; the rest of the row continues it.
            AnymexOnTap(
              onTap: media.onCoverTap ?? media.onTap,
              child: SizedBox(
                width: 40,
                height: 44,
                child: Icon(Icons.info_outline_rounded,
                    size: 19, color: context.colors.onSurface),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
