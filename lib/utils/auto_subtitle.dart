import 'package:anymex/services/anime_ids.dart';
import 'package:anymex/utils/subtitle_file.dart';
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

/// What came out of a search. [problem] says in plain words why there is no
/// subtitle, to be shown on screen.
class SubtitleAnswer {
  final FoundSubtitle? subtitle;
  final String? problem;

  const SubtitleAnswer.found(FoundSubtitle this.subtitle) : problem = null;
  const SubtitleAnswer.none(String this.problem) : subtitle = null;
}

/// Finds a subtitle online for an episode, without the person having to search.
/// Only takes one that names the right title, season and episode.
class AutoSubtitle {
  AutoSubtitle._();

  static final Map<String, Future<SubtitleAnswer>> _found = {};

  /// [length] gives the length of the video, or zero while it isn't known.
  static Future<SubtitleAnswer> find({
    required Media media,
    required String episode,
    required String languageCode,
    String? fallbackTitle,
    Duration Function()? length,
  }) {
    final key = '${media.id}|${media.title}|$episode|$languageCode';
    return _found[key] ??=
        _find(media, fallbackTitle, episode, languageCode, length)
            .timeout(const Duration(seconds: 45),
                onTimeout: () => const SubtitleAnswer.none(
                    'The subtitle sites took too long to answer'))
            .catchError((Object e) {
      Logger.i('No automatic subtitle: $e');
      return const SubtitleAnswer.none('The subtitle search did not work');
    }).then((answer) {
      if (answer.subtitle == null) _found.remove(key);
      return answer;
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

  static final _half = RegExp(
      r'(?<![a-z])(cd|dis[ck]|part|pt)[ ._\-]*([1-9]|i{1,3})(?![0-9a-z])',
      caseSensitive: false);

  /// Older files split a film in two. One of them only covers half of it.
  static bool isHalf(OnlineSubtitle sub, String title) =>
      _half.hasMatch('${sub.name} ${sub.release}') && !_half.hasMatch(title);

  /// "87m" or "1h 27m". A bare number isn't always in minutes.
  static Duration writtenLength(String text) {
    final hours = RegExp(r'(\d+)\s*h').firstMatch(text)?.group(1);
    final minutes = RegExp(r'(\d+)\s*m').firstMatch(text)?.group(1);
    return Duration(
        hours: int.tryParse(hours ?? '') ?? 0,
        minutes: int.tryParse(minutes ?? '') ?? 0);
  }

  /// The last line has to be near the end of the video, otherwise it belongs
  /// to something else.
  static bool fitsLength(String text, Duration length) {
    final cues = SubtitleFile.parse(text);
    if (cues.isEmpty) return false;
    if (length < const Duration(minutes: 2)) return true;
    final last = cues.map((c) => c.end).reduce((a, b) => a > b ? a : b);
    final total = length.inMilliseconds;
    return last > total * 0.6 && last < total * 1.05 + 60000;
  }

  static Future<Duration> _lengthOf(
      Media media, Duration Function()? length) async {
    for (var i = 0; length != null && i < 16; i++) {
      final now = length();
      if (now > Duration.zero) return now;
      await Future.delayed(const Duration(milliseconds: 500));
    }
    return writtenLength(media.duration);
  }

  static Future<SubtitleAnswer> _find(
      Media media,
      String? fallbackTitle,
      String episode,
      String languageCode,
      Duration Function()? length) async {
    final languageName = SubtitleTranslator.languages[languageCode] ?? 'English';
    final language =
        subtitleLanguageCode(languageName.split('(').first.trim());
    final movie = media.format.toUpperCase().contains('MOVIE');
    final number = double.tryParse(episode.trim());
    // Specials such as 7.5 have no place in the online lists.
    if (!movie && (number == null || number != number.roundToDouble())) {
      return const SubtitleAnswer.none('No subtitle found for this special');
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
      if (!movie && isLaterPart(raw)) {
        return const SubtitleAnswer.none(
            'No subtitle found. You can search for one in Tracks');
      }
      season = seasonOf(raw) ?? season;
      final base = baseTitle(raw);
      if (_plain(base).length < 2) continue;
      if (!titles.any((t) => _plain(t) == _plain(base))) titles.add(base);
    }

    final spoken = subtitleLanguages
        .firstWhere((l) => l.code == language,
            orElse: () => subtitleLanguages.first)
        .name;
    final sites = SubtitleSites();
    final year = season == 1 ? media.seasonYear : null;
    // Films often have another name on the subtitle sites.
    final imdb =
        movie ? await AnimeIds.of(media).then((ids) => ids?.imdb) : null;
    final tried = <String>{};

    Future<FoundSubtitle?> firstGood(
        List<OnlineSubtitle> results, String title) async {
      final good = results
          .where((s) => fits(s,
              title: title,
              episode: number?.toInt() ?? 1,
              season: season,
              movie: movie))
          .where((s) => !movie || !isHalf(s, title))
          .toList();
      // Best first: right speed, only the spoken words, loads without
      // reopening the video.
      int flaws(OnlineSubtitle s) =>
          (s.otherSpeed ? 4 : 0) +
          (s.hearingImpaired ? 2 : 0) +
          (const ['srt', 'vtt'].contains(s.format.toLowerCase()) ? 0 : 1);
      final ordered = [
        for (var flaw = 0; flaw < 8; flaw++)
          ...good.where((s) => flaws(s) == flaw),
      ].where((s) => tried.add(s.id)).take(4);

      for (final sub in ordered) {
        try {
          final path = await downloadOnlineSubtitle(sub);
          final text =
              SubtitleFile.decode(await File(path).readAsBytes());
          if (SubtitleFile.looksRight(text) &&
              fitsLength(text, await _lengthOf(media, length))) {
            return FoundSubtitle(path, '$spoken (online)');
          }
          Logger.i('Subtitle ${sub.name} does not belong to this video');
          if (!SubtitleFile.looksRight(text)) await File(path).delete();
        } catch (e) {
          Logger.i('Subtitle ${sub.name} could not be used: $e');
        }
      }
      return null;
    }

    // The quick site for every name first. The other one is slower, and some
    // networks block it.
    for (final title in titles) {
      final found = await firstGood(
          await searchStremio(
            title: title,
            language: language,
            episode: movie ? null : number!.toInt(),
            year: year,
            season: season,
            movie: movie,
            onlyThisSeason: true,
            imdb: imdb,
            sites: sites,
          ),
          title);
      if (found != null) return SubtitleAnswer.found(found);
      if (imdb != null) break;
    }
    for (final title in titles) {
      final found = await firstGood(
          await searchOpenSubtitles(
            query: title,
            language: language,
            episode: movie ? null : number!.toInt(),
            season: season,
            onlyThisSeason: true,
            sites: sites,
          ),
          title);
      if (found != null) return SubtitleAnswer.found(found);
    }
    return SubtitleAnswer.none(sites.allSilent
        ? "Couldn't reach the subtitle sites. Your network may block them"
        : 'No $spoken subtitle found online for this video');
  }
}
