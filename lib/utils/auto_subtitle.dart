import 'dart:convert';
import 'dart:io';

import 'package:anymex/models/Media/media.dart';
import 'package:anymex/utils/logger.dart';
import 'package:anymex/utils/online_subtitles.dart';
import 'package:anymex/utils/subtitle_translator.dart';

class FoundSubtitle {
  final String path;
  final String label;

  const FoundSubtitle(this.path, this.label);
}

/// Finds a subtitle online for an episode, without the person having to search.
/// Only takes one that names the right title, season and episode.
class AutoSubtitle {
  AutoSubtitle._();

  static final Map<String, Future<FoundSubtitle?>> _found = {};

  static Future<FoundSubtitle?> find({
    required Media media,
    required String episode,
    required String languageCode,
    String? fallbackTitle,
  }) {
    final key = '${media.id}|${media.title}|$episode|$languageCode';
    return _found[key] ??= _find(media, fallbackTitle, episode, languageCode)
        .timeout(const Duration(seconds: 40), onTimeout: () => null)
        .catchError((Object e) {
      Logger.i('No automatic subtitle: $e');
      return null;
    }).then((result) {
      if (result == null) _found.remove(key);
      return result;
    });
  }

  static String _plain(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

  /// "Title 2nd Season Part 2 (Dub)" → "Title"
  static String baseTitle(String title) => title
      .replaceAll(RegExp(r'[\(\[][^\)\]]*[\)\]]'), ' ')
      .replaceAll(
          RegExp(
              r'[\s:\-–]*(\d+(st|nd|rd|th)\s+season|season\s*\d+|\bs\d+\b|part\s*\d+|cour\s*\d+)',
              caseSensitive: false),
          ' ')
      .replaceAll(RegExp(r'\s+(II|III|IV|V|VI)$'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// The season named by a title, also when written as "Title III".
  static int? seasonOf(String title) {
    final guess = seasonGuess(title);
    if (guess != null) return guess;
    final numeral =
        RegExp(r'\s(II|III|IV|V|VI)$').firstMatch(title.trim())?.group(1);
    return const {'II': 2, 'III': 3, 'IV': 4, 'V': 5, 'VI': 6}[numeral];
  }

  /// Later parts start again at episode 1 while the online lists go on
  /// counting, so the numbers would point at the wrong episode.
  static bool isLaterPart(String title) =>
      RegExp(r'\b(part|cour)\s*([2-9]|ii+)\b', caseSensitive: false)
          .hasMatch(title);

  static bool fits(
    OnlineSubtitle sub, {
    required String title,
    required int episode,
    required int season,
    required bool movie,
  }) {
    if (sub.provider == 'Stremio') return true;
    if (!_plain(sub.name).contains(_plain(title))) return false;
    if (movie) return true;
    final mark = RegExp(r's(\d{1,2})[ ._-]?e(\d{1,4})', caseSensitive: false)
        .firstMatch(sub.name);
    if (mark != null) {
      return int.parse(mark.group(1)!) == season &&
          int.parse(mark.group(2)!) == episode;
    }
    return season == 1 && sub.episodeMatch;
  }

  static Future<FoundSubtitle?> _find(Media media, String? fallbackTitle,
      String episode, String languageCode) async {
    final languageName = SubtitleTranslator.languages[languageCode] ?? 'English';
    final language =
        subtitleLanguageCode(languageName.split('(').first.trim());
    final movie = media.format.toUpperCase().contains('MOVIE');
    final number = double.tryParse(episode.trim());
    // Specials such as 7.5 have no place in the online lists.
    if (!movie && (number == null || number != number.roundToDouble())) {
      return null;
    }

    final titles = <String>[];
    var season = 1;
    for (final raw in [
      media.englishTitle,
      media.title,
      media.romajiTitle,
      fallbackTitle,
    ]) {
      if (raw == null || raw.trim().isEmpty || raw.startsWith('?')) continue;
      if (!movie && isLaterPart(raw)) return null;
      season = seasonOf(raw) ?? season;
      final base = baseTitle(raw);
      if (_plain(base).length < 2) continue;
      if (!titles.any((t) => _plain(t) == _plain(base))) titles.add(base);
    }

    for (final title in titles) {
      final results = await searchOnlineSubtitles(
        query: title,
        language: language,
        episode: movie ? null : number!.toInt(),
        imdbTitle: title,
        year: season == 1 ? media.seasonYear : null,
        season: season,
        movie: movie,
        onlyThisSeason: true,
      );
      final good = results
          .where((s) => fits(s,
              title: title,
              episode: number?.toInt() ?? 1,
              season: season,
              movie: movie))
          .toList();
      // Plain subtitles load without reopening the video.
      bool plain(OnlineSubtitle s) =>
          s.format.toLowerCase() == 'srt' || s.format.toLowerCase() == 'vtt';
      final ordered = [...good.where(plain), ...good.where((s) => !plain(s))];

      for (final sub in ordered.take(3)) {
        try {
          final path = await downloadOnlineSubtitle(sub);
          if (await _isSubtitle(path)) {
            final name = subtitleLanguages
                .firstWhere((l) => l.code == language,
                    orElse: () => subtitleLanguages.first)
                .name;
            return FoundSubtitle(path, '$name (online)');
          }
          await File(path).delete();
        } catch (e) {
          Logger.i('Subtitle ${sub.name} could not be used: $e');
        }
      }
    }
    return null;
  }

  /// An error page from the site must not end up as a subtitle.
  static Future<bool> _isSubtitle(String path) async {
    final text = utf8.decode(await File(path).readAsBytes(),
        allowMalformed: true);
    return text.contains('-->') || text.contains('[Events]');
  }
}
