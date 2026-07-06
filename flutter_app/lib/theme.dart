import 'package:flutter/material.dart';

/// Central Material 3 theming for the app: one brand seed, light + dark, plus
/// consistent card / input / app-bar / segmented-button styling. Presentation
/// only — no behaviour lives here.
const _brandSeed = Color(0xFF3B5BDB);

/// Semantic risk colors (used by the gauge and result screen).
const riskSafe = Color(0xFF16A34A);
const riskWarn = Color(0xFFF59E0B);
const riskDanger = Color(0xFFDC2626);

ThemeData appTheme(Brightness brightness) {
  final isLight = brightness == Brightness.light;
  final scheme = ColorScheme.fromSeed(seedColor: _brandSeed, brightness: brightness);
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);

  final radius = BorderRadius.circular(14);

  return base.copyWith(
    scaffoldBackgroundColor:
        isLight ? const Color(0xFFF5F6FA) : const Color(0xFF0F1115),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surface,
      surfaceTintColor: Colors.transparent,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
    ),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 2,
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      titleTextStyle: base.textTheme.titleLarge
          ?.copyWith(fontWeight: FontWeight.w700, color: scheme.onSurface),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest.withValues(alpha: isLight ? 0.5 : 0.35),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: scheme.primary, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      elevation: 2,
      focusElevation: 2,
      hoverElevation: 3,
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant.withValues(alpha: 0.6),
      space: 24,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}

/// Risk color from a probability relative to the decision threshold.
Color riskColor(double probability, double threshold) {
  if (probability >= threshold) return riskDanger;
  if (probability >= threshold * 0.6) return riskWarn;
  return riskSafe;
}

/// Validated categorical series colors (blue, green) in a fixed order — index 0
/// is the primary/best model. Separately tuned per brightness so both pass the
/// dataviz palette validator (lightness band + CVD separation).
List<Color> seriesColors(Brightness brightness) => brightness == Brightness.light
    ? const [Color(0xFF2563EB), Color(0xFF16A34A)]
    : const [Color(0xFF5B8DEF), Color(0xFF2FA85F)];
