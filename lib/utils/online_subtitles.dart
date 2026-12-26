import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:anymex/controllers/network/network_manager.dart';

const _openSubtitlesBase = 'https://rest.opensubtitles.org/search';
const _openSubtitlesUa = 'TemporaryUserAgent';

class SubtitleLanguage {
  final String code;
  final String name;

  const SubtitleLanguage(this.code, this.name);
}

const subtitleLanguages = [
  SubtitleLanguage('eng', 'English'),
  SubtitleLanguage('spa', 'Spanish'),
  SubtitleLanguage('por', 'Portuguese'),
  SubtitleLanguage('pob', 'Portuguese (BR)'),
  SubtitleLanguage('fre', 'French'),
  SubtitleLanguage('ger', 'German'),
  SubtitleLanguage('ita', 'Italian'),
  SubtitleLanguage('rus', 'Russian'),
  SubtitleLanguage('ara', 'Arabic'),
  SubtitleLanguage('ind', 'Indonesian'),
  SubtitleLanguage('jpn', 'Japanese'),
  SubtitleLanguage('kor', 'Korean'),
  SubtitleLanguage('chi', 'Chinese'),
  SubtitleLanguage('tur', 'Turkish'),
  SubtitleLanguage('vie', 'Vietnamese'),
  SubtitleLanguage('tha', 'Thai'),
  SubtitleLanguage('pol', 'Polish'),
  SubtitleLanguage('dut', 'Dutch'),
  SubtitleLanguage('hin', 'Hindi'),
];

String subtitleLanguageCode(String name) {
  final wanted = name.trim().toLowerCase();
  for (final l in subtitleLanguages) {
    if (l.name.toLowerCase() == wanted || l.code == wanted) return l.code;
  }
  for (final l in subtitleLanguages) {
    if (wanted.isNotEmpty && l.name.toLowerCase().startsWith(wanted)) {
      return l.code;
    }
  }
  return 'eng';
}

class OnlineSubtitle {
  final String id;
  final String name;
  final String language;
  final String format;
  final String link;
  final int downloads;
  final bool hearingImpaired;
  final bool hashMatch;
  final bool episodeMatch;
  final bool packed;
  final String provider;

  /// Every name the file goes by, to tell halves of a film apart.
  final String release;

  /// Made for a video running at another speed, so it drifts away.
  final bool otherSpeed;

  const OnlineSubtitle({
    required this.id,
    required this.name,
    required this.language,
    required this.format,
    required this.link,
    required this.downloads,
    required this.hearingImpaired,
    required this.hashMatch,
    required this.episodeMatch,
    this.packed = true,
    this.provider = 'OpenSubtitles',
    this.release = '',
    this.otherSpeed = false,
  });
}

final _imdbCache = <String, String?>{};

int? seasonGuess(String title) {
  final m = RegExp(r'(?:season|\bs)\s*(\d+)', caseSensitive: false)
          .firstMatch(title) ??
      RegExp(r'(\d+)(?:st|nd|rd|th)\s+season', caseSensitive: false)
          .firstMatch(title);
  final value = m == null ? null : int.tryParse(m.group(1)!);
  return value != null && value > 1 && value < 40 ? value : null;
}

String _norm(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

Future<String?> imdbIdFor(String title,
    {int? year, bool movie = false, SubtitleSites? sites}) async {
  final key = '${movie ? 'm' : 's'}:${_norm(title)}:${year ?? ''}';
  if (_imdbCache.containsKey(key)) return _imdbCache[key];
  String? found;
  try {
    final kind = movie ? 'movie' : 'series';
    final response = await NetworkManager.instance.compatibleClient.get(
      Uri.parse(
        'https://v3-cinemeta.strem.io/catalog/$kind/top/search=${Uri.encodeComponent(title)}.json',
      ),
    ).timeout(_siteLimit);
    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      final metas = json is Map ? json['metas'] : null;
      if (metas is List) {
        final wanted = _norm(title);
        Map? best;
        var bestScore = -1;
        for (final m in metas) {
          if (m is! Map || m['imdb_id'] == null) continue;
          final name = _norm('${m['name']}');
          var score = name == wanted ? 100 : (name.startsWith(wanted) ? 60 : 0);
          final info = '${m['releaseInfo'] ?? ''}';
          if (year != null && info.startsWith('$year')) score += 30;
          if (score > bestScore) {
            best = m;
            bestScore = score;
          }
        }
        if (best != null && bestScore >= 60) found = '${best['imdb_id']}';
      }
    }
  } catch (e) {
    debugPrint('IMDb lookup failed for $title: $e');
    sites?.silent++;
    return null;
  }
  _imdbCache[key] = found;
  return found;
}

Future<String?> openSubtitlesHash(String path) async {
  try {
    final file = File(path);
    final size = await file.length();
    if (size < 131072) return null;
    final raf = await file.open();
    try {
      var hash = size;
      Future<void> chunk(int at) async {
        await raf.setPosition(at);
        final bytes = await raf.read(65536);
        final view = ByteData.sublistView(bytes);
        for (var i = 0; i + 8 <= bytes.length; i += 8) {
          hash += view.getUint64(i, Endian.little);
        }
      }

      await chunk(0);
      await chunk(size - 65536);
      return BigInt.from(hash)
          .toUnsigned(64)
          .toRadixString(16)
          .padLeft(16, '0');
    } finally {
      await raf.close();
    }
  } catch (e) {
    debugPrint('Subtitle hash calculation failed: $e');
    return null;
  }
}

bool _mentionsEpisode(String name, int episode) =>
    RegExp('(?<![0-9])0*$episode(?![0-9])').hasMatch(name);

const _siteLimit = Duration(seconds: 10);
const _downloadLimit = Duration(seconds: 15);

/// Which sites could not be reached during a search.
class SubtitleSites {
  int answered = 0;
  int silent = 0;

  bool get allSilent => answered == 0 && silent > 0;
}

Future<List<dynamic>> _fetchOpenSubtitles(String path) async {
  final response = await NetworkManager.instance.compatibleClient.get(
    Uri.parse('$_openSubtitlesBase/$path'),
    headers: {'User-Agent': _openSubtitlesUa},
  ).timeout(_siteLimit);
  if (response.statusCode == 200) {
    final decoded = jsonDecode(response.body);
    if (decoded is List) return decoded;
  }
  throw HttpException('HTTP ${response.statusCode}');
}

/// The quick list. Knows films and episodes by their IMDb number.
Future<List<OnlineSubtitle>> searchStremio({
  required String title,
  required String language,
  int? episode,
  int? year,
  int? season,
  bool movie = false,
  bool onlyThisSeason = false,
  String? imdb,
  SubtitleSites? sites,
}) async {
  final id = imdb ??
      await imdbIdFor(title, year: year, movie: movie, sites: sites);
  if (id == null) return const [];
  final seasons = movie
      ? const <int>[0]
      : onlyThisSeason
          ? [season ?? 1]
          : [if (season != null && season > 1) season, 1];
  for (final s in seasons) {
    final path = movie ? 'movie/$id.json' : 'series/$id:$s:${episode ?? 1}.json';
    try {
      final response = await NetworkManager.instance.compatibleClient
          .get(Uri.parse('https://opensubtitles-v3.strem.io/subtitles/$path'))
          .timeout(_siteLimit);
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      sites?.answered++;
      final decoded = jsonDecode(response.body);
      final rows = decoded is Map ? decoded['subtitles'] : null;
      final list = readStremio(rows is List ? rows : const [], language);
      if (list.isNotEmpty) return list;
    } catch (e) {
      sites?.silent++;
      debugPrint('Stremio subtitles: $e');
    }
  }
  return const [];
}

List<OnlineSubtitle> readStremio(List rows, String language) {
  final list = <OnlineSubtitle>[];
  for (final row in rows) {
    if (row is! Map || '${row['lang']}' != language) continue;
    final name =
        '${row['subtitleFileName'] ?? row['movieReleaseName'] ?? row['id']}';
    final ending = p.extension(name).replaceFirst('.', '').toLowerCase();
    final speed = row['fpsMilli'];
    list.add(OnlineSubtitle(
      id: 'stremio-${row['id']}',
      name: name,
      language: '${row['lang']}',
      format: const ['srt', 'vtt', 'ass', 'ssa'].contains(ending)
          ? ending
          : 'srt',
      link: '${row['url']}',
      downloads: 0,
      hearingImpaired: false,
      hashMatch: false,
      episodeMatch: true,
      packed: false,
      provider: 'Stremio',
      release: '$name ${row['movieReleaseName'] ?? ''}',
      // Anime runs at 23.976 pictures a second.
      otherSpeed: speed is num && speed > 0 && (speed - 23976).abs() > 60,
    ));
  }
  return list;
}

Future<List<OnlineSubtitle>> searchOpenSubtitles({
  required String query,
  required String language,
  int? episode,
  String? filePath,
  int? season,
  bool onlyThisSeason = false,
  SubtitleSites? sites,
}) async {
  final lang = 'sublanguageid-$language';
  final q = 'query-${Uri.encodeComponent(query.trim().toLowerCase())}';
  final found = <String, OnlineSubtitle>{};

  void collect(List<dynamic> rows, {bool hash = false}) {
    for (final row in rows) {
      if (row is! Map) continue;
      final id = '${row['IDSubtitleFile']}';
      final name = '${row['SubFileName']}';
      final link = '${row['SubDownloadLink']}';
      if (id.isEmpty || link.isEmpty) continue;
      final episodeMatch = episode != null &&
          (row['SeriesEpisode']?.toString() == '$episode' ||
              _mentionsEpisode(name, episode));
      final speed = double.tryParse('${row['MovieFPS']}') ?? 0;
      found.putIfAbsent(
        id,
        () => OnlineSubtitle(
          id: id,
          name: name,
          language: '${row['LanguageName'] ?? row['SubLanguageID'] ?? ''}',
          format: '${row['SubFormat'] ?? 'srt'}',
          link: link,
          downloads: int.tryParse('${row['SubDownloadsCnt']}') ?? 0,
          hearingImpaired: '${row['SubHearingImpaired']}' == '1',
          hashMatch: hash,
          episodeMatch: episodeMatch,
          release: '$name ${row['MovieReleaseName'] ?? ''}'
              '${(int.tryParse('${row['SubSumCD']}') ?? 1) > 1 ? ' cd1' : ''}',
          otherSpeed: speed > 1 && (speed - 23.976).abs() > 0.06,
        ),
      );
    }
  }

  Future<void> attempt(String path, {bool hash = false}) async {
    // A site that is blocked stays blocked, so asking again only costs time.
    if (sites != null && sites.silent > 1) return;
    try {
      collect(await _fetchOpenSubtitles(path), hash: hash);
      sites?.answered++;
    } catch (e) {
      sites?.silent++;
      debugPrint('OpenSubtitles: $e');
    }
  }

  if (filePath != null && File(filePath).existsSync()) {
    final hash = await openSubtitlesHash(filePath);
    if (hash != null) {
      final size = await File(filePath).length();
      await attempt('moviebytesize-$size/moviehash-$hash/$lang', hash: true);
    }
  }
  final listed = onlyThisSeason ? (season ?? 1) : 1;
  await Future.wait([
    if (episode != null) attempt('episode-$episode/$q/season-$listed/$lang'),
    attempt('$q/$lang'),
  ]);
  return found.values.toList();
}

/// Asks all sites at the same time, for the search by hand.
Future<List<OnlineSubtitle>> searchOnlineSubtitles({
  required String query,
  required String language,
  int? episode,
  String? filePath,
  String? imdbTitle,
  String? imdb,
  int? year,
  int? season,
  bool movie = false,
  bool onlyThisSeason = false,
}) async {
  final parts = await Future.wait([
    searchStremio(
      title: imdbTitle ?? query,
      language: language,
      episode: episode,
      year: year,
      season: season,
      movie: movie,
      onlyThisSeason: onlyThisSeason,
      imdb: imdb,
    ),
    searchOpenSubtitles(
      query: query,
      language: language,
      episode: movie ? null : episode,
      filePath: filePath,
      season: season,
      onlyThisSeason: onlyThisSeason,
    ),
  ]);
  final list = [...parts[0], ...parts[1]]..sort((a, b) {
      int score(OnlineSubtitle s) =>
          (s.hashMatch ? 4 : 0) + (s.episodeMatch ? 2 : 0);
      final byScore = score(b).compareTo(score(a));
      return byScore != 0 ? byScore : b.downloads.compareTo(a.downloads);
    });

  final matched = list.where((s) => s.hashMatch || s.episodeMatch).toList();
  return episode != null && matched.isNotEmpty ? matched : list;
}

Future<String> downloadOnlineSubtitle(OnlineSubtitle subtitle) async {
  final baseDir = await getApplicationSupportDirectory();
  final dir = Directory(p.join(baseDir.path, 'cache', 'subtitles'));
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
  final ext = subtitle.format.toLowerCase() == 'ssa' ? 'ass' : subtitle.format;
  final target = File(p.join(dir.path, '${subtitle.id}.$ext'));
  if (await target.exists() && await target.length() > 0) return target.path;

  final packed = File('${target.path}.gz');
  if (!subtitle.packed) {
    final response = await NetworkManager.instance.compatibleClient
        .get(Uri.parse(subtitle.link))
        .timeout(_downloadLimit);
    if (response.statusCode != 200) {
      throw HttpException('HTTP ${response.statusCode}');
    }
    await target.writeAsBytes(response.bodyBytes, flush: true);
  } else {
    final response = await NetworkManager.instance.compatibleClient.get(
      Uri.parse(subtitle.link),
      headers: {'User-Agent': _openSubtitlesUa},
    ).timeout(_downloadLimit);
    if (response.statusCode != 200) {
      throw HttpException('HTTP ${response.statusCode}');
    }
    await packed.writeAsBytes(response.bodyBytes, flush: true);
    try {
      final bytes = gzip.decode(await packed.readAsBytes());
      await target.writeAsBytes(bytes, flush: true);
    } finally {
      if (await packed.exists()) await packed.delete();
    }
  }
  return target.path;
}
