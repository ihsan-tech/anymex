// ignore_for_file: invalid_use_of_protected_member

import 'package:anymex/utils/plain_error.dart';
import 'package:anymex/widgets/common/source_selector.dart';
import 'package:anymex/constants/app_look.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'dart:io';

import 'package:anymex/controllers/settings/settings.dart';
import 'package:anymex/controllers/source/source_controller.dart';
import 'package:anymex/screens/extensions/ExtensionList.dart';
import 'package:anymex/screens/extensions/ExtensionSettings/ExtensionSettings.dart';
import 'package:anymex/screens/extensions/widgets/plugin_manager.dart';
import 'package:anymex/utils/function.dart';
import 'package:anymex/utils/language.dart';
import 'package:anymex/utils/logger.dart';
import 'package:anymex/utils/theme_extensions.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_dialog.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_image.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_progress.dart';
import 'package:anymex/widgets/non_widgets/snackbar.dart';
import 'package:anymex_extension_runtime_bridge/Services/CloudStream/CloudStreamSourceMethods.dart';
import 'package:anymex_extension_runtime_bridge/anymex_extension_runtime_bridge.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:iconsax/iconsax.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';

class ExtensionListTileWidget extends StatefulWidget {
  final Source source;
  final ItemType mediaType;
  final VoidCallback? onUpdate;
  final String? resolvedRepoUrl;
  final bool isFirst;
  final bool isLast;
  final BorderRadius? borderRadius;

  const ExtensionListTileWidget({
    super.key,
    required this.source,
    required this.mediaType,
    this.onUpdate,
    this.resolvedRepoUrl,
    this.isFirst = true,
    this.isLast = true,
    this.borderRadius,
  });

  @override
  State<ExtensionListTileWidget> createState() =>
      _ExtensionListTileWidgetState();
}

class _ExtensionListTileWidgetState extends State<ExtensionListTileWidget> {
  bool _isLoading = false;

  String get _sourceName => widget.source.name?.trim().isNotEmpty == true
      ? widget.source.name!.trim()
      : (widget.source.id ?? 'extension');

  /// Resolves the manager that owns this extension. The manager only exists
  /// once its runtime is available (e.g. Aniyomi/CloudStream need the runtime
  /// host APK), so a missing manager used to make installs fail silently.
  Future<bool> _ensureManagerAvailable() async {
    try {
      getSourceManager(widget.source);
      return true;
    } catch (e, stackTrace) {
      Logger.e(
        'No extension manager available for $_sourceName',
        error: e,
        stackTrace: stackTrace,
      );
      if (!mounted) return false;

      final l10n = context.l10n;
      final runtimeLoaded = await AnymeXRuntimeBridge.isLoaded();
      if (!mounted) return false;

      if (runtimeLoaded) {
        errorSnackBar(l10n.failedToInstall(_sourceName, plainError(e)));
        return false;
      }

      final managerName = widget.source.managerId?.trim().isNotEmpty == true
          ? widget.source.managerId!.trim()
          : _sourceName;
      errorSnackBar(l10n.toUseRepositoriesAndExtensions(managerName));
      await PluginManager().ensurePluginLoaded(context);
      return false;
    }
  }

  Future<void> _handleInstall() async {
    if (_isLoading) return;
    if (!await _ensureManagerAvailable()) return;
    _setLoading(true);
    var installed = false;
    try {
      await widget.source.install();
      installed = true;
    } catch (e, stackTrace) {
      Logger.e(
        'Failed to install $_sourceName',
        error: e,
        stackTrace: stackTrace,
      );
      if (mounted) {
        errorSnackBar(context.l10n.failedToInstall(_sourceName, plainError(e)));
      }
    } finally {
      _setLoading(false);
    }

    if (!installed) return;
    await _refreshAfterChange();
  }

  Future<void> _handleUpdate() async {
    if (_isLoading) return;
    if (!await _ensureManagerAvailable()) return;
    _setLoading(true);
    var updated = false;
    try {
      final manager = getSourceManager(widget.source);
      await manager.updateSource(widget.source);
      updated = true;
    } catch (e, stackTrace) {
      Logger.e(
        'Failed to update $_sourceName',
        error: e,
        stackTrace: stackTrace,
      );
      if (mounted) {
        errorSnackBar(context.l10n.failedToInstall(_sourceName, plainError(e)));
      }
    } finally {
      _setLoading(false);
    }

    if (!updated) return;
    await _refreshAfterChange();
  }

  Future<void> _handleUninstall() async {
    if (!await _ensureManagerAvailable()) return;
    _setLoading(true);
    var uninstalled = false;
    try {
      Logger.i("Uninstalling => ${widget.source.id}");
      await widget.source.uninstall();
      uninstalled = true;
    } catch (e, stackTrace) {
      Logger.e(
        'Failed to uninstall $_sourceName',
        error: e,
        stackTrace: stackTrace,
      );
      if (mounted) {
        errorSnackBar(
            context.l10n.failedToUninstall(_sourceName, e.toString()));
      }
    } finally {
      _setLoading(false);
    }

    if (!uninstalled) return;
    await _refreshAfterChange();
  }

  /// A refresh failure must not be reported as a failed install/uninstall:
  /// the extension change already succeeded, and the list can be refreshed
  /// later without asking the user to install again.
  Future<void> _refreshAfterChange() async {
    try {
      await sourceController.refreshSourceState(widget.source);
      widget.onUpdate?.call();
      if (mounted) {
        successSnackBar(context.l10n.installedSuccessfully(_sourceName));
      }
    } catch (e, stackTrace) {
      Logger.e(
        'Extension changed but refreshing $_sourceName failed',
        error: e,
        stackTrace: stackTrace,
      );
      widget.onUpdate?.call();
    }
  }

  void _setLoading(bool value) {
    if (mounted) setState(() => _isLoading = value);
  }

  Future<void> _handleOpenSettings() async {
    final source = widget.source;
    if (source is CloudStreamSource && source.hasSettings) {
      await CloudStreamSourceMethods(source).openNativeSettings();
    } else {
      navigate(() => SourcePreferenceScreen(source: source));
    }
  }

  bool get _isInstalled {
    final list = switch (widget.mediaType) {
      ItemType.manga => sourceController.installedMangaExtensions,
      ItemType.anime => sourceController.installedExtensions,
      ItemType.novel => sourceController.installedNovelExtensions,
    };
    return list.any((e) => e.id == widget.source.id);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.colors;
    final updateAvailable = sourceController.extensionHasUpdate(widget.source);

    Widget buildMainIcon() {
      final iconUrl = widget.source.iconUrl ?? '';
      if (iconUrl.isEmpty) {
        return Container(
          height: 40,
          width: 40,
          alignment: Alignment.center,
          child: Icon(Icons.extension_rounded, color: theme.onSurface, size: 20),
        );
      }

      return AnymeXImage(
        imageUrl: iconUrl,
        fit: BoxFit.cover,
        width: 40,
        height: 40,
        radius: 0,
      );
    }

    Widget buildManagerBadge() {
      final badgeUrl = widget.source.managerIcon;

      return Container(
        height: 19,
        width: 19,
        decoration: BoxDecoration(
          color: theme.surface,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.12),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        padding: const EdgeInsets.all(3),
        child: ClipOval(
          child: AnymeXImage(
            imageUrl: badgeUrl,
            height: 13,
            width: 13,
            radius: 0,
          ),
        ),
      );
    }

    final version =
        (widget.source.version ?? 'Unknown').toLowerCase().startsWith('v')
            ? (widget.source.version ?? 'Unknown')
            : 'v${widget.source.version ?? 'Unknown'}';

    return Obx(() {
      final isInstalled = _isInstalled;
      final showRepoBadge = Get.isRegistered<Settings>() &&
          Get.find<Settings>().showExtensionRepoBadge.value;
      final repoUrl = (widget.source.repo?.trim().isNotEmpty ?? false)
          ? widget.source.repo!.trim()
          : (widget.resolvedRepoUrl ?? '');
      final repoCreator = (showRepoBadge && repoUrl.isNotEmpty)
          ? formatExtensionRepoCreator(repoUrl)
          : '';

      final tileRadius = widget.borderRadius ??
          BorderRadius.vertical(
            top: Radius.circular(widget.isFirst ? 10 : 0),
            bottom: Radius.circular(widget.isLast ? 10 : 0),
          );
      final language =
          completeLanguageName(widget.source.lang?.toLowerCase() ?? '');
      final caption = [
        sourceTypeName(widget.source),
        if (language.isNotEmpty) language,
        version,
        if (repoCreator.isNotEmpty) 'by $repoCreator',
      ].join(' • ');

      return Container(
        margin: EdgeInsets.fromLTRB(16, 0, 16, widget.isLast ? 14 : 0),
        decoration: BoxDecoration(
          color: context.lookCard,
          borderRadius: tileRadius,
          border: widget.isLast
              ? null
              : Border(bottom: BorderSide(color: context.lookLine)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              height: 40,
              width: 40,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: ColoredBox(
                      color: context.lookRaised,
                      child: buildMainIcon(),
                    ),
                  ),
                  Positioned(
                    bottom: -5,
                    right: -6,
                    child: buildManagerBadge(),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: AnymeXText(
                          widget.source.name ?? '',
                          size: 14,
                          maxLines: 1,
                        ),
                      ),
                      if (widget.source.isNsfw == true) ...[
                        const SizedBox(width: 7),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: theme.errorContainer,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: AnymeXText('18+',
                              size: 10, color: theme.onErrorContainer),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  GestureDetector(
                    onTap: repoCreator.isEmpty
                        ? null
                        : () {
                            Clipboard.setData(ClipboardData(text: repoUrl));
                            snackBar(context.l10n.copiedRepoUrl(repoCreator));
                          },
                    child: AnymeXText(
                      caption,
                      size: 11.5,
                      maxLines: 1,
                      color: context.lookMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            (_isLoading ||
                    sourceController.updatingSourceIds
                        .contains(widget.source.id?.toString()))
                ? const SizedBox(
                    height: 40,
                    width: 40,
                    child: Center(
                      child: AnymeXProgressIndicator(strokeWidth: 2.0),
                    ),
                  )
                : _buildTrailing(isInstalled, updateAvailable, theme),
          ],
        ),
      );
    });
  }

  Widget _buildTrailing(
      bool isInstalled, bool updateAvailable, ColorScheme theme) {
    if (!isInstalled) {
      return _actionButton(
        icon: Icons.file_download_outlined,
        color: theme.onSurface,
        tooltip: context.l10n.download,
        onTap: _handleInstall,
      );
    }

    final hasSettings =
        (widget.source is CloudStreamSource && Platform.isAndroid) ||
            widget.source is! CloudStreamSource;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (updateAvailable) ...[
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _handleUpdate,
            child: Container(
              height: 36,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: theme.primary,
                borderRadius: BorderRadius.circular(18),
              ),
              child: AnymeXText.semiBold(
                context.l10n.update,
                size: 13,
                maxLines: 1,
                color: theme.onPrimary,
              ),
            ),
          ),
        ],
        if (hasSettings)
          _actionButton(
            icon: Iconsax.setting,
            color: theme.onSurface,
            tooltip: context.l10n.settings,
            onTap: _handleOpenSettings,
          ),
        _actionButton(
          icon: Iconsax.trash,
          color: theme.onSurface,
          tooltip: context.l10n.delete,
          onTap: () => _onActionTap(false),
        ),
      ],
    );
  }

  void _onActionTap(bool updateAvailable) {
    if (_isLoading) return;

    if (updateAvailable) {
      _handleUpdate();
    } else {
      AnymeXDialog(
        title: context.l10n.deleteExtension,
        message: context.l10n.areYouSureYouWantToDeleteThis,
        onConfirm: _handleUninstall,
        confirmText: context.l10n.delete,
        cancelText: context.l10n.cancel,
      ).show(context);
    }
  }
}

Widget _actionButton({
  required IconData icon,
  required Color color,
  required String tooltip,
  required VoidCallback onTap,
}) {
  return Tooltip(
    message: tooltip,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: 44,
        width: 40,
        child: Icon(icon, size: 20, color: color.withValues(alpha: 0.85)),
      ),
    ),
  );
}
