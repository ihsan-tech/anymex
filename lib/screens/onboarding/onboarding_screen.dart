import 'package:anymex/widgets/anymex_widgets/anymex_image.dart';
import 'package:anymex/widgets/common/round_button.dart';
import 'package:anymex/constants/app_look.dart';
import 'dart:io';

import 'package:anymex/constants/contants.dart';
import 'package:anymex/controllers/service_handler/service_handler.dart';
import 'package:anymex/controllers/services/section_registry.dart';
import 'package:anymex/controllers/settings/settings.dart';
import 'package:anymex/controllers/theme.dart';
import 'package:anymex/database/data_keys/keys.dart';
import 'package:anymex/l10n/l10n_extension.dart';
import 'package:anymex/screens/settings/sub_settings/settings_backup.dart';
import 'package:anymex/utils/function.dart';
import 'package:anymex/utils/logger.dart';
import 'package:anymex/utils/theme_extensions.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_animated_logo.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_selectable_grid.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_text.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_tile.dart';
import 'package:anymex/widgets/anymex_widgets/anymex_tile_builder.dart';
import 'package:anymex/widgets/common/anymex_scaffold.dart';
import 'package:anymex/widgets/non_widgets/snackbar.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:material_3_expressive/material_3_expressive.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  static Future<void> show(BuildContext context) {
    return Navigator.of(context).push(
      PageRouteBuilder(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, __, ___) => const OnboardingScreen(),
        transitionsBuilder: (_, animation, __, child) => FadeTransition(
          opacity: animation,
          child: child,
        ),
      ),
    );
  }

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  static const MethodChannel _utilsChannel =
      MethodChannel('com.ryan.anymex/utils');

  late final AnimationController _logoSpinController;
  final PageController _pageController = PageController();
  final ServiceHandler _serviceHandler = Get.find<ServiceHandler>();
  final Settings _settings = Get.find<Settings>();

  int _currentPage = 0;
  late ServicesType _selectedService;
  bool _isSigningIn = false;

  bool _trackAnime = true;
  bool _trackManga = true;
  bool _trackNovels = false;
  bool _trackMoviesSeries = true;

  bool _storageGranted = false;
  bool _installGranted = false;
  bool _autoComplete = true;

  bool get _hasPermissionsStep => Platform.isAndroid;
  int get _totalSteps => _hasPermissionsStep ? 5 : 4;

  static const List<
      ({
        ServicesType type,
        String label,
        String? asset,
        IconData fallbackIcon,
      })> _trackerOptions = [
    (
      type: ServicesType.anilist,
      label: 'AniList',
      asset: 'assets/images/anilist-icon.png',
      fallbackIcon: Icons.auto_awesome_rounded,
    ),
    (
      type: ServicesType.mal,
      label: 'MyAnimeList',
      asset: 'assets/images/mal-icon.png',
      fallbackIcon: Icons.list_alt_rounded,
    ),
    (
      type: ServicesType.simkl,
      label: 'Simkl',
      asset: 'assets/images/simkl-icon.png',
      fallbackIcon: Icons.movie_filter_rounded,
    ),
    (
      type: ServicesType.kitsu,
      label: 'Kitsu',
      asset: 'assets/images/kitsu-icon.png',
      fallbackIcon: Icons.pets_rounded,
    ),
    (
      type: ServicesType.trakt,
      label: 'Trakt',
      asset: 'assets/images/trakt-icon.png',
      fallbackIcon: Icons.live_tv_rounded,
    ),
    (
      type: ServicesType.mangabaka,
      label: 'MangaBaka',
      asset: 'assets/images/mangabaka-icon.png',
      fallbackIcon: Icons.menu_book_rounded,
    ),
    (
      type: ServicesType.mangaupdates,
      label: 'MangaUpdates',
      asset: 'assets/images/mangaupdates-icon.png',
      fallbackIcon: Icons.import_contacts_rounded,
    ),
    (
      type: ServicesType.offline,
      label: 'Local Only',
      asset: null,
      fallbackIcon: Icons.person_outline_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _logoSpinController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();
    _selectedService = _serviceHandler.serviceType.value;
    if (_selectedService == ServicesType.extensions) {
      _selectedService = ServicesType.anilist;
    }
    _autoComplete = General.autoSwitchToComplete.get<bool>(true);
    if (Platform.isAndroid) {
      _refreshPermissionStatus();
    }
  }

  @override
  void dispose() {
    _logoSpinController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _refreshPermissionStatus() async {
    try {
      final install = await Permission.requestInstallPackages.isGranted;
      final deviceInfo = DeviceInfoPlugin();
      final sdkInt = (await deviceInfo.androidInfo).version.sdkInt;
      bool storage = false;
      if (sdkInt >= 30) {
        storage = await Permission.manageExternalStorage.isGranted;
      } else {
        storage = await Permission.storage.isGranted;
      }
      if (mounted) {
        setState(() {
          _storageGranted = storage;
          _installGranted = install;
        });
      }
    } catch (_) {}
  }

  Future<void> _requestStoragePermission() async {
    if (!Platform.isAndroid) return;
    try {
      final deviceInfo = DeviceInfoPlugin();
      final sdkInt = (await deviceInfo.androidInfo).version.sdkInt;
      bool granted = false;

      if (sdkInt >= 33) {
        final statuses = await [
          Permission.photos,
          Permission.videos,
        ].request();
        if (await Permission.manageExternalStorage.isDenied) {
          final status = await Permission.manageExternalStorage.request();
          if (status.isPermanentlyDenied) {
            await openAppSettings();
            return;
          }
          granted = status.isGranted;
        } else {
          granted = statuses.values.every(
            (s) => s == PermissionStatus.granted || s == PermissionStatus.limited,
          );
        }
      } else if (sdkInt >= 30) {
        final status = await Permission.manageExternalStorage.request();
        if (status.isPermanentlyDenied) {
          await openAppSettings();
          return;
        }
        granted = status.isGranted;
      } else {
        final status = await Permission.storage.request();
        if (status.isPermanentlyDenied) {
          await openAppSettings();
          return;
        }
        granted = status.isGranted;
      }

      if (mounted) setState(() => _storageGranted = granted);
      if (!granted) {
        snackBar(Get.context!.l10n.storagePermissionIsRequiredToDownload);
      }
    } catch (e) {
      Logger.i('Storage permission request failed: $e');
    }
  }

  Future<void> _requestInstallPermission() async {
    final status = await Permission.requestInstallPackages.request();
    if (mounted) setState(() => _installGranted = status.isGranted);
    if (!status.isGranted) {
      snackBar(Get.context!.l10n.installPermissionIsRequiredToUpdate);
    }
  }

  Future<void> _openByDefaultSettings() async {
    bool opened = false;
    try {
      opened = (await _utilsChannel.invokeMethod<bool>(
            'openOpenByDefaultSettings',
          )) ??
          false;
    } catch (_) {}
    if (!opened) opened = await openAppSettings();
    if (!opened) {
      snackBar(Get.context!.l10n.couldntOpenAppSettingsOpenIt);
    }
  }

  void _applyMediaPreferences() {
    final service = _selectedService;
    final registry = SectionRegistry.to;
    final homeScope = SectionScope(
      service: service,
      page: 'home',
      label: 'Home',
    );

    void setSectionEnabled(String id, bool enabled) {
      final list = registry.entriesFor(homeScope);
      final idx = list.indexWhere((e) => e.id == id);
      if (idx != -1 && list[idx].enabled != enabled) {
        registry.toggle(homeScope, id);
      }
    }

    setSectionEnabled('Anime List Button', _trackAnime);
    setSectionEnabled('Manga List Button', _trackManga);
    setSectionEnabled('Novel List Button', _trackNovels);

    final isDesktop = MediaQuery.sizeOf(context).width > 600;
    final useLegacy = _settings.useLegacyNavbar;

    if (service == ServicesType.offline) {
      _settings.navigationTabOrder = [
        'Home',
        if (_trackAnime) 'Anime',
        if (_trackManga) 'Manga',
        if (_trackNovels) 'Novel',
        'Library',
        if (!isDesktop) 'You',
      ];
    } else if (useLegacy) {
      final hasAnime = _trackAnime || _trackMoviesSeries;
      _settings.navigationTabOrder = [
        'Home',
        if (hasAnime && service.supportsAnime) 'Anime',
        if (_trackManga && service.supportsManga) 'Manga',
        if (_trackNovels && service.supportsManga && !hasAnime) 'Novel',
        'Library',
        'Stats',
      ];
    } else {
      final showDiscover =
          _trackAnime || _trackManga || _trackNovels || _trackMoviesSeries;
      _settings.navigationTabOrder = [
        'Home',
        if (showDiscover) 'Discover',
        'Library',
        if (isDesktop) 'History',
        if (isDesktop) 'Stats',
        if (!isDesktop) 'You',
      ];
    }

    if (isDesktop &&
        !_settings.navigationTabOrder.contains(_settings.defaultHomeTab)) {
      _settings.defaultHomeTab = 'Home';
    }
  }

  void _completeOnboarding() {
    _serviceHandler.changeService(_selectedService);
    _applyMediaPreferences();
    General.autoSwitchToComplete.set(_autoComplete);
    General.isFirstTime.set(false);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _goNext() {
    if (_currentPage < _totalSteps - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else {
      _completeOnboarding();
    }
  }

  void _goBack() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Widget _buildCard({required Widget child, EdgeInsetsGeometry? padding}) {
    final colors = context.colors;
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.lookCard,
        borderRadius: BorderRadius.circular(10),
      ),
      child: child,
    );
  }

  Widget _buildStepHeader({
    required String title,
    required String subtitle,
  }) {
    return SizedBox(
      width: double.infinity,
      child: Column(
        children: [
          AnymeXText.semiBold(
            title,
            size: 26,
            textAlign: TextAlign.center,
            maxLines: 2,
          ),
          const SizedBox(height: 8),
          AnymeXText(
            subtitle,
            size: 13.5,
            color: context.lookMuted,
            textAlign: TextAlign.center,
            maxLines: 3,
          ),
        ],
      ),
    );
  }

  Widget _buildGroupTitle(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AnymeXText(text, size: 13, color: context.lookMuted),
      );

  /// First page: posters behind the logo, or a soft glow until they load.
  Widget _buildWelcomeStep() {
    final background = Theme.of(context).colorScheme.surface;
    return Stack(
      fit: StackFit.expand,
      children: [
        const _WelcomePosters(),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                background.withValues(alpha: 0.1),
                background.withValues(alpha: 0.55),
                background,
              ],
              stops: const [0, 0.4, 0.64],
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                AnymeXAnimatedLogo(size: 76, color: context.colors.onSurface),
                const SizedBox(height: 14),
                AnymeXText.semiBold(
                  context.l10n.welcomeToAnymex,
                  size: 28,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                AnymeXText(
                  context.l10n.onboardingTagline,
                  size: 14,
                  color: context.lookMuted,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                ),
                const SizedBox(height: 26),
                _buildMainButton(context.l10n.getStarted, _goNext),
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: () => navigate(() => const BackupRestorePage()),
                  style: TextButton.styleFrom(
                    foregroundColor: context.colors.onSurface,
                    minimumSize: const Size(120, 48),
                  ),
                  icon: const Icon(Icons.folder_outlined, size: 18),
                  label: AnymeXText.semiBold(
                    context.l10n.onboardingRestoreBackup,
                    size: 14,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMainButton(String label, VoidCallback onTap) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: context.colors.primary,
          foregroundColor: context.colors.onPrimary,
          shape: const StadiumBorder(),
        ),
        child: AnymeXText.semiBold(
          label,
          size: 15,
          color: context.colors.onPrimary,
        ),
      ),
    );
  }

  Widget _buildAppearanceStep() {
    final colors = context.colors;
    final themeProvider = Get.find<ThemeController>();
    final activeMode = themeProvider.isSystemMode
        ? 'system'
        : themeProvider.isLightMode
            ? 'light'
            : 'dark';
    final swatches = colorList.take(8).toList();

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildStepHeader(
            title: context.l10n.appearance,
            subtitle: context.l10n.onboardingTagline,
          ),
          const SizedBox(height: 22),
          _buildCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildGroupTitle(context.l10n.appearance),
                AnymeXSelectableGrid<String>(
                  columns: 3,
                  itemHeight: 44,
                  selectedValue: activeMode,
                  items: [
                    AnymeXGridItem(
                      value: 'system',
                      label: context.l10n.themeSystem,
                      icon: Icons.brightness_auto_rounded,
                    ),
                    AnymeXGridItem(
                      value: 'light',
                      label: context.l10n.themeLight,
                      icon: Icons.light_mode_rounded,
                    ),
                    AnymeXGridItem(
                      value: 'dark',
                      label: context.l10n.dark,
                      icon: Icons.dark_mode_rounded,
                    ),
                  ],
                  onSelected: (mode) {
                    if (mode == 'system') {
                      themeProvider.setSystemMode();
                    } else if (mode == 'light') {
                      themeProvider.setLightMode();
                    } else {
                      themeProvider.setDarkMode();
                    }
                    setState(() {});
                  },
                ),
                const SizedBox(height: 14),
                _buildGroupTitle(context.l10n.onboardingColorTheme),
                AnymeXSelectableGrid<String>(
                  columns: 2,
                  itemHeight: 42,
                  selectedValue: themeProvider.currentThemeMode == 'material'
                      ? 'material'
                      : 'default',
                  items: [
                    AnymeXGridItem(
                      value: 'default',
                      label: context.l10n.onboardingCustomPalette,
                      icon: Icons.palette_outlined,
                    ),
                    AnymeXGridItem(
                      value: 'material',
                      label: context.l10n.onboardingDynamicColor,
                      icon: Icons.auto_awesome_outlined,
                    ),
                  ],
                  onSelected: (mode) {
                    if (mode == 'material') {
                      themeProvider.loadDynamicTheme();
                    } else {
                      themeProvider.setDefaultTheme();
                    }
                    setState(() {});
                  },
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = 0; i < swatches.length; i++)
                      GestureDetector(
                        onTap: () {
                          themeProvider.setCustomSeedColor(i);
                          setState(() {});
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: swatches[i],
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: themeProvider.currentThemeMode ==
                                          'custom' &&
                                      themeProvider.seedColor == swatches[i]
                                  ? colors.onSurface
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Obx(
            () => AnymeXTileBuilder<int>(
              items: const [],
              isSelection: false,
              getTitle: (_) => '',
              onItemPressed: (_) {},
              children: [
                AnymeXTile.toggle(
                  icon: Icons.contrast_rounded,
                  title: context.l10n.oledMode,
                  subtitle: context.l10n.goSuperDarkMode,
                  value: themeProvider.isOled,
                  onChanged: (val) {
                    themeProvider.toggleOled(val);
                    setState(() {});
                  },
                ),
                AnymeXTile.toggle(
                  icon: Icons.water_drop_outlined,
                  title: context.l10n.liquidMode,
                  subtitle: context.l10n.makeEverythingGlassyLiquidy,
                  value: _settings.liquidMode,
                  onChanged: (val) {
                    _settings.liquidMode = val;
                    setState(() {});
                  },
                ),
                AnymeXTile.toggle(
                  icon: Icons.color_lens_outlined,
                  title: context.l10n.usePosterColor,
                  subtitle: context.l10n.appliesAnimeMangaPosterColorOn,
                  value: _settings.usePosterColor,
                  onChanged: (val) {
                    _settings.usePosterColor = val;
                    setState(() {});
                  },
                ),
                AnymeXTile.toggle(
                  icon: Icons.grain_rounded,
                  title: context.l10n.grainTextureOverlay,
                  subtitle: context.l10n.applyASubtleFilmGrainTexture,
                  value: _settings.useGrainTexture,
                  onChanged: (val) {
                    _settings.useGrainTexture = val;
                    setState(() {});
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _buildTrackerStep() {
    final colors = context.colors;
    final canSignIn = _selectedService != ServicesType.offline;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildStepHeader(
            title: context.l10n.onboardingChooseServiceTitle,
            subtitle: context.l10n.onboardingChooseServiceSubtitle,
          ),
          const SizedBox(height: 20),
          _buildCard(
            padding: EdgeInsets.zero,
            child: AnymeXSelectableGrid<ServicesType>(
              columns: 2,
              spacing: 10,
              runSpacing: 10,
              itemHeight: 60,
              itemPadding: const EdgeInsets.symmetric(horizontal: 12),
              selectedValue: _selectedService,
              onSelected: (type) {
                setState(() => _selectedService = type);
                _serviceHandler.changeService(type);
              },
              items: [
                for (final opt in _trackerOptions)
                  AnymeXGridItem<ServicesType>(
                    value: opt.type,
                    label: opt.type == ServicesType.offline
                        ? context.l10n.onboardingLocalOnly
                        : opt.label,
                    childBuilder: (context, selected) => Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: context.lookRaised,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: opt.asset != null
                              ? Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Image.asset(
                                    opt.asset!,
                                    fit: BoxFit.contain,
                                    color: opt.type == ServicesType.mangabaka
                                        ? null
                                        : colors.onSurface,
                                    errorBuilder: (_, __, ___) => Icon(
                                      opt.fallbackIcon,
                                      size: 16,
                                      color: colors.onSurface,
                                    ),
                                  ),
                                )
                              : Icon(
                                  opt.fallbackIcon,
                                  size: 17,
                                  color: colors.onSurface,
                                ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: AnymeXText(
                            opt.type == ServicesType.offline
                                ? context.l10n.onboardingLocalOnly
                                : opt.label,
                            size: 13,
                            variant: TextVariant.semiBold,
                            color: colors.onSurface,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (canSignIn)
            _buildCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AnymeXText(
                          _serviceHandler.isLoggedIn.value
                              ? context.l10n.onboardingAccountConnected
                              : context.l10n.onboardingSignInOptional,
                          size: 14,
                          variant: TextVariant.bold,
                          color: colors.onSurface,
                        ),
                        const SizedBox(height: 2),
                        AnymeXText(
                          context.l10n.onboardingSwitchTrackersLater,
                          size: 12,
                          color: colors.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Material(
                    color: colors.primary,
                    shape: const StadiumBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: _isSigningIn
                          ? null
                          : () async {
                              setState(() => _isSigningIn = true);
                              try {
                                await _serviceHandler.login(context);
                              } finally {
                                if (mounted) {
                                  setState(() => _isSigningIn = false);
                                }
                              }
                            },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        child: _isSigningIn
                            ? SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colors.onPrimary,
                                ),
                              )
                            : AnymeXText(
                                context.l10n.signIn,
                                size: 13,
                                variant: TextVariant.bold,
                                color: colors.onPrimary,
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMediaStep() {
    final colors = context.colors;
    final mediaChoices = [
      (
        id: 'anime',
        label: context.l10n.anime,
        subtitle: context.l10n.onboardingAnimeSubtitle,
        icon: Icons.movie_creation_outlined,
        selected: _trackAnime,
      ),
      (
        id: 'manga',
        label: context.l10n.manga,
        subtitle: context.l10n.onboardingMangaSubtitle,
        icon: Icons.menu_book_outlined,
        selected: _trackManga,
      ),
      (
        id: 'novels',
        label: context.l10n.novel,
        subtitle: context.l10n.onboardingNovelsSubtitle,
        icon: Icons.auto_stories_outlined,
        selected: _trackNovels,
      ),
      (
        id: 'movies',
        label: context.l10n.onboardingMoviesSeries,
        subtitle: context.l10n.onboardingMoviesSeriesSubtitle,
        icon: Icons.live_tv_rounded,
        selected: _trackMoviesSeries,
      ),
    ];

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildStepHeader(
            title: context.l10n.onboardingWhatDoYouTrackTitle,
            subtitle: context.l10n.onboardingWhatDoYouTrackSubtitle,
          ),
          const SizedBox(height: 18),
          AnymeXTileBuilder<
              ({
                String id,
                String label,
                String subtitle,
                IconData icon,
                bool selected,
              })>(
            items: mediaChoices,
            isRadio: false,
            isSelection: true,
            isSelected: (item) => item.selected,
            getTitle: (item) => item.label,
            getSubtitle: (item) => item.subtitle,
            getIcon: (item) => item.icon,
            onItemPressed: (item) {
              setState(() {
                switch (item.id) {
                  case 'anime':
                    _trackAnime = !_trackAnime;
                    break;
                  case 'manga':
                    _trackManga = !_trackManga;
                    break;
                  case 'novels':
                    _trackNovels = !_trackNovels;
                    break;
                  case 'movies':
                    _trackMoviesSeries = !_trackMoviesSeries;
                    break;
                }
              });
            },
          ),
          const SizedBox(height: 14),
          _buildCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildGroupTitle(context.l10n.navigationLayout),
                AnymeXSelectableGrid<bool>(
                  columns: 2,
                  itemHeight: 42,
                  selectedValue: _settings.useLegacyNavbar,
                  items: [
                    AnymeXGridItem(
                      value: false,
                      label: context.l10n.navLayoutModern,
                      icon: Icons.explore_outlined,
                    ),
                    AnymeXGridItem(
                      value: true,
                      label: context.l10n.navLayoutLegacy,
                      icon: Icons.view_carousel_outlined,
                    ),
                  ],
                  onSelected: (legacy) {
                    _settings.useLegacyNavbar = legacy;
                    setState(() {});
                  },
                ),
                const SizedBox(height: 14),
                _buildGroupTitle(context.l10n.onboardingTileStyle),
                AnymeXSelectableGrid<int>(
                  columns: 2,
                  itemHeight: 42,
                  selectedValue: _settings.tileStyle,
                  items: [
                    AnymeXGridItem(
                      value: 0,
                      label: context.l10n.tileStyleClassic,
                    ),
                    AnymeXGridItem(
                      value: 1,
                      label: context.l10n.tileStyleM3Expressive,
                    ),
                  ],
                  onSelected: (style) {
                    _settings.tileStyle = style;
                    setState(() {});
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AnymeXTileBuilder<int>(
            items: const [],
            isSelection: false,
            getTitle: (_) => '',
            onItemPressed: (_) {},
            children: [
              AnymeXTile.toggle(
                icon: Icons.task_alt_rounded,
                title: context.l10n.autoSwitchToComplete,
                subtitle: null,
                value: _autoComplete,
                onChanged: (val) => setState(() => _autoComplete = val),
              ),
              AnymeXTile(
                icon: Icons.restore_rounded,
                title: context.l10n.onboardingRestoreBackup,
                subtitle: context.l10n.onboardingRestoreBackupSubtitle,
                onTap: () => navigate(() => const BackupRestorePage()),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _buildPermissionsStep() {
    final colors = context.colors;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildStepHeader(
            title: context.l10n.onboardingPermissionsTitle,
            subtitle: context.l10n.onboardingPermissionsSubtitle,
          ),
          const SizedBox(height: 20),
          AnymeXTileBuilder<int>(
            items: const [],
            isSelection: false,
            getTitle: (_) => '',
            onItemPressed: (_) {},
            children: [
              AnymeXTile.toggle(
                icon: HugeIcons.strokeRoundedFolderSecurity,
                title: context.l10n.storagePermission,
                subtitle: context.l10n.onboardingStorageSubtitle,
                value: _storageGranted,
                onChanged: (val) {
                  if (val) _requestStoragePermission();
                },
              ),
              AnymeXTile.toggle(
                icon: HugeIcons.strokeRoundedDownload01,
                title: context.l10n.installPermission,
                subtitle: context.l10n.onboardingInstallSubtitle,
                value: _installGranted,
                onChanged: (val) {
                  if (val) _requestInstallPermission();
                },
              ),
              AnymeXTile(
                icon: Icons.link_rounded,
                title: context.l10n.openSupportedLinks,
                subtitle: context.l10n.onboardingLinksSubtitle,
                onTap: _openByDefaultSettings,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Material(
                  color: context.lookRaised,
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () async {
                      General.hasJoinedNewDiscord.set(true);
                      await launchUrl(
                        Uri.parse(_settings.discordUrl.value),
                        mode: LaunchMode.externalApplication,
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            HugeIcons.strokeRoundedDiscord,
                            size: 18,
                            color: colors.onSurface,
                          ),
                          const SizedBox(width: 8),
                          AnymeXText(
                            'Discord',
                            size: 13,
                            variant: TextVariant.bold,
                            color: colors.onSurface,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Material(
                  color: context.lookRaised,
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () async {
                      await launchUrl(
                        Uri.parse(_settings.telegramUrl.value),
                        mode: LaunchMode.externalApplication,
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            HugeIcons.strokeRoundedTelegram,
                            size: 18,
                            color: colors.onSurface,
                          ),
                          const SizedBox(width: 8),
                          AnymeXText(
                            'Telegram',
                            size: 13,
                            variant: TextVariant.bold,
                            color: colors.onSurface,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    final colors = context.colors;
    return SizedBox(
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 1; i < _totalSteps; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _currentPage ? 24 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == _currentPage
                        ? colors.primary
                        : context.lookOutline,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ],
          ),
          Row(
            children: [
              RoundButton(
                icon: Icons.arrow_back_ios_new_rounded,
                iconSize: 17,
                label: MaterialLocalizations.of(context).backButtonTooltip,
                onTap: _goBack,
              ),
              const Spacer(),
              TextButton(
                onPressed: _completeOnboarding,
                style: TextButton.styleFrom(
                  foregroundColor: colors.onSurface,
                  minimumSize: const Size(56, 44),
                ),
                child: AnymeXText(context.l10n.actionSkip, size: 14),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width > 600;
    final isFirst = _currentPage == 0;
    final isLast = _currentPage == _totalSteps - 1;
    Widget step(Widget child) => Padding(
          padding: EdgeInsets.fromLTRB(
              isDesktop ? 24 : 16, 16, isDesktop ? 24 : 16, 0),
          child: child,
        );
    final pages = <Widget>[
      _buildWelcomeStep(),
      step(_buildAppearanceStep()),
      step(_buildTrackerStep()),
      step(_buildMediaStep()),
      if (_hasPermissionsStep) step(_buildPermissionsStep()),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_currentPage > 0) {
          _goBack();
        }
      },
      child: AnymeXScaffold(
        showHeader: false,
        body: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: isDesktop ? 560 : double.infinity,
            ),
            child: Column(
              children: [
                if (!isFirst)
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                      child: _buildTopBar(),
                    ),
                  ),
                Expanded(
                  // Without a key the pages would start over when the bars
                  // above and below them appear.
                  key: const ValueKey('onboarding-pages'),
                  child: PageView(
                    controller: _pageController,
                    physics: const NeverScrollableScrollPhysics(),
                    onPageChanged: (index) =>
                        setState(() => _currentPage = index),
                    children: pages,
                  ),
                ),
                if (!isFirst)
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: _buildMainButton(
                        isLast
                            ? context.l10n.getStarted
                            : context.l10n.actionNext,
                        _goNext,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A tilted wall of trending posters.
class _WelcomePosters extends StatelessWidget {
  const _WelcomePosters();

  @override
  Widget build(BuildContext context) {
    final data = Get.find<ServiceHandler>().anilistService;
    return Obx(() {
      final posters = [
        ...data.trendingAnimes,
        ...data.popularAnimes,
      ].map((m) => m.poster).where((p) => p.startsWith('http')).toSet().toList();
      if (posters.length < 8) {
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -0.5),
              radius: 0.9,
              colors: [
                AppLook.glow.withValues(alpha: 0.38),
                AppLook.glow.withValues(alpha: 0),
              ],
            ),
          ),
        );
      }

      return ClipRect(
        child: OverflowBox(
          alignment: Alignment.topCenter,
          maxWidth: MediaQuery.sizeOf(context).width * 1.45,
          maxHeight: double.infinity,
          child: Transform.rotate(
            angle: -0.14,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var column = 0; column < 4; column++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                          left: 5, right: 5, top: column.isEven ? 0 : 46),
                      child: Column(
                        children: [
                          for (var row = 0; row < 4; row++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: AspectRatio(
                                aspectRatio: 0.7,
                                child: AnymeXImage(
                                  imageUrl: posters[
                                      (row * 4 + column) % posters.length],
                                  width: double.infinity,
                                  height: double.infinity,
                                  radius: 10,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    });
  }
}
