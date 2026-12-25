import 'package:anymex/widgets/common/look_panel.dart';
import 'package:anymex/constants/app_look.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'package:anymex/widgets/non_widgets/snackbar.dart';
import 'dart:async';

import 'package:anymex/controllers/service_handler/params.dart';
import 'package:anymex/controllers/service_handler/service_handler.dart';
import 'package:anymex/controllers/services/anilist/anilist_auth.dart';
import 'package:anymex/models/Media/media.dart';
import 'package:anymex/models/Service/online_service.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_dialog.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_progress.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_selectable_grid.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_tile.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:anymex/utils/theme_extensions.dart';
import 'package:anymex/models/Anilist/anilist_media_user.dart';
import 'package:get/get.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';

class ListEditorModal extends StatefulWidget {
  final RxString animeStatus;
  final RxDouble animeScore;
  final RxInt animeProgress;
  final Rx<dynamic> currentAnime;
  final Media media;
  final FutureOr<void> Function(
      String id,
      double score,
      String status,
      int progress,
      int season,
      DateTime? startedAt,
      DateTime? completedAt,
      bool? isPrivate) onUpdate;
  final Function(String) onDelete;
  final bool isManga;

  const ListEditorModal({
    super.key,
    required this.animeStatus,
    required this.animeScore,
    required this.animeProgress,
    required this.currentAnime,
    required this.media,
    required this.onUpdate,
    required this.onDelete,
    required this.isManga,
  });

  @override
  State<ListEditorModal> createState() => _ListEditorModalState();
}

class _ListEditorModalState extends State<ListEditorModal> {
  late String _localStatus;
  late double _localScore;
  late int _localProgress;
  late int _localSeason;
  DateTime? _startedAt;
  DateTime? _completedAt;
  bool _userEditedStartedAt = false;
  bool _userEditedCompletedAt = false;
  bool _isPrivate = false;

  // Status/date to restore if progress drops back below the total after the
  // editor auto-marked the entry as completed.
  String? _statusBeforeAutoComplete;
  DateTime? _completedAtBeforeAutoComplete;

  Map<int, int> _simklSeasons = {};
  bool _isLoadingSeasons = false;
  bool _isHydratingDates = false;
  bool _isSaving = false;

  late final TextEditingController _progressController;
  late final TextEditingController _seasonController;
  late final TextEditingController _tagsController;
  late final TextEditingController _customListController;
  late List<String> _initialTags;
  List<String> _localTags = [];
  late Set<String> _initialAnilistCustomLists;
  List<String> _availableAnilistCustomLists = [];
  List<String> _selectedAnilistCustomLists = [];
  final List<String> _createdAnilistCustomLists = [];
  bool _showNewCustomListInput = false;
  int _localRepeat = 0;
  late final TextEditingController _notesController;

  static List<(String, String)> get _statuses => [
        ('PLANNING', 'Planning'),
        ('CURRENT', 'Watching'),
        ('COMPLETED', 'Completed'),
        ('REPEATING', Get.context!.l10n.statusRepeating),
        ('PAUSED', 'Paused'),
        ('DROPPED', 'Dropped'),
      ];

  bool get _isAnilist {
    final activeService = Get.find<ServiceHandler>().serviceType;
    return activeService.value == ServicesType.anilist ||
        widget.currentAnime.value?.servicesType == ServicesType.anilist;
  }

  bool get _isMal {
    final serviceHandler = Get.find<ServiceHandler>();
    final activeService = serviceHandler.serviceType;
    return (activeService.value == ServicesType.mal ||
            widget.media.serviceType == ServicesType.mal ||
            widget.currentAnime.value?.servicesType == ServicesType.mal) &&
        serviceHandler.malService.isLoggedIn.value;
  }

  String get _malMediaId {
    if (widget.media.serviceType == ServicesType.mal) {
      return widget.media.id;
    }
    if (widget.media.idMal.isNotEmpty && widget.media.idMal != '0') {
      return widget.media.idMal;
    }
    return widget.media.id;
  }

  bool get _isAnilistLogged =>
      _isAnilist && Get.find<AnilistAuth>().isLoggedIn.value;

  String get _anilistMediaId {
    if (widget.media.serviceType == ServicesType.anilist) {
      return widget.media.id;
    }
    final trackedId = widget.currentAnime.value?.id?.toString() ?? '';
    if (widget.currentAnime.value?.servicesType == ServicesType.anilist &&
        trackedId.isNotEmpty) {
      return trackedId;
    }
    return widget.media.id;
  }

  String get _scoreFormat {
    if (_isAnilist && Get.find<AnilistAuth>().isLoggedIn.value) {
      return Get.find<AnilistAuth>().cachedSettings?.scoreFormat ?? 'POINT_10';
    }
    return 'POINT_10_DECIMAL';
  }

  double get _minScore => _scoreFormat == 'POINT_3' ? 1.0 : 0.0;

  double get _maxScore {
    switch (_scoreFormat) {
      case 'POINT_100':
        return 100.0;
      case 'POINT_10_DECIMAL':
      case 'POINT_10':
        return 10.0;
      case 'POINT_5':
        return 5.0;
      case 'POINT_3':
        return 3.0;
      default:
        return 10.0;
    }
  }

  int get _divisions {
    switch (_scoreFormat) {
      case 'POINT_100':
        return 100;
      case 'POINT_10_DECIMAL':
        return 100;
      case 'POINT_10':
        return 10;
      case 'POINT_5':
        return 5;
      case 'POINT_3':
        return 2;
      default:
        return 100;
    }
  }

  double _getNormalizedScore(double formatScore) {
    switch (_scoreFormat) {
      case 'POINT_100':
        return formatScore;
      case 'POINT_10_DECIMAL':
      case 'POINT_10':
        return formatScore * 10.0;
      case 'POINT_5':
        return formatScore * 20.0;
      case 'POINT_3':
        if (formatScore == 3.0) return 100.0;
        if (formatScore == 2.0) return 50.0;
        return 10.0;
      default:
        return formatScore * 10.0;
    }
  }

  @override
  void initState() {
    super.initState();
    _localStatus =
        widget.animeStatus.value.isEmpty ? 'CURRENT' : widget.animeStatus.value;
    _localProgress = widget.animeProgress.value;
    _localSeason = 1;

    final scoreMin = _minScore;
    final scoreMax = _maxScore;

    final rawVal = widget.animeScore.value;
    double initialVal;
    if (_scoreFormat == 'POINT_3') {
      if (rawVal >= 75.0) {
        initialVal = 3.0;
      } else if (rawVal >= 35.0) {
        initialVal = 2.0;
      } else {
        initialVal = 1.0;
      }
    } else {
      initialVal = _isAnilist
          ? Get.find<AnilistAuth>().convertNormalizedToFormat(rawVal)
          : rawVal / 10.0;
    }

    _localScore = initialVal;
    if (_localScore < scoreMin) {
      _localScore = scoreMin;
    } else if (_localScore > scoreMax) {
      _localScore = scoreMax;
    }

    _progressController =
        TextEditingController(text: _localProgress.toString());
    _seasonController = TextEditingController(text: _localSeason.toString());
    _tagsController = TextEditingController();
    _notesController = TextEditingController();
    _customListController = TextEditingController();

    TrackedMedia? tracked = widget.currentAnime.value;
    if (tracked == null ||
        (tracked.id ?? '').isEmpty ||
        (tracked.startedAt == null && tracked.completedAt == null) ||
        tracked.listTags.isEmpty) {
      final serviceHandler = Get.find<ServiceHandler>();
      final list = widget.isManga
          ? serviceHandler.onlineService.mangaList
          : serviceHandler.onlineService.animeList;
      final found = list.firstWhereOrNull((e) =>
          e.id == widget.media.id ||
          (widget.media.idMal.isNotEmpty && e.idMal == widget.media.idMal) ||
          e.mediaListId == widget.media.id ||
          (tracked?.id != null && e.id == tracked!.id));
      if (found != null) {
        tracked = found;
      }
    }

    if (tracked != null) {
      _startedAt ??= tracked.startedAt;
      _completedAt ??= tracked.completedAt;
      _isPrivate = tracked.isPrivate ?? false;
      _localTags = List<String>.from(tracked.listTags);
    }
    _initialTags = List<String>.from(_localTags);
    _initAnilistCustomLists();

    final hadExistingStartDate = tracked?.startedAt != null;
    final hadExistingEndDate = tracked?.completedAt != null;

    if (_localStatus == 'CURRENT' && _startedAt == null) {
      _startedAt = DateTime.now();
    } else if (_localStatus == 'COMPLETED') {
      _completedAt ??= DateTime.now();
      _startedAt ??= DateTime.now();
    }

    if (_isAnilistLogged &&
        widget.animeStatus.value.isNotEmpty &&
        (!hadExistingStartDate || !hadExistingEndDate)) {
      _hydrateAnilistDates(
        hydrateStart: !hadExistingStartDate,
        hydrateEnd: !hadExistingEndDate,
      );
    }

    final activeService = Get.find<ServiceHandler>().serviceType;
    final isSimklMedia = widget.media.serviceType == ServicesType.simkl ||
        activeService.value == ServicesType.simkl ||
        widget.currentAnime.value?.servicesType == ServicesType.simkl;

    if (isSimklMedia && !widget.isManga) {
      _fetchSimklSeasons();
    }
  }

  @override
  void dispose() {
    _progressController.dispose();
    _seasonController.dispose();
    _tagsController.dispose();
    _notesController.dispose();
    _customListController.dispose();
    super.dispose();
  }

  Future<void> _hydrateAnilistDates({
    required bool hydrateStart,
    required bool hydrateEnd,
  }) async {
    final mediaId = int.tryParse(widget.media.id);
    if (mediaId == null || mediaId <= 0) return;
    if (mounted) setState(() => _isHydratingDates = true);
    try {
      final dates =
          await Get.find<AnilistAuth>().fetchMediaListEntryDates(mediaId);
      if (!mounted || dates == null) return;
      final nextStart =
          hydrateStart && !_userEditedStartedAt && dates.startedAt != null
              ? dates.startedAt
              : null;
      final nextEnd =
          hydrateEnd && !_userEditedCompletedAt && dates.completedAt != null
              ? dates.completedAt
              : null;
      if (nextStart == null && nextEnd == null) return;
      setState(() {
        if (nextStart != null) _startedAt = nextStart;
        if (nextEnd != null) _completedAt = nextEnd;
      });
      final tracked = widget.currentAnime.value;
      if (tracked != null) {
        if (nextStart != null) tracked.startedAt = nextStart;
        if (nextEnd != null) tracked.completedAt = nextEnd;
      }
    } finally {
      if (mounted) setState(() => _isHydratingDates = false);
    }
  }

  void _initAnilistCustomLists() {
    if (!_isAnilistLogged) {
      _initialAnilistCustomLists = {};
      return;
    }
    final auth = Get.find<AnilistAuth>();
    final profileNames = widget.isManga
        ? auth.profileMangaCustomLists
        : auth.profileAnimeCustomLists;
    final listMap = widget.isManga
        ? auth.mangaCustomLists.value
        : auth.animeCustomLists.value;

    final available = <String>[];
    final sourceNames = auth.hasProfileCustomListsLoaded.value
        ? profileNames
        : [...profileNames, ...listMap.keys];
    for (final name in sourceNames) {
      final trimmed = name.trim();
      if (trimmed.isNotEmpty && !available.contains(trimmed)) {
        available.add(trimmed);
      }
    }

    final mediaId = _anilistMediaId;
    final malId = widget.media.idMal;
    final selected = <String>[];
    for (final entry in listMap.entries) {
      final containsMedia = entry.value.any((m) =>
          m.id == mediaId ||
          (malId.isNotEmpty && malId != '0' && m.idMal == malId));
      if (containsMedia && !selected.contains(entry.key)) {
        selected.add(entry.key);
      }
    }

    _availableAnilistCustomLists = available;
    _selectedAnilistCustomLists = selected;
    _initialAnilistCustomLists = selected.toSet();
  }

  Future<void> _fetchSimklSeasons() async {
    setState(() => _isLoadingSeasons = true);
    final service = Get.find<ServiceHandler>().simklService;
    var listId = widget.currentAnime.value?.id ?? widget.media.id;
    if (!listId.contains('*')) {
      listId = '$listId*SERIES';
    }
    final seasons = await service.getEpisodesBySeason(listId);
    if (mounted) {
      setState(() {
        _simklSeasons = seasons;
        _isLoadingSeasons = false;
        if (_simklSeasons.isNotEmpty &&
            !_simklSeasons.containsKey(_localSeason)) {
          final validSeasons = _simklSeasons.keys.where((k) => k > 0).toList()
            ..sort();
          if (validSeasons.isNotEmpty) {
            _localSeason = validSeasons.first;
            _seasonController.text = _localSeason.toString();
          }
        }
      });
    }
  }

  int? get _maxTotal {
    if (_simklSeasons.isNotEmpty && _simklSeasons.containsKey(_localSeason)) {
      return _simklSeasons[_localSeason];
    }
    final tracked = widget.currentAnime.value;
    final preferredRaw = widget.isManga
        ? widget.media.totalChapters
        : widget.media.totalEpisodes;
    final fallbackRaw = tracked?.totalEpisodes;
    final parsedPreferred = _parseKnownPositiveInt(preferredRaw);
    if (parsedPreferred != null) return parsedPreferred;
    return _parseKnownPositiveInt(fallbackRaw);
  }

  String get _displayTotal {
    if (_simklSeasons.isNotEmpty && _simklSeasons.containsKey(_localSeason)) {
      return _simklSeasons[_localSeason]?.toString() ?? '??';
    }
    final tracked = widget.currentAnime.value;
    final preferredRaw = widget.isManga
        ? widget.media.totalChapters
        : widget.media.totalEpisodes;
    final fallbackRaw = tracked?.totalEpisodes;
    final parsedPreferred = _parseKnownPositiveInt(preferredRaw);
    if (parsedPreferred != null) return parsedPreferred.toString();
    final parsedFallback = _parseKnownPositiveInt(fallbackRaw);
    if (parsedFallback != null) return parsedFallback.toString();
    return '??';
  }

  int? _parseKnownPositiveInt(String? raw) {
    if (raw == null) return null;
    final value = raw.trim();
    if (value.isEmpty || value == '?' || value == '??') return null;
    final parsed = int.tryParse(value);
    if (parsed == null || parsed <= 0) return null;
    return parsed;
  }

  void _setProgress(int value, {bool updateController = true}) {
    if (_simklSeasons.isNotEmpty) {
      final validSeasons = _simklSeasons.keys.where((k) => k > 0).toList()
        ..sort();
      final currentSeasonMax = _simklSeasons[_localSeason];

      if (currentSeasonMax != null) {
        if (value > currentSeasonMax) {
          final currentIdx = validSeasons.indexOf(_localSeason);
          if (currentIdx != -1 && currentIdx + 1 < validSeasons.length) {
            final nextSeason = validSeasons[currentIdx + 1];
            final remainder = value - currentSeasonMax;
            setState(() {
              _localSeason = nextSeason;
              _seasonController.text = _localSeason.toString();
            });
            _setProgress(remainder, updateController: updateController);
            return;
          }
        } else if (value < 0) {
          final currentIdx = validSeasons.indexOf(_localSeason);
          if (currentIdx > 0) {
            final prevSeason = validSeasons[currentIdx - 1];
            final prevMax = _simklSeasons[prevSeason] ?? 1;
            final remainder = prevMax + value + 1;
            setState(() {
              _localSeason = prevSeason;
              _seasonController.text = _localSeason.toString();
            });
            _setProgress(remainder.clamp(0, prevMax),
                updateController: updateController);
            return;
          }
        }
      }
    }

    final max = _maxTotal;
    setState(() {
      _localProgress =
          max != null ? value.clamp(0, max) : value.clamp(0, 99999);
      _syncCompletionWithProgress(max);
    });
    if (updateController) {
      _progressController.text = _localProgress.toString();
      _progressController.selection =
          TextSelection.collapsed(offset: _progressController.text.length);
    }
  }

  void _setSeason(int value, {bool updateController = true}) {
    if (_simklSeasons.isNotEmpty) {
      if (!_simklSeasons.containsKey(value)) return;
    }
    setState(() {
      _localSeason = value.clamp(1, 99999);
      if (_simklSeasons.isNotEmpty) {
        final newMax = _simklSeasons[_localSeason];
        if (newMax != null && _localProgress > newMax) {
          _localProgress = 0;
          _progressController.text = '0';
        }
      }
    });
    if (updateController) {
      _seasonController.text = _localSeason.toString();
      _seasonController.selection =
          TextSelection.collapsed(offset: _seasonController.text.length);
    }
  }

  void _applyStatusSideEffects(String newStatus) {
    if (newStatus == 'CURRENT' && _startedAt == null) {
      _startedAt = DateTime.now();
    }
    if (newStatus == 'COMPLETED') {
      _completedAt ??= DateTime.now();
      _startedAt ??= DateTime.now();
    }
  }

  /// Marks the entry as completed when progress reaches the final
  /// episode/chapter, and undoes that if progress is lowered again.
  /// Must be called inside setState.
  void _syncCompletionWithProgress(int? max) {
    if (!isAutoSwitchToCompleteEnabled()) return;
    final isLastSeason = _simklSeasons.isEmpty ||
        _simklSeasons.keys.where((k) => k > 0).every((k) => k <= _localSeason);
    final reachedEnd =
        max != null && max > 0 && _localProgress >= max && isLastSeason;

    if (reachedEnd && _localStatus != 'COMPLETED') {
      _statusBeforeAutoComplete = _localStatus;
      _completedAtBeforeAutoComplete = _completedAt;
      _localStatus = 'COMPLETED';
      _applyStatusSideEffects(_localStatus);
    } else if (!reachedEnd && _statusBeforeAutoComplete != null) {
      _localStatus = _statusBeforeAutoComplete!;
      _completedAt = _completedAtBeforeAutoComplete;
      _statusBeforeAutoComplete = null;
      _completedAtBeforeAutoComplete = null;
    }
  }

  ListCapabilities get _caps {
    final handler = Get.find<ServiceHandler>();
    final type = widget.media.serviceType != ServicesType.extensions
        ? widget.media.serviceType
        : handler.serviceType.value;
    return switch (type) {
      ServicesType.anilist => handler.anilistService.listCapabilities,
      ServicesType.mal => handler.malService.listCapabilities,
      ServicesType.simkl => handler.simklService.listCapabilities,
      ServicesType.kitsu => handler.kitsuService.listCapabilities,
      ServicesType.mangabaka => handler.mangabakaService.listCapabilities,
      ServicesType.mangaupdates => handler.mangaupdatesService.listCapabilities,
      ServicesType.trakt => handler.traktService.listCapabilities,
      _ => handler.onlineService.listCapabilities,
    };
  }

  bool get _supportsProgress => _caps.progress;
  bool get _supportsScore => _caps.score;
  bool get _supportsDates => _caps.dates;
  bool get _supportsPrivate => _caps.isPrivate;
  bool get _supportsSeason => _caps.season && !widget.isManga;

  List<(String, String)> get _availableStatuses {
    final allowed = _caps.statuses;
    return _statuses.where((s) => allowed.contains(s.$1)).toList();
  }

  /// One tap on plus or minus.
  double get _scoreStep => switch (_scoreFormat) {
        'POINT_10_DECIMAL' => 0.5,
        'POINT_100' => 5,
        _ => 1,
      };

  void _setScore(double value) {
    final step = (_maxScore - _minScore) / _divisions;
    final rounded = (value / step).round() * step;
    setState(() => _localScore =
        double.parse(rounded.clamp(_minScore, _maxScore).toStringAsFixed(1)));
  }

  String get _scoreText {
    if (_scoreFormat == 'POINT_3') {
      return const ['Bad', 'Okay', 'Good'][_localScore.round().clamp(1, 3) - 1];
    }
    if (_localScore <= 0) return '–';
    final number = _localScore == _localScore.roundToDouble()
        ? _localScore.toInt().toString()
        : _localScore.toStringAsFixed(1);
    return _scoreFormat == 'POINT_5' ? '$number ★' : number;
  }

  String _formatShortDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Future<void> _typeNumber({
    required String title,
    required String now,
    required String hint,
    required ValueChanged<double> onDone,
    bool decimals = false,
  }) async {
    final editController = TextEditingController(text: now);
    await AnymeXDialog(
      title: title,
      confirmText: context.l10n.done2,
      contentWidget: TextField(
        controller: editController,
        autofocus: true,
        keyboardType: TextInputType.numberWithOptions(decimal: decimals),
        inputFormatters: [
          FilteringTextInputFormatter.allow(
              RegExp(decimals ? r'[0-9.,]' : r'[0-9]')),
          LengthLimitingTextInputFormatter(6),
        ],
        decoration: InputDecoration(
          filled: true,
          fillColor: context.lookRaised,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          hintText: hint,
        ),
      ),
      onConfirm: () {
        final parsed =
            double.tryParse(editController.text.trim().replaceAll(',', '.'));
        if (parsed != null && parsed >= 0) onDone(parsed);
      },
    ).show(context);
    Future.delayed(const Duration(milliseconds: 400), editController.dispose);
  }

  Widget _buildStatusGrid(BuildContext context) {
    final items = _availableStatuses
        .map(
          (s) => AnymeXGridItem<String>(
            value: s.$1,
            label: s.$1 == 'CURRENT'
                ? (widget.isManga ? 'Reading' : 'Watching')
                : s.$2,
          ),
        )
        .toList();

    return AnymeXSelectableGrid<String>(
      columns: 3,
      items: items,
      selectedValue: _localStatus,
      onSelected: (code) {
        if (_localStatus == code) return;
        setState(() {
          _localStatus = code;
          _statusBeforeAutoComplete = null;
          _completedAtBeforeAutoComplete = null;
          _applyStatusSideEffects(_localStatus);
        });
      },
    );
  }

  /// Episode, score, dates and so on, one row each.
  Widget _buildMainGroup(BuildContext context) {
    final l10n = context.l10n;
    final max = _maxTotal;
    final seasons = _simklSeasons.keys.where((k) => k > 0).toList();
    final lastSeason =
        seasons.isEmpty ? null : seasons.reduce((a, b) => a > b ? a : b);

    Widget date(String title, DateTime? value, bool isStart) => LookRow(
          title: title,
          value: value == null ? 'Not yet' : _formatShortDate(value),
          chevron: true,
          onTap: () => _pickDate(context, isStart: isStart),
        );

    return LookGroup(
      children: [
        if (_supportsSeason)
          LookRow(
            title: l10n.season,
            trailing: LookStepper(
              text: lastSeason == null
                  ? '$_localSeason'
                  : '$_localSeason of $lastSeason',
              onLess: _localSeason > 1
                  ? () => _setSeason(_localSeason - 1)
                  : null,
              onMore: lastSeason == null || _localSeason < lastSeason
                  ? () => _setSeason(_localSeason + 1)
                  : null,
              onTapText: () => _typeNumber(
                title: l10n.season,
                now: '$_localSeason',
                hint: '1',
                onDone: (v) => _setSeason(v.toInt()),
              ),
            ),
          ),
        if (_supportsProgress)
          LookRow(
            title: widget.isManga ? 'Chapter' : 'Episode',
            trailing: LookStepper(
              text: max == null ? '$_localProgress' : '$_localProgress of $max',
              onLess: _localProgress > 0
                  ? () => _setProgress(_localProgress - 1)
                  : null,
              onMore: max == null || _localProgress < max
                  ? () => _setProgress(_localProgress + 1)
                  : null,
              onTapText: () => _typeNumber(
                title: widget.isManga
                    ? l10n.listEditorChaptersRead
                    : l10n.listEditorEpisodesWatched,
                now: '$_localProgress',
                hint: max == null ? '0' : '0 - $max',
                onDone: (v) => _setProgress(v.toInt()),
              ),
            ),
          ),
        if (_supportsProgress && max != null && _localProgress < max)
          LookRow(
            title: widget.isManga ? 'All chapters read' : 'All episodes watched',
            trailing: LookTextAction(
              label: l10n.listEditorMarkAll,
              onTap: () => _setProgress(max),
            ),
          ),
        if (_supportsScore)
          LookRow(
            title: 'Score',
            trailing: LookStepper(
              text: _scoreText,
              onLess: _localScore > _minScore
                  ? () => _setScore(_localScore - _scoreStep)
                  : null,
              onMore: _localScore < _maxScore
                  ? () => _setScore(_localScore + _scoreStep)
                  : null,
              onTapText: _scoreFormat == 'POINT_3'
                  ? null
                  : () => _typeNumber(
                        title: 'Score',
                        now: _localScore <= 0 ? '' : _scoreText.split(' ').first,
                        hint: '0 - ${_maxScore.toInt()}',
                        decimals: _scoreFormat == 'POINT_10_DECIMAL',
                        onDone: _setScore,
                      ),
            ),
          ),
        if (_supportsDates) ...[
          date(l10n.listEditorStarted, _startedAt, true),
          date(l10n.finished, _completedAt, false),
        ],
        if (_caps.repeat)
          LookRow(
            title: widget.isManga
                ? l10n.listEditorTimesReread
                : l10n.listEditorTimesRewatched,
            trailing: LookStepper(
              text: '$_localRepeat',
              textWidth: 40,
              onLess: _localRepeat > 0
                  ? () => setState(() => _localRepeat--)
                  : null,
              onMore: () => setState(() => _localRepeat++),
            ),
          ),
        if (_supportsPrivate)
          LookRow(
            title: 'Private',
            onTap: () => setState(() => _isPrivate = !_isPrivate),
            trailing: Switch(
              value: _isPrivate,
              onChanged: (val) => setState(() => _isPrivate = val),
            ),
          ),
      ],
    );
  }

  Widget _buildNotesCard(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LookGroupTitle(context.l10n.notesLabel),
        TextField(
          controller: _notesController,
          minLines: 2,
          maxLines: 4,
          style: const TextStyle(fontSize: 16),
          decoration: InputDecoration(
            filled: true,
            fillColor: LookGroup.fill(context),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide.none,
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            hintText: context.l10n.listEditorNotesHint,
            hintStyle: TextStyle(color: context.lookMuted),
          ),
        ),
      ],
    );
  }

  Widget _buildExpressiveCustomListsCard(BuildContext context) {
    final colors = context.colors;
    const springCurve = Cubic(0.34, 1.56, 0.64, 1.0);

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LookGroupTitle(context.l10n.customLists),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ..._availableAnilistCustomLists.map((listName) {
                final selected = _selectedAnilistCustomLists.contains(listName);
                bool isPressed = false;
                return StatefulBuilder(
                  builder: (context, setChipState) {
                    final duration = Duration(milliseconds: isPressed ? 100 : 400);
                    final curve = isPressed ? Curves.easeOutCubic : springCurve;
                    final radius = BorderRadius.circular(13);
                    return GestureDetector(
                      onTapDown: (_) => setChipState(() => isPressed = true),
                      onTapUp: (_) => setChipState(() => isPressed = false),
                      onTapCancel: () => setChipState(() => isPressed = false),
                      onTap: () {
                        setState(() {
                          if (selected) {
                            _selectedAnilistCustomLists.remove(listName);
                          } else {
                            _selectedAnilistCustomLists.add(listName);
                          }
                        });
                      },
                      child: AnimatedScale(
                        scale: isPressed ? 0.93 : 1.0,
                        duration: duration,
                        curve: curve,
                        child: AnimatedContainer(
                          duration: duration,
                          curve: curve,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 15, vertical: 11),
                          decoration: BoxDecoration(
                            color: selected
                                ? colors.primary
                                : colors.onSurface.withValues(alpha: 0.13),
                            borderRadius: radius,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedSize(
                                duration: const Duration(milliseconds: 240),
                                curve: springCurve,
                                child: selected
                                    ? Padding(
                                        padding:
                                            const EdgeInsets.only(right: 6),
                                        child: Icon(Icons.check_rounded,
                                            size: 15, color: colors.onPrimary),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                              AnymeXText(
                                listName,
                                size: 13,
                                variant: TextVariant.semiBold,
                                color: selected
                                    ? colors.onPrimary
                                    : colors.onSurface,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              }),
              Material(
                color: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                  side: BorderSide(color: context.lookOutline),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => setState(
                      () => _showNewCustomListInput = !_showNewCustomListInput),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 15, vertical: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedRotation(
                          turns: _showNewCustomListInput ? 0.125 : 0,
                          duration: const Duration(milliseconds: 280),
                          curve: springCurve,
                          child: Icon(
                            Icons.add_rounded,
                            size: 15,
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(width: 4),
                        AnymeXText(
                          _showNewCustomListInput
                              ? context.l10n.cancel
                              : context.l10n.listEditorNewList,
                          size: 13,
                          variant: TextVariant.semiBold,
                          color: colors.onSurface,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: springCurve,
            alignment: Alignment.topCenter,
            child: _showNewCustomListInput
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: _buildTagOrCustomListInputRow(
                      context,
                      controller: _customListController,
                      hintText: context.l10n.addCustomListHint,
                      onSubmit: (val) {
                        _addCustomListFromRaw(val);
                        if (val.trim().isNotEmpty) {
                          setState(() => _showNewCustomListInput = false);
                        }
                      },
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.82;
    final isLoadingDetails = _isLoadingSeasons || _isHydratingDates;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(context),
          const SizedBox(height: 16),
          Flexible(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              switchInCurve: const Cubic(0.34, 1.56, 0.64, 1.0),
              switchOutCurve: Curves.easeInCubic,
              child: isLoadingDetails
                  ? const Padding(
                      key: ValueKey('loading'),
                      padding: EdgeInsets.symmetric(vertical: 64),
                      child: Center(
                        child: AnymeXProgressIndicator(),
                      ),
                    )
                  : Stack(
                      key: const ValueKey('content'),
                      children: [
                        ShaderMask(
                          shaderCallback: (bounds) => const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: [0.0, 0.82, 0.96, 1.0],
                            colors: [
                              Colors.white,
                              Colors.white,
                              Color(0x55FFFFFF),
                              Colors.transparent,
                            ],
                          ).createShader(bounds),
                          blendMode: BlendMode.dstIn,
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.only(bottom: 76),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildStatusGrid(context),
                                const SizedBox(height: 16),
                                _buildMainGroup(context),
                                if (_isMal)
                                  LookGroup(
                                      children: [_buildMalTagsTile(context)]),
                                if (_isAnilistLogged)
                                  _buildExpressiveCustomListsCard(context),
                                if (_caps.notes) _buildNotesCard(context),
                                const SizedBox(height: 12),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: _buildActionButtons(context),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final isListed = widget.animeStatus.value.isNotEmpty;
    final service = widget.media.serviceType != ServicesType.extensions
        ? widget.media.serviceType
        : Get.find<ServiceHandler>().serviceType.value;
    return LookPanelHeader(
      title: widget.media.title,
      subtitle: AnymeXText(
        isListed
            ? 'In your ${service.displayName}'
            : 'Not in your ${service.displayName} yet',
        size: 14,
        maxLines: 1,
        color: context.lookMuted,
      ),
      onClose: () => Get.back(),
    );
  }

  void _addTagsFromRaw(String raw, {bool updateState = true}) {
    final parts =
        raw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty);
    var added = false;
    for (final tag in parts) {
      if (!_localTags.contains(tag)) {
        _localTags.add(tag);
        added = true;
      }
    }
    if (added) {
      _tagsController.clear();
      if (updateState) setState(() {});
    }
  }

  Widget _buildTagOrCustomListInputRow(
    BuildContext context, {
    required TextEditingController controller,
    required String hintText,
    required ValueChanged<String> onSubmit,
    bool splitOnComma = false,
  }) {
    final colors = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: LookGroup.fill(context),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: TextField(
              controller: controller,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colors.onSurface,
                  ),
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                filled: false,
                hintText: hintText,
                hintStyle: TextStyle(color: colors.onSurfaceVariant),
              ),
              onChanged: splitOnComma
                  ? (val) {
                      if (val.contains(',')) {
                        onSubmit(val);
                      }
                    }
                  : null,
              onSubmitted: onSubmit,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Material(
          color: AppLook.action,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onSubmit(controller.text),
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(
                Icons.add_rounded,
                size: 22,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _addCustomListFromRaw(String raw, {bool updateState = true}) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;
    if (!_availableAnilistCustomLists.contains(trimmed)) {
      _availableAnilistCustomLists.add(trimmed);
      _createdAnilistCustomLists.add(trimmed);
    }
    if (!_selectedAnilistCustomLists.contains(trimmed)) {
      _selectedAnilistCustomLists.add(trimmed);
    }
    _customListController.clear();
    if (updateState) setState(() {});
  }

  Widget _buildMalTagsTile(BuildContext context) {
    final colors = context.colors;
    final malService = Get.find<ServiceHandler>().malService;
    final existingMap = widget.isManga
        ? malService.mangaTagLists.value
        : malService.animeTagLists.value;
    final suggestions =
        existingMap.keys.where((t) => !_localTags.contains(t)).toList();

    return AnymeXTile(
      icon: Icons.label_outline_rounded,
      title: context.l10n.malTags,
      subtitle:
          _localTags.isEmpty ? context.l10n.noTagsAdded : _localTags.join(', '),
      showChevron: false,
      customContent: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_localTags.isNotEmpty) ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _localTags
                    .map(
                      (tag) => InputChip(
                        label: AnymeXText(
                          tag,
                          size: 12,
                          variant: TextVariant.semiBold,
                        ),
                        deleteIcon: const Icon(Icons.close_rounded, size: 15),
                        onDeleted: () => setState(() => _localTags.remove(tag)),
                        backgroundColor:
                            colors.primary.opaque(0.14, iReallyMeanIt: true),
                        side: BorderSide(
                          color:
                              colors.primary.opaque(0.3, iReallyMeanIt: true),
                        ),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 8),
            ],
            _buildTagOrCustomListInputRow(
              context,
              controller: _tagsController,
              hintText: context.l10n.addTagHint,
              splitOnComma: true,
              onSubmit: _addTagsFromRaw,
            ),
            if (suggestions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: suggestions
                    .map(
                      (tag) => ActionChip(
                        label: AnymeXText('+ $tag', size: 11),
                        onPressed: () => setState(() => _localTags.add(tag)),
                        backgroundColor: colors.surfaceContainerHighest,
                        side: BorderSide.none,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    final colors = context.colors;
    final actionsDisabled = _isLoadingSeasons || _isHydratingDates || _isSaving;
    return Row(
      children: [
        Semantics(
          button: true,
          label: context.l10n.delete,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: actionsDisabled ? null : () => _confirmDelete(context),
            child: Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: colors.errorContainer,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(
                Icons.delete_outline_rounded,
                color: colors.error,
                size: 24,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Stack(
            alignment: Alignment.center,
            children: [
            LookMainButton(
              label: _isSaving ? '' : 'Save',
              onTap: () async {
                if (actionsDisabled) return;
                setState(() => _isSaving = true);
                try {
                  final normalizedScore = _getNormalizedScore(_localScore);
                  if (_isMal && _tagsController.text.trim().isNotEmpty) {
                    _addTagsFromRaw(_tagsController.text, updateState: false);
                  }
                  if (_isAnilistLogged &&
                      _customListController.text.trim().isNotEmpty) {
                    _addCustomListFromRaw(_customListController.text,
                        updateState: false);
                  }
                  await widget.onUpdate(
                    widget.media.id,
                    normalizedScore,
                    _localStatus,
                    _localProgress,
                    _localSeason,
                    _startedAt,
                    _completedAt,
                    _supportsPrivate ? _isPrivate : null,
                  );
                  if (_isMal && !listEquals(_localTags, _initialTags)) {
                    await Get.find<ServiceHandler>()
                        .malService
                        .updateListEntry(UpdateListEntryParams(
                          listId: _malMediaId,
                          isAnime: !widget.isManga,
                          listTags: _localTags,
                          crossSync: false,
                        ));
                  }
                  if (_isAnilistLogged &&
                      !setEquals(_selectedAnilistCustomLists.toSet(),
                          _initialAnilistCustomLists)) {
                    final auth = Get.find<AnilistAuth>();
                    if (_createdAnilistCustomLists.isNotEmpty) {
                      await auth.ensureCustomListsExist(
                        _createdAnilistCustomLists,
                        isAnime: !widget.isManga,
                      );
                    }
                    await Get.find<ServiceHandler>()
                        .anilistService
                        .updateListEntry(UpdateListEntryParams(
                          listId: _anilistMediaId,
                          isAnime: !widget.isManga,
                          customLists: _selectedAnilistCustomLists,
                          crossSync: false,
                        ));
                  }
                  if (_caps.repeat || _caps.notes) {
                    final notesText = _notesController.text.trim();
                    final shouldSendRepeat = _caps.repeat && _localRepeat > 0;
                    final shouldSendNotes = _caps.notes && notesText.isNotEmpty;
                    if (shouldSendRepeat || shouldSendNotes) {
                      final handler = Get.find<ServiceHandler>();
                      final targetService =
                          widget.media.serviceType != ServicesType.extensions
                              ? widget.media.serviceType
                              : handler.serviceType.value;
                      final OnlineService? target = switch (targetService) {
                        ServicesType.anilist => handler.anilistService,
                        ServicesType.mal => handler.malService,
                        ServicesType.kitsu => handler.kitsuService,
                        _ => null,
                      };
                      if (target != null) {
                        await target.updateListEntry(UpdateListEntryParams(
                          listId: targetService == ServicesType.mal
                              ? _malMediaId
                              : widget.media.id,
                          isAnime: !widget.isManga,
                          repeat: shouldSendRepeat ? _localRepeat : null,
                          notes: shouldSendNotes ? notesText : null,
                          crossSync: false,
                        ));
                      }
                    }
                  }
                  if (mounted) Get.back();
                } catch (e) {
                  if (mounted) {
                    errorSnackBar(Get.context!.l10n.failedToUpdateListEntry);
                  }
                } finally {
                  if (mounted) {
                    setState(() => _isSaving = false);
                  }
                }
              },
            ),
              if (_isSaving)
                const IgnorePointer(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.2, color: Colors.white),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _confirmDelete(BuildContext context) {
    AnymeXDialog(
      title: context.l10n.delete,
      message: context.l10n.areYouSureYouWantToDeleteThisEntry,
      confirmText: context.l10n.delete,
      cancelText: context.l10n.cancel,
      onConfirm: () {
        if (!mounted) return;
        Navigator.pop(this.context);
        widget.onDelete(widget.media.id);
      },
    ).show(context);
  }

  Future<void> _pickDate(BuildContext context, {required bool isStart}) async {
    final initial = isStart
        ? (_startedAt ?? DateTime.now())
        : (_completedAt ?? DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1990),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (ctx, child) => Theme(
          data: Theme.of(ctx).copyWith(colorScheme: context.colors),
          child: child!),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startedAt = picked;
        _userEditedStartedAt = true;
      } else {
        _completedAt = picked;
        _userEditedCompletedAt = true;
      }
    });
  }
}
