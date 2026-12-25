import 'package:anymex/widgets/common/round_button.dart';
import 'package:anymex/widgets/common/anymex_scaffold.dart';
import 'package:anymex/widgets/common/look_section.dart';
import 'package:anymex/controllers/settings/methods.dart';
import 'package:anymex/controllers/settings/settings.dart';
import 'package:anymex/controllers/source/source_controller.dart';
import 'package:anymex/models/Media/media.dart';
import 'package:anymex/models/Media/staff.dart';
import 'package:anymex/models/models_convertor/carousel/carousel_data.dart';
import 'package:anymex/screens/anime/details_page.dart';
import 'package:anymex/screens/anime/widgets/character_staff_sheet.dart';
import 'package:anymex/screens/manga/details_page.dart';
import 'package:anymex/screens/novel/details/details_view.dart';
import 'package:anymex/utils/function.dart';
import 'package:anymex/utils/theme_extensions.dart';
import 'package:anymex/widgets/animation/slide_scale.dart';
import 'package:anymex/widgets/common/cards/card_gate.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_progress.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/helper/platform_builder.dart';
import 'package:anymex/widgets/helper/tv_wrapper.dart';
import 'package:anymex/widgets/media_items/media_peek_popup.dart';
import 'package:anymex_extension_runtime_bridge/Models/Source.dart';
import 'package:anymex_extension_runtime_bridge/anymex_extension_runtime_bridge.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax/iconsax.dart';
import 'package:anymex/l10n/ui_labels.dart';
import 'package:anymex/l10n/l10n_extension.dart';

class ReusableCarousel extends StatefulWidget {
  final List<dynamic> data;
  final String title;
  final ItemType type;
  final DataVariant variant;
  final bool isLoading;
  final Source? source;
  final void Function(dynamic item)? onItemTap;

  /// Shows everything under each other in place of one sideways row.
  final bool asGrid;

  /// Slightly smaller posters, for pages with many rows.
  final bool isCompact;

  const ReusableCarousel({
    super.key,
    required this.data,
    required this.title,
    this.type = ItemType.anime,
    this.variant = DataVariant.regular,
    this.isLoading = false,
    this.source,
    this.onItemTap,
    this.asGrid = false,
    this.isCompact = false,
  });

  @override
  State<ReusableCarousel> createState() => _ReusableCarouselState();
}

class _ReusableCarouselState extends State<ReusableCarousel> {
  static int _nextInstanceId = 0;
  final int _instanceId = _nextInstanceId++;

  @override
  Widget build(BuildContext context) {
    if (_isEmptyOrOffline) {
      return _buildOfflinePlaceholder();
    }

    if (widget.data.isEmpty && !widget.isLoading) {
      return const SizedBox.shrink();
    }

    if (widget.asGrid) return _buildGrid();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.title.trim().isNotEmpty) ...[
            _buildHeaderTitle(),
            const SizedBox(height: 10),
          ],
          widget.isLoading
              ? const Center(child: AnymeXProgressIndicator())
              : _buildCarouselList(),
        ],
      ),
    );
  }

  bool get _isEmptyOrOffline =>
      widget.data.isEmpty && widget.variant == DataVariant.offline;

  Widget _buildHeaderTitle() {
    final many = widget.data.length > 5 &&
        !widget.isLoading &&
        widget.variant != DataVariant.staff;
    return LookSectionTitle(
      title: uiLabel(context.l10n, widget.title),
      onSeeAll: many ? _seeAll : null,
    );
  }

  void _seeAll() {
    navigate(() => SeeAllPage(
          title: uiLabel(context.l10n, widget.title),
          child: ReusableCarousel(
            data: List<dynamic>.of(widget.data),
            title: widget.title,
            type: widget.type,
            variant: widget.variant,
            source: widget.source,
            onItemTap: widget.onItemTap,
            asGrid: true,
          ),
        ));
  }

  Widget _buildGrid() {
    return Obx(() {
      final items = convertData(widget.data, variant: widget.variant);
      final style = settingsController.cardStyle;
      final custom = settingsController.customCardStyle;
      final desktop = getPlatform(context);
      return LayoutBuilder(
        builder: (context, constraints) {
          // Three across on a phone, more on a turned one.
          final columns = (constraints.maxWidth / (custom.isLandscape ? 185 : 125))
              .floor()
              .clamp(custom.isLandscape ? 2 : 3, 12);
          final cell = (constraints.maxWidth - 20) / columns;
          final poster = (cell - 12) / custom.ratioValue;
          return GridView.builder(
            padding: EdgeInsets.fromLTRB(
                10, 4, 10, MediaQuery.paddingOf(context).bottom + 30),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: 14,
              mainAxisExtent: poster + custom.getExtraHeight(style, desktop),
            ),
            itemCount: items.length,
            itemBuilder: (context, index) =>
                _buildCarouselItem(items[index], false, index),
          );
        },
      );
    });
  }

  Widget _buildOfflinePlaceholder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.max,
      children: [
        _buildHeaderTitle(),
        const SizedBox(height: 15, width: double.infinity),
        SizedBox(
          height: 280,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(widget.type != ItemType.anime
                  ? Iconsax.book
                  : Icons.movie_filter_rounded),
              const SizedBox(height: 10, width: double.infinity),
              AnymeXText(widget.type != ItemType.anime
                    ? context.l10n.whyArentYouReadingYet
                    : context.l10n.timeForBingeSesh,
                variant: TextVariant.semiBold,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCarouselList() {
    return Obx(() {
      final List<CarouselData> processedData =
          convertData(widget.data, variant: widget.variant);
      final enableAnimation = settingsController.enableAnimation;
      final cardStyleIndex = settingsController.cardStyle;
      final custom = settingsController.customCardStyle;
      final compact = widget.isCompact &&
          cardStyleIndex == 5 &&
          !custom.isLandscape &&
          !getPlatform(context);
      final compactWidth = 126.0 * custom.scale;

      return SizedBox(
        height: compact
            ? compactWidth / custom.ratioValue +
                custom.getExtraHeight(5, false) +
                10 -
                (widget.variant == DataVariant.extension ? 17 : 0)
            : getCardHeight(cardStyleIndex, getPlatform(context)) + 12,
        child: ListView.builder(
          key: PageStorageKey<String>('carousel-${widget.title}'),
          itemCount: processedData.length,
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.fromLTRB(
              cardStyleIndex == 5 ? 10 : 11.5, 2, 11.5, 8),
          itemBuilder: (context, index) {
            final item = _buildCarouselItem(
                processedData[index], enableAnimation, index);
            return compact
                ? SizedBox(width: compactWidth + 12, child: item)
                : item;
          },
        ),
      );
    });
  }

  Widget _buildCarouselItem(CarouselData itemData, bool enableAnimation, int index) {
    final tag = '${widget.title}-${itemData.id}-$index-$_instanceId';

    final card = enableAnimation
        ? SlideAndScaleAnimation(
            initialScale: 0.0,
            finalScale: 1.0,
            initialOffset: const Offset(1.0, 0.0),
            duration: Duration(milliseconds: getAnimationDuration()),
            child: _buildCard(itemData, tag),
          )
        : _buildCard(itemData, tag);

    final child = AnymexOnTap(
      onTap: () {
        if (widget.onItemTap != null) {
          widget.onItemTap!(widget.data[index]);
          return;
        }
        _navigateToDetailsPage(itemData, tag);
      },
      child: GestureDetector(
        onLongPress: () => widget.type == ItemType.novel ? {} : _showPeekPopup(context, itemData, tag),
        child: card,
      ),
    );
    return KeyedSubtree(
      key: ValueKey(tag),
      child: child,
    );
  }

  void _showPeekPopup(BuildContext context, CarouselData itemData, String tag) {
    if (widget.variant == DataVariant.staff) return;
    final ItemType mediaType = _determineItemType(itemData);
    final media = Media.fromCarouselData(itemData, mediaType);
    if (media.userStatus != null && media.userStatus!.isNotEmpty) return;
    MediaPeekPopup.show(context, media, mediaType, tag);
  }

  MediaCardGate _buildCard(CarouselData itemData, String tag) {
    return MediaCardGate(
        itemData: itemData,
        tag: tag,
        variant: widget.variant,
        type: widget.type);
  }

  void _navigateToDetailsPage(CarouselData itemData, String tag) {
    if (widget.variant == DataVariant.staff) {
      final staffItem = widget.data.firstWhereOrNull(
            (element) =>
                element is Staff && element.id?.toString() == itemData.id,
          ) ??
          Staff(
            id: itemData.id,
            name: itemData.title,
            nativeName: itemData.romajiTitle,
            image: itemData.poster,
            role: itemData.extraData,
          );
      showCharacterStaffSheet(context,
          item: staffItem, isCharacter: false, heroTag: tag);
      return;
    }

    final controller = Get.find<SourceController>();
    final ItemType mediaType = _determineItemType(itemData);
    final media = Media.fromCarouselData(itemData, mediaType);

    void onTapHandler() {
      if (mediaType == ItemType.novel || widget.type == ItemType.novel) {
        final source = widget.source ??
            controller.activeNovelSource.value ??
            controller.installedNovelExtensions.firstOrNull;
        navigateWithAnimation(() => NovelDetailsPage(
              media: media,
              tag: tag,
              source: source,
            ));
      } else if (mediaType == ItemType.manga) {
        navigateWithAnimation(() => MangaDetailsPage(
              media: media,
              tag: tag,
            ));
      } else {
        navigateWithAnimation(() => AnimeDetailsPage(
              media: media,
              tag: tag,
            ));
      }
    }

    _setActiveSource(controller, itemData, mediaType);
    onTapHandler();
  }

  ItemType _determineItemType(CarouselData itemData) {
    if (widget.variant == DataVariant.staff) {
      return ItemType.anime;
    }
    if (widget.variant == DataVariant.recommendation) {
      return widget.type;
    }
    if ((widget.variant == DataVariant.relation &&
            itemData.source?.toUpperCase() == "NOVEL") ||
        widget.source?.itemType == ItemType.novel ||
        widget.type == ItemType.novel) {
      return ItemType.novel;
    }
    if ((widget.variant == DataVariant.relation &&
            itemData.source?.toUpperCase() == "MANGA") ||
        widget.source?.itemType == ItemType.manga ||
        widget.type == ItemType.manga) {
      return ItemType.manga;
    }
    return ItemType.anime;
  }

  void _setActiveSource(
      SourceController controller, CarouselData itemData, ItemType mediaType) {
    if (widget.source != null) {
      controller.setActiveSource(widget.source!);
    } else if (itemData.source != null) {
      if (mediaType == ItemType.novel || widget.type == ItemType.novel) {
        controller.getNovelExtensionByName(itemData.source!);
      } else if (mediaType == ItemType.manga || widget.type == ItemType.manga) {
        controller.getMangaExtensionByName(itemData.source!);
      } else {
        controller.getExtensionByValue(itemData.source!);
      }
    }
  }
}

/// Everything of one row on a page of its own.
class SeeAllPage extends StatelessWidget {
  final String title;
  final Widget child;

  const SeeAllPage({super.key, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnymeXScaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: MediaQuery.paddingOf(context).top + 6),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                const RoundBackButton(),
                const SizedBox(width: 12),
                Expanded(
                  child: AnymeXText.bold(title, size: 21, maxLines: 1),
                ),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}
