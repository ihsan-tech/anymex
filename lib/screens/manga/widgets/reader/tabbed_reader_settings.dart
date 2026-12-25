import 'package:anymex/widgets/common/app_segmented.dart';
import 'package:anymex/widgets/common/look_panel.dart';
import 'package:anymex/constants/app_look.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'dart:io';
import 'package:anymex/controllers/settings/settings.dart';
import 'package:anymex/screens/manga/controller/reader_controller.dart';
import 'package:anymex/screens/manga/widgets/reader/color_filter_settings_page.dart';
import 'package:anymex/screens/manga/widgets/reader/upscale_settings_page.dart';
import 'package:anymex/screens/manga/widgets/reader/themes/setup/reader_control_theme_registry.dart';
import 'package:anymex/screens/settings/sub_settings/settings_tap_zones.dart';
import 'package:anymex/utils/function.dart';
import 'package:anymex/utils/theme_extensions.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_section_builder.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_tile.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_bottomsheet.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_dialog.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_tile_builder.dart';
import 'package:anymex/widgets/common/reader_chapters_panel.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax/iconsax.dart';

class TabbedReaderSettings {
  final ReaderController controller;

  TabbedReaderSettings({required this.controller});

  void openSettings(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width > 600;
    if (isDesktop || !controller.preferSettingsSheet.value) {
      controller.toggleSettings();
      return;
    }
    showSettings(context);
  }

  Future<void> showSettings(BuildContext context) {
    final settings = Get.find<Settings>();
    final wasVolumeEnabled = controller.volumeKeysEnabled.value;
    if (wasVolumeEnabled) controller.pauseVolumeKeys();

    return AnymeXSheet.custom(
      _TabbedSettingsSheet(
        controller: controller,
        settings: settings,
      ),
      context,
      showDragHandle: true,
    ).then((_) {
      if (wasVolumeEnabled) controller.resumeVolumeKeys();
    });
  }
}

class MangaSettingsPanel extends StatelessWidget {
  final ReaderController controller;

  const MangaSettingsPanel({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final settings = Get.find<Settings>();
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isDesktop = screenWidth > 600;
    final hasDesktopTitleBar =
        Platform.isWindows || Platform.isLinux || Platform.isMacOS;
    final paneWidth = isDesktop
        ? ReaderChaptersPanel.desktopPaneWidth(context)
        : (screenWidth * 0.85).clamp(280.0, 380.0);
    final paneRadius = isDesktop
        ? BorderRadius.circular(30)
        : const BorderRadius.horizontal(left: Radius.circular(30));
    final topInset = isDesktop ? (hasDesktopTitleBar ? 52.0 : 12.0) : 0.0;

    return Obx(() {
      final isVisible = controller.showSettings.value;
      return Stack(
        children: [
          if (!isDesktop)
            IgnorePointer(
              ignoring: !isVisible,
              child: GestureDetector(
                onTap: () => controller.showSettings.value = false,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 220),
                  opacity: isVisible ? 1.0 : 0.0,
                  child: Container(
                    color: Colors.black.opaque(0.55, iReallyMeanIt: true),
                  ),
                ),
              ),
            ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            top: topInset,
            bottom: isDesktop ? 12 : 0,
            right: isVisible ? (isDesktop ? 12 : 0) : -(paneWidth + 24),
            width: paneWidth,
            child: IgnorePointer(
              ignoring: !isVisible,
              child: Material(
                color: Colors.transparent,
                child: LookGlass(
                  borderRadius: paneRadius,
                  opacity: 0.82,
                  blur: isVisible,
                  child: LookPanelTheme(
                    child: SafeArea(
                      top: !isDesktop,
                      bottom: !isDesktop,
                      left: false,
                      maintainBottomViewPadding: true,
                      minimum: !isDesktop
                          ? EdgeInsets.only(
                              top: MediaQuery.viewPaddingOf(context).top,
                              bottom: MediaQuery.viewPaddingOf(context).bottom,
                            )
                          : EdgeInsets.zero,
                      child: _TabbedSettingsSheet(
                        controller: controller,
                        settings: settings,
                        asPane: true,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    });
  }
}

class _TabbedSettingsSheet extends StatefulWidget {
  final ReaderController controller;
  final Settings settings;
  final bool asPane;

  const _TabbedSettingsSheet({
    required this.controller,
    required this.settings,
    this.asPane = false,
  });

  @override
  State<_TabbedSettingsSheet> createState() => _TabbedSettingsSheetState();
}

class _TabbedSettingsSheetState extends State<_TabbedSettingsSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int _selectedIndex = 0;

  static const _tabCount = 4;

  void _onTabChanged() {
    if (!mounted) return;
    final int newIndex;
    if (_tabController.indexIsChanging) {
      newIndex = _tabController.index;
    } else if (_tabController.animation != null) {
      newIndex = _tabController.animation!.value.round();
    } else {
      newIndex = _tabController.index;
    }
    final clamped = newIndex.clamp(0, _tabCount - 1);
    if (clamped != _selectedIndex) {
      setState(() => _selectedIndex = clamped);
    }
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabCount, vsync: this);
    _tabController.addListener(_onTabChanged);
    _tabController.animation?.addListener(_onTabChanged);
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.animation?.removeListener(_onTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width <= 600;
    final maxH = MediaQuery.sizeOf(context).height * 0.8;

    return Container(
      constraints: widget.asPane ? null : BoxConstraints(maxHeight: maxH),
      child: Column(
        mainAxisSize: widget.asPane ? MainAxisSize.max : MainAxisSize.min,
        children: [
          Padding(
            padding: widget.asPane
                ? const EdgeInsets.fromLTRB(18, 10, 14, 6)
                : const EdgeInsets.fromLTRB(4, 0, 0, 6),
            child: LookPanelHeader(
              title: 'Reading',
              size: widget.asPane ? 20 : 23,
              actions: [
                if (isMobile)
                  _buildHeaderBtn(
                    context,
                    icon: widget.asPane
                        ? Icons.vertical_align_bottom_rounded
                        : Icons.view_sidebar_outlined,
                    onTap: () {
                      if (widget.asPane) {
                        widget.controller.preferSettingsSheet.value = true;
                        widget.controller.showSettings.value = false;
                        TabbedReaderSettings(controller: widget.controller)
                            .showSettings(context);
                      } else {
                        widget.controller.preferSettingsSheet.value = false;
                        Navigator.of(context).pop();
                        widget.controller.showSettings.value = true;
                      }
                    },
                  ),
              ],
              onClose: () {
                if (widget.asPane) {
                  widget.controller.showSettings.value = false;
                } else {
                  Navigator.of(context).pop();
                }
              },
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
                widget.asPane ? 14 : 0, 4, widget.asPane ? 14 : 0, 10),
            child: AppSegmented(
              labels: const ['Page', 'General', 'Colour', 'Upscale'],
              selectedIndex: _selectedIndex,
              onChanged: (index) {
                setState(() {
                  _selectedIndex = index;
                  _tabController.animateTo(index);
                });
              },
            ),
          ),
          Flexible(
            fit: widget.asPane ? FlexFit.tight : FlexFit.loose,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.asPane ? 12 : 0),
              child: AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                alignment: Alignment.topCenter,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  layoutBuilder: (currentChild, previousChildren) => Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      ...previousChildren,
                      if (currentChild != null) currentChild,
                    ],
                  ),
                  transitionBuilder:
                      (Widget child, Animation<double> animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: child,
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey<int>(_selectedIndex),
                    child: switch (_selectedIndex) {
                      0 => _ReadingModePage(controller: widget.controller),
                      1 => _GeneralPage(
                          controller: widget.controller,
                          settings: widget.settings),
                      2 => ColorFilterSettingsPage(
                          controller: widget.controller),
                      _ => UpscaleSettingsPage(controller: widget.controller),
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderBtn(
    BuildContext context, {
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      label: widget.asPane ? 'Show at the bottom' : 'Show at the side',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 44,
          child: Icon(icon, size: 22, color: context.lookMuted),
        ),
      ),
    );
  }
}

/// Large tile with a small picture of the choice.
class _LayoutTile extends StatelessWidget {
  final String label;
  final Widget picture;
  final bool selected;
  final VoidCallback onTap;

  const _LayoutTile({
    required this.label,
    required this.picture,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = context.colors.onSurface;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 92,
            decoration: BoxDecoration(
              color: color.withValues(alpha: selected ? 0.18 : 0.08),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? color : Colors.transparent,
                width: 2,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(height: 30, child: Center(child: picture)),
                const SizedBox(height: 7),
                AnymeXText.semiBold(label, size: 14, maxLines: 1),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _sheetOfPaper(BuildContext context, double width, double height) =>
    Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(2.5),
        border: Border.all(color: context.colors.onSurface, width: 2),
      ),
    );

class _ReadingModePage extends StatelessWidget {
  const _ReadingModePage({required this.controller});
  final ReaderController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final currentLayout = controller.readingLayout.value;
      final currentDirection = controller.readingDirection.value;
      final currentDual = controller.dualPageMode.value;

      final paged = currentLayout == MangaPageViewMode.paged;
      final twoPages = paged && currentDual != DualPageMode.off;

      void choose(MangaPageViewMode layout, {bool two = false}) {
        if (controller.readingLayout.value != layout) {
          controller.changeReadingLayout(layout);
        }
        if (layout == MangaPageViewMode.paged) {
          if (!two && controller.dualPageMode.value != DualPageMode.off) {
            controller.toggleDualPageMode(DualPageMode.off);
          } else if (two &&
              controller.dualPageMode.value == DualPageMode.off) {
            controller.toggleDualPageMode(DualPageMode.force);
          }
        }
      }

      const directions = [
        (MangaPageViewDirection.down, Icons.arrow_downward_rounded, 'Down'),
        (MangaPageViewDirection.up, Icons.arrow_upward_rounded, 'Up'),
        (MangaPageViewDirection.left, Icons.arrow_back_rounded, 'To the left'),
        (
          MangaPageViewDirection.right,
          Icons.arrow_forward_rounded,
          'To the right'
        ),
      ];

      return SingleChildScrollView(
        padding: const EdgeInsets.only(top: 2, bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LookGroupTitle(context.l10n.layout),
            Row(
              children: [
                _LayoutTile(
                  label: 'Scroll',
                  selected: !paged,
                  onTap: () => choose(MangaPageViewMode.continuous),
                  picture: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _sheetOfPaper(context, 18, 13),
                      const SizedBox(height: 3),
                      _sheetOfPaper(context, 18, 13),
                    ],
                  ),
                ),
                const SizedBox(width: 9),
                _LayoutTile(
                  label: 'One page',
                  selected: paged && !twoPages,
                  onTap: () => choose(MangaPageViewMode.paged),
                  picture: _sheetOfPaper(context, 18, 28),
                ),
                const SizedBox(width: 9),
                _LayoutTile(
                  label: 'Two pages',
                  selected: twoPages,
                  onTap: () => choose(MangaPageViewMode.paged, two: true),
                  picture: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _sheetOfPaper(context, 16, 25),
                      const SizedBox(width: 2),
                      _sheetOfPaper(context, 16, 25),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            LookGroupTitle(context.l10n.direction),
            Row(
              children: [
                for (var i = 0; i < directions.length; i++) ...[
                  if (i > 0) const SizedBox(width: 9),
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: directions[i].$1 == currentDirection,
                      label: directions[i].$3,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () =>
                            controller.changeReadingDirection(directions[i].$1),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          height: 46,
                          decoration: BoxDecoration(
                            color: directions[i].$1 == currentDirection
                                ? context.colors.primary
                                : context.colors.onSurface
                                    .withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            directions[i].$2,
                            size: 22,
                            color: directions[i].$1 == currentDirection
                                ? context.colors.onPrimary
                                : context.colors.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            AnymeXSectionBuilder(
              margin: const EdgeInsets.only(bottom: 14),
              children: [
                if (!paged)
                  AnymeXTile.toggle(
                    title: 'Two pages side by side',
                    value: currentDual != DualPageMode.off,
                    onChanged: (on) => controller.toggleDualPageMode(
                        on ? DualPageMode.force : DualPageMode.off),
                  ),
                if (currentDual != DualPageMode.off)
                  AnymeXTile.toggle(
                    title: 'Two pages only when turned',
                    value: currentDual == DualPageMode.auto,
                    onChanged: (on) => controller.toggleDualPageMode(
                        on ? DualPageMode.auto : DualPageMode.force),
                  ),
                if (Platform.isAndroid || Platform.isIOS)
                  AnymeXTile(
                    title: context.l10n.tapZones,
                    subtitle: context.l10n.customizeGestures,
                    icon: Icons.touch_app_rounded,
                    onTap: () {
                      Navigator.pop(context);
                      navigate(() => const TapZoneSettingsScreen());
                    },
                  ),
              ],
            ),
            AnymeXSectionBuilder(
              margin: const EdgeInsets.only(bottom: 14),
              children: [
                AnymeXTile.toggle(
                  icon: Iconsax.pharagraphspacing,
                  title: context.l10n.spacedPages,
                  subtitle: context.l10n.continuousModeOnly2,
                  value: controller.spacedPages.value,
                  onChanged: (_) => controller.toggleSpacedPages(),
                ),
                AnymeXTile.toggle(
                  icon: Iconsax.arrow,
                  title: context.l10n.overscroll,
                  subtitle: context.l10n.toPrevNextChapter,
                  value: controller.overscrollToChapter.value,
                  onChanged: (_) => controller.toggleOverscrollToChapter(),
                ),
                AnymeXTile.toggle(
                  icon: Icons.smartphone_rounded,
                  title: context.l10n.autoWebtoonMode,
                  subtitle:
                      context.l10n.automaticallySwitchToContinuousModeFor,
                  value: controller.autoWebtoonMode.value,
                  onChanged: (_) => controller.toggleAutoWebtoonMode(),
                ),
                AnymeXTile.toggle(
                  icon: Icons.onetwothree_rounded,
                  title: context.l10n.navigateByNumber,
                  subtitle: context.l10n.alwaysChecksCurrentChapterNumberAnd,
                  value: controller.navigateByNumber.value,
                  onChanged: (_) => controller.toggleNavigateByNumber(),
                ),
                AnymeXTile.toggle(
                  icon: Icons.fullscreen_rounded,
                  title: context.l10n.fitToScreenWidth,
                  subtitle: context.l10n.stretchImagesToFitScreenWidth,
                  value: controller.fitToScreen.value,
                  onChanged: (_) => controller.toggleFitToScreen(),
                ),
              ],
            ),
          ],
        ),
      );
    });
  }
}

class _GeneralPage extends StatelessWidget {
  const _GeneralPage({required this.controller, required this.settings});
  final ReaderController controller;
  final Settings settings;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      return SingleChildScrollView(
        padding: const EdgeInsets.only(top: 2, bottom: 8),
        child: Column(
          children: [
            AnymeXSectionBuilder(
              margin: const EdgeInsets.only(bottom: 12),
              children: [
                AnymeXTile.pills<String>(
                  icon: Icons.style_rounded,
                  title: context.l10n.controlTheme,
                  value: settings.readerControlThemeRx.value,
                  options: ReaderControlThemeRegistry.themes
                      .map((t) => t.id)
                      .toList(),
                  optionLabelTransformer: (id) =>
                      ReaderControlThemeRegistry.resolve(id).name,
                  onChanged: (id) => settings.readerControlTheme = id,
                ),
                AnymeXTile(
                  title: context.l10n.background,
                  subtitle: switch (controller.readerTheme.value) {
                    0 => 'White',
                    1 => 'Black',
                    2 => 'Gray',
                    _ => 'Automatic',
                  },
                  icon: Icons.format_paint_rounded,
                  onTap: () => _showThemePicker(context),
                ),
                AnymeXTile(
                  title: context.l10n.imageFilterQuality,
                  subtitle: switch (controller.imageFilterQuality.value) {
                    0 => context.l10n.filterQualityNoneNearest,
                    1 => 'Low (Bilinear)',
                    3 => 'High (Bicubic)',
                    4 => context.l10n.filterQualityLanczos,
                    _ => 'Medium (Default)',
                  },
                  icon: Icons.image_search_rounded,
                  onTap: () => _showFilterQualityDialog(context),
                ),
              ],
            ),
            AnymeXSectionBuilder(
              margin: const EdgeInsets.only(bottom: 12),
              children: [
                AnymeXTile.toggle(
                  icon: Iconsax.eye,
                  title: context.l10n.persistentPageIndicator,
                  subtitle: context.l10n.alwaysShowPageIndicator,
                  value: controller.showPageIndicator.value,
                  onChanged: (_) => controller.togglePageIndicator(),
                ),
                AnymeXTile.toggle(
                  icon: Icons.crop_rounded,
                  title: context.l10n.cropBorders,
                  subtitle: context.l10n.removeWhiteBlackBorders,
                  value: controller.cropImages.value,
                  onChanged: (_) => controller.toggleCropImages(),
                ),
                AnymeXTile.toggle(
                  icon: Icons.screen_lock_rotation_rounded,
                  title: context.l10n.keepScreenOn,
                  subtitle: context.l10n.preventScreenFromSleepingWhileReading,
                  value: controller.keepScreenOn.value,
                  onChanged: (_) => controller.toggleKeepScreenOn(),
                ),
                AnymeXTile.toggle(
                  icon: Icons.compare_arrows_rounded,
                  title: context.l10n.alwaysShowChapterTransition,
                  subtitle:
                      context.l10n.showTransitionPageEvenWhenChapters,
                  value: controller.alwaysShowChapterTransition.value,
                  onChanged: (_) =>
                      controller.toggleAlwaysShowChapterTransition(),
                ),
                AnymeXTile.toggle(
                  icon: Icons.touch_app_rounded,
                  title: context.l10n.longPressForPageActions,
                  subtitle: context.l10n.longPressAPageToSave,
                  value: controller.longPressPageActionsEnabled.value,
                  onChanged: (_) => controller.toggleLongPressPageActions(),
                ),
              ],
            ),
            AnymeXSectionBuilder(
              margin: const EdgeInsets.only(bottom: 12),
              children: [
                AnymeXTile.toggle(
                  icon: Icons.monitor_rounded,
                  title: context.l10n.eInkDisplayRefresh,
                  subtitle: context.l10n.flashScreenOnPageTurnTo,
                  value: controller.displayRefreshEnabled.value,
                  onChanged: (_) => controller.toggleDisplayRefresh(),
                ),
                if (controller.displayRefreshEnabled.value) ...[
                  AnymeXTile.slider(
                    title: context.l10n.flashDuration,
                    icon: Icons.timer_rounded,
                    subtitle: context.l10n.milliseconds,
                    value: controller.displayRefreshDurationMs.value.toDouble(),
                    min: 50,
                    max: 500,
                    divisions: 18,
                    onChanged: (v) =>
                        controller.displayRefreshDurationMs.value = v.toInt(),
                  ),
                  AnymeXTile.slider(
                    title: context.l10n.flashEveryNPages,
                    icon: Icons.refresh_rounded,
                    subtitle: context.l10n.flashFrequency,
                    value: controller.displayRefreshInterval.value.toDouble(),
                    min: 1,
                    max: 10,
                    divisions: 9,
                    onChanged: (v) =>
                        controller.displayRefreshInterval.value = v.toInt(),
                  ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                    child: Row(
                      children: [
                        const Icon(Icons.palette_rounded, size: 20),
                        const SizedBox(width: 10),
                        AnymeXText(context.l10n.flashColor),
                        const Spacer(),
                        ChoiceChip(
                          label: AnymeXText(context.l10n.black),
                          selected:
                              controller.displayRefreshColor.value == 'black',
                          onSelected: (_) {
                            controller.displayRefreshColor.value = 'black';
                            controller.savePreferences();
                          },
                        ),
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: AnymeXText(context.l10n.white),
                          selected:
                              controller.displayRefreshColor.value == 'white',
                          onSelected: (_) {
                            controller.displayRefreshColor.value = 'white';
                            controller.savePreferences();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
                if (Platform.isAndroid) ...[
                  AnymeXTile.toggle(
                    icon: Iconsax.volume_high,
                    title: context.l10n.volumeKeysNavigation,
                    subtitle: context.l10n.useVolumeKeysToChangePages,
                    value: controller.volumeKeysEnabled.value,
                    onChanged: (_) => controller.toggleVolumeKeys(),
                  ),
                  AnymeXTile.toggle(
                    icon: Iconsax.arrow_swap_horizontal,
                    title: context.l10n.invertVolumeKeys,
                    subtitle: context.l10n.swapUpDownActions2,
                    value: controller.invertVolumeKeys.value,
                    onChanged: (val) {
                      controller.invertVolumeKeys.value = val;
                      controller.savePreferences();
                    },
                  ),
                ],
                if (controller.readingLayout.value ==
                    MangaPageViewMode.continuous) ...[
                  AnymeXTile.toggle(
                    icon: Icons.play_arrow_rounded,
                    title: context.l10n.autoScroll,
                    subtitle: context.l10n.automaticallyScrollAdvancePages,
                    value: controller.autoScrollEnabled.value,
                    onChanged: (_) => controller.toggleAutoScroll(),
                  ),
                  if (controller.autoScrollEnabled.value)
                    AnymeXTile.slider(
                      title: context.l10n.autoScrollSpeed,
                      icon: Icons.speed,
                      subtitle: context.l10n.secondsPerPageScreen,
                      value: controller.autoScrollSpeed.value,
                      min: 1.0,
                      max: 10.0,
                      divisions: 18,
                      onChanged: controller.setAutoScrollSpeed,
                    ),
                ],
              ],
            ),
            AnymeXSectionBuilder(
              margin: const EdgeInsets.only(bottom: 20),
              children: [
                AnymeXTile.slider(
                  title: context.l10n.preloadPages,
                  icon: Icons.image_aspect_ratio_rounded,
                  subtitle: context.l10n.pagesAheadOfTimeForFaster,
                  value: controller.preloadPages.value.toDouble(),
                  min: 1,
                  max: 15,
                  divisions: 14,
                  onChanged: (v) => controller.preloadPages.value = v.toInt(),
                ),
                if (!Platform.isAndroid && !Platform.isIOS) ...[
                  AnymeXTile.slider(
                    title: context.l10n.imageWidth,
                    icon: Icons.image_aspect_ratio_rounded,
                    subtitle: context.l10n.continuousModeOnly2,
                    value: controller.pageWidthMultiplier.value,
                    min: 1.0,
                    max: 2.5,
                    divisions: 15,
                    onChanged: (v) => controller.pageWidthMultiplier.value = v,
                  ),
                  AnymeXTile.slider(
                    title: context.l10n.scrollMultiplier,
                    icon: Icons.speed,
                    subtitle: context.l10n.keyVolumeScrollingSpeed,
                    value: controller.scrollSpeedMultiplier.value,
                    min: 1.0,
                    max: 5.0,
                    divisions: 9,
                    onChanged: (v) =>
                        controller.scrollSpeedMultiplier.value = v,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 20),
          ],
        ),
      );
    });
  }

  void _showThemePicker(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AnymeXDialog(
        title: context.l10n.readerBackground,
        showCancelButton: false,
        confirmText: context.l10n.close,
        onConfirm: () {},
        contentWidget: Obx(
          () => AnymeXTileBuilder<int>(
            items: const [0, 1, 2, 3],
            selectedItem: controller.readerTheme.value,
            getTitle: (val) => switch (val) {
              0 => context.l10n.white,
              1 => context.l10n.black,
              2 => context.l10n.gray,
              _ => context.l10n.automatic,
            },
            getIcon: (val) => switch (val) {
              0 => Icons.light_mode_rounded,
              1 => Icons.dark_mode_rounded,
              2 => Icons.contrast_rounded,
              _ => Icons.brightness_auto_rounded,
            },
            onItemPressed: (val) {
              controller.readerTheme.value = val;
              controller.savePreferences();
            },
          ),
        ),
      ),
    );
  }

  void _showFilterQualityDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AnymeXDialog(
        title: context.l10n.imageFilterQuality,
        showCancelButton: false,
        confirmText: context.l10n.close,
        onConfirm: () {},
        contentWidget: Obx(
          () => AnymeXTileBuilder<int>(
            items: const [0, 1, 2, 3, 4],
            selectedItem: controller.imageFilterQuality.value,
            getTitle: (val) => switch (val) {
              0 => context.l10n.noneNearestNeighbor,
              1 => context.l10n.lowBilinear,
              2 => context.l10n.mediumDefault,
              3 => context.l10n.highBicubic,
              _ => context.l10n.lanczosPreScaleBestQualitySlower,
            },
            getIcon: (val) => switch (val) {
              0 => Icons.speed_rounded,
              1 => Icons.filter_1_rounded,
              2 => Icons.filter_2_rounded,
              3 => Icons.filter_3_rounded,
              _ => Icons.auto_awesome_rounded,
            },
            onItemPressed: controller.setImageFilterQuality,
          ),
        ),
      ),
    );
  }
}
