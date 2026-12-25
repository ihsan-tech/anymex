// Opens the real app in a phone sized window, walks through its pages and
// saves a picture of each. Used by .github/workflows/pictures.yml only.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:anymex/database/isar_models/chapter.dart';
import 'package:anymex/main.dart' as app;
import 'package:anymex/controllers/service_handler/service_handler.dart';
import 'package:anymex/models/Media/media.dart';
import 'package:anymex/screens/anime/details_page.dart';
import 'package:anymex/screens/anime/home_page.dart';
import 'package:anymex/screens/anime/misc/calendar.dart';
import 'package:anymex/screens/anime/misc/recommendation.dart';
import 'package:anymex/screens/anime/widgets/comments/media_comments_page.dart';
import 'package:anymex/screens/anime/widgets/watch_order_page.dart';
import 'package:anymex/screens/community/community_recommendations_page.dart';
import 'package:anymex/screens/downloads/download_screen.dart';
import 'package:anymex/screens/downloads/nested_screens/active_downloads/active_downloads.dart';
import 'package:anymex/screens/extensions/ExtensionScreen.dart';
import 'package:anymex/screens/extensions/ExtensionTesting/extension_test_page.dart';
import 'package:anymex/screens/library/editor/list_editor.dart';
import 'package:anymex/screens/library/history_page.dart';
import 'package:anymex/screens/library/local/add_local_entry_page.dart';
import 'package:anymex/screens/library/local/local_library_page.dart';
import 'package:anymex/screens/library/my_library.dart';
import 'package:anymex/screens/library/stats_page.dart';
import 'package:anymex/screens/manga/details_page.dart';
import 'package:anymex/screens/notifications/notification_screen.dart';
import 'package:anymex/screens/other_features.dart';
import 'package:anymex/screens/profile/compatibility/compatibility_input_page.dart';
import 'package:anymex/screens/profile/profile_page.dart';
import 'package:anymex/screens/profile/user_profile_page.dart';
import 'package:anymex/screens/profile/widgets/closet_page.dart';
import 'package:anymex/screens/search/search_view.dart';
import 'package:anymex/screens/settings/misc/sauce_finder_view.dart';
import 'package:anymex/screens/settings/settings.dart';
import 'package:anymex/screens/settings/sub_settings/card_customizer_page.dart';
import 'package:anymex/screens/settings/sub_settings/contributors/contributors.dart';
import 'package:anymex/screens/settings/sub_settings/settings_about.dart';
import 'package:anymex/screens/settings/sub_settings/settings_accounts.dart';
import 'package:anymex/screens/settings/sub_settings/settings_addons.dart';
import 'package:anymex/screens/settings/sub_settings/settings_backup.dart';
import 'package:anymex/screens/settings/sub_settings/settings_common.dart';
import 'package:anymex/screens/settings/sub_settings/settings_downloads.dart';
import 'package:anymex/screens/settings/sub_settings/settings_extension_manager.dart';
import 'package:anymex/screens/settings/sub_settings/settings_extensions.dart';
import 'package:anymex/screens/settings/sub_settings/settings_player.dart';
import 'package:anymex/screens/settings/sub_settings/settings_reader.dart';
import 'package:anymex/screens/settings/sub_settings/settings_services.dart';
import 'package:anymex/screens/settings/sub_settings/settings_storage_manager.dart';
import 'package:anymex/screens/settings/sub_settings/settings_tap_zones.dart';
import 'package:anymex/screens/settings/sub_settings/settings_theme.dart';
import 'package:anymex/screens/settings/sub_settings/settings_ui.dart';
import 'package:anymex/screens/stats/user_stats_page.dart';
import 'package:anymex/screens/watchium/watchium_page.dart';
import 'package:anymex/screens/you/you_page.dart';
import 'package:anymex/utils/function.dart';
import 'package:anymex/database/isar_models/episode.dart';
import 'package:anymex/screens/anime/watch/controller/player_controller.dart';
import 'package:anymex/screens/anime/watch/controls/themes/setup/themed_controls.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/audio_popup.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/episodes_pane.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/player_settings_pane.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/source_popup.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/speed_popup.dart';
import 'package:anymex/screens/anime/watch/controls/widgets/tracks_popup.dart';
import 'package:anymex/screens/library/widgets/history_model.dart';
import 'package:anymex/screens/manga/controller/reader_controller.dart';
import 'package:anymex/screens/manga/widgets/reader/bottom_controls.dart';
import 'package:anymex/screens/manga/widgets/reader/tabbed_reader_settings.dart';
import 'package:anymex/screens/manga/widgets/reader/top_controls.dart';
import 'package:anymex/screens/novel/reader/controller/reader_controller.dart'
    hide LoadingState;
import 'package:anymex/screens/novel/reader/widgets/bottom_controls.dart';
import 'package:anymex/screens/novel/reader/widgets/top_controls.dart';
import 'package:anymex/screens/settings/widgets/history_card_gate.dart';
import 'package:anymex/screens/settings/widgets/history_card_selector.dart';
import 'package:anymex/widgets/common/anymex_scaffold.dart';
import 'package:anymex/widgets/common/reader_chapters_panel.dart';
import 'package:anymex_extension_runtime_bridge/Models/Source.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';
import 'package:window_manager/window_manager.dart';

final _out = Directory(Platform.environment['PICTURES'] ?? 'pictures');
final _log = File('${_out.path}/log.txt');

void _say(String line) {
  _log.writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
}

String _now = '';
final _seen = <String>{};

Future<void> _wait(int ms) => Future.delayed(Duration(milliseconds: ms));

Future<void> _shoot(String name) async {
  final view = WidgetsBinding.instance.renderViews.first;
  // ignore: invalid_use_of_protected_member
  final layer = view.layer! as OffsetLayer;
  final size = view.size * view.flutterView.devicePixelRatio;
  final image = await layer.toImage(Offset.zero & size, pixelRatio: 1);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  await File('${_out.path}/$name.png')
      .writeAsBytes(bytes!.buffer.asUint8List());
  _say('$name ${size.width.toInt()}x${size.height.toInt()}');
}

/// The first scrolling area of the page in front.
ScrollPosition? _front() {
  ScrollPosition? found;
  void visit(Element e) {
    if (e is StatefulElement && e.state is ScrollableState) {
      final p = (e.state as ScrollableState).position;
      if (p.axis == Axis.vertical &&
          p.hasContentDimensions &&
          p.maxScrollExtent > 60) {
        final box = e.renderObject;
        if (box is RenderBox && box.attached && box.hasSize) {
          final at = box.localToGlobal(Offset.zero);
          if (at.dx.abs() < 40) found = p;
        }
      }
    }
    e.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement!.visitChildren(visit);
  return found;
}

Future<void> _page(String name, Widget Function() page,
    {int wait = 3000, int more = 0, Future<void> Function()? then}) async {
  try {
    unawaited(Navigator.of(Get.context!, rootNavigator: true)
        .push(MaterialPageRoute<void>(builder: (_) => page())));
    _now = name;
    await _wait(wait);
    await _shoot(name);
    if (then != null) await then();
    for (var i = 1; i <= more; i++) {
      final p = _front();
      if (p == null || p.pixels >= p.maxScrollExtent) break;
      p.jumpTo((p.pixels + 640).clamp(0, p.maxScrollExtent));
      await _wait(1200);
      await _shoot('${name}_$i');
    }
  } catch (e) {
    _say('FAILED $name: $e');
  }
  try {
    Navigator.of(Get.context!, rootNavigator: true)
        .popUntil((r) => r.isFirst);
  } catch (e) {
    _say('could not close $name: $e');
  }
  await _wait(500);
}

Media _media(String id, String title, ItemType type) => Media(
      id: id,
      title: title,
      romajiTitle: title,
      mediaType: type,
      serviceType: ServicesType.anilist,
    );

Widget _own(Widget page) => AnymeXScaffold(body: page);

/// Taps the middle of the last thing on screen that [test] accepts.
Future<bool> _tap(bool Function(Widget w) test, {int wait = 1800}) async {
  RenderBox? box;
  void visit(Element e) {
    if (test(e.widget)) {
      final r = e.renderObject;
      if (r is RenderBox && r.attached && r.hasSize) box = r;
    }
    e.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement!.visitChildren(visit);
  if (box == null) {
    _say('$_now: nothing to tap');
    return false;
  }
  final at = box!.localToGlobal(box!.size.center(Offset.zero));
  final b = GestureBinding.instance;
  b.handlePointerEvent(PointerDownEvent(pointer: ++_finger, position: at));
  await _wait(60);
  b.handlePointerEvent(PointerUpEvent(pointer: _finger, position: at));
  await _wait(wait);
  return true;
}

int _finger = 100;
String _art = '';

Future<bool> _tapText(String text) =>
    _tap((w) => (w is Text && w.data == text) ||
        (w is RichText && w.text.toPlainText() == text));

Future<bool> _tapIcon(IconData icon) =>
    _tap((w) => w is Icon && w.icon == icon);

Future<void> _more(String name, Future<void> Function() step) async {
  try {
    await step();
    await _shoot(name);
  } catch (e) {
    _say('FAILED $name: $e');
  }
}

Future<void> _walk() async {
  final before = FlutterError.onError;
  FlutterError.onError = (d) {
    final line = d.exceptionAsString().split('\n').take(3).join(' | ');
    if (_seen.add('$_now$line')) {
      _say('ERROR on $_now: $line');
      final at = d.stack?.toString().split('\n').where(
          (l) => l.contains('package:anymex/')).take(3).join(' < ');
      _say('   at $at');
    }
    before?.call(d);
  };
  await _wait(9000);
  await windowManager.setMinimumSize(const Size(300, 400));
  await windowManager.setSize(const Size(393, 852));
  await _wait(3000);
  await _shoot('00_welcome');
  await _more('00_welcome_look', () => _tapText('Get Started'));
  await _more('00_welcome_service', () => _tapText('Next'));
  await _more('00_welcome_use', () => _tapText('Next'));
  Navigator.of(Get.context!, rootNavigator: true).popUntil((r) => r.isFirst);
  await _wait(6000);
  await _shoot('01_home');
  final p = _front();
  if (p != null) {
    p.jumpTo((p.pixels + 640).clamp(0, p.maxScrollExtent));
    await _wait(1500);
    await _shoot('01_home_1');
  }

  final frieren = _media('154587', "Frieren: Beyond Journey's End", ItemType.anime);
  final manga = _media('118586', "Frieren: Beyond Journey's End", ItemType.manga);

  await _page('02_explore', () => _own(const AnimeHomePage()), more: 1);
  await _page('03_you', () => _own(const YouPage()), more: 1);
  await _page('10_library', () => _own(const MyLibrary()));
  await _page('11_history', () => _own(const AnymeXHistoryPage()));
  await _page('12_stats', () => const StatisticsPage());
  await _page('13_user_stats', () => _own(const UserStatsPage()), more: 1);
  await _page('14_local', () => const LocalLibraryPage());
  await _page('15_local_add',
      () => const AddLocalEntryPage(type: ItemType.anime));
  await _page('16_lists', () => const CustomListsEditor(type: ItemType.anime));
  await _page('20_search',
      () => const SearchPage(searchTerm: 'Frieren', type: ItemType.anime),
      wait: 6000);
  await _page('20_search_list',
      () => const SearchPage(searchTerm: 'Frieren', type: ItemType.anime),
      wait: 5000, then: () async {
    await _more('20_search_list', () => _tapText('List'));
  });
  await _page('21_search_empty',
      () => const SearchPage(searchTerm: '', type: ItemType.anime),
      then: () async {
    await _more('22_filters', () => _tapIcon(Icons.tune_rounded));
  });
  await _page('30_details', () => AnimeDetailsPage(media: frieren, tag: 'a'),
      wait: 9000, more: 4);
  await _page('31_details_watch',
      () => AnimeDetailsPage(media: frieren, tag: 'b', initialTabIndex: 1),
      wait: 7000, more: 1);
  await _page('32_details_talk',
      () => AnimeDetailsPage(media: frieren, tag: 'c', initialTabIndex: 2),
      wait: 7000);
  await _page('33_manga', () => MangaDetailsPage(media: manga, tag: 'd'),
      wait: 8000, more: 1);
  await _page('34_comments', () => MediaCommentsPage(media: frieren),
      wait: 6000);
  await _page('35_order',
      () => const WatchOrderPage(title: 'Fate/stay night'), wait: 7000);
  await _page('36_calendar', () => const Calendar(), wait: 7000);
  await _page('37_ai', () => const AIRecommendation(isManga: false),
      wait: 5000);
  await _page(
      '38_community',
      () => const CommunityRecommendationsPage(
          category: 'anime', type: ItemType.anime),
      wait: 6000);
  await _page('40_extensions', () => const ExtensionScreen(), wait: 5000);
  await _page('41_repos', () => const SettingsExtensions());
  await _page('42_test', () => const ExtensionTestPage());
  await _page('43_addons', () => const SettingsAddons());
  await _page('44_manager', () => const SettingsExtensionManager());
  await _page('50_downloads', () => const DownloadScreen());
  await _page('51_active', () => const ActiveDownloads());
  await _page('52_notifications', () => const NotificationScreen());
  await _page('53_profile', () => const ProfilePage());
  await _page('54_user', () => const UserProfilePage(userId: 5276667),
      wait: 8000, more: 2);
  await _page('55_match', () => const CompatibilityInputPage());
  await _page('56_closet', () => const ClosetPage(), wait: 5000);
  await _page('57_watchium', () => const WatchiumPage());
  await _page('58_sauce', () => const SauceFinderView());
  await _page('59_other', () => const OtherFeaturesPage());
  final hero = Get.find<ServiceHandler>().anilistService.trendingAnimes;
  if (hero.isNotEmpty) {
    _art = (hero.first.cover ?? '').startsWith('http')
        ? hero.first.cover!
        : hero.first.poster;
  }
  await _page('17_history_rows', () => _own(ListView(
        padding: const EdgeInsets.fromLTRB(16, 60, 16, 20),
        children: [
          for (final style in HistoryCardStyle.values)
            for (var i = 0; i < 2; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SizedBox(
                  height: getHistoryCardHeight(style, Get.context!),
                  child: HistoryCardGate(
                    cardStyle: style,
                    data: HistoryModel(
                      title: 'Attack on Titan',
                      cover: _art,
                      poster: _art,
                      formattedEpisodeTitle: 'Episode 5',
                      progressTitle: 'First Battle',
                      calculatedProgress: 0.6,
                      progressText: '09:12 left',
                      date: 'Today',
                      isManga: false,
                    ),
                  ),
                ),
              ),
        ],
      )));
  final reader = ReaderController.preview();
  await _page('61_manga_reader', () => Material(
        color: Colors.black,
        child: Stack(children: [
          Positioned.fill(child: Image.network(_art, fit: BoxFit.cover)),
          ReaderTopControls(controller: reader),
          ReaderBottomControls(controller: reader),
        ]),
      ), then: () async {
    await _more('62_reader_settings', () async {
      unawaited(TabbedReaderSettings(controller: reader)
          .showSettings(Get.context!));
      await _wait(1500);
    });
    await _more('62_reader_settings_general', () => _tapText('General'));
  });
  await _page('63_novel_reader', () {
    final novel = NovelReaderController(
      initialChapter: Chapter(number: 3, title: 'The Golden Fairy'),
      chapters: [
        for (var i = 1; i < 49; i++)
          Chapter(number: i.toDouble(), title: 'Chapter $i', link: '$i'),
      ],
      media: _media('0', 'Gosick', ItemType.novel),
    );
    novel.currentChapter.value = novel.initialChapter;
    novel.showControls.value = true;
    novel.progress.value = 0.38;
    return Scaffold(
      body: Stack(children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(22, 130, 22, 0),
          child: Text(
            'The stairs went up so far that the top was lost in the dark. '
            'He counted the steps for a while, then gave up and climbed.',
            style: TextStyle(fontSize: 17, height: 1.65),
          ),
        ),
        NovelTopControls(controller: novel),
        NovelBottomControls(controller: novel),
      ]),
    );
  });
  await _players();
  await _page(
    '60_chapters_panel',
    () => _own(ReaderChaptersPanel(
        isVisible: true,
        asSheet: true,
        onClose: () {},
        onSwitchMode: () {},
        chapters: [
          for (var i = 1; i < 30; i++)
            Chapter(number: i.toDouble(), title: 'Chapter $i', link: '$i'),
        ],
        currentChapter: Chapter(number: 4, title: 'Chapter 4', link: '4'),
        onChapterTap: (_, __) {},
      ),
    ),
  );
  await _page('70_settings', () => const SettingsPage(), more: 1,
      then: () async {
    await _more('70_settings', () => _tapText('Maybe Later'));
  });
  await _page('71_accounts', () => const SettingsAccounts());
  await _page('72_theme', () => const SettingsTheme(), more: 2);
  await _page('73_ui', () => const SettingsUi(), more: 1);
  await _page('74_common', () => const SettingsCommon(), more: 1);
  await _page('75_player', () => const SettingsPlayer(), more: 1);
  await _page('76_reader', () => const SettingsReader(), more: 1);
  await _page('77_downloads', () => const SettingsDownloads());
  await _page('78_services', () => const SettingsServices());
  await _page('79_storage', () => const SettingsStorageManager());
  await _page('80_backup', () => const BackupRestorePage());
  await _page('81_about', () => const AboutPage(), more: 1);
  await _page('82_cards', () => const CardCustomizerPage());
  await _page('83_zones', () => const TapZoneSettingsScreen());
  await _page('84_people', () => const ContributorsPage(), wait: 5000);
}

/// Player controls and panels, on a turned phone.
Future<void> _players() async {
  await windowManager.setSize(const Size(852, 433));
  await _wait(1500);
  final player = Get.put(PlayerController.preview());
  player.showControls.value = true;
  player.episodeList.addAll([
    for (var i = 89; i < 99; i++) Episode(number: '$i', title: 'Episode $i'),
  ]);
  Widget stage(Widget pane) => Material(
        color: Colors.black,
        child: Stack(children: [
          Positioned.fill(
              child: Image.network(_art, fit: BoxFit.cover)),
          const Positioned.fill(child: ThemedCenterControls()),
          const Align(
              alignment: Alignment.topCenter, child: ThemedTopControls()),
          const Align(
              alignment: Alignment.bottomCenter,
              child: ThemedBottomControls()),
          Positioned.fill(child: pane),
        ]),
      );
  final panes = <String, (Widget, Rx<bool>)>{
    'episodes': (EpisodesPane(controller: player), player.isEpisodePaneOpened),
    'subtitles': (TracksPopup(controller: player), player.isTracksPaneOpened),
    'audio': (AudioPopup(controller: player), player.isAudioPaneOpened),
    'speed': (SpeedPopup(controller: player), player.isSpeedPaneOpened),
    'quality': (SourcePopup(controller: player), player.isSourcePaneOpened),
    'settings': (
      PlayerSettingsPane(controller: player),
      player.isSettingsPaneOpened
    ),
  };
  await _page('64_player', () => stage(const SizedBox.shrink()));
  for (final e in panes.entries) {
    await _page('64_player_${e.key}', () => stage(e.value.$1), wait: 700,
        then: () async {
      await _more('64_player_${e.key}', () async {
        e.value.$2.value = true;
        await _wait(1600);
      });
      e.value.$2.value = false;
    });
  }
  await windowManager.setSize(const Size(393, 852));
  await _wait(1500);
}

void main(List<String> args) {
  _out.createSync(recursive: true);
  _say('start');
  app.main(args);
  Future<void>(() async {
    try {
      await _walk().timeout(const Duration(minutes: 14));
      _say('done');
    } catch (e, st) {
      _say('stopped: $e\n$st');
    }
    exit(0);
  });
}
