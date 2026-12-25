import 'dart:ui';

import 'package:anymex/constants/app_look.dart';
import 'package:anymex/controllers/service_handler/service_handler.dart';
import 'package:anymex/controllers/services/anilist/anilist_data.dart';
import 'package:anymex/controllers/services/kitsu/kitsu_service.dart';
import 'package:anymex/controllers/services/mal/mal_service.dart';
import 'package:anymex/controllers/services/mangabaka/mangabaka_service.dart';
import 'package:anymex/controllers/services/simkl/simkl_service.dart';
import 'package:anymex/controllers/services/trakt/trakt_service.dart';
import 'package:anymex/controllers/settings/settings.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'package:anymex/models/Media/media.dart';
import 'package:anymex/screens/manga/widgets/search_selector.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_animated_logo.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_image.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/common/carousel/carousel_types.dart';
import 'package:anymex/widgets/common/carousel/themes/big_carousel_cinematic.dart';
import 'package:anymex/widgets/common/round_button.dart';
import 'package:anymex/widgets/header/header.dart';
import 'package:anymex/widgets/non_widgets/settings_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_iconly/flutter_iconly.dart';
import 'package:get/get.dart';

/// What the big poster row on Home shows for each account type.
({List<Media> items, bool isManga}) homeHeroFor(ServicesType service) {
  switch (service) {
    case ServicesType.anilist:
      return (
        items: Get.find<AnilistData>().trendingAnimes.toList(),
        isManga: false
      );
    case ServicesType.mal:
      return (
        items: Get.find<MalService>().trendingAnimes.toList(),
        isManga: false
      );
    case ServicesType.simkl:
      return (
        items: Get.find<SimklService>().trendingMovies.toList(),
        isManga: false
      );
    case ServicesType.trakt:
      return (
        items: Get.find<TraktService>().trendingMovies.toList(),
        isManga: false
      );
    case ServicesType.kitsu:
      return (
        items: Get.find<KitsuService>().trendingAnime.toList(),
        isManga: false
      );
    case ServicesType.mangabaka:
      return (
        items: Get.find<MangaBakaService>().trendingManga.toList(),
        isManga: true
      );
    case ServicesType.mangaupdates:
    case ServicesType.extensions:
    case ServicesType.offline:
      return (items: const <Media>[], isManga: false);
  }
}

class HomeHero extends StatelessWidget {
  final ValueChanged<Media> onActiveChanged;

  const HomeHero({super.key, required this.onActiveChanged});

  @override
  Widget build(BuildContext context) {
    final services = Get.find<ServiceHandler>();
    return Obx(() {
      final service = services.serviceType.value;
      final hero = homeHeroFor(service);
      if (hero.items.isEmpty) return const SizedBox.shrink();
      return BigCarouselCinematic(
        key: ValueKey('home-hero-${service.name}'),
        data: hero.items,
        carouselType: hero.isManga ? CarouselType.manga : CarouselType.anime,
        tagPrefix: 'home',
        onActiveChanged: onActiveChanged,
      );
    });
  }
}

/// Soft light from the open poster, behind the top of the page.
class HomeGlow extends StatelessWidget {
  final ValueNotifier<String> imageUrl;

  const HomeGlow({super.key, required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox(
          height: 420,
          child: ValueListenableBuilder<String>(
            valueListenable: imageUrl,
            builder: (context, url, _) => AnimatedSwitcher(
              duration: const Duration(milliseconds: 700),
              child: url.isEmpty
                  ? const SizedBox.expand()
                  : Stack(
                      key: ValueKey(url),
                      fit: StackFit.expand,
                      children: [
                        ClipRect(
                          child: ImageFiltered(
                            imageFilter:
                                ImageFilter.blur(sigmaX: 50, sigmaY: 50),
                            child: AnymeXImage(
                              imageUrl: url,
                              fit: BoxFit.cover,
                              width: double.infinity,
                              height: 420,
                              radius: 0,
                              memCacheWidth: 90,
                            ),
                          ),
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                surface.withValues(alpha: 0.55),
                                surface.withValues(alpha: 0.72),
                                surface,
                              ],
                              stops: const [0, 0.55, 1],
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Logo (opens the content source list), greeting and search.
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final services = Get.find<ServiceHandler>();
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppLook.gutter),
      child: SizedBox(
        height: AppLook.touch,
        child: Row(
          children: [
            Semantics(
              button: true,
              label: context.l10n.contentSource,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => SettingsSheet().showServiceSelector(context),
                child: SizedBox(
                  width: 38,
                  height: AppLook.touch,
                  child: Center(
                    child:
                        AnymeXAnimatedLogo(size: 38, color: colors.onSurface),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Obx(() {
                final name = services.profileData.value.name ?? '';
                final signedIn = services.isLoggedIn.value && name.isNotEmpty;
                final hey = context.l10n.hey.trim();
                final incognito = settingsController.isIncognito.value;
                return Row(
                  children: [
                    Flexible(
                      child: AnymeXText.semiBold(
                        signedIn ? '$hey $name' : 'AnymeX',
                        size: 20,
                        maxLines: 1,
                      ),
                    ),
                    if (incognito) ...[
                      const SizedBox(width: 8),
                      Icon(Icons.visibility_off_rounded,
                          size: 17, color: context.lookMuted),
                    ],
                  ],
                );
              }),
            ),
            const SizedBox(width: 8),
            Obx(() {
              final offline =
                  services.serviceType.value == ServicesType.offline;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!offline)
                    RoundButton(
                      icon: IconlyLight.search,
                      label: context.l10n.search,
                      onTap: () =>
                          showMediaSearchPickerSheet(context, autoFocus: true),
                    ),
                  if (!settingsController.hasYouTab) ...[
                    const SizedBox(width: 8),
                    const HeaderProfileAvatar(),
                  ],
                ],
              );
            }),
          ],
        ),
      ),
    );
  }
}

/// Shown on Home until the person signs in to the chosen account.
class HomeSignInCard extends StatelessWidget {
  const HomeSignInCard({super.key});

  @override
  Widget build(BuildContext context) {
    final services = Get.find<ServiceHandler>();
    final colors = Theme.of(context).colorScheme;

    return Obx(() {
      final service = services.serviceType.value;
      if (service == ServicesType.offline ||
          service == ServicesType.extensions ||
          services.isLoggedIn.value) {
        return const SizedBox.shrink();
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          decoration: BoxDecoration(
            color: context.lookCard,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(IconlyLight.profile, size: 20, color: colors.onSurface),
              const SizedBox(width: 12),
              Expanded(
                child: AnymeXText(
                  context.l10n.signInToContinue,
                  size: 13,
                  maxLines: 2,
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => services.login(context),
                child: Container(
                  height: 36,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: AnymeXText.semiBold(
                    context.l10n.signIn,
                    size: 13,
                    maxLines: 1,
                    color: colors.onPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}
