import 'package:anymex/widgets/common/app_segmented.dart';
import 'package:anymex/widgets/common/look_panel.dart';
import 'package:anymex/controllers/services/anilist/anilist_data.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'package:anymex/screens/search/widgets/search_filter_kit.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_bottomsheet.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/common/anymex_pills.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class SearchFilterConstants {
  static Map<String, int> animeStreamingServices = {};
  static Map<String, Map<String, List<int>>> mangaReadableOnServices = {};

  static void updateStreamingServices(List<Map<String, dynamic>> services) {
    final animeServices = <String, int>{};
    final mangaByLang = <String, Map<String, List<int>>>{};

    for (final s in services) {
      final id = s['id'] as int;
      final site = s['site'] as String;
      final lang = s['language'] as String?;

      animeServices[site] = id;

      final langKey = (lang ?? 'GLOBAL').toUpperCase();
      mangaByLang.putIfAbsent(langKey, () => {});
      mangaByLang[langKey]!.putIfAbsent(site, () => []);
      mangaByLang[langKey]![site]!.add(id);
    }

    animeStreamingServices = animeServices;
    mangaReadableOnServices = mangaByLang;
  }

  static String formatSort(String sortBy) {
    final l10n = Get.context!.l10n;
    switch (sortBy) {
      case 'SCORE_DESC':
        return l10n.scoreDesc;
      case 'SCORE':
        return l10n.scoreAsc;
      case 'POPULARITY_DESC':
        return l10n.popularityDesc;
      case 'POPULARITY':
        return l10n.popularityAsc;
      case 'TRENDING_DESC':
        return l10n.trendingDesc;
      case 'TRENDING':
        return l10n.trendingAsc;
      case 'START_DATE_DESC':
        return l10n.sortNewest;
      case 'START_DATE':
        return l10n.sortOldest;
      case 'TITLE_ROMAJI':
        return l10n.titleAZ;
      case 'TITLE_ROMAJI_DESC':
        return l10n.titleZA;
      default:
        return sortBy;
    }
  }

  static String formatStatus(String status, {bool isManga = false}) {
    final l10n = Get.context!.l10n;
    switch (status) {
      case 'FINISHED':
        return 'Finished';
      case 'RELEASING':
        return isManga ? 'Releasing' : 'Airing';
      case 'NOT_YET_RELEASED':
        return isManga ? l10n.notYetReleased : l10n.notYetAired;
      case 'HIATUS':
        return 'Hiatus';
      case 'CANCELLED':
        return 'Cancelled';
      default:
        return status;
    }
  }

  static String formatFormat(String format, {bool isManga = false}) {
    if (isManga) {
      switch (format) {
        case 'MANGA':
          return 'Manga';
        case 'NOVEL':
          return 'Light Novel';
        case 'ONE_SHOT':
          return 'One Shot';
        default:
          return format;
      }
    }
    switch (format) {
      case 'TV':
        return Get.context!.l10n.tvShowLabel;
      case 'TV_SHORT':
        return 'TV Short';
      case 'MOVIE':
        return 'Movie';
      case 'SPECIAL':
        return 'Special';
      case 'OVA':
        return 'OVA';
      case 'ONA':
        return 'ONA';
      case 'MUSIC':
        return 'Music';
      default:
        return format;
    }
  }

  static String formatCountry(String country) {
    switch (country) {
      case 'JP':
        return 'Japan';
      case 'KR':
        return 'South Korea';
      case 'CN':
        return 'China';
      case 'TW':
        return 'Taiwan';
      default:
        return country;
    }
  }
}

enum ServiceType { anilist, mal }

class FilterConfig {
  const FilterConfig._({
    required this.serviceType,
    required this.isManga,
    this.supportsYear = true,
    this.supportsGenres = true,
    this.supportsTags = true,
    this.supportsSeason = true,
    this.supportsCountry = false,
    this.supportsSource = false,
    this.supportsStreaming = false,
    this.supportsRanges = false,
    this.supportsOnList = false,
    this.supportsAdult = false,
    this.supportsExclude = false,
  });

  final ServiceType serviceType;
  final bool isManga;
  final bool supportsYear;
  final bool supportsGenres;
  final bool supportsTags;
  final bool supportsSeason;
  final bool supportsCountry;
  final bool supportsSource;
  final bool supportsStreaming;
  final bool supportsRanges;
  final bool supportsOnList;
  final bool supportsAdult;
  final bool supportsExclude;

  static const anilistAnime = FilterConfig._(
    serviceType: ServiceType.anilist,
    isManga: false,
    supportsCountry: true,
    supportsSource: true,
    supportsStreaming: true,
    supportsRanges: true,
    supportsOnList: true,
    supportsAdult: true,
    supportsExclude: true,
  );

  static const anilistManga = FilterConfig._(
    serviceType: ServiceType.anilist,
    isManga: true,
    supportsSeason: false,
    supportsCountry: true,
    supportsSource: true,
    supportsStreaming: true,
    supportsRanges: true,
    supportsOnList: true,
    supportsAdult: true,
    supportsExclude: true,
  );

  static const malAnime = FilterConfig._(
    serviceType: ServiceType.mal,
    isManga: false,
  );

  static const malManga = FilterConfig._(
    serviceType: ServiceType.mal,
    isManga: true,
    supportsSeason: false,
  );
}

void prefetchFilterMeta({
  String mediaType = 'anime',
  FilterConfig? config,
}) {
  final resolved = config ??
      (mediaType == 'manga'
          ? FilterConfig.anilistManga
          : FilterConfig.anilistAnime);

  if (resolved.serviceType == ServiceType.anilist) {
    AnilistData.fetchFilterData(isManga: resolved.isManga);
  } else {
    AnilistData.fetchMalFilterData(isManga: resolved.isManga);
  }
}

void showFilterBottomSheet(
  BuildContext context,
  Function(dynamic args) onApplyFilter, {
  Map<String, dynamic>? currentFilters,
  String mediaType = 'anime',
  FilterConfig? config,
}) {
  final resolved = config ??
      (mediaType == 'manga'
          ? FilterConfig.anilistManga
          : FilterConfig.anilistAnime);

  prefetchFilterMeta(mediaType: mediaType, config: resolved);

  AnymeXSheet(
    showDragHandle: true,
    customWidget: SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.74,
      child: SearchFilterSheet(
        onApplyFilter: onApplyFilter,
        currentFilters: currentFilters,
        mediaType: mediaType,
        config: resolved,
        isInSheet: true,
        onClose: () => Navigator.pop(context),
      ),
    ),
  ).show(context);
}

class SearchFilterSheet extends StatefulWidget {
  const SearchFilterSheet({
    super.key,
    required this.onApplyFilter,
    this.currentFilters,
    this.mediaType = 'anime',
    required this.config,
    this.onClose,
    this.isInSheet = false,
  });

  final Function(dynamic args) onApplyFilter;
  final Map<String, dynamic>? currentFilters;
  final String mediaType;
  final FilterConfig config;
  final VoidCallback? onClose;
  final bool isInSheet;

  @override
  State<SearchFilterSheet> createState() => _SearchFilterSheetState();
}

class _SearchFilterSheetState extends State<SearchFilterSheet> {
  static const _sortAllowlist = {
    'TITLE_ROMAJI',
    'POPULARITY',
    'TRENDING',
    'SCORE',
    'START_DATE',
  };

  static const _sortLabelOverrides = {
    'TITLE_ROMAJI': 'Title',
    'POPULARITY': 'Popularity',
    'TRENDING': 'Trending',
    'SCORE': 'Score',
    'START_DATE': 'Start Date',
  };

  static const _sourceLabels = {
    'ORIGINAL': 'Original',
    'MANGA': 'Manga',
    'LIGHT_NOVEL': 'Light Novel',
    'VISUAL_NOVEL': 'Visual Novel',
    'VIDEO_GAME': 'Video Game',
    'NOVEL': 'Novel',
    'DOUJINSHI': 'Doujinshi',
    'ANIME': 'Anime',
    'WEB_NOVEL': 'Web Novel',
    'LIVE_ACTION': 'Live Action',
    'GAME': 'Game',
    'COMIC': 'Comic',
    'MULTIMEDIA_PROJECT': 'Multimedia Project',
    'PICTURE_BOOK': 'Picture Book',
    'OTHER': 'Other',
  };

  static const _countryLabels = {
    'JP': 'Japan',
    'KR': 'South Korea',
    'CN': 'China',
    'TW': 'Taiwan',
  };

  bool _isFilterDataLoaded = false;
  String _tagQuery = '';
  final TextEditingController _tagSearchController = TextEditingController();

  Map<String, Map<String, String>> sortOptions = {};
  List<String> seasons = [];
  List<String> statuses = [];
  List<String> formats = [];
  List<String> sources = [];
  List<String> countries = [];
  List<String> genres = [];
  List<String> allTags = [];

  String? selectedSortBy;
  String? selectedSortType;
  String? selectedSeason;
  String? selectedStatus;
  String? selectedFormat;
  List<String> selectedGenres = [];
  List<String> selectedTags = [];
  String? selectedCountry;
  List<int> selectedStreamingOn = [];
  int? selectedYear;
  RangeValues yearRange = const RangeValues(1940, 2027);
  bool useYearRange = false;
  RangeValues episodeRange = const RangeValues(0, 150);
  bool useEpisodeRange = false;
  RangeValues durationRange = const RangeValues(0, 170);
  bool useDurationRange = false;
  RangeValues chaptersRange = const RangeValues(0, 500);
  bool useChaptersRange = false;
  RangeValues volumesRange = const RangeValues(0, 50);
  bool useVolumesRange = false;
  String? selectedSource;
  bool onlyShowMine = false;
  bool hideMine = false;
  String? _pendingSortRestore;

  int _minYear = 1940;
  double _maxEpisodes = 150;
  double _maxDuration = 170;
  double _maxChapters = 500;
  double _maxVolumes = 50;

  bool get isManga => widget.mediaType == 'manga';
  FilterConfig get cfg => widget.config;

  @override
  void initState() {
    super.initState();
    _loadCurrentFilters();
    _fetchFilterData();
  }

  @override
  void didUpdateWidget(covariant SearchFilterSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentFilters != widget.currentFilters ||
        oldWidget.config != widget.config ||
        oldWidget.mediaType != widget.mediaType) {
      _loadCurrentFilters();
      if (oldWidget.config != widget.config ||
          oldWidget.mediaType != widget.mediaType) {
        _isFilterDataLoaded = false;
        _fetchFilterData();
      }
    }
  }

  @override
  void dispose() {
    _tagSearchController.dispose();
    super.dispose();
  }

  static Map<String, Map<String, String>> _buildSortOptions(
    List<String> rawSorts,
  ) {
    final pairs = <String, Map<String, String>>{};
    for (final base in _sortAllowlist) {
      final hasAsc = rawSorts.contains(base);
      final hasDesc = rawSorts.contains('${base}_DESC');
      if (!hasAsc && !hasDesc) continue;
      final desc = hasDesc ? '${base}_DESC' : base;
      final asc = hasAsc ? base : desc;
      final label = _sortLabelOverrides[base] ?? base;
      pairs[label] = {'desc': desc, 'asc': asc};
    }
    return pairs;
  }

  Future<void> _fetchFilterData() async {
    if (cfg.serviceType == ServiceType.anilist) {
      final data = await AnilistData.fetchFilterData(isManga: isManga);
      if (!mounted) return;
      setState(() {
        genres = (data['genres'] as List<String>?) ?? [];
        allTags = (data['tags'] as List<String>?) ?? [];

        final allFormats = (data['formats'] as List<String>?) ?? [];
        formats = isManga
            ? allFormats
                .where((f) => ['MANGA', 'NOVEL', 'ONE_SHOT'].contains(f))
                .toList()
            : allFormats
                .where((f) => !['MANGA', 'NOVEL', 'ONE_SHOT'].contains(f))
                .toList();

        final allStatuses = (data['statuses'] as List<String>?) ?? [];
        statuses = isManga
            ? allStatuses
            : allStatuses.where((s) => s != 'HIATUS').toList();

        final allSources = (data['sources'] as List<String>?) ?? [];
        final sourceSet = allSources.toSet();
        final orderedSources = [
          ..._sourceLabels.keys.where(sourceSet.contains),
          ...allSources.where((s) => !_sourceLabels.containsKey(s)),
        ];
        sources = isManga
            ? orderedSources.where((s) => s != 'ANIME').toList()
            : orderedSources;

        seasons = (data['seasons'] as List<String>?) ?? [];
        sortOptions =
            _buildSortOptions((data['sortOptions'] as List<String>?) ?? []);
        _restoreSortFromRawValue();
        countries = (data['countries'] as List<String>?) ?? [];

        _minYear = (data['minYear'] as int?) ?? 1940;
        _maxEpisodes = (data['maxEpisodes'] as double?) ?? 150;
        _maxDuration = (data['maxDuration'] as double?) ?? 170;
        _maxChapters = (data['maxChapters'] as double?) ?? 500;
        _maxVolumes = (data['maxVolumes'] as double?) ?? 50;

        if (!useYearRange && selectedYear == null) {
          yearRange =
              RangeValues(_minYear.toDouble(), DateTime.now().year + 1.0);
        }
        if (!useEpisodeRange) episodeRange = RangeValues(0, _maxEpisodes);
        if (!useDurationRange) durationRange = RangeValues(0, _maxDuration);
        if (!useChaptersRange) chaptersRange = RangeValues(0, _maxChapters);
        if (!useVolumesRange) volumesRange = RangeValues(0, _maxVolumes);

        final services =
            (data['streamingServices'] as List<Map<String, dynamic>>?) ?? [];
        SearchFilterConstants.updateStreamingServices(services);
        _isFilterDataLoaded = true;
      });
    } else {
      final data = await AnilistData.fetchMalFilterData(isManga: isManga);
      if (!mounted) return;
      setState(() {
        genres = (data['genres'] as List<String>?) ?? [];
        _isFilterDataLoaded = true;
      });
    }
  }

  void _loadCurrentFilters() {
    selectedSortBy = null;
    selectedSortType = null;
    selectedSeason = null;
    selectedStatus = null;
    selectedCountry = null;
    selectedYear = null;
    selectedFormat = null;
    selectedGenres = [];
    selectedTags = [];
    selectedStreamingOn = [];
    useYearRange = false;
    useEpisodeRange = false;
    useDurationRange = false;
    useChaptersRange = false;
    useVolumesRange = false;
    selectedSource = null;
    onlyShowMine = false;
    hideMine = false;

    final filters = widget.currentFilters;
    if (filters == null) return;

    String? currentSort;
    if (filters['sort'] is List && (filters['sort'] as List).isNotEmpty) {
      currentSort = (filters['sort'] as List).first.toString();
    } else if (filters['sort'] is String) {
      currentSort = filters['sort'];
    }
    if (currentSort != null) {
      _pendingSortRestore = currentSort;
      _restoreSortFromRawValue();
    }

    selectedSeason = filters['season'];
    selectedStatus = filters['status'];
    selectedCountry = filters['countryOfOrigin'];
    onlyShowMine = filters['onList'] ?? false;
    hideMine = filters['onList'] == false;
    if (filters['source'] is String) selectedSource = filters['source'];

    if (filters['format'] is List && (filters['format'] as List).isNotEmpty) {
      selectedFormat = (filters['format'] as List).first?.toString();
    } else if (filters['format'] is String) {
      selectedFormat = filters['format'];
    }
    if (filters['genres'] is List) {
      selectedGenres = List<String>.from(filters['genres']);
    }
    if (filters['tags'] is List) {
      selectedTags = List<String>.from(filters['tags']);
    }
    if (filters['licensedBy'] is List) {
      selectedStreamingOn = List<int>.from(filters['licensedBy']);
    }

    final yearVal = filters['year'];
    if (yearVal is String && yearVal.endsWith('%')) {
      selectedYear = int.tryParse(yearVal.replaceAll('%', ''));
    } else if (yearVal is int) {
      selectedYear = yearVal;
    }

    final yg = filters['yearGreater'];
    final yl = filters['yearLesser'];
    if (yg != null && yl != null) {
      yearRange = RangeValues(
        ((yg as int) ~/ 10000).toDouble(),
        (((yl as int) ~/ 10000) - 1).toDouble(),
      );
      useYearRange = true;
    }

    final eg = filters['episodeGreater'];
    final el = filters['episodeLesser'];
    if (eg != null && el != null) {
      episodeRange =
          RangeValues((eg as int).toDouble(), (el as int).toDouble());
      useEpisodeRange = true;
    }

    final dg = filters['durationGreater'];
    final dl = filters['durationLesser'];
    if (dg != null && dl != null) {
      durationRange =
          RangeValues((dg as int).toDouble(), (dl as int).toDouble());
      useDurationRange = true;
    }

    final cg = filters['chapterGreater'];
    final cl = filters['chapterLesser'];
    if (cg != null && cl != null) {
      chaptersRange =
          RangeValues((cg as int).toDouble(), (cl as int).toDouble());
      useChaptersRange = true;
    }

    final vg = filters['volumeGreater'];
    final vl = filters['volumeLesser'];
    if (vg != null && vl != null) {
      volumesRange =
          RangeValues((vg as int).toDouble(), (vl as int).toDouble());
      useVolumesRange = true;
    }
  }

  void _restoreSortFromRawValue() {
    if (_pendingSortRestore == null || sortOptions.isEmpty) return;
    for (final sortKey in sortOptions.keys) {
      if (sortOptions[sortKey]!['desc'] == _pendingSortRestore) {
        selectedSortBy = sortKey;
        selectedSortType = 'desc';
        _pendingSortRestore = null;
        return;
      }
      if (sortOptions[sortKey]!['asc'] == _pendingSortRestore) {
        selectedSortBy = sortKey;
        selectedSortType = 'asc';
        _pendingSortRestore = null;
        return;
      }
    }
  }

  int _getActiveFilterCount() {
    int count = 0;
    if (selectedSortBy != null) count++;
    if (selectedFormat != null) count++;
    if (selectedSeason != null) count++;
    if (selectedStatus != null) count++;
    if (selectedCountry != null) count++;
    if (selectedYear != null || useYearRange) count++;
    if (useEpisodeRange) count++;
    if (useDurationRange) count++;
    if (useChaptersRange) count++;
    if (useVolumesRange) count++;
    if (selectedSource != null) count++;
    if (onlyShowMine || hideMine) count++;
    count += selectedGenres.length;
    count += selectedTags.length;
    count += selectedStreamingOn.length;
    return count;
  }

  Map<String, dynamic> get _flatServiceMap {
    if (!isManga) return SearchFilterConstants.animeStreamingServices;
    final flat = <String, List<int>>{};
    for (final group in SearchFilterConstants.mangaReadableOnServices.values) {
      flat.addAll(group);
    }
    return flat;
  }

  void _resetFilters() {
    setState(() {
      selectedSortBy = null;
      selectedSortType = null;
      selectedSeason = null;
      selectedStatus = null;
      selectedCountry = null;
      selectedYear = null;
      selectedFormat = null;
      selectedGenres.clear();
      selectedTags.clear();
      selectedStreamingOn.clear();
      useYearRange = false;
      yearRange = RangeValues(_minYear.toDouble(), DateTime.now().year + 1.0);
      useEpisodeRange = false;
      episodeRange = RangeValues(0, _maxEpisodes);
      useDurationRange = false;
      durationRange = RangeValues(0, _maxDuration);
      useChaptersRange = false;
      chaptersRange = RangeValues(0, _maxChapters);
      useVolumesRange = false;
      volumesRange = RangeValues(0, _maxVolumes);
      selectedSource = null;
      onlyShowMine = false;
      hideMine = false;
    });
    _applyFilters(closeSheet: false);
  }

  void _applyFilters({bool closeSheet = true}) {
    List<String>? finalSort;
    if (selectedSortBy != null && selectedSortType != null) {
      final s = sortOptions[selectedSortBy!]?[selectedSortType!];
      if (s != null) finalSort = [s];
    }

    final result = <String, dynamic>{
      'season': isManga ? null : selectedSeason,
      'sort': finalSort,
      'format': selectedFormat,
      'genres': selectedGenres.isEmpty ? null : selectedGenres,
      'tags': selectedTags.isEmpty ? null : selectedTags,
      'status': selectedStatus,
      'countryOfOrigin': selectedCountry,
      'licensedBy':
          selectedStreamingOn.isEmpty ? null : selectedStreamingOn.toList(),
      'isLicensed': selectedStreamingOn.isNotEmpty ? true : null,
      'onList': onlyShowMine
          ? true
          : hideMine
              ? false
              : null,
      'source': selectedSource,
    };

    if (!useYearRange && selectedYear != null) {
      result['year'] = '$selectedYear%';
    }
    if (useYearRange) {
      result['yearGreater'] = yearRange.start.toInt() * 10000;
      if (yearRange.end < DateTime.now().year + 1) {
        result['yearLesser'] = (yearRange.end.toInt() + 1) * 10000;
      }
    }

    if (!isManga) {
      if (useEpisodeRange) {
        result['episodeGreater'] = episodeRange.start.toInt();
        if (episodeRange.end < _maxEpisodes) {
          result['episodeLesser'] = episodeRange.end.toInt();
        }
      }
      if (useDurationRange) {
        result['durationGreater'] = durationRange.start.toInt();
        if (durationRange.end < _maxDuration) {
          result['durationLesser'] = durationRange.end.toInt();
        }
      }
    } else {
      if (useChaptersRange) {
        result['chapterGreater'] = chaptersRange.start.toInt();
        if (chaptersRange.end < _maxChapters) {
          result['chapterLesser'] = chaptersRange.end.toInt();
        }
      }
      if (useVolumesRange) {
        result['volumeGreater'] = volumesRange.start.toInt();
        if (volumesRange.end < _maxVolumes) {
          result['volumeLesser'] = volumesRange.end.toInt();
        }
      }
    }

    widget.onApplyFilter(result);
    if (closeSheet) widget.onClose?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rows = <Widget>[
      if (sortOptions.isNotEmpty)
        LookExpandRow(
          title: 'Sort by',
          value: selectedSortBy ?? 'Best match',
          open: false,
          child: _sortChoices(),
        ),
      if (cfg.supportsYear)
        LookExpandRow(
          title: l10n.year,
          value: useYearRange
              ? '${yearRange.start.toInt()} – ${yearRange.end.toInt()}'
              : (selectedYear?.toString() ?? l10n.anyLabel),
          child: _yearChoices(),
        ),
      if (formats.isNotEmpty)
        LookExpandRow(
          title: l10n.format,
          value: selectedFormat == null
              ? l10n.anyLabel
              : SearchFilterConstants.formatFormat(selectedFormat!,
                  isManga: isManga),
          child: _chips(
            formats,
            selectedFormat,
            (f) => SearchFilterConstants.formatFormat(f, isManga: isManga),
            (v) => setState(() => selectedFormat = v),
          ),
        ),
    ];
    final more = <Widget>[
      if (cfg.supportsCountry && countries.isNotEmpty)
        LookExpandRow(
          title: l10n.countryOfOrigin,
          value: selectedCountry == null
              ? l10n.anyLabel
              : (_countryLabels[selectedCountry] ?? selectedCountry),
          child: _chips(
            countries,
            selectedCountry,
            (c) => _countryLabels[c] ?? c,
            (v) => setState(() => selectedCountry = v),
          ),
        ),
      if (cfg.supportsSource && sources.isNotEmpty)
        LookExpandRow(
          title: l10n.source,
          value: selectedSource == null
              ? l10n.anyLabel
              : (_sourceLabels[selectedSource] ?? selectedSource),
          child: _chips(
            sources,
            selectedSource,
            (c) => _sourceLabels[c] ?? c,
            (v) => setState(() => selectedSource = v),
          ),
        ),
      if (cfg.supportsRanges)
        LookExpandRow(
          title: isManga ? 'Chapters and volumes' : 'Episodes and length',
          value: (isManga
                  ? (useChaptersRange || useVolumesRange)
                  : (useEpisodeRange || useDurationRange))
              ? 'Set'
              : l10n.anyLabel,
          child: _rangeChoices(),
        ),
      if (cfg.supportsTags && allTags.isNotEmpty)
        LookExpandRow(
          title: 'Tags',
          value: selectedTags.isEmpty
              ? l10n.anyLabel
              : '${selectedTags.length} chosen',
          child: _tagChoices(),
        ),
      if (cfg.supportsStreaming && _flatServiceMap.isNotEmpty)
        LookExpandRow(
          title: isManga ? 'Readable on' : 'Streaming on',
          value: selectedStreamingOn.isEmpty
              ? l10n.anyLabel
              : '${selectedStreamingOn.length} chosen',
          child: _streamingChoices(),
        ),
      if (cfg.supportsOnList) ...[
        LookRow(
          title: isManga ? l10n.myMangaOnly : l10n.myAnimeOnly,
          onTap: () => _setMine(!onlyShowMine, false),
          trailing: Switch(
            value: onlyShowMine,
            onChanged: (v) => _setMine(v, false),
          ),
        ),
        LookRow(
          title: isManga ? l10n.hideMyManga : l10n.hideMyAnime,
          onTap: () => _setMine(false, !hideMine),
          trailing: Switch(
            value: hideMine,
            onChanged: (v) => _setMine(false, v),
          ),
        ),
      ],
    ];

    return FilterPanel(
      isInSheet: widget.isInSheet,
      isLoading: !_isFilterDataLoaded,
      activeCount: _getActiveFilterCount(),
      onReset: _resetFilters,
      onApply: _applyFilters,
      onClose: widget.onClose,
      children: [
        if (rows.isNotEmpty) LookGroup(children: rows),
        if (cfg.supportsSeason && seasons.isNotEmpty)
          _buildSingleSelectPills(
            title: l10n.season,
            options: seasons,
            selected: selectedSeason,
            labelOf: (s) => _plainName(
                {
                  'WINTER': l10n.seasonWinter,
                  'SPRING': l10n.seasonSpring,
                  'SUMMER': l10n.seasonSummer,
                  'FALL': l10n.seasonFall,
                }[s] ??
                s),
            onSelect: (v) => setState(() => selectedSeason = v),
          ),
        if (statuses.isNotEmpty)
          _buildSingleSelectPills(
            title: 'Status',
            options: statuses,
            selected: selectedStatus,
            labelOf: (s) =>
                SearchFilterConstants.formatStatus(s, isManga: isManga),
            onSelect: (v) => setState(() => selectedStatus = v),
          ),
        if (cfg.supportsGenres && genres.isNotEmpty) _buildGenresSection(),
        if (more.isNotEmpty) LookGroup(children: more),
      ],
    );
  }

  /// "❄ Winter" without the small picture.
  static String _plainName(String label) {
    final at = label.indexOf(RegExp(r'\p{L}', unicode: true));
    return at < 0 ? label : label.substring(at);
  }

  void _setMine(bool only, bool hide) => setState(() {
        onlyShowMine = only;
        hideMine = hide;
      });

  Widget _chips(
    List<String> options,
    String? selected,
    String Function(String) labelOf,
    ValueChanged<String?> onSelect,
  ) {
    return AnymeXPills(
      style: PillStyle.expressive,
      wrap: true,
      scrollPadding: EdgeInsets.zero,
      items: [
        for (final option in options)
          PillItem(
            label: labelOf(option),
            isSelected: selected == option,
            onTap: () => onSelect(selected == option ? null : option),
          ),
      ],
    );
  }

  Widget _buildSingleSelectPills({
    required String title,
    required List<String> options,
    required String? selected,
    required String Function(String) labelOf,
    required ValueChanged<String?> onSelect,
  }) {
    return buildFilterSectionCard(
      context,
      title: title,
      child: _chips(options, selected, labelOf, onSelect),
    );
  }

  Widget _sortChoices() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _chips(
          sortOptions.keys.toList(),
          selectedSortBy,
          (key) => key,
          (key) => setState(() {
            selectedSortBy = key;
            selectedSortType = key == null ? null : (selectedSortType ?? 'desc');
          }),
        ),
        if (selectedSortBy != null) ...[
          const SizedBox(height: 12),
          AppSegmented(
            labels: const ['Highest first', 'Lowest first'],
            selectedIndex: selectedSortType == 'asc' ? 1 : 0,
            onChanged: (i) =>
                setState(() => selectedSortType = i == 1 ? 'asc' : 'desc'),
          ),
        ],
      ],
    );
  }

  Widget _yearChoices() {
    final maxYear = DateTime.now().year + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSegmented(
          labels: const ['One year', 'From – to'],
          selectedIndex: useYearRange ? 1 : 0,
          onChanged: (i) => setState(() {
            useYearRange = i == 1;
            if (useYearRange) selectedYear = null;
          }),
        ),
        const SizedBox(height: 12),
        if (!useYearRange)
          AnymeXPills(
            style: PillStyle.expressive,
            scrollPadding: EdgeInsets.zero,
            items: [
              for (var y = maxYear; y >= _minYear; y--)
                PillItem(
                  label: '$y',
                  isSelected: selectedYear == y,
                  onTap: () => setState(
                      () => selectedYear = selectedYear == y ? null : y),
                ),
            ],
          )
        else
          _range(
            label:
                '${yearRange.start.toInt()} – ${yearRange.end.toInt() >= maxYear ? "$maxYear+" : yearRange.end.toInt()}',
            values: yearRange,
            min: _minYear.toDouble(),
            max: maxYear.toDouble(),
            divisions: maxYear - _minYear,
            onChanged: (v) => setState(() => yearRange = v),
          ),
      ],
    );
  }

  Widget _buildGenresSection() {
    return buildFilterSectionCard(
      context,
      title: 'Genres',
      trailing: selectedGenres.isNotEmpty
          ? AnymeXText.semiBold(
              '${selectedGenres.length} chosen',
              size: 14,
              color: Theme.of(context).colorScheme.secondary,
            )
          : null,
      child: _manyChips(genres, selectedGenres),
    );
  }

  Widget _manyChips(List<String> options, List<String> chosen) {
    return AnymeXPills(
      style: PillStyle.expressive,
      wrap: true,
      scrollPadding: EdgeInsets.zero,
      items: [
        for (final option in options)
          PillItem(
            label: option,
            isSelected: chosen.contains(option),
            onTap: () => setState(() {
              if (!chosen.remove(option)) chosen.add(option);
            }),
          ),
      ],
    );
  }

  Widget _rangeChoices() {
    String upTo(double value, double max) =>
        value.toInt() >= max.toInt() ? '${max.toInt()}+' : '${value.toInt()}';
    return Column(
      children: isManga
          ? [
              _rangeToggle(
                label: context.l10n.filterByChapterCount,
                enabled: useChaptersRange,
                onToggle: (v) => setState(() => useChaptersRange = v),
                rangeLabel: context.l10n.rangeChapters(
                  chaptersRange.start.toInt().toString(),
                  upTo(chaptersRange.end, _maxChapters),
                ),
                values: chaptersRange,
                max: _maxChapters,
                onChanged: (v) => setState(() => chaptersRange = v),
              ),
              _rangeToggle(
                label: context.l10n.filterByVolumeCount,
                enabled: useVolumesRange,
                onToggle: (v) => setState(() => useVolumesRange = v),
                rangeLabel: context.l10n.rangeVolumes(
                  volumesRange.start.toInt().toString(),
                  upTo(volumesRange.end, _maxVolumes),
                ),
                values: volumesRange,
                max: _maxVolumes,
                onChanged: (v) => setState(() => volumesRange = v),
              ),
            ]
          : [
              _rangeToggle(
                label: context.l10n.filterByEpisodeCount,
                enabled: useEpisodeRange,
                onToggle: (v) => setState(() => useEpisodeRange = v),
                rangeLabel: context.l10n.rangeEps(
                  episodeRange.start.toInt().toString(),
                  upTo(episodeRange.end, _maxEpisodes),
                ),
                values: episodeRange,
                max: _maxEpisodes,
                onChanged: (v) => setState(() => episodeRange = v),
              ),
              _rangeToggle(
                label: context.l10n.filterByDurationMin,
                enabled: useDurationRange,
                onToggle: (v) => setState(() => useDurationRange = v),
                rangeLabel: context.l10n.rangeMin(
                  durationRange.start.toInt().toString(),
                  upTo(durationRange.end, _maxDuration),
                ),
                values: durationRange,
                max: _maxDuration,
                onChanged: (v) => setState(() => durationRange = v),
              ),
            ],
    );
  }

  Widget _rangeToggle({
    required String label,
    required bool enabled,
    required ValueChanged<bool> onToggle,
    required String rangeLabel,
    required RangeValues values,
    required double max,
    required ValueChanged<RangeValues> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: AnymeXText(label, size: 15, maxLines: 2)),
              Switch(value: enabled, onChanged: onToggle),
            ],
          ),
          if (enabled)
            _range(
              label: rangeLabel,
              values: values,
              min: 0,
              max: max,
              divisions: max.clamp(1, 200).toInt(),
              onChanged: onChanged,
            ),
        ],
      ),
    );
  }

  Widget _range({
    required String label,
    required RangeValues values,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<RangeValues> onChanged,
  }) {
    return Column(
      children: [
        AnymeXText.semiBold(label, size: 15),
        RangeSlider(
          values: values,
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _tagChoices() {
    final query = _tagQuery.trim().toLowerCase();
    final shown = query.isEmpty
        ? [
            ...selectedTags,
            ...allTags.where((t) => !selectedTags.contains(t)).take(35),
          ]
        : allTags
            .where((t) => t.toLowerCase().contains(query))
            .take(50)
            .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _tagSearchController,
          onChanged: (v) => setState(() => _tagQuery = v),
          decoration: filterFieldDecoration(context,
              hint: context.l10n.searchTags, search: true),
        ),
        const SizedBox(height: 12),
        _manyChips(shown, selectedTags),
      ],
    );
  }

  Widget _streamingChoices() {
    return AnymeXPills(
      style: PillStyle.expressive,
      wrap: true,
      scrollPadding: EdgeInsets.zero,
      items: _flatServiceMap.entries.map((e) {
        final ids =
            e.value is List ? (e.value as List).cast<int>() : [e.value as int];
        final isSelected = ids.any(selectedStreamingOn.contains);
        return PillItem(
          label: e.key,
          isSelected: isSelected,
          onTap: () => setState(() {
            if (isSelected) {
              selectedStreamingOn.removeWhere(ids.contains);
            } else {
              for (final id in ids) {
                if (!selectedStreamingOn.contains(id)) {
                  selectedStreamingOn.add(id);
                }
              }
            }
          }),
        );
      }).toList(),
    );
  }
}
