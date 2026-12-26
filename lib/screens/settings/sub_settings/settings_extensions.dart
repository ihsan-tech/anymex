import 'package:anymex/database/data_keys/keys.dart';
import 'package:anymex/widgets/common/top_fade.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_section_builder.dart';
import 'package:anymex/widgets/common/anymex_pills.dart';
import 'package:anymex/widgets/common/round_button.dart';
import 'package:anymex/constants/app_look.dart';
import 'dart:io';

import 'package:anymex/controllers/settings/settings.dart';
import 'package:anymex/controllers/source/source_controller.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'package:anymex/screens/settings/sub_settings/settings_addons.dart';
import 'package:anymex/screens/settings/sub_settings/settings_extension_manager.dart';
import 'package:anymex/services/crash_detector.dart';
import 'package:anymex/utils/function.dart';
import 'package:anymex/utils/theme_extensions.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_dialog.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_header.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_image.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_progress.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_tabbar.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_tile.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_tile_builder.dart';
import 'package:anymex/widgets/common/anymex_scaffold.dart';
import 'package:anymex/widgets/common/custom_tiles.dart';
import 'package:anymex/widgets/non_widgets/snackbar.dart';
import 'package:anymex_extension_runtime_bridge/AnymeXBridge.dart';
import 'package:anymex_extension_runtime_bridge/ExtensionManager.dart';
import 'package:anymex_extension_runtime_bridge/Extensions/Extensions.dart';
import 'package:anymex_extension_runtime_bridge/Models/Source.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

class SettingsExtensions extends StatefulWidget {
  final Function()? onSave;
  const SettingsExtensions({super.key, this.onSave});

  @override
  State<SettingsExtensions> createState() => _SettingsExtensionsState();

  static void push(BuildContext context, {Function()? onSave}) =>
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => SettingsExtensions(onSave: onSave)),
      );
}

class _SettingsExtensionsState extends State<SettingsExtensions> {
  static const Cubic _springCurve = Cubic(0.34, 1.56, 0.64, 1.0);

  final em = Get.find<ExtensionManager>();
  final controller = Get.find<SourceController>();

  bool get _isPluginInstalled =>
      AnymeXRuntimeBridge.isPluginInstalled ||
      AnymeXRuntimeBridge.controller.isReady.value;

  ItemType _tab = ItemType.anime;
  int _sectionTab = 0;
  bool _didApplyHighlightTab = false;
  final Map<String, bool> _deleting = {};

  static List<({String label, IconData icon, ItemType type})> get _typeTabs => [
        (
          label: Get.context!.l10n.anime,
          icon: Icons.movie_creation_outlined,
          type: ItemType.anime,
        ),
        (
          label: Get.context!.l10n.manga,
          icon: Icons.menu_book_outlined,
          type: ItemType.manga,
        ),
        (
          label: Get.context!.l10n.novel,
          icon: Icons.auto_stories_outlined,
          type: ItemType.novel,
        ),
      ];

  List<Map<String, dynamic>> get _displayManagers {
    final List<Map<String, dynamic>> list = [];
    final activeManagers = em.managers;

    for (final m in activeManagers) {
      list.add({
        'name': m.name,
        'manager': m,
        'isMock': false,
      });
    }

    final hasAniyomi =
        activeManagers.any((m) => m.name.toLowerCase().contains('aniyomi'));
    final hasCloudStream =
        activeManagers.any((m) => m.name.toLowerCase().contains('cloudstream'));

    if (!hasAniyomi) {
      list.add({
        'name': 'Aniyomi',
        'manager': null,
        'isMock': true,
      });
    }
    if (!hasCloudStream) {
      list.add({
        'name': 'CloudStream',
        'manager': null,
        'isMock': true,
      });
    }

    list.sort((a, b) {
      final managerA = a['manager'] as Extension?;
      final managerB = b['manager'] as Extension?;

      final aRequires = managerA?.requiresPlugin ??
          _isMockPluginRequired(a['name'] as String);
      final bRequires = managerB?.requiresPlugin ??
          _isMockPluginRequired(b['name'] as String);

      if (aRequires != bRequires) {
        return aRequires ? 1 : -1;
      }

      final aName = (a['name'] as String).toLowerCase();
      final bName = (b['name'] as String).toLowerCase();
      if (aName.contains('mangayomi')) return -1;
      if (bName.contains('mangayomi')) return 1;

      return aName.compareTo(bName);
    });

    return list;
  }

  bool _isMockPluginRequired(String name) {
    final lower = name.toLowerCase();
    return lower.contains('aniyomi') || lower.contains('cloudstream');
  }

  bool _managerSupports(Map<String, dynamic> entry, ItemType type) {
    final manager = entry['manager'] as Extension?;
    if (manager != null) {
      return type == ItemType.anime
          ? manager.supportsAnime
          : type == ItemType.manga
              ? manager.supportsManga
              : manager.supportsNovel;
    }
    final name = (entry['name'] as String).toLowerCase();
    if (name.contains('cloudstream')) {
      return type == ItemType.anime;
    }
    if (name.contains('aniyomi')) {
      return type == ItemType.anime || type == ItemType.manga;
    }
    return false;
  }

  IconData _managerIcon(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('cloudstream')) return Icons.cloud_outlined;
    if (lower.contains('aniyomi')) return Icons.play_circle_outline_rounded;
    if (lower.contains('mangayomi')) return Icons.extension_outlined;
    return Icons.widgets_outlined;
  }

  String? _getManagerIconUrl(Map<String, dynamic> entry) {
    final manager = entry['manager'] as Extension?;
    if (manager != null && manager.icon.isNotEmpty) {
      return manager.icon;
    }
    final name = (entry['name'] as String).toLowerCase();
    if (name.contains('aniyomi')) {
      return 'https://aniyomi.org/img/logo-128px.png';
    }
    if (name.contains('cloudstream')) {
      return 'https://static.everythingmoe.com/icons/cloudstream.png';
    }
    if (name.contains('mangayomi')) {
      return 'https://raw.githubusercontent.com/kodjodevf/mangayomi/main/assets/app_icons/icon-red.png';
    }
    return null;
  }

  Widget _buildManagerIcon(String name, String? iconUrl) {
    final colors = context.colors;
    final fallbackIcon = _managerIcon(name);

    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.lookCard,
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: (iconUrl != null && iconUrl.isNotEmpty)
          ? AnymeXImage(
              imageUrl: iconUrl,
              width: 28,
              height: 28,
              fit: BoxFit.cover,
              radius: 8,
            )
          : Icon(fallbackIcon, size: 20, color: colors.primary),
    );
  }

  Widget _buildConnectivePillPair({
    required String left,
    required String right,
    Color? leftBackground,
    Color? leftForeground,
  }) {
    final colors = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: leftBackground ??
                colors.primary.opaque(0.18, iReallyMeanIt: true),
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(12),
              right: Radius.circular(4),
            ),
          ),
          child: AnymeXText(
            left,
            size: 11,
            variant: TextVariant.bold,
            color: leftForeground ?? colors.primary,
          ),
        ),
        const SizedBox(width: 2),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: context.lookRaised,
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(4),
              right: Radius.circular(12),
            ),
          ),
          child: AnymeXText(
            right,
            size: 11,
            variant: TextVariant.semiBold,
            color: colors.onSurface,
          ),
        ),
      ],
    );
  }

  Future<({int added, int duplicates})> _addRepos(
      ItemType type, List<String> urls, Extension activeManager) async {
    final existingUrls = activeManager
        .getReposRx(type)
        .value
        .map((r) => r.url.trim())
        .toSet();
    final trimmed =
        urls.map((u) => u.trim()).where((u) => u.isNotEmpty).toList();
    final duplicates = trimmed
        .where((u) => existingUrls.any((e) => Extension.isMatchingRepoUrl(e, u)))
        .length;
    final toAdd = trimmed
        .where(
            (u) => !existingUrls.any((e) => Extension.isMatchingRepoUrl(e, u)))
        .toList();

    if (toAdd.isEmpty) {
      return (added: 0, duplicates: duplicates);
    }

    final before = activeManager.getReposRx(type).value.length;
    // Kotatsu holds one file, so its count stays the same when it is replaced.
    final replaces = activeManager.id.startsWith('kotatsu') && before > 0;
    await em.addRepos(toAdd, type, activeManager.id);
    activeManager.getReposRx(type).refresh();
    widget.onSave?.call();
    if (mounted) setState(() {});
    final after = activeManager.getReposRx(type).value.length;
    return (
      added: replaces ? 1 : (after - before).clamp(0, toAdd.length),
      duplicates: duplicates,
    );
  }

  void _confirmRemoveRepo(Repo repo, ItemType type) {
    AnymeXDialog(
      title: 'Remove Repository',
      message: 'Are you sure you want to remove "${_readableRepoName(repo.url)}"?',
      confirmText: context.l10n.remove,
      cancelText: context.l10n.cancel,
      onConfirm: () => _removeRepo(repo, type),
    ).show(context);
  }

  Future<void> _removeRepo(Repo repo, ItemType type) async {
    final key = '${repo.url}_${type.name}';
    setState(() => _deleting[key] = true);
    try {
      await em.removeRepo(repo, type);
      widget.onSave?.call();
    } catch (_) {
      snackBar(Get.context!.l10n.failedToRemoveRepo);
    } finally {
      if (mounted) setState(() => _deleting.remove(key));
    }
  }

  void _openAddDialog(Extension targetManager) {
    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.5),
      builder: (_) => _AddRepoDialog(
        type: _tab,
        manager: targetManager,
        colors: context.colors,
        // A failure is shown inside the window, with the link still there.
        onAdd: (urls) async {
          final result = await _addRepos(_tab, urls, targetManager);
          if (!mounted) return;
          if (result.added > 0) {
            snackBar(context.l10n.reposAddedCount(result.added));
          } else if (result.duplicates > 0) {
            snackBar(result.duplicates == 1
                ? 'Repository already added.'
                : 'Repositories already added.');
          } else {
            throw Exception(
                'Could not save repository. Check the URL and try again.');
          }
        },
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didApplyHighlightTab) return;
    _didApplyHighlightTab = true;

    final highlight = SettingsHighlightProvider.of(context)?.highlightTitle;
    final nextTab = switch (highlight) {
      'Anime' => ItemType.anime,
      'Manga' => ItemType.manga,
      'Novel' => ItemType.novel,
      _ => null,
    };

    if (nextTab != null && _tab != nextTab) {
      setState(() => _tab = nextTab);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDesktop = MediaQuery.sizeOf(context).width > 600;
    final hPad = isDesktop ? 24.0 : 16.0;

    return AnymeXScaffold(
      showHeader: false,
      body: ScrollFade(
        child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnymeXHeader(
              title: context.l10n.repositories,
              action: RoundButton(
                icon: Icons.settings_outlined,
                label: context.l10n.extensionManager,
                onTap: () => navigate(() => const SettingsExtensionManager()),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: hPad),
              child: AnymeXTabBar(
                selectTabs: [
                  context.l10n.extensions,
                  context.l10n.addOns,
                ],
                icons: const [
                  Icons.extension_rounded,
                  Icons.widgets_rounded,
                ],
                selectedIndex: _sectionTab,
                theme: AnymeXTabBarTheme.expandingCapsule,
                size: AnymeXTabBarSize.s,
                onTabSelected: (idx) => setState(() => _sectionTab = idx),
              ),
            ),
            const SizedBox(height: 14),
            if (_sectionTab == 0) ...[
              Padding(
                padding: EdgeInsets.symmetric(horizontal: hPad),
                child: _buildTypeBar(),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: hPad),
                child: AnymeXTile.toggle(
                  icon: Icons.alt_route_rounded,
                  title: 'Try other extensions automatically',
                  subtitle:
                      'When one fails, looks for the same title and episode in your other extensions, in your own order',
                  value: General.tryOtherExtensions.get<bool>(true),
                  onChanged: (val) => setState(
                      () => General.tryOtherExtensions.set(val)),
                  borderRadius: BorderRadius.circular(10),
                  backgroundColor: context.lookCard,
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: hPad),
                child: Obx(() {
                  final settings = Get.find<Settings>();
                  return AnymeXTile.toggle(
                    icon: Icons.alternate_email_rounded,
                    title: context.l10n.showRepoCreatorBadge,
                    subtitle: context.l10n.showRepoCreatorBadgeDesc,
                    value: settings.showExtensionRepoBadge.value,
                    onChanged: settings.saveShowExtensionRepoBadge,
                    borderRadius: BorderRadius.circular(10),
                    backgroundColor: context.lookCard,
                  );
                }),
              ),
              const SizedBox(height: 14),
              _buildBody(hPad),
            ] else
              Padding(
                padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 40),
                child: const SettingsAddons(embedded: true),
              ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildTypeBar() {
    final tabs = _typeTabs;
    final currentIndex = tabs.indexWhere((t) => t.type == _tab);

    return Align(
      alignment: Alignment.centerLeft,
      child: AnymeXPills(
        scrollPadding: EdgeInsets.zero,
        items: [
          for (var i = 0; i < tabs.length; i++)
            PillItem(
              label: tabs[i].label,
              isSelected: i == currentIndex,
              onTap: () => setState(() => _tab = tabs[i].type),
            ),
        ],
      ),
    );
  }

  Widget _buildBody(double hPad) {
    final supportedManagers =
        _displayManagers.where((m) => _managerSupports(m, _tab)).toList();

    if (supportedManagers.isEmpty) {
      return _buildEmptyTypeState();
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 14),
      child: Column(
        children: [
          for (final entry in supportedManagers) _buildManagerCard(entry),
        ],
      ),
    );
  }

  Widget _buildEmptyTypeState() {
    final colors = context.colors;
    final tabInfo = _typeTabs.firstWhere((t) => t.type == _tab);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 32),
      child: Center(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color:
                context.lookCard,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: colors.primary.opaque(0.14, iReallyMeanIt: true),
                  shape: BoxShape.circle,
                ),
                child: Icon(tabInfo.icon, size: 26, color: colors.primary),
              ),
              const SizedBox(height: 14),
              AnymeXText(
                context.l10n.noManagersAvailable(tabInfo.label),
                variant: TextVariant.bold,
                size: 15,
                color: colors.onSurface,
              ),
              const SizedBox(height: 6),
              AnymeXText(
                context.l10n
                    .noExtensionManagersCurrentlySupport(tabInfo.label.toLowerCase()),
                variant: TextVariant.regular,
                size: 12.5,
                textAlign: TextAlign.center,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildManagerCard(Map<String, dynamic> entry) {
    final colors = context.colors;
    final name = entry['name'] as String;
    final bool isMock = entry['isMock'] as bool;
    final Extension? manager = entry['manager'] as Extension?;
    final iconUrl = _getManagerIconUrl(entry);

    if (isMock) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color:
                context.lookCard,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _buildManagerIcon(name, iconUrl),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AnymeXText(
                          name,
                          variant: TextVariant.bold,
                          size: 15.5,
                          color: colors.onSurface,
                        ),
                        if (!_isPluginInstalled) ...[
                          const SizedBox(height: 4),
                          _buildConnectivePillPair(
                            left: context.l10n.pluginRequired,
                            right: context.l10n.settingsUnavailable,
                            leftBackground:
                                colors.tertiary.opaque(0.2, iReallyMeanIt: true),
                            leftForeground: colors.tertiary,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildMockManagerContent(name),
            ],
          ),
        ),
      );
    }

    if (manager == null) {
      return const SizedBox.shrink();
    }

    return Obx(() {
      final repos = manager.getReposRx(_tab).value;
      return Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _buildManagerIcon(name, iconUrl),
                const SizedBox(width: 9),
                Expanded(
                  child: AnymeXText(name, size: 14, color: colors.onSurface),
                ),
                AnymeXText(
                  '${repos.length} ${repos.length == 1 ? context.l10n.settingsRepoSingular : context.l10n.settingsRepoPlural}',
                  size: 12,
                  color: context.lookMuted,
                ),
              ],
            ),
            const SizedBox(height: 9),
            _buildRealManagerContent(manager, repos),
          ],
        ),
      );
    });
  }

  Widget _buildMockManagerContent(String name) {
    final colors = context.colors;

    if (!_isPluginInstalled) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnymeXText(
            context.l10n.toUseRepositoriesAndExtensions(name),
            variant: TextVariant.regular,
            size: 12.5,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          _buildActionPillButton(
            label: context.l10n.openPluginDownloader,
            icon: Icons.download_rounded,
            background: colors.primary,
            foreground: colors.onPrimary,
            onTap: () => navigate(() => const SettingsExtensionManager()),
          ),
        ],
      );
    }

    return Obx(() {
      if (Platform.isAndroid && CrashDetector.isBridgeBlocked.value) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnymeXText(
              context.l10n.runtimeHostCrashDesc,
              variant: TextVariant.regular,
              size: 12.5,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            _buildActionPillButton(
              label: context.l10n.enableAndRetry,
              icon: Icons.refresh_rounded,
              background: colors.primary,
              foreground: colors.onPrimary,
              onTap: () => CrashDetector.restoreAndRetryRuntimeHost(),
            ),
          ],
        );
      }

      if (AnymeXRuntimeBridge.controller.error.value.isNotEmpty) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnymeXText(
              AnymeXRuntimeBridge.controller.error.value,
              variant: TextVariant.regular,
              size: 12,
              color: colors.error,
            ),
            const SizedBox(height: 12),
            _buildActionPillButton(
              label: context.l10n.actionRetry,
              icon: Icons.refresh_rounded,
              background: colors.primary,
              foreground: colors.onPrimary,
              onTap: () => AnymeXRuntimeBridge.checkAndInitialize(),
            ),
          ],
        );
      }

      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: AnymeXProgressIndicator(),
          ),
          const SizedBox(width: 10),
          AnymeXText(
            context.l10n.startingExtensionRuntime,
            variant: TextVariant.regular,
            size: 12.5,
            color: colors.onSurfaceVariant,
          ),
        ],
      );
    });
  }

  Widget _buildRealManagerContent(Extension manager, List<Repo> repos) {
    final colors = context.colors;

    return AnymeXSectionBuilder(
      margin: EdgeInsets.zero,
      children: [
        for (final repo in repos)
          AnymeXTile(
            title: _readableRepoName(repo.url),
            subtitle: repo.url,
            maxLines: 1,
            showChevron: false,
            trailing: _buildGroupedActionButtons(
              repo: repo,
              isDeleting: _deleting['${repo.url}_${_tab.name}'] == true,
            ),
            onTap: () {
              Clipboard.setData(ClipboardData(text: repo.url));
              snackBar(context.l10n.urlCopiedToClipboard);
            },
          ),
        AnymeXTile(
          icon: Icons.add_rounded,
          iconColor: colors.tertiary,
          title: context.l10n.addRepository,
          titleStyle: TextStyle(color: colors.tertiary),
          showChevron: false,
          onTap: () => _openAddDialog(manager),
        ),
      ],
    );
  }

  Widget _buildActionPillButton({
    required String label,
    required IconData icon,
    required Color background,
    required Color foreground,
    required VoidCallback onTap,
  }) {
    bool isPressed = false;
    return StatefulBuilder(
      builder: (context, setBtnState) => GestureDetector(
        onTapDown: (_) => setBtnState(() => isPressed = true),
        onTapUp: (_) => setBtnState(() => isPressed = false),
        onTapCancel: () => setBtnState(() => isPressed = false),
        onTap: onTap,
        child: AnimatedScale(
          scale: isPressed ? 0.96 : 1.0,
          duration: Duration(milliseconds: isPressed ? 90 : 340),
          curve: isPressed ? Curves.easeOutCubic : _springCurve,
          child: Container(
            width: double.infinity,
            height: 44,
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: foreground),
                const SizedBox(width: 8),
                Flexible(
                  child: AnymeXText(
                    label,
                    variant: TextVariant.bold,
                    size: 13,
                    color: foreground,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGroupedActionButtons({
    required Repo repo,
    required bool isDeleting,
  }) {
    final colors = context.colors;
    Widget button(IconData icon, String tip, VoidCallback? onTap) => Tooltip(
          message: tip,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox(
              width: 40,
              height: 44,
              child: Icon(icon, size: 19, color: colors.onSurface),
            ),
          ),
        );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(Icons.copy_rounded, context.l10n.settingsCopyUrl, () {
          Clipboard.setData(ClipboardData(text: repo.url));
          snackBar(context.l10n.urlCopiedToClipboard);
        }),
        if (isDeleting)
          const SizedBox(
            width: 40,
            height: 44,
            child: Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          )
        else
          button(Icons.delete_outline_rounded, context.l10n.remove,
              () => _confirmRemoveRepo(repo, _tab)),
      ],
    );
  }

  String _readableRepoName(String url) {
    try {
      final segments = Uri.parse(url)
          .pathSegments
          .where((s) => s.trim().isNotEmpty)
          .toList();
      if (segments.length >= 2) {
        return '${segments[0]}/${segments[1]}';
      }
      if (segments.isNotEmpty) {
        return segments.first;
      }
      return url;
    } catch (_) {
      return url;
    }
  }

  String? _host(String url) {
    try {
      final h = Uri.parse(url).host;
      return h.isEmpty ? null : h;
    } catch (_) {
      return null;
    }
  }
}

class _AddRepoDialog extends StatefulWidget {
  final ItemType type;
  final Extension manager;
  final ColorScheme colors;
  final Future<void> Function(List<String>) onAdd;

  const _AddRepoDialog({
    required this.type,
    required this.manager,
    required this.colors,
    required this.onAdd,
  });

  @override
  State<_AddRepoDialog> createState() => _AddRepoDialogState();
}

class _AddRepoDialogState extends State<_AddRepoDialog> {
  final _ctrl = TextEditingController();
  bool _loading = false;
  String? _error;

  bool get _isKotatsu => widget.manager.id.startsWith('kotatsu');

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final urls = _ctrl.text
        .trim()
        .split(RegExp(r'[\n,]'))
        .map((u) => u.trim())
        .where((u) => u.isNotEmpty)
        .toList();
    if (urls.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.onAdd(urls);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _loading = false;
        });
      }
    } finally {
      if (mounted && _error == null) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final label = widget.type.name.capitalizeFirst ?? widget.type.name;

    return AnymeXDialog(
      title: context.l10n.addRepository,
      confirmText:
          _loading ? context.l10n.addingEllipsis : context.l10n.addRepository,
      onConfirm: _loading ? () {} : _submit,
      isConfirmEnabled: !_loading,
      forceAction: _loading,
      showCancelButton: !_loading,
      autoDismiss: false,
      contentWidget: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: c.primary.opaque(0.18, iReallyMeanIt: true),
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(12),
                    right: Radius.circular(4),
                  ),
                ),
                child: AnymeXText(
                  widget.manager.name,
                  variant: TextVariant.bold,
                  size: 11.5,
                  color: c.primary,
                ),
              ),
              const SizedBox(width: 2),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: c.surfaceContainerHighest
                      .opaque(0.7, iReallyMeanIt: true),
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(4),
                    right: Radius.circular(12),
                  ),
                ),
                child: AnymeXText(
                  label,
                  variant: TextVariant.semiBold,
                  size: 11.5,
                  color: c.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AnymeXText(
            _isKotatsu
                ? 'Paste the direct link of a .jar file. A new one replaces the old one.'
                : context.l10n.enterOneOrMoreRepository,
            variant: TextVariant.regular,
            size: 12,
            color: c.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            enabled: !_loading,
            autofocus: true,
            maxLines: 3,
            minLines: 1,
            style: TextStyle(
              fontSize: 12.5,
              fontFamily: 'monospace',
              color: c.onSurface,
              height: 1.45,
            ),
            decoration: InputDecoration(
              hintText: _isKotatsu
                  ? 'https://github.com/.../kotatsu.jar'
                  : 'https://raw.githubusercontent.com/...',
              hintStyle: TextStyle(
                fontSize: 12,
                color: c.onSurfaceVariant.opaque(0.65, iReallyMeanIt: true),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              filled: true,
              fillColor:
                  c.surfaceContainerHighest.opaque(0.55, iReallyMeanIt: true),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          if (_loading) ...[
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: AnymeXProgressIndicator(),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: AnymeXText(
                    _isKotatsu
                        ? 'Getting the manga sites ready. The first time can take a few minutes, keep the app open.'
                        : context.l10n.addingRepositoryFetchingExtensions,
                    variant: TextVariant.regular,
                    size: 12,
                    color: c.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            AnymeXText(
              _error!,
              variant: TextVariant.regular,
              size: 12,
              color: c.error,
            ),
          ],
        ],
      ),
    );
  }
}
