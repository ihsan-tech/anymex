import 'package:anymex/constants/app_look.dart';
import 'package:anymex/controllers/media_mode_controller.dart';
import 'package:anymex/controllers/settings/settings.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'package:anymex/screens/library/widgets/history_model.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_image.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex_extension_runtime_bridge/anymex_extension_runtime_bridge.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

/// Wide episode pictures with a play button and how far the person got.
class ContinueWatchingRow extends StatelessWidget {
  const ContinueWatchingRow({super.key});

  @override
  Widget build(BuildContext context) {
    final history = Get.isRegistered<MediaModeController>()
        ? Get.find<MediaModeController>()
        : Get.put(MediaModeController());

    return Obx(() {
      final items = history.continueWatchingAnime.take(12).toList();
      if (items.isEmpty || !settingsController.showHomeContinueWatching.value) {
        return const SizedBox.shrink();
      }

      final width =
          (MediaQuery.sizeOf(context).width * 0.56).clamp(200.0, 260.0);
      final pictureHeight = width * 0.55;

      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppLook.gutter),
              child: AnymeXText.semiBold(
                context.l10n.continueWatching,
                size: 17,
                maxLines: 1,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: pictureHeight + 50,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: AppLook.gutter),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 9),
                itemBuilder: (context, index) => _card(
                  context,
                  HistoryModel.fromOfflineMedia(items[index], ItemType.anime),
                  width,
                  pictureHeight,
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _card(BuildContext context, HistoryModel item, double width,
      double pictureHeight) {
    final progress = (item.calculatedProgress ?? 0).clamp(0.0, 1.0).toDouble();
    final caption = [
      item.formattedEpisodeTitle ?? '',
      item.progressText ?? '',
    ].where((t) => t.trim().isNotEmpty).join(' • ');

    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            button: true,
            label: context.l10n.playerPlay,
            child: GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                item.onTap?.call();
              },
              onLongPress: item.onCoverTap,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: width,
                  height: pictureHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      AnymeXImage(
                        imageUrl: item.cover,
                        errorImage: item.poster,
                        fit: BoxFit.cover,
                        width: width,
                        height: pictureHeight,
                        radius: 0,
                      ),
                      ColoredBox(color: Colors.black.withValues(alpha: 0.22)),
                      const Center(
                        child: Icon(Icons.play_arrow_rounded,
                            size: 34, color: Colors.white),
                      ),
                      Align(
                        alignment: Alignment.bottomLeft,
                        child: FractionallySizedBox(
                          widthFactor: progress,
                          child: const SizedBox(
                            height: 3,
                            child: ColoredBox(color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: item.onCoverTap,
              child: Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnymeXText.semiBold(item.title ?? '',
                        size: 13, maxLines: 1),
                    const SizedBox(height: 2),
                    AnymeXText(caption,
                        size: 11, maxLines: 1, color: context.lookMuted),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
