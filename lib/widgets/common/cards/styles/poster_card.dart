import 'package:anymex/constants/app_look.dart';
import 'package:anymex/controllers/settings/settings.dart';
import 'package:anymex/utils/function.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/common/cards/base_card.dart';
import 'package:anymex/widgets/common/cards/card_components.dart';
import 'package:anymex/widgets/common/cards/media_card_registry.dart';
import 'package:anymex_extension_runtime_bridge/Models/Source.dart';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';

const int _styleIndex = 5;

/// Plain poster with the name and one quiet line under it.
class PosterCardStyle implements MediaCardStyle {
  @override
  String get id => 'poster';
  @override
  String get displayName => 'Poster';
  @override
  String get description => 'Poster with the name and one line under it';

  @override
  double getHeight(bool isDesktop) =>
      settingsController.customCardStyle.getCardHeight(_styleIndex, isDesktop);

  @override
  double getExtraHeight(bool isDesktop) =>
      settingsController.customCardStyle.getExtraHeight(_styleIndex, isDesktop);

  @override
  double getAspectRatio(bool isDesktop) => settingsController.customCardStyle
      .getCardAspectRatio(_styleIndex, isDesktop);

  @override
  Widget buildCard(BuildContext context, MediaCardProps props) {
    return PosterCard(
      itemData: props.itemData,
      tag: props.tag,
      variant: props.variant,
      type: props.type,
    );
  }
}

class PosterCard extends CarouselCard {
  final DataVariant variant;
  final ItemType type;

  const PosterCard({
    super.key,
    required super.itemData,
    required super.tag,
    required this.variant,
    required this.type,
  });

  String _caption() {
    if (variant == DataVariant.library) {
      final source = itemData.source ?? '';
      final progress = source.isEmpty ? '1' : source;
      final lower = progress.toLowerCase();
      if (lower.startsWith('ch') || lower.startsWith('ep')) return progress;
      return type == ItemType.anime ? 'Episode $progress' : 'Chapter $progress';
    }
    return getBadgeText(itemData, variant, type);
  }

  @override
  Widget build(BuildContext context) {
    final desktop = isDesktop(context);
    final config = settingsController.customCardStyle;
    final cardWidth = config.cardWidth(desktop, _styleIndex);
    // Extensions have nothing to say under the name.
    final caption = variant == DataVariant.extension ? '' : _caption();
    final isScore = variant != DataVariant.library &&
        getIconForVariant(itemData.extraData ?? '', variant, type) ==
            Iconsax.star5;

    return Container(
      width: cardWidth,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MediaPoster(
                  imageUrl: itemData.poster ?? '',
                  heroTag: tag,
                  radius: 10,
                  sourceId: itemData.source,
                  isAnime: type == ItemType.anime,
                  cacheWidth: (cardWidth * 3.0).round(),
                ),
                buildScoreBadge(context, variant),
              ],
            ),
          ),
          SizedBox(
            height: config.getBottomHeight(_styleIndex, desktop) -
                (variant == DataVariant.extension ? 17 : 0),
            child: Padding(
              padding: const EdgeInsets.only(top: 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Flexible(
                    child: AnymeXText.semiBold(
                      itemData.title ?? '?',
                      size: 14,
                      maxLines: config.titleLines,
                    ),
                  ),
                  if (caption.isNotEmpty &&
                      caption != '?' &&
                      caption != '??' &&
                      caption != '0.0' &&
                      caption != 'null') ...[
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        if (isScore) ...[
                          Icon(Icons.star_rounded,
                              size: 12, color: context.lookMuted),
                          const SizedBox(width: 3),
                        ],
                        Expanded(
                          child: AnymeXText(
                            caption,
                            size: 12,
                            maxLines: 1,
                            color: context.lookMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
