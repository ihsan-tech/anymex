import 'package:anymex/constants/app_look.dart';
import 'package:anymex/controllers/service_handler/service_handler.dart';
import 'package:anymex/controllers/services/anilist/anilist_auth.dart';
import 'package:anymex/controllers/settings/settings.dart';
import 'package:anymex/controllers/source/source_controller.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'package:anymex/screens/downloads/download_screen.dart';
import 'package:anymex/screens/extensions/ExtensionScreen.dart';
import 'package:anymex/screens/library/history_page.dart';
import 'package:anymex/screens/library/local/local_library_page.dart';
import 'package:anymex/screens/notifications/notification_controller.dart';
import 'package:anymex/screens/notifications/notification_screen.dart';
import 'package:anymex/screens/other_features.dart';
import 'package:anymex/screens/profile/profile_page.dart';
import 'package:anymex/screens/settings/settings.dart';
import 'package:anymex/screens/settings/sub_settings/settings_about.dart';
import 'package:anymex/screens/settings/sub_settings/settings_accounts.dart';
import 'package:anymex/screens/settings/sub_settings/settings_common.dart';
import 'package:anymex/screens/settings/sub_settings/settings_donation.dart';
import 'package:anymex/screens/stats/user_stats_page.dart';
import 'package:anymex/screens/watchium/watchium_page.dart';
import 'package:anymex/services/commentum_service.dart';
import 'package:anymex/utils/function.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_dialog.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_image.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_section_builder.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_tile.dart';
import 'package:anymex/widgets/common/anymex_scaffold.dart';
import 'package:anymex/widgets/common/policy_sheet.dart';
import 'package:anymex/widgets/non_widgets/settings_sheet.dart';
import 'package:anymex/widgets/non_widgets/snackbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_iconly/flutter_iconly.dart';
import 'package:get/get.dart';
import 'package:iconsax/iconsax.dart';

int unreadNotificationCount() {
  var unread = 0;
  if (Get.isRegistered<AnilistAuth>()) {
    unread += Get.find<AnilistAuth>().unreadAnilistCount.value;
  }
  if (Get.isRegistered<CommentumService>()) {
    unread += Get.find<CommentumService>().unreadNotificationCount.value;
  }
  return unread;
}

/// Picture of the signed-in person for the bottom bar, with a red dot when
/// there is something new.
class YouTabIcon extends StatelessWidget {
  final double size;

  const YouTabIcon({super.key, this.size = 24});

  @override
  Widget build(BuildContext context) {
    final services = Get.find<ServiceHandler>();
    final colors = Theme.of(context).colorScheme;
    return Obx(() {
      final avatar = services.profileData.value.avatar ?? '';
      final signedIn = services.isLoggedIn.value && avatar.isNotEmpty;
      final hasNews = unreadNotificationCount() > 0 ||
          Get.find<SourceController>().extensionUpdatesCount.value > 0;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          if (signedIn)
            ClipOval(
              child: AnymeXImage(
                imageUrl: avatar,
                width: size,
                height: size,
                fit: BoxFit.cover,
                radius: 0,
              ),
            )
          else
            SizedBox(
              width: size,
              height: size,
              child:
                  Icon(IconlyLight.profile, size: 21, color: colors.onSurface),
            ),
          if (hasNews)
            Positioned(
              top: -1,
              right: -1,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: colors.error,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      );
    });
  }
}

class YouPage extends StatelessWidget {
  const YouPage({super.key});

  void _openTabPage(Widget page) => navigate(() => AnymeXScaffold(body: page));

  void _openNotifications() {
    if (!Get.isRegistered<NotificationController>()) {
      Get.put(NotificationController());
    } else {
      final controller = Get.find<NotificationController>();
      if (controller.anilistNotifications.isEmpty) {
        controller.loadAnilistNotifications();
      }
    }
    Get.to(() => const NotificationScreen());
  }

  void _confirmSignOut(BuildContext context, ServiceHandler services) {
    AnymeXDialog(
      title: context.l10n.logoutAction,
      message: services.serviceType.value.displayName,
      confirmText: context.l10n.logoutAction,
      onConfirm: () => services.logout(),
    ).show(context);
  }

  @override
  Widget build(BuildContext context) {
    final services = Get.find<ServiceHandler>();
    final padding = MediaQuery.paddingOf(context);
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      body: Obx(() {
        final service = services.serviceType.value;
        final signedIn = services.isLoggedIn.value;
        final canSignIn = service != ServicesType.extensions &&
            service != ServicesType.offline;
        final canOpenProfile = signedIn && service == ServicesType.anilist;
        final unread = unreadNotificationCount();
        final updates =
            Get.find<SourceController>().extensionUpdatesCount.value;

        return ListView(
          padding: EdgeInsets.fromLTRB(AppLook.gutter, padding.top + 10,
              AppLook.gutter, padding.bottom + 110),
          children: [
            SizedBox(
              height: AppLook.touch,
              child: Center(
                child: AnymeXText.semiBold(context.l10n.account, size: 19),
              ),
            ),
            const SizedBox(height: 18),
            _Person(
              name: services.profileData.value.name ?? '',
              avatar: services.profileData.value.avatar ?? '',
              signedIn: signedIn,
              service: service,
              onTap: canOpenProfile
                  ? () => navigate(() => const ProfilePage())
                  : null,
            ),
            const SizedBox(height: 18),
            AnymeXSectionBuilder(
              children: [
                _SourceRow(
                  service: service,
                  onSwitch: () => SettingsSheet().showServiceSelector(context),
                ),
                if (canOpenProfile)
                  AnymeXTile(
                    icon: IconlyLight.profile,
                    title: context.l10n.viewProfile,
                    onTap: () => navigate(() => const ProfilePage()),
                  ),
                if (canSignIn && !signedIn)
                  AnymeXTile(
                    icon: Icons.login_rounded,
                    title: context.l10n.signIn,
                    onTap: () => services.login(context),
                  ),
              ],
            ),
            AnymeXSectionBuilder(
              title: context.l10n.account,
              children: [
                AnymeXTile(
                  icon: IconlyLight.notification,
                  title: context.l10n.notifications,
                  trailing: _Trailing(unread > 0 ? '$unread' : ''),
                  onTap: _openNotifications,
                ),
                AnymeXTile(
                  icon: Iconsax.user_tag,
                  title: context.l10n.accounts,
                  trailing: const _Trailing(''),
                  onTap: () => navigate(() => const SettingsAccounts()),
                ),
                AnymeXTile(
                  icon: Iconsax.setting,
                  title: context.l10n.labelSettings,
                  trailing: const _Trailing(''),
                  onTap: () => navigate(() => const SettingsPage()),
                ),
                AnymeXTile(
                  icon: Icons.language_rounded,
                  title: context.l10n.labelLanguage,
                  trailing: const _Trailing(''),
                  onTap: () => navigate(() => const SettingsCommon()),
                ),
              ],
            ),
            AnymeXSectionBuilder(
              title: 'AnymeX',
              children: [
                AnymeXTile(
                  icon: Icons.extension_outlined,
                  title: context.l10n.navExtensions,
                  trailing: _Trailing(updates > 0 ? '$updates' : ''),
                  onTap: () => navigate(() => const ExtensionScreen()),
                ),
                AnymeXTile(
                  icon: IconlyLight.download,
                  title: context.l10n.labelDownloads,
                  trailing: const _Trailing(''),
                  onTap: () => navigate(() => const DownloadScreen()),
                ),
                AnymeXTile(
                  icon: Icons.folder_outlined,
                  title: context.l10n.localMedia,
                  subtitle: context.l10n.watchVideoFilesFromDeviceStorage,
                  trailing: const _Trailing(''),
                  onTap: () => navigate(() => const LocalLibraryPage()),
                ),
                AnymeXTile(
                  icon: Iconsax.clock,
                  title: context.l10n.history,
                  trailing: const _Trailing(''),
                  onTap: () => _openTabPage(const AnymeXHistoryPage()),
                ),
                AnymeXTile(
                  icon: IconlyLight.chart,
                  title: context.l10n.stats,
                  trailing: const _Trailing(''),
                  onTap: () => _openTabPage(const UserStatsPage()),
                ),
                AnymeXTile(
                  icon: Icons.people_outline_rounded,
                  title: context.l10n.watchTogether,
                  subtitle: context.l10n.syncWatchPartyWithFriends,
                  trailing: const _Trailing(''),
                  onTap: () => navigate(() => const WatchiumPage()),
                ),
                AnymeXTile(
                  icon: Icons.grid_view_rounded,
                  title: context.l10n.otherFeatures,
                  subtitle: context.l10n.calendarAiPicksAndMore,
                  trailing: const _Trailing(''),
                  onTap: () => navigate(() => const OtherFeaturesPage()),
                ),
                AnymeXTile.toggle(
                  icon: settingsController.isIncognito.value
                      ? Iconsax.eye_slash
                      : Iconsax.eye,
                  title: context.l10n.incognitoMode,
                  subtitle: context.l10n.pauseWatchHistoryAndSync,
                  value: settingsController.isIncognito.value,
                  onChanged: (_) {
                    settingsController.toggleIncognito();
                    snackBar(settingsController.isIncognito.value
                        ? context.l10n.incognitoEnabled2
                        : context.l10n.incognitoDisabled2);
                  },
                ),
              ],
            ),
            AnymeXSectionBuilder(
              title: context.l10n.about,
              children: [
                AnymeXTile(
                  icon: Icons.favorite_border_rounded,
                  title: context.l10n.donate,
                  trailing: const _Trailing(''),
                  onTap: () => navigate(() => const SettingsDonation()),
                ),
                AnymeXTile(
                  icon: Icons.info_outline_rounded,
                  title: context.l10n.labelAbout,
                  trailing: const _Trailing(''),
                  onTap: () => navigate(() => const AboutPage()),
                ),
                AnymeXTile(
                  icon: Icons.lock_outline_rounded,
                  title: context.l10n.termsOfServicePrivacyPolicy,
                  trailing: const _Trailing(''),
                  onTap: () => showPolicySheet(context, PolicyType.tos),
                ),
              ],
            ),
            if (canSignIn && signedIn)
              AnymeXSectionBuilder(
                margin: EdgeInsets.zero,
                children: [
                  AnymeXTile(
                    icon: Icons.logout_rounded,
                    iconColor: colors.error,
                    title: context.l10n.logoutAction,
                    titleStyle: TextStyle(color: colors.error),
                    showChevron: false,
                    onTap: () => _confirmSignOut(context, services),
                  ),
                ],
              ),
          ],
        );
      }),
    );
  }
}

class _Person extends StatelessWidget {
  final String name;
  final String avatar;
  final bool signedIn;
  final ServicesType service;
  final VoidCallback? onTap;

  const _Person({
    required this.name,
    required this.avatar,
    required this.signedIn,
    required this.service,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        children: [
          ClipOval(
            child: signedIn && avatar.isNotEmpty
                ? AnymeXImage(
                    imageUrl: avatar,
                    width: 92,
                    height: 92,
                    fit: BoxFit.cover,
                    radius: 0,
                  )
                : Container(
                    width: 92,
                    height: 92,
                    color: context.lookRaised,
                    child: Icon(IconlyLight.profile,
                        size: 36, color: colors.onSurface),
                  ),
          ),
          const SizedBox(height: 12),
          AnymeXText.semiBold(
            signedIn && name.isNotEmpty ? name : context.l10n.guest,
            size: 18,
            maxLines: 1,
          ),
          const SizedBox(height: 3),
          AnymeXText(
            service.displayName,
            size: 12,
            maxLines: 1,
            color: context.lookMuted,
          ),
        ],
      ),
    );
  }
}

class _SourceRow extends StatelessWidget {
  final ServicesType service;
  final VoidCallback onSwitch;

  const _SourceRow({required this.service, required this.onSwitch});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final asset = service.iconAsset;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onSwitch,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnymeXText(
                    context.l10n.contentSource,
                    size: 12,
                    maxLines: 1,
                    color: context.lookMuted,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (asset != null)
                        Image.asset(
                          asset,
                          width: 22,
                          height: 22,
                          color: service.tintIcon ? colors.onSurface : null,
                        )
                      else
                        Icon(
                          service == ServicesType.offline
                              ? Icons.folder_outlined
                              : Icons.extension_outlined,
                          size: 22,
                          color: colors.onSurface,
                        ),
                      const SizedBox(width: 9),
                      Flexible(
                        child: AnymeXText.semiBold(
                          service.displayName,
                          size: 18,
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: context.lookOutline),
              ),
              child:
                  Icon(Icons.sync_rounded, size: 19, color: colors.onSurface),
            ),
          ],
        ),
      ),
    );
  }
}

class _Trailing extends StatelessWidget {
  final String value;

  const _Trailing(this.value);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (value.isNotEmpty) ...[
          AnymeXText(value, size: 12, color: context.lookMuted),
          const SizedBox(width: 8),
        ],
        Icon(
          Icons.arrow_forward_ios_rounded,
          size: 14,
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
        ),
      ],
    );
  }
}
