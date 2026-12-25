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
import 'package:anymex/widgets/common/reader_chapters_panel.dart';
import 'package:anymex_extension_runtime_bridge/Models/Source.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';
import 'package:window_manager/window_manager.dart';

final _out = Directory(Platform.environment['PICTURES'] ?? 'pictures');
final _log = File('${_out.path}/log.txt');

void _say(String line) {
  _log.writeAsStringSync('$line\n', mode: FileMode.append, flush: true);
}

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
    {int wait = 3500, int more = 0}) async {
  try {
    unawaited(Get.to<void>(page,
        transition: Transition.noTransition, preventDuplicates: false));
    await _wait(wait);
    await _shoot(name);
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

Future<void> _walk() async {
  await _wait(9000);
  await windowManager.setMinimumSize(const Size(300, 400));
  await windowManager.setSize(const Size(393, 852));
  await _wait(3000);
  await _shoot('00_first');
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

  await _page('02_explore', () => const AnimeHomePage(), more: 1);
  await _page('03_you', () => const YouPage(), more: 1);
  await _page('10_library', () => const MyLibrary());
  await _page('11_history', () => const AnymeXHistoryPage());
  await _page('12_stats', () => const StatisticsPage());
  await _page('13_user_stats', () => const UserStatsPage(), more: 1);
  await _page('14_local', () => const LocalLibraryPage());
  await _page('15_local_add',
      () => const AddLocalEntryPage(type: ItemType.anime));
  await _page('16_lists', () => const CustomListsEditor(type: ItemType.anime));
  await _page('20_search',
      () => const SearchPage(searchTerm: 'Frieren', type: ItemType.anime),
      wait: 6000);
  await _page('21_search_empty',
      () => const SearchPage(searchTerm: '', type: ItemType.anime));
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
  await _page('54_user', () => const UserProfilePage(userId: 1),
      wait: 8000, more: 2);
  await _page('55_match', () => const CompatibilityInputPage());
  await _page('56_closet', () => const ClosetPage(), wait: 5000);
  await _page('57_watchium', () => const WatchiumPage());
  await _page('58_sauce', () => const SauceFinderView());
  await _page('59_other', () => const OtherFeaturesPage());
  await _page(
    '60_chapters_panel',
    () => Scaffold(
      body: ReaderChaptersPanel(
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
  await _page('70_settings', () => const SettingsPage(), more: 1);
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

void main(List<String> args) {
  _out.createSync(recursive: true);
  _say('start');
  app.main(args);
  Future<void>(() async {
    try {
      await _walk().timeout(const Duration(minutes: 12));
      _say('done');
    } catch (e, st) {
      _say('stopped: $e\n$st');
    }
    exit(0);
  });
}
