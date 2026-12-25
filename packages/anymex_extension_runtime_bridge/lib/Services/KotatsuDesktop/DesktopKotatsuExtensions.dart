import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import '../../Logger.dart';
import '../../anymex_extension_runtime_bridge.dart';
import '../../Settings/KvStore.dart';
import '../Mangayomi/http/m_client.dart';
import 'KotatsuPlugin.dart';

class DesktopKotatsuExtensions extends DesktopExtensionBase {
  @override
  String get id => 'kotatsu-desktop';

  @override
  String get name => 'Kotatsu';

  @override
  String get icon =>
      'https://raw.githubusercontent.com/KotatsuApp/Kotatsu/devel/metadata/en-US/icon.png';

  @override
  bool get supportsAnime => false;

  @override
  bool get supportsNovel => false;

  @override
  bool get requiresPlugin => true;

  @override
  Source parseSourceJson(Map<String, dynamic> json) =>
      KotatsuSource.fromJson(json);

  @override
  SourceMethods createSourceMethods(Source source) =>
      DesktopKotatsuSourceMethods(source);

  Future<String> _getExtensionsPath() async {
    return getExtensionsPath('Kotatsu');
  }

  List<Repo> _loadRepos(ItemType type) {
    final key = '$id${type.name}Repos';
    final encoded = getVal<List<String>>(key);
    if (encoded == null || encoded.isEmpty) return const [];
    return encoded
        .map((e) => Repo.fromJson(jsonDecode(e)))
        .toSet()
        .toList(growable: false);
  }

  void _saveRepos(List<Repo> repos, ItemType type) {
    final key = '$id${type.name}Repos';
    setVal(
      key,
      repos.toSet().map((e) => jsonEncode(e.toJson())).toList(growable: false),
    );
  }

  static const _loadTime = Duration(minutes: 10);

  /// Only one file fits, so links are handled one after the other.
  static Future<void> _adding = Future.value();

  @override
  Future<void> addRepo(String repoUrl, ItemType type) {
    final done = _adding.then((_) => _addRepo(repoUrl, type));
    _adding = done.catchError((_) {});
    return done;
  }

  Future<void> _addRepo(String repoUrl, ItemType type) async {
    File? download;
    File? converted;
    try {
      final uri = Uri.tryParse(repoUrl);
      if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
        throw Exception('This is not a valid link.');
      }

      final repos = _loadRepos(type);
      if (repos.any((r) => r.url == repoUrl)) return;

      await ensureRuntimeStarted();

      final client = MClient.init();
      final link = await resolveKotatsuLink(repoUrl, (url) async {
        final page = await client.get(url);
        return page.statusCode == 200 ? page.body : null;
      });
      final res = await client.get(Uri.parse(link));
      if (res.statusCode != 200) {
        throw Exception(
            'The file could not be downloaded (error ${res.statusCode}).');
      }

      final info = await compute(inspectKotatsuPlugin, res.bodyBytes);
      if (info.problem != null) throw Exception(info.problem);
      if (info.needsConverting &&
          Platform.isIOS &&
          info.codeSize > maxCodeSizeOnPhone) {
        throw Exception(
            'This file is made for Android and too big to convert on a phone. '
            'Use one that is already converted.');
      }

      final extPath = await _getExtensionsPath();
      final stamp = DateTime.now().millisecondsSinceEpoch;
      download =
          File(p.join(Directory.systemTemp.path, 'plugin_$stamp.jar'));
      await download.writeAsBytes(res.bodyBytes, flush: true);

      var ready = download;
      if (info.needsConverting) {
        converted =
            File(p.join(Directory.systemTemp.path, 'plugin_ready_$stamp.jar'));
        await BridgeDispatcher().invokeMethod(
          'dex2jar',
          {'dexPath': download.path, 'outJarPath': converted.path},
          timeout: _loadTime,
        );
        if (!await converted.exists() || await converted.length() == 0) {
          throw Exception('The file could not be converted.');
        }
        ready = converted;
      }

      // The old file is replaced only now, so a bad link leaves it working.
      await _clearLoaded(extPath);
      await ready.copy(p.join(extPath, 'plugin.jar'));

      final sites = await _loadSites(extPath, timeout: _loadTime);
      if (sites.isEmpty) {
        await _clearLoaded(extPath);
        _saveRepos(const [], type);
        getReposRx(type).value = const [];
        await setInstalled(ItemType.manga, const []);
        getAvailableRx(ItemType.manga).value = const [];
        throw Exception('No manga site in this file works with the app.');
      }

      _saveRepos([Repo(url: repoUrl, managerId: id)], type);
      await fetchInstalledMangaExtensions();
      await fetchMangaExtensions();
    } catch (e) {
      Logger.log("Failed to add Desktop Kotatsu repo $repoUrl: $e");
      rethrow;
    } finally {
      for (final file in [download, converted]) {
        try {
          if (file != null && await file.exists()) await file.delete();
        } catch (_) {}
      }
    }
  }

  Future<void> _clearLoaded(String extPath) async {
    for (final name in const [
      'plugin.jar',
      '.plugin_jar_converted',
      'kotatsu_extensions_cache.json',
    ]) {
      final file = File(p.join(extPath, name));
      if (await file.exists()) await file.delete();
    }
  }

  /// Every manga site in the file. The Java part keeps a list of them, so only
  /// the first call for a file is slow.
  Future<List<KotatsuSource>> _loadSites(String extPath,
      {Duration timeout = const Duration(minutes: 5)}) async {
    var data = await BridgeDispatcher().invokeMethod(
      'kotatsuLoadExtensions',
      {'folderPath': extPath},
      timeout: timeout,
    );
    if (data is String) data = jsonDecode(data);
    if (data is! List) return const [];
    return data.map((e) {
      final src = KotatsuSource.fromJson(Map<String, dynamic>.from(e));
      src.managerId = id;
      return src;
    }).toList();
  }

  @override
  Future<void> removeRepo(String repoUrl, ItemType type) async {
    try {
      final repos = _loadRepos(type)
          .where((r) => !Extension.isMatchingRepoUrl(r.url, repoUrl))
          .toList(growable: false);
      _saveRepos(repos, type);

      final extPath = await _getExtensionsPath();
      final jarFile = File(p.join(extPath, 'plugin.jar'));
      if (await jarFile.exists()) {
        await jarFile.delete();
      }

      final markerFile = File(p.join(extPath, '.plugin_jar_converted'));
      if (await markerFile.exists()) {
        await markerFile.delete();
      }
      final cacheFile = File(p.join(extPath, 'kotatsu_extensions_cache.json'));
      if (await cacheFile.exists()) {
        await cacheFile.delete();
      }

      setVal('kotatsu_active_sources', <String>[]);

      await setInstalled(ItemType.manga, const []);
      purgeRepoFromAvailable(repoUrl, type);
      getReposRx(type).value = repos;
    } catch (e) {
      Logger.log("Failed to remove Desktop Kotatsu repo $repoUrl: $e");
    }
  }

  @override
  Future<void> fetchAnimeExtensions() async {}

  @override
  Future<void> fetchNovelExtensions() async {}

  @override
  Future<void> fetchInstalledAnimeExtensions() async {}

  @override
  Future<void> fetchInstalledNovelExtensions() async {}

  @override
  Future<void> fetchInstalledMangaExtensions() async {
    try {
      final repos = _loadRepos(ItemType.manga);
      getReposRx(ItemType.manga).value = repos;

      if (repos.isEmpty) {
        await setInstalled(ItemType.manga, const []);
        return;
      }

      final extPath = await _getExtensionsPath();
      final jarFile = File(p.join(extPath, 'plugin.jar'));
      if (!await jarFile.exists()) {
        // Get it again in the background, for example after a restored backup.
        Logger.log('Kotatsu file is missing. Downloading it again...');
        _saveRepos(const [], ItemType.manga);
        unawaited(addRepo(repos.first.url, ItemType.manga).catchError((_) {
          _saveRepos(repos, ItemType.manga);
          getReposRx(ItemType.manga).value = repos;
        }));
        await setInstalled(ItemType.manga, const []);
        return;
      }

      await ensureRuntimeStarted();
      final allSources = await _loadSites(extPath);

      final activeIds = getVal<List<String>>('kotatsu_active_sources') ?? [];
      final activeSet = activeIds.toSet();

      final installedSources =
          allSources.where((s) => activeSet.contains(s.id)).toList();
      await setInstalled(ItemType.manga, installedSources);
    } catch (e) {
      Logger.log('Failed to fetch installed Desktop Kotatsu extensions: $e');
      await setInstalled(ItemType.manga, const []);
    }
  }

  @override
  Future<void> fetchMangaExtensions() async {
    try {
      final repos = _loadRepos(ItemType.manga);
      getReposRx(ItemType.manga).value = repos;

      if (repos.isEmpty) {
        getAvailableRx(ItemType.manga).value = const [];
        return;
      }

      final extPath = await _getExtensionsPath();
      final jarFile = File(p.join(extPath, 'plugin.jar'));
      if (!await jarFile.exists()) {
        getAvailableRx(ItemType.manga).value = const [];
        return;
      }

      await ensureRuntimeStarted();
      final allSources = await _loadSites(extPath);

      final activeIds = getVal<List<String>>('kotatsu_active_sources') ?? [];
      final activeSet = activeIds.toSet();

      final availableSources =
          allSources.where((s) => !activeSet.contains(s.id)).toList();
      getAvailableRx(ItemType.manga).value = availableSources;
      getRawAvailableRx(ItemType.manga).value = allSources;
      saveCachedSources(ItemType.manga, allSources, raw: true);
      saveCachedSources(ItemType.manga, availableSources);
    } catch (e) {
      Logger.log('Failed to fetch available Desktop Kotatsu extensions: $e');
      if (getAvailableRx(ItemType.manga).value.isEmpty) {
        getAvailableRx(ItemType.manga).value = const [];
      }
    }
  }

  @override
  Future<void> installSource(Source source) async {
    await ensureRuntimeStarted();
    final activeIds = getVal<List<String>>('kotatsu_active_sources') ?? [];
    if (!activeIds.contains(source.id)) {
      final updated = List<String>.from(activeIds)..add(source.id!);
      setVal('kotatsu_active_sources', updated);
    }
    await fetchInstalledMangaExtensions();
    await fetchMangaExtensions();
  }

  @override
  Future<void> uninstallSource(Source source) async {
    final activeIds = getVal<List<String>>('kotatsu_active_sources') ?? [];
    if (activeIds.contains(source.id)) {
      final updated = List<String>.from(activeIds)..remove(source.id);
      setVal('kotatsu_active_sources', updated);
    }
    await fetchInstalledMangaExtensions();
    await fetchMangaExtensions();
  }

  @override
  Future<void> updateSource(Source source) async {
    await fetchInstalledMangaExtensions();
    await fetchMangaExtensions();
  }
}
