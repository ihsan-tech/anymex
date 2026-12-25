import 'package:anymex/widgets/common/anymex_scaffold.dart';
import 'package:anymex/utils/function.dart';
import 'package:anymex/screens/library/history_page.dart';
import 'package:anymex/widgets/common/look_section.dart';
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
          (MediaQuery.sizeOf(context).width * 0.7).clamp(230.0, 290.0);
      final pictureHeight = width * 9 / 16;

      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LookSectionTitle(
              title: context.l10n.continueWatching,
              onSeeAll: () => navigate(
                  () => const AnymeXScaffold(body: AnymeXHistoryPage())),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: pictureHeight + 56,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: AppLook.gutter),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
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
                borderRadius: BorderRadius.circular(12),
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
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x1A000000), Color(0x99000000)],
                            stops: [0.4, 1],
                          ),
                        ),
                      ),
                      Center(
                        child: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.black.withValues(alpha: 0.45),
                          ),
                          child: const Icon(Icons.play_arrow_rounded,
                              size: 30, color: Colors.white),
                        ),
                      ),
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 11,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: SizedBox(
                            height: 4,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                ColoredBox(
                                    color:
                                        Colors.white.withValues(alpha: 0.35)),
                                FractionallySizedBox(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: progress,
                                  child: const ColoredBox(
                                      color: AppLook.progress),
                                ),
                              ],
                            ),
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
                        size: 15, maxLines: 1),
                    const SizedBox(height: 2),
                    AnymeXText(caption,
                        size: 13, maxLines: 1, color: context.lookMuted),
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
