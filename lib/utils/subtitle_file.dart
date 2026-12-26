import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

class SubtitleCue {
  final int start;
  final int end;
  final String text;

  const SubtitleCue(this.start, this.end, this.text);
}

/// Reads any subtitle file the extensions hand out (SRT, VTT, ASS) and writes
/// it as SRT, with the times moved. The native player can only show SRT and
/// VTT, and has no timing control of its own.
class SubtitleFile {
  SubtitleFile._();

  static Future<String?> load(String address,
      {Map<String, String>? headers}) async {
    if (address.isEmpty) return null;
    final uri = Uri.tryParse(address);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      // Some sites want the headers of the video, a few refuse them.
      for (final sent in [headers ?? const <String, String>{}, null]) {
        if (sent == null && (headers == null || headers.isEmpty)) break;
        try {
          final res = await http
              .get(uri, headers: sent)
              .timeout(const Duration(seconds: 15));
          if (res.statusCode != 200) continue;
          final text = decode(res.bodyBytes);
          if (looksRight(text)) return text;
        } catch (_) {}
      }
      return null;
    }
    try {
      final path =
          address.startsWith('file:') ? Uri.parse(address).toFilePath() : address;
      final text = decode(await File(path).readAsBytes());
      return looksRight(text) ? text : null;
    } catch (_) {
      return null;
    }
  }

  static String decode(List<int> raw) {
    var bytes = Uint8List.fromList(raw);
    if (bytes.length > 2 && bytes[0] == 0x1f && bytes[1] == 0x8b) {
      bytes = Uint8List.fromList(gzip.decode(bytes));
    }
    if (bytes.length > 1 &&
        ((bytes[0] == 0xff && bytes[1] == 0xfe) ||
            (bytes[0] == 0xfe && bytes[1] == 0xff))) {
      final low = bytes[0] == 0xff ? 0 : 1;
      return String.fromCharCodes([
        for (var i = 2; i + 1 < bytes.length; i += 2)
          bytes[i + low] | (bytes[i + 1 - low] << 8)
      ]);
    }
    try {
      return utf8.decode(bytes).replaceFirst('\ufeff', '');
    } catch (_) {
      return latin1.decode(bytes);
    }
  }

  static bool looksRight(String text) =>
      text.contains('-->') || text.contains('Dialogue:');

  static final _arrow = RegExp(
      r'^\s*((?:\d+:)?\d{1,2}:\d{2}(?:[.,]\d{1,3})?)\s*-->\s*((?:\d+:)?\d{1,2}:\d{2}(?:[.,]\d{1,3})?)');

  static int _time(String value) {
    final parts = value.trim().replaceAll(',', '.').split(':');
    final seconds = double.tryParse(parts.last) ?? 0;
    final minutes = int.tryParse(parts[parts.length - 2]) ?? 0;
    final hours = parts.length > 2 ? int.tryParse(parts[0]) ?? 0 : 0;
    return ((hours * 60 + minutes) * 60000) + (seconds * 1000).round();
  }

  static List<SubtitleCue> parse(String text) {
    final lines = const LineSplitter().convert(text);
    return text.contains('Dialogue:') && !text.contains('-->')
        ? _parseAss(lines)
        : _parseTimed(lines);
  }

  static List<SubtitleCue> _parseTimed(List<String> lines) {
    final cues = <SubtitleCue>[];
    for (var i = 0; i < lines.length; i++) {
      final match = _arrow.firstMatch(lines[i]);
      if (match == null) continue;
      final words = <String>[];
      while (i + 1 < lines.length && lines[i + 1].trim().isNotEmpty) {
        // A number and a time without an empty line in front of them.
        if (_arrow.hasMatch(lines[i + 1])) break;
        if (i + 2 < lines.length &&
            _arrow.hasMatch(lines[i + 2]) &&
            int.tryParse(lines[i + 1].trim()) != null) {
          break;
        }
        words.add(lines[++i].trimRight());
      }
      if (words.isEmpty) continue;
      cues.add(SubtitleCue(
          _time(match.group(1)!), _time(match.group(2)!), words.join('\n')));
    }
    return cues;
  }

  static List<SubtitleCue> _parseAss(List<String> lines) {
    var fields = const [
      'layer', 'start', 'end', 'style', 'name', //
      'marginl', 'marginr', 'marginv', 'effect', 'text',
    ];
    var inEvents = false;
    final cues = <SubtitleCue>[];
    for (final line in lines) {
      if (line.startsWith('[')) {
        inEvents = line.trim().toLowerCase() == '[events]';
      } else if (inEvents && line.startsWith('Format:')) {
        fields = line
            .substring(7)
            .split(',')
            .map((f) => f.trim().toLowerCase())
            .toList();
      } else if (line.startsWith('Dialogue:')) {
        final parts = line.substring(9).split(',');
        final textAt = fields.indexOf('text');
        final startAt = fields.indexOf('start');
        final endAt = fields.indexOf('end');
        if (textAt < 0 || startAt < 0 || endAt < 0) continue;
        if (parts.length <= textAt) continue;
        final raw = parts.sublist(textAt).join(',');
        // Shapes drawn by the subtitle, not words.
        if (RegExp(r'\\p[1-9]').hasMatch(raw)) continue;
        final words = raw
            .replaceAll(RegExp(r'\{[^}]*\}'), '')
            .replaceAll(RegExp(r'\\[Nn]'), '\n')
            .replaceAll(r'\h', ' ')
            .trim();
        if (words.isEmpty) continue;
        cues.add(
            SubtitleCue(_time(parts[startAt]), _time(parts[endAt]), words));
      }
    }
    cues.sort((a, b) => a.start.compareTo(b.start));
    return cues;
  }

  static String _stamp(int ms) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(ms ~/ 3600000)}:${two(ms ~/ 60000 % 60)}:'
        '${two(ms ~/ 1000 % 60)},${(ms % 1000).toString().padLeft(3, '0')}';
  }

  /// [delay] above zero shows every line later. Null when nothing is in it.
  static String? toSrt(String text, {Duration delay = Duration.zero}) {
    final move = delay.inMilliseconds;
    final out = StringBuffer();
    var number = 0;
    for (final cue in parse(text)) {
      final end = cue.end + move;
      if (end <= 0) continue;
      final start = cue.start + move;
      out
        ..writeln(++number)
        ..writeln('${_stamp(start < 0 ? 0 : start)} --> ${_stamp(end)}')
        ..writeln(cue.text)
        ..writeln();
    }
    return number == 0 ? null : out.toString();
  }
}
