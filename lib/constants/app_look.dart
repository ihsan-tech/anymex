import 'package:flutter/material.dart';

/// Colours and sizes of the black and white look.
///
/// Used when the app colour is "default". A custom or material colour picked
/// in Settings still builds its own scheme.
abstract final class AppLook {
  static const Color background = Color(0xFF000000);
  static const Color card = Color(0xFF17171A);
  static const Color sheet = Color(0xFF1A1A1E);
  static const Color raised = Color(0xFF26262B);
  static const Color accent = Color(0xFF93A6FF);

  /// The one strong colour: Play, main buttons and switches.
  static const Color action = Color(0xFF4A63F0);

  /// How far along: episodes, sliders.
  static const Color progress = Color(0xFF6F87FF);

  /// Corners of floating panels.
  static const double panelRadius = 36;
  static const Color glow = Color(0xFF4664FF);
  static const Color danger = Color(0xFFFF8A8A);

  static const double gutter = 16;
  static const double touch = 44;

  static final ColorScheme dark = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: Brightness.dark,
    dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
  ).copyWith(
    primary: Colors.white,
    onPrimary: background,
    primaryContainer: const Color(0xFF2C2C2C),
    onPrimaryContainer: Colors.white,
    secondary: accent,
    onSecondary: background,
    secondaryContainer: const Color(0xFF242424),
    onSecondaryContainer: Colors.white,
    tertiary: accent,
    onTertiary: background,
    tertiaryContainer: const Color(0xFF20263D),
    onTertiaryContainer: const Color(0xFFC9D3FF),
    error: danger,
    onError: const Color(0xFF2A0A0A),
    errorContainer: const Color(0xFF2E1616),
    onErrorContainer: const Color(0xFFFF9A9A),
    surface: background,
    onSurface: Colors.white,
    onSurfaceVariant: const Color(0xFFA3A3A3),
    surfaceDim: background,
    surfaceBright: const Color(0xFF2E2E2E),
    surfaceContainerLowest: const Color(0xFF050505),
    surfaceContainerLow: const Color(0xFF1A1A1E),
    surfaceContainer: const Color(0xFF1A1A1A),
    surfaceContainerHigh: const Color(0xFF202020),
    surfaceContainerHighest: const Color(0xFF2C2C2C),
    outline: const Color(0xFF6B6B6B),
    outlineVariant: const Color(0xFF333333),
    inverseSurface: Colors.white,
    onInverseSurface: background,
    inversePrimary: background,
    surfaceTint: Colors.transparent,
  );

  static final ColorScheme light = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: Brightness.light,
    dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
  ).copyWith(
    primary: background,
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFFE4E4E4),
    onPrimaryContainer: background,
    secondary: const Color(0xFF3F5BD9),
    onSecondary: Colors.white,
    secondaryContainer: const Color(0xFFE9E9EB),
    onSecondaryContainer: background,
    tertiary: const Color(0xFF3F5BD9),
    onTertiary: Colors.white,
    tertiaryContainer: const Color(0xFFDDE3FF),
    onTertiaryContainer: const Color(0xFF1B2A6B),
    surface: const Color(0xFFF7F7F8),
    onSurface: background,
    onSurfaceVariant: const Color(0xFF5F5F63),
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: const Color(0xFFF1F1F2),
    surfaceContainer: const Color(0xFFECECEE),
    surfaceContainerHigh: const Color(0xFFE6E6E8),
    surfaceContainerHighest: const Color(0xFFDDDDE0),
    outline: const Color(0xFF8A8A8F),
    outlineVariant: const Color(0xFFD5D5D9),
    surfaceTint: Colors.transparent,
  );
}

extension AppLookContext on BuildContext {
  bool get _isDark => Theme.of(this).brightness == Brightness.dark;

  /// Group card on a page.
  Color get lookCard => _isDark
      ? Color.alphaBlend(
          Theme.of(this).colorScheme.onSurface.withValues(alpha: 0.09),
          Theme.of(this).colorScheme.surface)
      : Colors.white;

  /// Bottom sheet and dialog background.
  Color get lookSheet => _isDark
      ? Color.alphaBlend(
          Theme.of(this).colorScheme.onSurface.withValues(alpha: 0.105),
          Theme.of(this).colorScheme.surface)
      : Colors.white;

  /// Selected part of a segmented control, round buttons.
  Color get lookRaised => _isDark
      ? Color.alphaBlend(
          Theme.of(this).colorScheme.onSurface.withValues(alpha: 0.18),
          Theme.of(this).colorScheme.surface)
      : const Color(0xFFE3E3E6);

  Color get lookMuted =>
      Theme.of(this).colorScheme.onSurface.withValues(alpha: 0.64);

  Color get lookLine =>
      Theme.of(this).colorScheme.onSurface.withValues(alpha: 0.07);

  Color get lookOutline =>
      Theme.of(this).colorScheme.onSurface.withValues(alpha: 0.28);
}
