import 'package:anymex/utils/language.dart';
import 'package:anymex/widgets/common/look_panel.dart';
import 'package:anymex/utils/plain_error.dart';
import 'package:anymex/controllers/services/trakt/trakt_service.dart';
import 'package:anymex/controllers/services/simkl/simkl_service.dart';
import 'package:anymex/controllers/services/mangaupdates/mangaupdates_service.dart';
import 'package:anymex/controllers/services/mangabaka/mangabaka_service.dart';
import 'package:anymex/controllers/services/mal/mal_service.dart';
import 'package:anymex/controllers/services/kitsu/kitsu_service.dart';
import 'package:anymex/controllers/network/cloudflare_watch.dart';
import 'dart:async';
import 'package:anymex/widgets/common/round_button.dart';
import 'package:anymex/constants/app_look.dart';
import 'dart:convert';
import 'package:anymex/l10n/l10n_extension.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_popup_menu.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_tabbar.dart';
import 'package:anymex/controllers/service_handler/params.dart';
import 'package:anymex/controllers/service_handler/service_handler.dart';
import 'package:anymex/controllers/source/source_controller.dart';
import 'package:anymex/database/data_keys/keys.dart';
import 'package:anymex/models/Media/media.dart';
import 'package:anymex/screens/anime/details_page.dart';
import 'package:anymex/screens/manga/details_page.dart';
import 'package:anymex/screens/novel/details/details_view.dart';
import 'package:anymex/screens/extensions/ExtensionSettings/ExtensionSettings.dart';
import 'package:anymex/screens/search/widgets/extension_filter_sheet.dart';
import 'package:anymex/screens/search/widgets/inline_search_history.dart';
import 'package:anymex/screens/search/widgets/search_filter_kit.dart';
import 'package:anymex/screens/search/widgets/search_view_kit.dart';
import 'package:anymex/screens/search/widgets/search_widgets.dart';
import 'package:anymex/services/shortcuts/shortcut_action.dart';
import 'package:anymex/services/shortcuts/shortcut_service.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_bottomsheet.dart';
import 'package:anymex/screens/settings/misc/sauce_finder_view.dart';
import 'package:anymex/utils/extension_utils.dart';
import 'package:anymex/utils/function.dart';
import 'package:anymex/widgets/common/anymex_pills.dart';
import 'package:anymex/widgets/common/cloudflare_webview.dart';
import 'package:anymex/widgets/non_widgets/snackbar.dart';
import 'package:anymex/utils/logger.dart';
import 'package:anymex/utils/theme_extensions.dart';
import 'package:anymex/widgets/common/anymex_scaffold.dart';
import 'package:anymex/widgets/helper/platform_builder.dart';
import 'package:anymex/widgets/media_items/media_item.dart';
import 'package:anymex/widgets/media_items/media_peek_popup.dart';
import 'package:anymex_extension_runtime_bridge/anymex_extension_runtime_bridge.dart';
import 'package:expressive_loading_indicator/expressive_loading_indicator.dart';
import 'package:flutter/material.dart';
import 'package:anymex/widgets/common/cards/card_gate.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_image.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_search_bar.dart';
import 'package:anymex/controllers/settings/settings.dart';
import 'package:get/get.dart';
import 'package:iconsax/iconsax.dart';

enum ViewMode { grid, list }

enum SearchState { initial, loading, success, error, empty }

enum _ExtensionBrowseMode { search, popular, latest }

class ExtensionSearchItem {
  final Source source;
  final Future<List<dynamic>> future;
  int status;
  String errorMessage;
  bool isResolved;
  List<dynamic>? cachedData;
  Object? cachedError;

  ExtensionSearchItem({
    required this.source,
    required this.future,
    this.status = 1,
    this.errorMessage = '',
    this.isResolved = false,
    this.cachedData,
    this.cachedError,
  });
}

/// Starts at most [atOnce] jobs together. Zero means all of them.
class _Queue {
  final int atOnce;
  final List<void Function()> _waiting = [];
  int _running = 0;

  _Queue(this.atOnce);

  Future<T> add<T>(Future<T> Function() job) {
    if (atOnce <= 0) return Future.sync(job);
    final done = Completer<T>();
    void start() {
      _running++;
      Future.sync(job).then(done.complete, onError: done.completeError).whenComplete(() {
        _running--;
        if (_waiting.isNotEmpty) _waiting.removeAt(0)();
      });
    }

    _running < atOnce ? start() : _waiting.add(start);
    return done.future;
  }
}

class SearchPage extends StatefulWidget {
  final String searchTerm;
  final dynamic source;
  final bool isManga;
  final ItemType? type;
  final Map<String, dynamic>? initialFilters;
  final bool autoFocus;

  const SearchPage({
    super.key,
    required this.searchTerm,
    this.isManga = false,
    this.type,
    this.source,
    this.initialFilters,
    this.autoFocus = false,
  });

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> with TickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  final ServiceHandler _serviceHandler = Get.find<ServiceHandler>();
  final SourceController _sourceController = Get.find<SourceController>();
  final RxList<String> _searchedTerms = <String>[].obs;
  final ScrollController _resultsScrollController = ScrollController();

  Source? _selectedSource;
  List<ExtensionSearchItem> _extensionSearchItems = [];

  List<Media>? _searchResults;
  ViewMode _currentViewMode = ViewMode.grid;
  SearchState _searchState = SearchState.initial;
  String? _errorMessage;
  Map<String, dynamic> _activeFilters = {};
  bool isAdult = false;
  bool _isFilterPaneOpen = false;
  bool _isExtensionFilterPane = false;
  bool _isBestMatch = false;
  final ValueNotifier<bool> _showScrollToTop = ValueNotifier<bool>(false);
  ItemType? _selectedTypeOverride;
  late ServicesType _searchServiceType;
  ServicesType? _previousNonNovelService;
  int _currentPage = 1;
  bool _isLoadingMore = false;
  bool _hasMoreResults = false;
  String _lastSearchQuery = '';
  Map<String, dynamic> _lastApiFilters = {};

  _ExtensionBrowseMode _extensionBrowseMode = _ExtensionBrowseMode.search;
  List<dynamic> _extensionFilterList = [];
  List<dynamic> _extensionActiveFilters = [];
  bool _extensionFiltersLoaded = false;

  /// True while the page shows titles to look through, with nothing typed.
  bool _isFeed = false;

  /// Grows with every new search, so a slow answer to an old one is dropped.
  int _ticket = 0;

  final FocusNode _searchFocusNode = FocusNode();
  final FocusNode _shortcutFocusNode = FocusNode(debugLabel: 'SearchShortcuts');
  VoidCallback? _unregisterShortcuts;

  final Map<String, List<ExtensionSearchItem>> _allSourcesCache = {};
  final Map<String, List<Media>> _singleSourceCache = {};
  final Map<String, ({List<Media> results, bool hasMore, int page})>
      _serviceSearchCache = {};

  ItemType get effectiveType {
    if (_searchServiceType == ServicesType.simkl ||
        _searchServiceType == ServicesType.trakt) {
      return ItemType.anime;
    }
    final resolved = _selectedTypeOverride ??
        widget.type ??
        (widget.isManga ? ItemType.manga : ItemType.anime);
    if (!_searchServiceType.supportsAnime && resolved == ItemType.anime) {
      return ItemType.manga;
    }
    return resolved;
  }

  bool get isManga => _searchServiceType == ServicesType.simkl
      ? false
      : (effectiveType == ItemType.manga ||
          (effectiveType == ItemType.novel && !isExtensionMode));

  bool get isExtensionMode =>
      _searchServiceType == ServicesType.extensions ||
      _selectedSource != null ||
      (effectiveType == ItemType.novel &&
          _searchServiceType != ServicesType.mangabaka &&
          _searchServiceType != ServicesType.mangaupdates &&
          _searchServiceType != ServicesType.anilist &&
          _searchServiceType != ServicesType.kitsu);

  bool get _canOpenServiceFilters =>
      !isExtensionMode &&
      (_searchServiceType == ServicesType.anilist ||
          _searchServiceType == ServicesType.mal);

  @override
  void initState() {
    super.initState();
    _unregisterShortcuts = ShortcutService.maybe?.registerHandlers({
      'search.cycleMediaType': _cycleSearchMediaType,
      'search.cycleService': _cycleSearchService,
      'search.openFilters': _openSearchFilters,
    });
    isAdult = General.hideAdultContent.get(true)
        ? false
        : General.searchIsAdult.get(false);
    _selectedSource = widget.source is Source ? widget.source as Source : null;
    final initialType =
        widget.type ?? (widget.isManga ? ItemType.manga : ItemType.anime);
    if (_selectedSource != null || initialType == ItemType.novel) {
      final activeService = _serviceHandler.serviceType.value;
      if (_selectedSource == null &&
          (activeService == ServicesType.mangabaka ||
              activeService == ServicesType.mangaupdates ||
              activeService == ServicesType.anilist ||
              activeService == ServicesType.kitsu)) {
        _searchServiceType = activeService;
      } else {
        if (activeService != ServicesType.extensions) {
          _previousNonNovelService = activeService;
        }
        _searchServiceType = ServicesType.extensions;
      }
    } else {
      _searchServiceType = _serviceHandler.serviceType.value;
      if (!_searchServiceType.supportsAnime &&
          initialType == ItemType.anime) {
        _selectedTypeOverride = ItemType.manga;
      }
    }
    _initializeAnimations();
    _initializeData();

    if (_selectedSource != null) {
      _loadExtensionFilters(_selectedSource!);
    }
  }

  void _initializeAnimations() {
    _resultsScrollController.addListener(_onResultsScroll);
  }

  void _initializeData() {
    _searchController.text = widget.searchTerm;
    _searchedTerms.value = DynamicKeys.searchHistory.get<List<String>>(
      '${effectiveType.name}_${_searchServiceType.name}',
      <String>[],
    );

    if (widget.initialFilters != null) {
      _activeFilters = Map<String, dynamic>.from(widget.initialFilters!);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _performSearch(filters: _activeFilters);
      });
    } else if (widget.searchTerm.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _performSearch();
      });
    } else if (_selectedSource != null) {
      _browseSelectedSource();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _performSearch();
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.autoFocus) _searchFocusNode.requestFocus();
        _performSearch();
      });
    }
    _searchFocusNode.addListener(_onFocusChanged);
  }

  void _onFocusChanged() {
    // The recent searches show while the search box is open.
    if (mounted && _isFeed) setState(() {});
  }

  FilterConfig _resolvedFilterConfig() {
    if (_searchServiceType == ServicesType.mal) {
      return isManga ? FilterConfig.malManga : FilterConfig.malAnime;
    }
    return isManga ? FilterConfig.anilistManga : FilterConfig.anilistAnime;
  }

  void _saveHistory() {
    if (Get.isRegistered<Settings>() &&
        Get.find<Settings>().isIncognito.value) {
      return;
    }
    DynamicKeys.searchHistory.set(
      '${effectiveType.name}_${_searchServiceType.name}',
      _searchedTerms.toList(),
    );
  }

  void _onResultsScroll() {
    if (!_resultsScrollController.hasClients) return;

    final shouldShowTop = _resultsScrollController.offset > 220;
    if (shouldShowTop != _showScrollToTop.value) {
      _showScrollToTop.value = shouldShowTop;
    }

    if (_searchState != SearchState.success ||
        _searchResults == null ||
        _searchResults!.isEmpty ||
        _isLoadingMore ||
        !_hasMoreResults) {
      return;
    }

    final position = _resultsScrollController.position;
    if (position.pixels >= position.maxScrollExtent - 250) {
      _loadMoreResults();
    }
  }

  List<Media> get _displayedSearchResults {
    final results = _searchResults;
    if (results == null || results.isEmpty) return const [];
    final query = (_lastSearchQuery.isNotEmpty
            ? _lastSearchQuery
            : _searchController.text)
        .trim()
        .toLowerCase();
    if (!_isBestMatch || query.isEmpty) return results;

    final indexed = results.asMap().entries.toList();
    indexed.sort((a, b) {
      final scoreCmp = _bestMatchScore(b.value, query)
          .compareTo(_bestMatchScore(a.value, query));
      return scoreCmp != 0 ? scoreCmp : a.key.compareTo(b.key);
    });
    return indexed.map((e) => e.value).toList();
  }

  int _bestMatchScore(Media media, String query) {
    final candidates = [
      media.title,
      media.romajiTitle,
      media.englishTitle ?? '',
      media.nativeTitle ?? '',
    ].map((t) => t.trim().toLowerCase()).where((t) => t.isNotEmpty && t != '?');

    final tokens =
        query.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    int best = 0;

    for (final title in candidates) {
      int score = 0;
      if (title == query) {
        score = 10000;
      } else if (title.startsWith(query)) {
        score = 7500 - (title.length - query.length).clamp(0, 500);
      } else if (title.contains(query)) {
        final idx = title.indexOf(query);
        score = 5000 - idx * 10 - (title.length - query.length).clamp(0, 300);
      } else if (tokens.isNotEmpty) {
        int matched = 0;
        for (final token in tokens) {
          if (title.contains(token)) matched++;
        }
        if (matched > 0) {
          score = (matched * 1000 ~/ tokens.length) -
              (title.length - query.length).abs().clamp(0, 200);
        }
      }
      if (score > best) best = score;
    }
    return best;
  }

  String _mediaKey(Media media) {
    final rawId = media.id.toString();
    return '${media.serviceType.name}|$rawId';
  }

  String _buildSearchCacheKey(
    String query,
    Map<String, dynamic> apiFilters,
  ) {
    final sortedFilters = Map.fromEntries(
      apiFilters.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
    );
    return '${_searchServiceType.name}|${effectiveType.name}|${query.trim().toLowerCase()}|$isAdult|${jsonEncode(sortedFilters)}';
  }

  Map<String, dynamic> _buildApiFilters(String searchQuery) {
    final apiFilters = Map<String, dynamic>.from(_activeFilters);
    if (apiFilters['sort'] == null && searchQuery.isEmpty) {
      apiFilters['sort'] = ['POPULARITY_DESC'];
    }
    return apiFilters;
  }

  Future<void> _performSearch({
    String? query,
    Map<String, dynamic>? filters,
  }) async {
    if (filters != null) {
      filters = Map<String, dynamic>.from(filters)
        ..removeWhere((key, value) => value == null);
    }

    final searchQuery = query ?? _searchController.text.trim();

    Map<String, dynamic> currentFilters = filters ?? _activeFilters;
    bool hasActiveContent = currentFilters.isNotEmpty;
    bool hasActiveExtFilters =
        isExtensionMode && _extensionActiveFilters.isNotEmpty;

    if ((searchQuery.isNotEmpty || hasActiveExtFilters) &&
        isExtensionMode &&
        _selectedSource != null) {
      _extensionBrowseMode = _ExtensionBrowseMode.search;
    }

    final isExtBrowse = isExtensionMode &&
        _selectedSource != null &&
        _extensionBrowseMode != _ExtensionBrowseMode.search;

    if (searchQuery.isEmpty &&
        !hasActiveContent &&
        !isExtBrowse &&
        !hasActiveExtFilters) {
      await _showFeed();
      return;
    }

    final ticket = ++_ticket;

    setState(() {
      _isFeed = false;
      _searchState = SearchState.loading;
      _errorMessage = null;
      _currentPage = 1;
      _isLoadingMore = false;
      _hasMoreResults = true;
      if (filters != null) {
        _activeFilters = Map<String, dynamic>.from(filters);
      }
    });

    if (searchQuery.isNotEmpty && !_searchedTerms.contains(searchQuery)) {
      _searchedTerms.add(searchQuery);
      _saveHistory();
    }

    if (isExtensionMode) {
      if (_selectedSource != null) {
        if (_extensionBrowseMode == _ExtensionBrowseMode.popular) {
          await _performPopularBrowse();
        } else if (_extensionBrowseMode == _ExtensionBrowseMode.latest) {
          await _performLatestBrowse();
        } else {
          await _performSingleSourceSearch(searchQuery);
        }
      } else {
        _performAllSourcesSearch(searchQuery);
      }
      return;
    }

    final apiFilters = _buildApiFilters(searchQuery);
    final cacheKey = _buildSearchCacheKey(searchQuery, apiFilters);
    final cached = _serviceSearchCache[cacheKey];
    if (cached != null) {
      setState(() {
        _searchResults = List<Media>.from(cached.results);
        _currentPage = cached.page;
        _hasMoreResults = cached.hasMore;
        _isLoadingMore = false;
        _lastSearchQuery = searchQuery;
        _lastApiFilters = Map<String, dynamic>.from(apiFilters);
        _searchState =
            cached.results.isEmpty ? SearchState.empty : SearchState.success;
      });
      if (_resultsScrollController.hasClients) {
        _resultsScrollController.jumpTo(0);
      }
      return;
    }

    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted || ticket != _ticket) return;

    try {
      final effectiveFilters = Map<String, dynamic>.from(apiFilters);
      if (effectiveType == ItemType.novel) {
        if (_searchServiceType == ServicesType.mangabaka) {
          effectiveFilters['type'] = const ['novel'];
        } else if (_searchServiceType == ServicesType.mangaupdates) {
          effectiveFilters['type'] = const ['Novel'];
        } else if (_searchServiceType == ServicesType.anilist) {
          effectiveFilters['format_in'] = const ['NOVEL'];
        } else if (_searchServiceType == ServicesType.kitsu) {
          effectiveFilters['subtype'] = 'novel';
        }
      }
      final results = (await _searchServiceType.service.search(SearchParams(
            query: searchQuery,
            isManga: isManga,
            filters: effectiveFilters.isNotEmpty ? effectiveFilters : null,
            args: isAdult,
            page: 1,
          ))) ??
          [];
      if (!mounted || ticket != _ticket) return;

      final uniqueResults = <Media>[];
      final seen = <String>{};
      for (final item in results) {
        final key = _mediaKey(item);
        if (seen.add(key)) {
          uniqueResults.add(item);
        }
      }

      _serviceSearchCache[cacheKey] = (
        results: List<Media>.from(uniqueResults),
        hasMore: uniqueResults.isNotEmpty,
        page: 1,
      );

      setState(() {
        _searchResults = uniqueResults;
        _currentPage = 1;
        _hasMoreResults = uniqueResults.isNotEmpty;
        _lastSearchQuery = searchQuery;
        _lastApiFilters = Map<String, dynamic>.from(apiFilters);
        _searchState =
            uniqueResults.isEmpty ? SearchState.empty : SearchState.success;
      });

      if (_resultsScrollController.hasClients) {
        _resultsScrollController.jumpTo(0);
      }
    } catch (e) {
      if (!mounted || ticket != _ticket) return;
      setState(() {
        _searchState = SearchState.error;
        _errorMessage = _getErrorMessage(e);
        _isLoadingMore = false;
        _hasMoreResults = false;
      });
      Logger.i('Search failed: $e');
    }
  }

  Future<void> _performSingleSourceSearch(String searchQuery) async {
    final ticket = _ticket;
    final queryKey = searchQuery.toLowerCase().trim();
    final filterKey = _extensionActiveFilters.hashCode.toString();
    final cacheKey = '${_selectedSource!.id}|$queryKey|$filterKey';

    if (_singleSourceCache.containsKey(cacheKey)) {
      final cachedList = _singleSourceCache[cacheKey]!;
      setState(() {
        _searchResults = List<Media>.from(cachedList);
        _currentPage = 1;
        _hasMoreResults = cachedList.isNotEmpty;
        _lastSearchQuery = searchQuery;
        _searchState =
            cachedList.isEmpty ? SearchState.empty : SearchState.success;
      });
      if (_resultsScrollController.hasClients) {
        _resultsScrollController.jumpTo(0);
      }
      return;
    }

    if (_extensionActiveFilters.isEmpty &&
        _allSourcesCache.containsKey(queryKey)) {
      final allItems = _allSourcesCache[queryKey]!;
      final match = allItems.firstWhereOrNull((e) =>
          e.source.id == _selectedSource!.id && e.cachedError == null);
      if (match != null) {
        try {
          final rawList = await match.future;
          if (!mounted || ticket != _ticket) return;
          final mediaList = rawList
              .map((e) => Media.froXMedia(e, effectiveType)
                ..sourceId = _selectedSource!.id
                ..sourceName = _selectedSource!.name)
              .toList();
          _singleSourceCache[cacheKey] = mediaList;
          setState(() {
            _searchResults = List<Media>.from(mediaList);
            _currentPage = 1;
            _hasMoreResults = mediaList.isNotEmpty;
            _lastSearchQuery = searchQuery;
            _searchState =
                mediaList.isEmpty ? SearchState.empty : SearchState.success;
          });
          if (_resultsScrollController.hasClients) {
            _resultsScrollController.jumpTo(0);
          }
          return;
        } catch (_) {}
      }
    }

    try {
      final res = await _selectedSource!.methods
          .search(searchQuery, 1, _extensionActiveFilters)
          .timeout(_patience(_selectedSource!));
      final rawList = res.list;
      if (!mounted || ticket != _ticket) return;

      final mediaList = rawList
          .map((e) => Media.froXMedia(e, effectiveType)
            ..sourceId = _selectedSource!.id
            ..sourceName = _selectedSource!.name)
          .toList();
      _singleSourceCache[cacheKey] = mediaList;

      setState(() {
        _searchResults = mediaList;
        _currentPage = 1;
        _hasMoreResults = mediaList.isNotEmpty;
        _lastSearchQuery = searchQuery;
        _searchState =
            mediaList.isEmpty ? SearchState.empty : SearchState.success;
      });

      if (_resultsScrollController.hasClients) {
        _resultsScrollController.jumpTo(0);
      }
    } catch (e) {
      if (!mounted || ticket != _ticket) return;
      setState(() {
        _searchState = SearchState.error;
        _errorMessage = plainError(e);
        _hasMoreResults = false;
      });
    }
  }

  Future<void> _performPopularBrowse() async {
    final ticket = _ticket;
    try {
      final pages = await _selectedSource!.methods.getPopular(1).timeout(_patience(_selectedSource!));
      if (!mounted || ticket != _ticket) return;
      final mediaList = pages.list
          .map((e) => Media.froXMedia(e, effectiveType)
            ..sourceId = _selectedSource!.id
            ..sourceName = _selectedSource!.name)
          .toList();
      setState(() {
        _searchResults = mediaList;
        _currentPage = 1;
        _hasMoreResults = mediaList.isNotEmpty;
        _lastSearchQuery = '';
        _searchState =
            mediaList.isEmpty ? SearchState.empty : SearchState.success;
      });
      if (_resultsScrollController.hasClients) {
        _resultsScrollController.jumpTo(0);
      }
    } catch (e) {
      if (!mounted || ticket != _ticket) return;
      setState(() {
        _searchState = SearchState.error;
        _errorMessage = plainError(e);
        _hasMoreResults = false;
      });
    }
  }

  Future<void> _performLatestBrowse() async {
    final ticket = _ticket;
    try {
      final pages = await _selectedSource!.methods.getLatestUpdates(1).timeout(_patience(_selectedSource!));
      if (!mounted || ticket != _ticket) return;
      final mediaList = pages.list
          .map((e) => Media.froXMedia(e, effectiveType)
            ..sourceId = _selectedSource!.id
            ..sourceName = _selectedSource!.name)
          .toList();
      setState(() {
        _searchResults = mediaList;
        _currentPage = 1;
        _hasMoreResults = mediaList.isNotEmpty;
        _lastSearchQuery = '';
        _searchState =
            mediaList.isEmpty ? SearchState.empty : SearchState.success;
      });
      if (_resultsScrollController.hasClients) {
        _resultsScrollController.jumpTo(0);
      }
    } catch (e) {
      if (!mounted || ticket != _ticket) return;
      setState(() {
        _searchState = SearchState.error;
        _errorMessage = plainError(e);
        _hasMoreResults = false;
      });
    }
  }

  Future<void> _loadExtensionFilters(Source source) async {
    if (_extensionFiltersLoaded) return;
    try {
      final filters = await source.methods.getFilterList();
      if (!mounted) return;
      setState(() {
        _extensionFilterList = filters;
        _extensionFiltersLoaded = true;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _extensionFiltersLoaded = true);
      }
    }
  }

  void _showExtensionFilterSheet() {
    if (_extensionFilterList.isEmpty) return;
    if (isFilterDesktop(context)) {
      setState(() {
        _isExtensionFilterPane = true;
        _isFilterPaneOpen = true;
      });
      return;
    }
    AnymeXSheet(
      showDragHandle: true,
      customWidget: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.74,
        child: ExtensionFilterSheet(
          filterList: _extensionFilterList,
          activeFilters: List.from(_extensionActiveFilters),
          onReset: _resetExtensionFilters,
          onApply: _applyExtensionFilters,
          isInSheet: true,
          onClose: () => Navigator.pop(context),
        ),
      ),
    ).show(context);
  }

  Future<List<dynamic>> _resetExtensionFilters() async {
    final fresh = await _selectedSource!.methods.getFilterList();
    if (mounted) {
      setState(() {
        _extensionFilterList = fresh;
      });
    }
    return fresh;
  }

  void _applyExtensionFilters(List<dynamic> applied) {
    setState(() {
      _extensionActiveFilters = applied;
      _singleSourceCache.clear();
      if (applied.isNotEmpty) {
        _extensionBrowseMode = _ExtensionBrowseMode.search;
      }
    });
    _performSearch();
  }

  /// How long an extension may take. The Java based ones are slower.
  static Duration _patience(Source source) =>
      (source.managerId ?? '').endsWith('-desktop')
          ? const Duration(seconds: 45)
          : const Duration(seconds: 20);

  /// Sora extensions can only search, they have no list of popular titles.
  static bool _isSearchOnly(Source source) => source.managerId == 'sora';

  static bool _hasLatest(Source source) =>
      source.supportsLatest == true ||
      const {'mangayomi', 'lnreader'}.contains(source.managerId);

  Future<List<dynamic>> _searchIn(Source source, String query) => source.methods
      .search(query, 1, [])
      .timeout(_patience(source))
      .then<List<dynamic>>((res) => res.list);

  Future<List<dynamic>> _popularIn(Source source) => source.methods
      .getPopular(1)
      .timeout(_patience(source))
      .then<List<dynamic>>((res) => res.list);

  void _performAllSourcesSearch(String searchQuery) {
    final key = '${effectiveType.name}|${searchQuery.toLowerCase().trim()}';
    _showSourceRows(
      key,
      searchQuery,
      (source) => _searchIn(source, searchQuery),
    );
  }

  /// One row per installed extension. Rows that failed or found nothing the
  /// last time are asked again.
  void _showSourceRows(
    String key,
    String query,
    Future<List<dynamic>> Function(Source source) load, {
    int atOnce = 0,
  }) {
    final before = _allSourcesCache[key] ?? const <ExtensionSearchItem>[];
    final queue = _Queue(atOnce);
    final items = <ExtensionSearchItem>[
      for (final source in effectiveType.extensions)
        before.firstWhereOrNull((item) =>
                item.source.id == source.id &&
                !(item.isResolved &&
                    (item.cachedError != null ||
                        (item.cachedData?.isEmpty ?? true)))) ??
            ExtensionSearchItem(
              source: source,
              // A row further down may not listen yet when this fails.
              future: queue.add(() => load(source))..ignore(),
            ),
    ];

    CloudflareWatch.shown = {
      for (final item in items) CloudflareWatch.hostOf(item.source.baseUrl),
    };
    _allSourcesCache[key] = items;
    setState(() {
      _extensionSearchItems = List<ExtensionSearchItem>.from(items);
      _lastSearchQuery = query;
      _searchState = items.isEmpty ? SearchState.empty : SearchState.success;
    });
  }

  /// Titles to look through before anything is typed.
  Future<void> _showFeed() async {
    final ticket = ++_ticket;
    setState(() {
      _isFeed = true;
      _searchState = SearchState.loading;
      _searchResults = null;
      _activeFilters = {};
      _errorMessage = null;
      _currentPage = 1;
      _isLoadingMore = false;
      _hasMoreResults = false;
      _lastSearchQuery = '';
      _lastApiFilters = {};
      _extensionSearchItems = [];
    });

    if (isExtensionMode) {
      if (_selectedSource != null) {
        // Only for extensions that can't list anything by themselves.
        setState(() => _searchState = SearchState.initial);
        return;
      }
      _showSourceRows(
        '${effectiveType.name}|popular titles',
        '',
        (source) => _isSearchOnly(source)
            ? Future.value(const <dynamic>[])
            : _popularIn(source),
        atOnce: 4,
      );
      return;
    }

    try {
      var results = <Media>[];
      var filters = <String, dynamic>{};
      if (_searchServiceType == ServicesType.anilist) {
        filters = _buildApiFilters('');
        final key = _buildSearchCacheKey('', filters);
        final known = _serviceSearchCache[key];
        if (known != null && known.results.isNotEmpty) {
          results = List<Media>.from(known.results);
          _currentPage = known.page;
        } else {
          results = List<Media>.from(
            await _searchServiceType.service.search(SearchParams(
              query: '',
              isManga: isManga,
              filters: {
                ...filters,
                if (effectiveType == ItemType.novel)
                  'format_in': const ['NOVEL'],
              },
              args: false,
              page: 1,
            )),
          );
          if (results.isNotEmpty) {
            _serviceSearchCache[key] = (
              results: List<Media>.from(results),
              hasMore: true,
              page: 1,
            );
          }
        }
      } else {
        results = _serviceFeed();
        if (results.isEmpty) {
          await _searchServiceType.service
              .fetchHomePage()
              .timeout(const Duration(seconds: 25));
          if (!mounted || ticket != _ticket) return;
          results = _serviceFeed();
        }
      }
      if (!mounted || ticket != _ticket) return;
      final seen = <String>{};
      results = results.where((media) => seen.add(_mediaKey(media))).toList();
      setState(() {
        _searchResults = results;
        _lastApiFilters = filters;
        _hasMoreResults =
            _searchServiceType == ServicesType.anilist && results.isNotEmpty;
        _searchState =
            results.isEmpty ? SearchState.initial : SearchState.success;
      });
    } catch (e) {
      Logger.i('Could not load titles for the search page: $e');
      if (!mounted || ticket != _ticket) return;
      setState(() {
        _searchState = SearchState.error;
        _errorMessage = plainError(e);
      });
    }
  }

  /// The lists that the chosen account type also shows on its own pages.
  List<Media> _serviceFeed() {
    final type = effectiveType;
    switch (_searchServiceType) {
      case ServicesType.mal:
        final mal = Get.find<MalService>();
        return type == ItemType.anime
            ? [...mal.popularAnimes, ...mal.trendingAnimes, ...mal.topAnimes]
            : [...mal.trendingManga, ...mal.topManga];
      case ServicesType.simkl:
        final simkl = Get.find<SimklService>();
        return [...simkl.trendingMovies, ...simkl.trendingSeries];
      case ServicesType.trakt:
        final trakt = Get.find<TraktService>();
        return [
          ...trakt.trendingMovies,
          ...trakt.trendingShows,
          ...trakt.popularMovies,
          ...trakt.popularShows,
        ];
      case ServicesType.kitsu:
        final kitsu = Get.find<KitsuService>();
        return switch (type) {
          ItemType.anime => [
              ...kitsu.popularAnime,
              ...kitsu.trendingAnime,
              ...kitsu.topRatedAnime,
            ],
          ItemType.manga => [
              ...kitsu.popularManga,
              ...kitsu.trendingManga,
              ...kitsu.topRatedManga,
            ],
          ItemType.novel => [...kitsu.popularNovels, ...kitsu.topRatedNovels],
        };
      case ServicesType.mangabaka:
        final baka = Get.find<MangaBakaService>();
        return type == ItemType.novel
            ? [
                ...baka.popularNovels,
                ...baka.trendingNovels,
                ...baka.topRatedNovels,
              ]
            : [
                ...baka.popularManga,
                ...baka.trendingManga,
                ...baka.topRatedManga,
              ];
      case ServicesType.mangaupdates:
        final updates = Get.find<MangaUpdatesService>();
        return type == ItemType.novel
            ? [...updates.popularNovels, ...updates.topNovels]
            : [
                ...updates.popularManga,
                ...updates.topManga,
                ...updates.newestManga,
              ];
      default:
        return const [];
    }
  }

  /// What a page of one extension opens with.
  void _browseSelectedSource() {
    final source = _selectedSource;
    _extensionBrowseMode = source == null || _isSearchOnly(source)
        ? _ExtensionBrowseMode.search
        : _ExtensionBrowseMode.popular;
  }

  /// Lets the person pass a site's check, then asks the site again.
  Future<void> _verifySource(Source source) async {
    final address = source.baseUrl;
    if (address == null || address.isEmpty) return;
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => CloudflareBypassWebView(url: address)),
    );
    if (done == true && mounted) await _performSearch();
  }

  Future<void> _loadMoreResults() async {
    if (_isLoadingMore ||
        !_hasMoreResults ||
        _searchResults == null ||
        _searchResults!.isEmpty) {
      return;
    }

    setState(() {
      _isLoadingMore = true;
    });

    final nextPage = _currentPage + 1;
    final ticket = _ticket;

    try {
      List<Media> results = [];
      if (_selectedSource != null) {
        if (_extensionBrowseMode == _ExtensionBrowseMode.popular) {
          final pages = await _selectedSource!.methods.getPopular(nextPage);
          results = pages.list
              .map((e) => Media.froXMedia(e, effectiveType)
                ..sourceId = _selectedSource!.id
                ..sourceName = _selectedSource!.name)
              .toList();
        } else if (_extensionBrowseMode == _ExtensionBrowseMode.latest) {
          final pages =
              await _selectedSource!.methods.getLatestUpdates(nextPage);
          results = pages.list
              .map((e) => Media.froXMedia(e, effectiveType)
                ..sourceId = _selectedSource!.id
                ..sourceName = _selectedSource!.name)
              .toList();
        } else {
          final res = await _selectedSource!.methods
              .search(_lastSearchQuery, nextPage, _extensionActiveFilters);
          results = res.list
              .map((e) => Media.froXMedia(e, effectiveType)
                ..sourceId = _selectedSource!.id
                ..sourceName = _selectedSource!.name)
              .toList();
        }
      } else {
        final effectiveFilters = Map<String, dynamic>.from(_lastApiFilters);
        if (effectiveType == ItemType.novel) {
          if (_searchServiceType == ServicesType.mangabaka) {
            effectiveFilters['type'] = const ['novel'];
          } else if (_searchServiceType == ServicesType.mangaupdates) {
            effectiveFilters['type'] = const ['Novel'];
          } else if (_searchServiceType == ServicesType.anilist) {
            effectiveFilters['format_in'] = const ['NOVEL'];
          } else if (_searchServiceType == ServicesType.kitsu) {
            effectiveFilters['subtype'] = 'novel';
          }
        }
        results = (await _searchServiceType.service.search(SearchParams(
              query: _lastSearchQuery,
              isManga: isManga,
              filters: effectiveFilters.isNotEmpty ? effectiveFilters : null,
              args: isAdult,
              page: nextPage,
            ))) ??
            [];
      }

      if (!mounted || ticket != _ticket) return;

      if (results.isEmpty) {
        setState(() {
          _hasMoreResults = false;
        });
        return;
      }

      final existingKeys = _searchResults!.map(_mediaKey).toSet();
      final newItems = <Media>[];

      for (final item in results) {
        final key = _mediaKey(item);
        if (existingKeys.add(key)) {
          newItems.add(item);
        }
      }

      setState(() {
        if (newItems.isEmpty) {
          _hasMoreResults = false;
        } else {
          _searchResults!.addAll(newItems);
          _currentPage = nextPage;
        }
      });
      if (!isExtensionMode) {
        final cacheKey =
            _buildSearchCacheKey(_lastSearchQuery, _lastApiFilters);
        _serviceSearchCache[cacheKey] = (
          results: List<Media>.from(_searchResults!),
          hasMore: _hasMoreResults,
          page: _currentPage,
        );
      }
    } catch (e) {
      Logger.i('Failed to load more search results: $e');
      if (!mounted || ticket != _ticket) return;
      setState(() {
        _hasMoreResults = false;
      });
    } finally {
      if (mounted && ticket == _ticket) {
        setState(() {
          _isLoadingMore = false;
        });
      }
    }
  }

  String _getErrorMessage(dynamic error) {
    if (error.toString().contains('network') ||
        error.toString().contains('connection')) {
      return 'Network error. Please check your connection.';
    } else if (error.toString().contains('timeout')) {
      return context.l10n.searchTimedOut;
    } else if (error.toString().contains('404')) {
      return context.l10n.serviceNotAvailable;
    } else {
      return context.l10n.somethingWentWrongTryAgain;
    }
  }

  @override
  void dispose() {
    CloudflareWatch.shown = {};
    _unregisterShortcuts?.call();
    _resultsScrollController
      ..removeListener(_onResultsScroll)
      ..dispose();
    _showScrollToTop.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _shortcutFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _shortcutFocusNode,
      autofocus: !widget.autoFocus,
      onKeyEvent: (_, event) =>
          ShortcutService.maybe?.handle(event, ShortcutScope.mediaSearch) ??
          KeyEventResult.ignored,
      child: AnymeXScaffold(
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_isSourcePage) _sourceHeader(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Row(
                      children: [
                        if (!_isSourcePage &&
                            Navigator.of(context).canPop()) ...[
                          const RoundBackButton(),
                          const SizedBox(width: 10),
                        ],
                        Expanded(child: _buildModernSearchBar()),
                        if (_isSourcePage &&
                            _extensionFilterList.isNotEmpty) ...[
                          const SizedBox(width: 10),
                          _sourceFilterButton(),
                        ],
                      ],
                    ),
                  ),
                  _buildControlsSection(),
                  const SizedBox(height: 6),
                  Expanded(child: _buildMainContent()),
                ],
              ),
            ),
            if (!_isFilterPaneOpen)
              ValueListenableBuilder<bool>(
                valueListenable: _showScrollToTop,
                builder: (context, showTop, _) => Positioned(
                  right: 16,
                  bottom: MediaQuery.paddingOf(context).bottom + 16,
                  child: IgnorePointer(
                    ignoring: !showTop,
                    child: AnimatedOpacity(
                      opacity: showTop ? 1 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: LookGlass(
                        borderRadius: BorderRadius.circular(24),
                        blur: showTop,
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: IconButton(
                            tooltip: 'Scroll to top',
                            icon: const Icon(Icons.arrow_upward_rounded,
                                size: 22),
                            onPressed: () {
                              if (_resultsScrollController.hasClients) {
                                _resultsScrollController.animateTo(
                                  0,
                                  duration: const Duration(milliseconds: 350),
                                  curve: Curves.easeOutCubic,
                                );
                              }
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            FilterSidePane(
              isOpen: _isFilterPaneOpen,
              onClose: () => setState(() => _isFilterPaneOpen = false),
              child: _buildFilterPaneContent(),
            ),
          ],
        )));
  }

  Widget _buildFilterPaneContent() {
    if (!_isFilterPaneOpen) return const SizedBox.shrink();
    if (_isExtensionFilterPane && _extensionFilterList.isNotEmpty) {
      return ExtensionFilterSheet(
        filterList: _extensionFilterList,
        activeFilters: List.from(_extensionActiveFilters),
        onReset: _resetExtensionFilters,
        onApply: _applyExtensionFilters,
        onClose: () => setState(() => _isFilterPaneOpen = false),
      );
    }
    return SearchFilterSheet(
      onApplyFilter: (filters) => _performSearch(filters: filters),
      currentFilters: _activeFilters,
      mediaType: isManga ? 'manga' : 'anime',
      config: _resolvedFilterConfig(),
      onClose: () => setState(() => _isFilterPaneOpen = false),
    );
  }

  int _countActiveFilters() {
    int count = 0;
    _activeFilters.forEach((key, value) {
      if (key == 'isLicensed' || value == null) return;
      if (value is List) {
        if (value.isNotEmpty) count += value.length;
      } else {
        count++;
      }
    });
    return count;
  }

  void _switchMediaType(ItemType nextType) {
    if (effectiveType == nextType) return;
    setState(() {
      _selectedTypeOverride = nextType;
      if (nextType == ItemType.novel) {
        if (_searchServiceType != ServicesType.mangabaka &&
            _searchServiceType != ServicesType.mangaupdates &&
            _searchServiceType != ServicesType.anilist &&
            _searchServiceType != ServicesType.kitsu) {
          if (_searchServiceType != ServicesType.extensions) {
            _previousNonNovelService = _searchServiceType;
          }
          _searchServiceType = ServicesType.extensions;
        }
      } else if (_previousNonNovelService != null) {
        _searchServiceType = _previousNonNovelService!;
        _previousNonNovelService = null;
      }
      if (nextType == ItemType.manga &&
          _searchServiceType == ServicesType.simkl) {
        _searchServiceType = ServicesType.anilist;
      }
      _selectedSource = null;
      _searchResults = null;
      _extensionSearchItems.clear();
      _searchState = SearchState.initial;
      _currentPage = 1;
      _hasMoreResults = false;
      _isLoadingMore = false;
      _activeFilters.clear();
      _extensionActiveFilters.clear();
      _extensionFilterList.clear();
      _extensionFiltersLoaded = false;
      _showScrollToTop.value = false;
      _searchedTerms.value = DynamicKeys.searchHistory.get<List<String>>(
        '${nextType.name}_${_searchServiceType.name}',
        <String>[],
      );
    });
    _performSearch(query: _searchController.text.trim());
  }

  void _switchSearchService(ServicesType nextService) {
    if (_searchServiceType == nextService) return;
    setState(() {
      _searchServiceType = nextService;
      if (nextService != ServicesType.extensions &&
          nextService != ServicesType.mangabaka &&
          nextService != ServicesType.mangaupdates &&
          nextService != ServicesType.anilist &&
          nextService != ServicesType.kitsu) {
        _previousNonNovelService = null;
        if (effectiveType == ItemType.novel) {
          _selectedTypeOverride = ItemType.anime;
        }
      }
      if (nextService == ServicesType.simkl ||
          nextService == ServicesType.trakt) {
        _selectedTypeOverride = ItemType.anime;
      } else if (!nextService.supportsAnime &&
          effectiveType == ItemType.anime) {
        _selectedTypeOverride = ItemType.manga;
      }
      _selectedSource = null;
      _searchResults = null;
      _extensionSearchItems.clear();
      _searchState = SearchState.initial;
      _currentPage = 1;
      _hasMoreResults = false;
      _isLoadingMore = false;
      _activeFilters.clear();
      _extensionActiveFilters.clear();
      _extensionFilterList.clear();
      _extensionFiltersLoaded = false;
      _showScrollToTop.value = false;
      _searchedTerms.value = DynamicKeys.searchHistory.get<List<String>>(
        '${effectiveType.name}_${_searchServiceType.name}',
        <String>[],
      );
    });
    _performSearch(query: _searchController.text.trim());
  }

  void _cycleSearchMediaType() {
    final types = !_searchServiceType.supportsAnime
        ? const [ItemType.manga, ItemType.novel]
        : (!_searchServiceType.supportsManga
            ? const [ItemType.anime]
            : ItemType.values);
    final index = types.indexOf(effectiveType);
    if (index == -1 || types.length < 2) return;
    _switchMediaType(types[(index + 1) % types.length]);
  }

  void _cycleSearchService() {
    final availableServices = ServicesType.values.where((service) {
      return switch (effectiveType) {
        ItemType.anime => service.supportsAnime,
        ItemType.manga => service.supportsManga,
        ItemType.novel => service.supportsNovel,
      };
    }).toList();
    if (availableServices.length < 2) return;
    final index = availableServices.indexOf(_searchServiceType);
    final nextIndex = index < 0 ? 0 : (index + 1) % availableServices.length;
    _switchSearchService(availableServices[nextIndex]);
  }

  /// A page that shows one extension only.
  bool get _isSourcePage => widget.source is Source && _selectedSource != null;

  /// One extension on a page of its own. Going back leaves this page as it
  /// was, at the same place.
  void _openSource(Source source) {
    _searchFocusNode.unfocus();
    _sourceController.setActiveSource(source);
    navigate(() => SearchPage(
          searchTerm: _isFeed ? '' : _lastSearchQuery,
          source: source,
          type: effectiveType,
          isManga: effectiveType == ItemType.manga,
        )).then((_) {
      // The page that was just left has its own list of sites to watch.
      CloudflareWatch.shown = {
        for (final item in _extensionSearchItems)
          CloudflareWatch.hostOf(item.source.baseUrl),
      };
    });
  }

  static String _appOf(Source source) {
    final id = (source.managerId ?? '').split('-').first;
    return switch (id) {
      '' => '',
      'cloudstream' => 'CloudStream',
      'lnreader' => 'LNReader',
      _ => id[0].toUpperCase() + id.substring(1),
    };
  }

  Widget _sourceHeader() {
    final source = _selectedSource!;
    final icon = source.iconUrl ?? '';
    final about = [
      _appOf(source),
      extensionLanguageName(source.lang),
    ].where((t) => t.trim().isNotEmpty && t != 'Unknown').join(' • ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 10, 2),
      child: Row(
        children: [
          const RoundBackButton(),
          const SizedBox(width: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: icon.isNotEmpty
                ? AnymeXImage(
                    imageUrl: icon, width: 40, height: 40, fit: BoxFit.cover)
                : Container(
                    width: 40,
                    height: 40,
                    color: context.lookRaised,
                    child: const Icon(Icons.extension_rounded, size: 22),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnymeXText.bold(source.name ?? '', size: 21, maxLines: 1),
                if (about.isNotEmpty)
                  AnymeXText(about,
                      size: 13, maxLines: 1, color: context.lookMuted),
              ],
            ),
          ),
          _MoreOptionsPillContent(
            src: source,
            onTap: (action) {
              if (action == 'settings') {
                navigate(() => SourcePreferenceScreen(source: source));
              } else if (source.baseUrl?.isNotEmpty ?? false) {
                navigate(() => CloudflareBypassWebView(url: source.baseUrl!));
              } else {
                snackBar(context.l10n.baseUrlNotAvailableForThis);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _sourceFilterButton() {
    final on = _extensionActiveFilters.isNotEmpty;
    return Semantics(
      button: true,
      label: context.l10n.filter,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _showExtensionFilterSheet,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: on ? AppLook.action : context.lookCard,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(Icons.tune_rounded,
              size: 22,
              color: on ? Colors.white : context.colors.onSurface),
        ),
      ),
    );
  }

  /// Popular and Latest as large words, and the grid or list switch.
  Widget _sourceTabs() {
    final source = _selectedSource!;
    void open(_ExtensionBrowseMode mode) {
      _searchFocusNode.unfocus();
      _searchController.clear();
      setState(() {
        _extensionBrowseMode = mode;
        _extensionActiveFilters = [];
      });
      _performSearch();
    }

    Widget word(String label, _ExtensionBrowseMode mode) {
      final on = _extensionBrowseMode == mode;
      return Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => open(mode),
          child: Padding(
            padding: const EdgeInsets.only(right: 22),
            child: SizedBox(
              height: 44,
              child: Center(
                child: AnymeXText.bold(
                  label,
                  size: 21,
                  color: context.colors.onSurface
                      .withValues(alpha: on ? 1 : 0.5),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 10, 0),
      child: Row(
        children: [
          if (!_isSearchOnly(source))
            word(context.l10n.popular, _ExtensionBrowseMode.popular),
          if (_hasLatest(source))
            word(context.l10n.latest, _ExtensionBrowseMode.latest),
          const Spacer(),
          _viewModeButton(),
        ],
      ),
    );
  }

  Widget _viewModeButton() {
    final isGrid = _currentViewMode == ViewMode.grid;
    return IconButton(
      tooltip: isGrid ? 'Show as list' : 'Show as grid',
      icon: Icon(
        isGrid ? Icons.view_agenda_outlined : Icons.grid_view_rounded,
        size: 21,
        color: context.colors.onSurface,
      ),
      onPressed: () => setState(() =>
          _currentViewMode = isGrid ? ViewMode.list : ViewMode.grid),
    );
  }

  void _openSearchFilters() {
    if (isExtensionMode) {
      if (_extensionFilterList.isNotEmpty) _showExtensionFilterSheet();
    } else if (_canOpenServiceFilters) {
      _showFilterBottomSheet();
    }
  }

  Widget _buildModernSearchBar() {
    final hintText = _selectedSource != null
        ? context.l10n.searchTargetEllipsis(_selectedSource!.name ?? '')
        : context.l10n
            .searchTargetEllipsis(effectiveType.name.capitalizeFirst ?? '');

    final colors = Theme.of(context).colorScheme;
    final canFilterService = _canOpenServiceFilters;
    final activeFilterCount = _countActiveFilters();

    return AnymeXSearchBar(
      controller: _searchController,
      focusNode: _searchFocusNode,
      hintText: hintText,
      onSubmitted: (query) => _performSearch(query: query),
      onClear: () {
        _showScrollToTop.value = false;
        _browseSelectedSource();
        _performSearch(query: '');
      },
      trailing: [
        if (!isExtensionMode &&
            !isManga &&
            _searchServiceType == ServicesType.anilist)
          IconButton(
            onPressed: () => navigate(() => const SauceFinderView()),
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.image_search_rounded,
              size: 18,
              color: colors.onSurface.opaque(0.7, iReallyMeanIt: true),
            ),
          ),
        if (canFilterService)
          IconButton(
            onPressed: _showFilterBottomSheet,
            visualDensity: VisualDensity.compact,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  Icons.tune_rounded,
                  size: 19,
                  color: activeFilterCount > 0
                      ? colors.primary
                      : colors.onSurface.opaque(0.7, iReallyMeanIt: true),
                ),
                if (activeFilterCount > 0)
                  Positioned(
                    top: -5,
                    right: -6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(50),
                      ),
                      child: AnymeXText.bold(
                        '$activeFilterCount',
                        size: 9,
                        color: colors.onPrimary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        if (!_isSourcePage)
          Padding(
            padding: const EdgeInsets.only(left: 2, right: 5),
            child: SearchServiceButton(
              itemType: effectiveType,
              serviceType: _searchServiceType,
              onServiceChanged: _switchSearchService,
            ),
          ),
      ],
    );
  }

  Widget _buildControlsSection() {
    final installedSources = effectiveType.extensions;

    if (isExtensionMode && _selectedSource != null) {
      return _sourceTabs();
    }

    final types = !_searchServiceType.supportsAnime
        ? const [ItemType.manga, ItemType.novel]
        : (!_searchServiceType.supportsManga
            ? const [ItemType.anime]
            : const [ItemType.anime, ItemType.manga, ItemType.novel]);

    final tabIcons = types
        .map((t) => switch (t) {
              ItemType.anime => Icons.movie_creation_outlined,
              ItemType.manga => Icons.menu_book_outlined,
              ItemType.novel => Icons.auto_stories_outlined,
            })
        .toList();
    final selectedIndex =
        types.indexOf(effectiveType).clamp(0, types.length - 1);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.source == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: AnymeXTabBar(
              selectTabs: types
                  .map((t) => (t == ItemType.anime &&
                          (_searchServiceType == ServicesType.simkl ||
                              _searchServiceType == ServicesType.trakt))
                      ? context.l10n.moviesAndSeries
                      : (t.name.capitalizeFirst ?? t.name))
                  .toList(),
              icons: tabIcons,
              selectedIndex: selectedIndex,
              onTabSelected: (index) => _switchMediaType(types[index]),
            ),
          ),
        if (isExtensionMode && installedSources.isNotEmpty)
          SizedBox(
            height: 50,
            child: ListView.separated(
              key: ValueKey('sources_${effectiveType.name}'),
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 7, 16, 5),
              itemCount: installedSources.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return AnymeXPills(
                    scrollable: false,
                    scrollPadding: EdgeInsets.zero,
                    items: [
                      PillItem(
                        label: 'All',
                        isSelected: _selectedSource == null,
                        onTap: _performSearch,
                      ),
                    ],
                  );
                }
                final src = installedSources[index - 1];
                return AnymeXPills(
                  scrollable: false,
                  scrollPadding: EdgeInsets.zero,
                  items: [
                    PillItem(
                      label:
                          src.name ?? context.l10n.srcLabel,
                      iconUrl: src.iconUrl,
                      isSelected: _selectedSource?.id == src.id,
                      onTap: () => _openSource(src),
                    ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }

  List<Widget> _buildFilterChips() {
    List<Widget> chips = [];

    final Map<dynamic, String> currentServiceMap = {};
    if (isManga) {
      SearchFilterConstants.mangaReadableOnServices.forEach((lang, services) {
        services.forEach((name, idList) {
          for (var id in idList) {
            currentServiceMap[id] = name;
          }
        });
      });
    } else {
      SearchFilterConstants.animeStreamingServices.forEach((name, id) {
        currentServiceMap[id] = name;
      });
    }

    final Set<String> skipKeys = {'isLicensed'};

    void addRangeChip(String baseKey, String label) {
      if (_activeFilters.containsKey('${baseKey}Greater') ||
          _activeFilters.containsKey('${baseKey}Lesser')) {
        skipKeys.add('${baseKey}Greater');
        skipKeys.add('${baseKey}Lesser');

        final greater = _activeFilters['${baseKey}Greater'] ?? 0;
        final lesser =
            _activeFilters['${baseKey}Lesser'] ?? context.l10n.anyLabel;

        String display;
        if (baseKey == 'year') {
          display =
              '$label: ${greater ~/ 10000} - ${lesser is int ? (lesser ~/ 10000) - 1 : lesser}';
        } else {
          display = '$label: $greater - $lesser';
        }

        chips.add(_buildFilterChip(display, () {
          setState(() {
            _activeFilters.remove('${baseKey}Greater');
            _activeFilters.remove('${baseKey}Lesser');
          });
          _performSearch(filters: _activeFilters);
        }));
      }
    }

    addRangeChip('year', 'Year');
    if (isManga) {
      addRangeChip('chapter', 'Chapters');
      addRangeChip('volume', 'Volumes');
    } else {
      addRangeChip('episode', 'Episodes');
      addRangeChip('duration', context.l10n.durationMins);
    }

    _activeFilters.forEach((key, value) {
      if (skipKeys.contains(key)) return;
      if ((key == 'genres' || key == 'tags' || key == 'licensedBy') &&
          value is List &&
          value.isNotEmpty) {
        if (key == 'licensedBy') {
          final Map<String, List<int>> groupedPlatforms = {};
          for (var item in value) {
            String name =
                currentServiceMap[item] ?? context.l10n.unknownService;
            groupedPlatforms.putIfAbsent(name, () => []).add(item as int);
          }
          groupedPlatforms.forEach((name, ids) {
            chips.add(_buildFilterChip(name, () {
              for (var id in ids) {
                _removeFilter(key, id);
              }
            }));
          });
        } else {
          for (var item in value) {
            chips.add(_buildFilterChip(
                item.toString(), () => _removeFilter(key, item)));
          }
        }
      } else if (value != null && value.toString().isNotEmpty) {
        String displayText = _formatFilterValue(key, value);
        chips.add(
            _buildFilterChip(displayText, () => _removeFilter(key, value)));
      }
    });

    return chips;
  }

  Widget _buildFilterChip(String text, VoidCallback onRemove) {
    return GestureDetector(
      onTap: onRemove,
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        constraints: const BoxConstraints(minHeight: 34),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.lookOutline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnymeXText(
              text,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: context.colors.primary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.close,
              size: 16,
              color: context.colors.primary.opaque(0.7),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainContent() {
    if (isExtensionMode && _selectedSource == null) {
      return _buildAllSourcesContent();
    }

    switch (_searchState) {
      case SearchState.initial:
        return _buildInitialState();
      case SearchState.loading:
        return _buildLoadingState();
      case SearchState.success:
        return _buildSuccessState();
      case SearchState.error:
        return _buildErrorState();
      case SearchState.empty:
        return _buildEmptyState();
    }
  }

  Widget _buildAllSourcesContent() {
    if (_extensionSearchItems.isEmpty) {
      return _buildInitialState();
    }

    final bottomPadding = MediaQuery.paddingOf(context).bottom + 96.0;
    final isFeed = _isFeed;
    final query = _lastSearchQuery;

    return ListView.builder(
      controller: _resultsScrollController,
      physics: const BouncingScrollPhysics(),
      cacheExtent: 600,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(0, 4, 0, bottomPadding),
      itemCount: _extensionSearchItems.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _recentSearches(),
          );
        }
        final item = _extensionSearchItems[index - 1];
        return SourceSearchCarousel(
          key: ObjectKey(item),
          source: item.source,
          future: item.future,
          type: effectiveType,
          isFeed: isFeed,
          onOpen: () => _openSource(item.source),
          emptyText: isFeed && _isSearchOnly(item.source)
              ? 'This extension only works with search'
              : null,
          isInitiallyResolved: item.isResolved,
          initialData: item.cachedData,
          initialError: item.cachedError,
          onResolved: (data, error) {
            item.isResolved = true;
            item.cachedData = data;
            item.cachedError = error;
          },
          onRetry: () {
            item.isResolved = false;
            item.cachedData = null;
            item.cachedError = null;
            return isFeed
                ? _popularIn(item.source)
                : _searchIn(item.source, query);
          },
        );
      },
    );
  }

  /// Recent searches, while the search box is open and still empty.
  Widget _recentSearches({bool always = false}) {
    if (!always && (!_isFeed || !_searchFocusNode.hasFocus)) {
      return const SizedBox.shrink();
    }
    return Obx(() {
      if (_searchedTerms.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: InlineSearchHistory(
          searchTerms: _searchedTerms,
          isManga: isManga,
          serviceType: _searchServiceType,
          onTermSelected: (term) {
            _searchController.text = term;
            _performSearch(query: term);
          },
          onTermFill: (term) {
            _searchController.text = term;
            _searchController.selection = TextSelection.collapsed(
              offset: term.length,
            );
            _searchFocusNode.requestFocus();
          },
          onHistoryUpdated: (updatedTerms) {
            setState(() {
              _searchedTerms.value = updatedTerms;
            });
            _saveHistory();
          },
        ),
      );
    });
  }

  Widget _buildInitialState() {
    final bottomPadding = MediaQuery.paddingOf(context).bottom + 96.0;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(16, 10, 16, bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _recentSearches(always: true),
          if (_selectedSource != null && _isSearchOnly(_selectedSource!))
            Padding(
              padding: const EdgeInsets.only(top: 40),
              child: Center(
                child: AnymeXText(
                  'This extension only works with search',
                  size: 13,
                  color: context.lookMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // Poster cards bring 6 points of air on each side themselves.
  double get _gridSide => settingsController.cardStyle == 5 ? 10 : 16;
  double get _gridGap => settingsController.cardStyle == 5 ? 0 : 10;

  Widget _buildLoadingState() {
    final isList = _currentViewMode == ViewMode.list;
    final crossAxisCount = getResponsiveValue(
      context,
      mobileValue: 3,
      desktopValue: getResponsiveCrossAxisVal(
        MediaQuery.sizeOf(context).width,
        itemWidth: 160,
      ),
    );
    final bottomPadding = MediaQuery.paddingOf(context).bottom + 96.0;

    return GridView.builder(
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomPadding),
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: isList
          ? const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 1,
              mainAxisExtent: 120,
              mainAxisSpacing: 0,
            )
          : SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: _gridGap,
              mainAxisSpacing: 12.0,
              childAspectRatio: getGridCardAspectRatio(
                context: context,
                crossAxisCount: crossAxisCount,
                spacing: _gridGap,
                padding: _gridSide * 2,
              ),
            ),
      itemCount: isList ? 6 : crossAxisCount * 3,
      itemBuilder: (context, index) =>
          buildSearchCardSkeleton(context, isList: isList),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: context.colors.error.opaque(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Iconsax.warning_2,
              size: 48,
              color: context.colors.error,
            ),
          ),
          const SizedBox(height: 24),
          AnymeXText.bold(
            context.l10n.oopsSomethingWentWrong,
            size: 18,
          ),
          const SizedBox(height: 8),
          AnymeXText.regular(
            _errorMessage ?? context.l10n.pleaseTryAgainLater,
            textAlign: TextAlign.center,
            size: 14,
            color: Theme.of(context).colorScheme.onSurface.opaque(0.7),
          ),
          const SizedBox(height: 24),
          if (_selectedSource != null)
            Obx(() => CloudflareWatch.isBlocked(_selectedSource?.baseUrl)
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TextButton.icon(
                      onPressed: () => _verifySource(_selectedSource!),
                      icon: const Icon(Icons.shield_outlined, size: 18),
                      label: const AnymeXText.semiBold('Verify', size: 14),
                    ),
                  )
                : const SizedBox.shrink()),
          ElevatedButton.icon(
            onPressed: () => _performSearch(),
            icon: Icon(Iconsax.refresh, color: context.colors.onPrimary),
            label: const AnymeXText.semiBold('Try Again', size: 14),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.colors.primary,
              foregroundColor: context.colors.onPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: const StadiumBorder(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceVariant.opaque(0.5),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Iconsax.search_normal,
              size: 48,
              color: context.colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          const AnymeXText.bold(
            'No results found',
            size: 18,
          ),
          const SizedBox(height: 8),
          AnymeXText.regular(
            context.l10n.tryAdjustingSearchFilters,
            textAlign: TextAlign.center,
            size: 14,
            color: Theme.of(context).colorScheme.onSurface.opaque(0.7),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessState() {
    return _buildSearchResults();
  }

  Widget _buildSearchResults() {
    final results = _displayedSearchResults;
    if (results.isEmpty) {
      return const SizedBox.shrink();
    }

    final isList = _currentViewMode == ViewMode.list;
    final crossAxisCount = getResponsiveValue(context,
        mobileValue: 3,
        desktopValue: getResponsiveCrossAxisVal(
            MediaQuery.sizeOf(context).width,
            itemWidth: 160));
    final loadingSkeletonCount =
        _isLoadingMore ? (isList ? 1 : crossAxisCount) : 0;
    final itemCount = results.length + loadingSkeletonCount;

    final bottomPadding = MediaQuery.paddingOf(context).bottom + 96.0;
    final colors = Theme.of(context).colorScheme;
    final displayQuery = (_lastSearchQuery.isNotEmpty
            ? _lastSearchQuery
            : _searchController.text)
        .trim();

    return CustomScrollView(
      controller: _resultsScrollController,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
                16, _isSourcePage ? 2 : 6, _isSourcePage ? 16 : 6, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _recentSearches(),
                if (!_isSourcePage || displayQuery.isNotEmpty)
                  Row(
                    children: [
                      Expanded(
                        child: AnymeXText.bold(
                          displayQuery.isNotEmpty
                              ? displayQuery
                              : context.l10n.popular,
                          size: 21,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (displayQuery.isNotEmpty ||
                          _activeFilters.isNotEmpty) ...[
                        const SizedBox(width: 10),
                        AnymeXText(
                          results.length == 1
                              ? '1 result'
                              : '${results.length} results',
                          size: 13,
                          color: context.lookMuted,
                        ),
                      ],
                      if (!_isSourcePage) _viewModeButton(),
                    ],
                  ),
                if (displayQuery.isNotEmpty || _activeFilters.isNotEmpty)
                  const SizedBox(height: 10),
                if (displayQuery.isNotEmpty || _activeFilters.isNotEmpty)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      _buildSortChip(colors),
                      ..._buildFilterChips(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(isList ? 16 : _gridSide, 8,
              isList ? 16 : _gridSide, bottomPadding),
          sliver: SliverGrid(
            gridDelegate: isList
                ? const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 1,
                    mainAxisExtent: 112,
                    mainAxisSpacing: 0,
                  )
                : SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: _gridGap,
                    mainAxisSpacing: 12.0,
                    childAspectRatio: getGridCardAspectRatio(
                      context: context,
                      crossAxisCount: crossAxisCount,
                      spacing: _gridGap,
                      padding: _gridSide * 2,
                    ),
                  ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                if (index >= results.length) {
                  return buildSearchCardSkeleton(context, isList: isList);
                }

                final media = results[index];
                return AnimationConfiguration.staggeredGrid(
                  position: index,
                  columnCount: isList ? 1 : 3,
                  child: ScaleAnimation(
                    duration: const Duration(milliseconds: 100),
                    child: isList
                        ? _buildListItem(
                            media,
                            index == 0,
                            index == results.length - 1,
                          )
                        : GridAnimeCard(
                            data: media,
                            isManga: isManga,
                            type: effectiveType,
                            variant: CardVariant.search,
                          ),
                  ),
                );
              },
              childCount: itemCount.toInt(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSortChip(ColorScheme colors) {
    return AnymeXPopupMenuButton<bool>(
      tooltip: _isBestMatch ? 'Best Match' : 'Relevance',
      title: 'Sort Results',
      onSelected: (value) {
        if (value != null && value != _isBestMatch) {
          setState(() => _isBestMatch = value);
        }
      },
      items: [
        AnymeXMenuItem<bool>(
          value: false,
          title: 'Relevance',
          subtitle: 'Default search order',
          leadingIcon: Icons.swap_vert_rounded,
          trailingIcon: !_isBestMatch ? Icons.check_rounded : null,
          color: !_isBestMatch ? colors.primary : null,
        ),
        AnymeXMenuItem<bool>(
          value: true,
          title: 'Best Match',
          subtitle: 'Local match with search term',
          leadingIcon: Icons.auto_awesome_rounded,
          trailingIcon: _isBestMatch ? Icons.check_rounded : null,
          color: _isBestMatch ? colors.primary : null,
        ),
      ],
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        constraints: const BoxConstraints(minHeight: 34),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.lookOutline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _isBestMatch
                  ? Icons.auto_awesome_rounded
                  : Icons.swap_vert_rounded,
              size: 14,
              color: colors.primary,
            ),
            const SizedBox(width: 5),
            AnymeXText.semiBold(
              _isBestMatch ? 'Best Match' : 'Relevance',
              size: 12,
              color: colors.primary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildListItem(Media media, bool isFirst, bool isLast) {
    final heroTag = '${media.id}-search-list';
    final facts = [
      if (media.seasonYear != null) '${media.seasonYear}',
      if (media.format.isNotEmpty && media.format != '?')
        media.format.replaceAll('_', ' '),
    ].join(' • ');
    final score = double.tryParse(media.rating) ?? 0;

    return GestureDetector(
      onTap: () => _navigateToDetails(media, heroTag),
      onLongPress: () {
        if (media.userStatus == null || media.userStatus!.isEmpty) {
          MediaPeekPopup.show(context, media, effectiveType, heroTag);
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: context.lookCard,
        ),
        child: Row(
          children: [
            Hero(
              tag: heroTag,
              transitionOnUserGestures: true,
              flightShuttleBuilder: AnymeXImage.heroFlightShuttleBuilder,
              child: AnymeXImage(
                width: 74,
                height: double.infinity,
                imageUrl: media.poster,
                radius: 0,
                fit: BoxFit.cover,
                fadeInDuration: Duration.zero,
                fadeOutDuration: Duration.zero,
                sourceId: media.sourceId,
                isAnime: media.mediaType == ItemType.anime,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnymeXText.semiBold(media.title, maxLines: 2, size: 14.5),
                  if (facts.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    AnymeXText(facts,
                        size: 12, maxLines: 1, color: context.lookMuted),
                  ],
                  if (score > 0) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(Icons.star_rounded,
                            size: 14, color: context.colors.tertiary),
                        const SizedBox(width: 5),
                        AnymeXText.semiBold(media.rating, size: 12.5),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded,
                size: 14, color: context.lookMuted),
            const SizedBox(width: 14),
          ],
        ),
      ),
    );
  }

  void _navigateToDetails(Media media, String heroTag) {
    if (effectiveType == ItemType.novel) {
      final novSource = _selectedSource ??
          (media.serviceType == ServicesType.extensions
              ? (_sourceController.activeNovelSource.value ??
                  _sourceController.installedNovelExtensions.firstOrNull)
              : null);
      navigateWithAnimation(() => NovelDetailsPage(
            media: media,
            tag: heroTag,
            source: novSource,
          ));
    } else if (effectiveType == ItemType.manga) {
      final mangaSource = _selectedSource ??
          (media.serviceType == ServicesType.extensions
              ? (_sourceController.activeMangaSource.value ??
                  _sourceController.installedMangaExtensions.firstOrNull)
              : null);
      navigateWithAnimation(() => MangaDetailsPage(
            media: media,
            tag: heroTag,
            source: mangaSource,
          ));
    } else {
      final animeSource = _selectedSource ??
          (media.serviceType == ServicesType.extensions
              ? (_sourceController.activeSource.value ??
                  _sourceController.installedExtensions.firstOrNull)
              : null);
      navigateWithAnimation(() => AnimeDetailsPage(
            media: media,
            tag: heroTag,
            source: animeSource,
          ));
    }
  }

  void _showFilterBottomSheet() {
    if (isFilterDesktop(context)) {
      setState(() {
        _isExtensionFilterPane = false;
        _isFilterPaneOpen = true;
      });
      return;
    }
    showFilterBottomSheet(context, (filters) {
      _performSearch(filters: filters);
    },
        currentFilters: _activeFilters,
        mediaType: isManga ? 'manga' : 'anime',
        config: _resolvedFilterConfig());
  }

  void _removeFilter(String key, dynamic value) {
    if (_activeFilters.containsKey(key)) {
      setState(() {
        if ((key == 'genres' || key == 'tags' || key == 'licensedBy') &&
            _activeFilters[key] is List) {
          List<dynamic> items = List<dynamic>.from(_activeFilters[key]);
          items.remove(value);
          if (items.isEmpty) {
            _activeFilters.remove(key);
            if (key == 'licensedBy') {
              _activeFilters.remove('isLicensed');
            }
          } else {
            _activeFilters[key] = items;
          }
        } else {
          _activeFilters.remove(key);
        }
      });
      _performSearch(filters: _activeFilters);
    }
  }

  String _formatFilterValue(String key, dynamic value) {
    switch (key) {
      case 'onList':
        if (isManga) {
          return value == true
              ? context.l10n.myMangaOnly
              : context.l10n.hideMyManga;
        }
        return value == true
            ? context.l10n.myAnimeOnly
            : context.l10n.hideMyAnime;

      case 'status':
        return value.toString();

      case 'format':
        return value.toString();

      case 'season':
        return value.toString();

      case 'sort':
        if (value is List && value.isNotEmpty) {
          return SearchFilterConstants.formatSort(value.first.toString());
        }
        return SearchFilterConstants.formatSort(value.toString());

      case 'year':
        return "Year: $value";

      case 'episodeGreater':
        return context.l10n.minEpValue(value.toString());
      case 'episodeLesser':
        return context.l10n.maxEpValue(value.toString());
      case 'chapterGreater':
        return context.l10n.minChapValue(value.toString());
      case 'chapterLesser':
        return context.l10n.maxChapValue(value.toString());

      default:
        return value.toString();
    }
  }
}

class _MoreOptionsPillContent extends StatelessWidget {
  final Source src;
  final void Function(String action) onTap;

  const _MoreOptionsPillContent({
    required this.src,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) {
        final position = details.globalPosition;
        showAnymeXPopupMenu<String>(
          context: context,
          position: position,
          width: 190.0,
          items: [
            AnymeXMenuItem<String>(
              value: 'settings',
              title: context.l10n.extensionSettings,
              leadingIcon: Icons.settings_outlined,
              onTap: () => onTap('settings'),
            ),
            AnymeXMenuItem<String>(
              value: 'webview',
              title: context.l10n.openWebview,
              leadingIcon: Icons.public_rounded,
              onTap: () => onTap('webview'),
            ),
          ],
        );
      },
      child: SizedBox(
        width: 44,
        height: 44,
        child: Icon(
          Icons.more_horiz_rounded,
          size: 25,
          color: colors.onSurface,
        ),
      ),
    );
  }
}
