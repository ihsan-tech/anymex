import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// What a downloaded Kotatsu file turned out to be.
class KotatsuPluginInfo {
  /// Made for Android, so it has to be converted before Java can load it.
  final bool needsConverting;

  /// Size of the Android code in bytes, 0 for a file that is ready to use.
  final int codeSize;

  /// Why this file can't be used, or null when it can.
  final String? problem;

  const KotatsuPluginInfo({
    this.needsConverting = false,
    this.codeSize = 0,
    this.problem,
  });
}

/// The converter runs without speed-ups on iPhone. Bigger files than this take
/// so long that iOS closes the app before they are done.
const int maxCodeSizeOnPhone = 2 * 1024 * 1024;

const _parserNames = 'org/koitharu/kotatsu/parsers/';

/// Looks into the file before it replaces the one in use. Runs in the
/// background because the bigger files take a moment to unpack.
KotatsuPluginInfo inspectKotatsuPlugin(Uint8List bytes) {
  if (bytes.length < 4 || bytes[0] != 0x50 || bytes[1] != 0x4B) {
    return const KotatsuPluginInfo(
      problem: 'This link is not a .jar file. Paste the direct download link '
          'of the file, not the page it is on.',
    );
  }

  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    return const KotatsuPluginInfo(
      problem: 'The file did not download completely. Please try again.',
    );
  }

  var hasClasses = false;
  var hasSites = false;
  var wrongNames = false;
  var codeSize = 0;
  for (final file in archive) {
    if (!file.isFile) continue;
    if (file.name.endsWith('.class')) {
      hasClasses = true;
      if (file.name.startsWith('${_parserNames}site/')) hasSites = true;
      if (!file.name.startsWith('org/koitharu/')) wrongNames = true;
    } else if (file.name.endsWith('.dex')) {
      final code = file.content as List<int>;
      codeSize += code.length;
      final names = latin1.decode(code);
      if (names.contains('L${_parserNames}MangaParserFactory')) {
        hasSites = true;
      } else if (names.contains('MangaParserFactory') ||
          names.contains('ContentParserFactory')) {
        wrongNames = true;
      }
    }
  }

  if (!hasClasses && codeSize == 0) {
    return const KotatsuPluginInfo(
      problem: 'There is no Kotatsu code in this file.',
    );
  }
  if (!hasSites) {
    return KotatsuPluginInfo(
      problem: wrongNames
          ? 'This file was made for another version of Kotatsu and does not '
              'fit this app.'
          : 'There are no manga sites in this file.',
    );
  }
  return KotatsuPluginInfo(needsConverting: !hasClasses, codeSize: codeSize);
}

/// Turns a GitHub page into the link of the .jar in its latest release. Other
/// links are returned as they are.
Future<String> resolveKotatsuLink(
  String link,
  Future<String?> Function(Uri url) getText,
) async {
  final uri = Uri.parse(link);
  if (uri.host != 'github.com' && uri.host != 'www.github.com') return link;
  final parts = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (parts.length < 2 || uri.path.toLowerCase().endsWith('.jar')) return link;

  final tag = parts.length >= 5 && parts[2] == 'releases' && parts[3] == 'tag'
      ? 'tags/${parts[4]}'
      : 'latest';
  final text = await getText(Uri.parse(
      'https://api.github.com/repos/${parts[0]}/${parts[1]}/releases/$tag'));
  final release = text == null ? null : jsonDecode(text);
  final files = release is Map && release['assets'] is List
      ? (release['assets'] as List)
          .whereType<Map>()
          .where((a) => '${a['name']}'.toLowerCase().endsWith('.jar'))
          .toList()
      : const <Map>[];
  if (files.length == 1) return '${files.first['browser_download_url']}';
  if (files.isEmpty) {
    throw Exception('This GitHub page has no .jar file to download.');
  }
  throw Exception('This GitHub page has several files: '
      '${files.map((f) => f['name']).join(', ')}. '
      'Paste the link of the one you want.');
}
