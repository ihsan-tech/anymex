import 'package:anymex/widgets/common/app_segmented.dart';
import 'package:anymex/widgets/common/look_panel.dart';
import 'dart:io';

import 'package:anymex/database/isar_models/video.dart' as model;
import 'package:anymex/l10n/l10n_extension.dart';
import 'package:anymex/screens/anime/watch/controller/player_controller.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/episodes_pane.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/watch_settings_pane.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_tile_builder.dart';
import 'package:anymex/screens/anime/watch/player/base_player.dart';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';

enum _QualityTab { servers, sub, dub, inbuilt }

enum _ServerTestState { testing, ok, failed }

typedef _ServerTestResult = ({
  _ServerTestState state,
  int? latencyMs,
  int? statusCode,
});

class SourcePopup extends StatelessWidget {
  final PlayerController controller;

  const SourcePopup({super.key, required this.controller});

  void _closePane() {
    controller.isSourcePaneOpened.value = false;
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() => EpisodeSidePane(
          isVisible: controller.isSourcePaneOpened.value,
          onOverlayTap: _closePane,
          child: _SourcePopupContent(
            controller: controller,
            onClose: _closePane,
          ),
        ));
  }
}

class _SourcePopupContent extends StatefulWidget {
  final PlayerController controller;
  final VoidCallback onClose;

  const _SourcePopupContent({
    required this.controller,
    required this.onClose,
  });

  @override
  State<_SourcePopupContent> createState() => _SourcePopupContentState();
}

class _SourcePopupContentState extends State<_SourcePopupContent> {
  _QualityTab _currentTab = _QualityTab.servers;
  final RxMap<int, _ServerTestResult> _testResults =
      <int, _ServerTestResult>{}.obs;
  final RxBool _isTestingAll = false.obs;

  Future<void> _testAllServers(List<model.Video> servers) async {
    if (_isTestingAll.value || servers.isEmpty) return;

    _isTestingAll.value = true;
    final initial = <int, _ServerTestResult>{};
    for (var i = 0; i < servers.length; i++) {
      initial[i] = (
        state: _ServerTestState.testing,
        latencyMs: null,
        statusCode: null,
      );
    }
    _testResults.assignAll(initial);

    await Future.wait([
      for (var i = 0; i < servers.length; i++) _testSingleServer(i, servers[i]),
    ]);

    if (mounted) {
      _isTestingAll.value = false;
    }
  }

  Future<void> _testSingleServer(int index, model.Video server) async {
    final result = await _probeServer(server);
    if (!mounted) return;
    _testResults[index] = result;
  }

  Future<_ServerTestResult> _probeServer(model.Video server) async {
    final rawUrl = server.url?.trim() ?? '';
    if (rawUrl.isEmpty) {
      return (state: _ServerTestState.failed, latencyMs: null, statusCode: null);
    }

    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (!uri.hasScheme)) {
      final exists = File(rawUrl).existsSync();
      return (
        state: exists ? _ServerTestState.ok : _ServerTestState.failed,
        latencyMs: exists ? 0 : null,
        statusCode: null,
      );
    }
    if (uri.scheme == 'file') {
      final exists = File(uri.toFilePath()).existsSync();
      return (
        state: exists ? _ServerTestState.ok : _ServerTestState.failed,
        latencyMs: exists ? 0 : null,
        statusCode: null,
      );
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      return (state: _ServerTestState.failed, latencyMs: null, statusCode: null);
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 6)
      ..badCertificateCallback = (_, __, ___) => true;

    final headers = server.headers ?? const <String, String>{};
    final stopwatch = Stopwatch()..start();

    try {
      Future<int> sendProbe(String method, {bool withRange = false}) async {
        final request = await client
            .openUrl(method, uri)
            .timeout(const Duration(seconds: 6));
        request.followRedirects = true;
        headers.forEach((k, v) {
          if (k.toLowerCase() != 'host') {
            request.headers.set(k, v);
          }
        });
        if (withRange) {
          request.headers.set(HttpHeaders.rangeHeader, 'bytes=0-0');
        }
        final response =
            await request.close().timeout(const Duration(seconds: 6));
        final code = response.statusCode;
        await response.drain<void>().catchError((_) {});
        return code;
      }

      var statusCode = await sendProbe('HEAD');
      if (statusCode == 405 || statusCode == 403 || statusCode == 400) {
        statusCode = await sendProbe('GET', withRange: true);
      }

      stopwatch.stop();
      final isOk = statusCode >= 200 && statusCode < 400;
      return (
        state: isOk ? _ServerTestState.ok : _ServerTestState.failed,
        latencyMs: stopwatch.elapsedMilliseconds,
        statusCode: statusCode,
      );
    } catch (_) {
      stopwatch.stop();
      return (
        state: _ServerTestState.failed,
        latencyMs: null,
        statusCode: null,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Extensions name their servers freely. When some say dub and others
  /// don't, both kinds get a tab.
  static bool _isDub(model.Video server) => RegExp(r'\bdub', caseSensitive: false)
      .hasMatch(server.quality ?? '');

  bool _hasBothKinds(List<model.Video> servers) =>
      servers.any(_isDub) && servers.any((s) => !_isDub(s));

  Widget _buildStatusBadge(
    ColorScheme cs,
    ThemeData theme,
    _ServerTestResult? result,
  ) {
    if (result == null) return const SizedBox.shrink();

    if (result.state == _ServerTestState.testing) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 11,
              height: 11,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: cs.primary,
              ),
            ),
            const SizedBox(width: 5),
            AnymeXText(
              'Testing',
              style: theme.textTheme.labelSmall?.copyWith(
                color: cs.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    if (result.state == _ServerTestState.ok) {
      final ms = result.latencyMs ?? 0;
      final badgeColor = ms < 500
          ? Colors.green
          : ms < 1500
              ? Colors.orange
              : Colors.deepOrange;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: badgeColor.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(10),
        ),
        child: AnymeXText(
          '${ms}ms',
          style: theme.textTheme.labelSmall?.copyWith(
            color: badgeColor,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      );
    }

    final errorLabel =
        result.statusCode != null ? 'Err ${result.statusCode}' : 'Failed';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: cs.error.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
      ),
      child: AnymeXText(
        errorLabel,
        style: theme.textTheme.labelSmall?.copyWith(
          color: cs.error,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final cs = theme.colorScheme;

    return Obx(() {
      final qualities = widget.controller.embeddedQuality.value
          .where((e) => e.height != null && e.width != null)
          .toList();
      final servers = widget.controller.episodeTracks.toList();
      final hasInbuilt = qualities.isNotEmpty;

      final tabs = [
        if (_hasBothKinds(servers)) ...[_QualityTab.sub, _QualityTab.dub]
        else _QualityTab.servers,
        if (hasInbuilt) _QualityTab.inbuilt,
      ];
      if (!tabs.contains(_currentTab)) {
        final playing = widget.controller.selectedVideo.value;
        _currentTab = tabs.contains(_QualityTab.dub) &&
                playing != null &&
                _isDub(playing)
            ? _QualityTab.dub
            : tabs.first;
      }
      final onServers = _currentTab != _QualityTab.inbuilt;

      return WatchSettingsPane(
        title: 'Quality',
        onClose: widget.onClose,
        actions: [
          if (onServers &&
              (widget.controller.isServerStreamLoading.value ||
                  _isTestingAll.value))
            const Padding(
              padding: EdgeInsets.all(13),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          if (onServers && servers.isNotEmpty && !_isTestingAll.value)
            LookTextAction(
              icon: Icons.speed_rounded,
              label: 'Test',
              onTap: () => _testAllServers(servers),
            ),
        ],
        tabBar: tabs.length < 2
            ? null
            : Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: AppSegmented(
                  labels: [
                    for (final tab in tabs)
                      switch (tab) {
                        _QualityTab.servers => context.l10n.servers,
                        _QualityTab.sub => 'Sub',
                        _QualityTab.dub => 'Dub',
                        _QualityTab.inbuilt => context.l10n.tabInbuilt,
                      },
                  ],
                  selectedIndex: tabs.indexOf(_currentTab),
                  onChanged: (i) => setState(() => _currentTab = tabs[i]),
                ),
              ),
        child: onServers
            ? _buildServersList(cs, theme)
            : _buildInbuiltList(cs, theme),
      );
    });
  }

  Widget _buildServersList(ColorScheme cs, ThemeData theme) {
    return Obx(() {
      final all = widget.controller.episodeTracks.toList();
      final servers = switch (_currentTab) {
        _QualityTab.sub => all.where((s) => !_isDub(s)).toList(),
        _QualityTab.dub => all.where(_isDub).toList(),
        _ => all,
      };
      final selectedServer = widget.controller.selectedVideo.value;
      final resultsSnapshot = Map<int, _ServerTestResult>.from(_testResults);

      if (servers.isEmpty) {
        return _buildEmpty(
            cs, theme, Icons.dns_rounded, 'No servers available');
      }

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: AnymeXTileBuilder<model.Video>(
          items: servers,
          selectedItem: selectedServer,
          getTitle: (server) => server.quality ?? 'Auto',
          getSubtitleWidget: (server) {
            final idx = all.indexOf(server);
            return _buildStatusBadge(
                cs, theme, idx >= 0 ? resultsSnapshot[idx] : null);
          },
          getIcon: (server) => Icons.dns_rounded,
          onItemPressed: (server) {
            widget.controller.setServerTrack(server);
          },
          lazy: true,
        ),
      );
    });
  }

  Widget _buildInbuiltList(ColorScheme cs, ThemeData theme) {
    return Obx(() {
      final qualities = widget.controller.embeddedQuality.value
          .where((e) => e.height != null && e.width != null)
          .toList();
      final selected = widget.controller.selectedQualityTrack.value;

      if (qualities.isEmpty) {
        return _buildEmpty(
            cs, theme, Icons.high_quality_rounded, context.l10n.noQualityTracks);
      }

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: AnymeXTileBuilder<VideoTrack>(
          items: qualities,
          selectedItem: selected,
          getTitle: (track) => '${track.height}p',
          getIcon: (track) => Icons.high_quality_rounded,
          onItemPressed: (track) {
            widget.controller.setVideoTrack(track);
            widget.controller.selectedQualityTrack.value = track;
          },
          lazy: true,
        ),
      );
    });
  }

  Widget _buildEmpty(
      ColorScheme cs, ThemeData theme, IconData icon, String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 48, color: cs.onSurface.withOpacity(0.3)),
          const SizedBox(height: 16),
          AnymeXText(
            message,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: cs.onSurface.withOpacity(0.5),
            ),
          ),
        ],
      ),
    );
  }
}
