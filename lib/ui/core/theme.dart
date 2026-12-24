import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class AppSpacing {
  const AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
}

class AppRadius {
  const AppRadius._();

  static const double sm = 10;
  static const double md = 14;
  static const double lg = 20;
  static const double pill = 999;
}

class AppColors {
  const AppColors._();

  // Brand emerald inspired by Grab, tuned for WCAG AA contrast on surfaces.
  static const Color brandEmerald = Color(0xFF00B14F);
  static const Color lightPrimary = Color(0xFF00873C);
  static const Color lightPrimaryContainer = Color(0xFFD7F5E3);
  static const Color lightOnPrimaryContainer = Color(0xFF003818);

  static const Color lightSecondary = Color(0xFFC94A1A);
  static const Color lightSecondaryContainer = Color(0xFFFFECE4);
  static const Color lightOnSecondaryContainer = Color(0xFF7B2608);

  static const Color lightSurface = Color(0xFFF6F9F6);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightSurfaceHigh = Color(0xFFEAF0EB);
  static const Color lightOnSurface = Color(0xFF151D17);
  static const Color lightOnSurfaceVariant = Color(0xFF49554C);

  static const Color darkPrimary = Color(0xFF4ADE80);
  static const Color darkOnPrimary = Color(0xFF003919);
  static const Color darkPrimaryContainer = Color(0xFF005226);
  static const Color darkOnPrimaryContainer = Color(0xFFB7F7CE);

  static const Color darkSecondary = Color(0xFFFF8F66);
  static const Color darkOnSecondary = Color(0xFF4D1600);
  static const Color darkSecondaryContainer = Color(0xFF6B2409);
  static const Color darkOnSecondaryContainer = Color(0xFFFFDBD0);

  static const Color darkSurface = Color(0xFF0F1511);
  static const Color darkCard = Color(0xFF17201A);
  static const Color darkSurfaceHigh = Color(0xFF222E26);
  static const Color darkOnSurface = Color(0xFFE8EFE9);
  static const Color darkOnSurfaceVariant = Color(0xFFB5C2B8);
}

ThemeData buildAppTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final colorScheme = isDark
      ? const ColorScheme(
          brightness: Brightness.dark,
          primary: AppColors.darkPrimary,
          onPrimary: AppColors.darkOnPrimary,
          primaryContainer: AppColors.darkPrimaryContainer,
          onPrimaryContainer: AppColors.darkOnPrimaryContainer,
          secondary: AppColors.darkSecondary,
          onSecondary: AppColors.darkOnSecondary,
          secondaryContainer: AppColors.darkSecondaryContainer,
          onSecondaryContainer: AppColors.darkOnSecondaryContainer,
          error: Color(0xFFFFB4AB),
          onError: Color(0xFF690005),
          surface: AppColors.darkSurface,
          onSurface: AppColors.darkOnSurface,
          onSurfaceVariant: AppColors.darkOnSurfaceVariant,
          surfaceContainerLowest: AppColors.darkCard,
          surfaceContainerLow: Color(0xFF141C16),
          surfaceContainer: AppColors.darkCard,
          surfaceContainerHigh: AppColors.darkSurfaceHigh,
          outline: Color(0xFF3A473E),
          outlineVariant: Color(0xFF26332A),
        )
      : const ColorScheme(
          brightness: Brightness.light,
          primary: AppColors.lightPrimary,
          onPrimary: Colors.white,
          primaryContainer: AppColors.lightPrimaryContainer,
          onPrimaryContainer: AppColors.lightOnPrimaryContainer,
          secondary: AppColors.lightSecondary,
          onSecondary: Colors.white,
          secondaryContainer: AppColors.lightSecondaryContainer,
          onSecondaryContainer: AppColors.lightOnSecondaryContainer,
          error: Color(0xFFBA1A1A),
          onError: Colors.white,
          surface: AppColors.lightSurface,
          onSurface: AppColors.lightOnSurface,
          onSurfaceVariant: AppColors.lightOnSurfaceVariant,
          surfaceContainerLowest: AppColors.lightCard,
          surfaceContainerLow: Color(0xFFFDFEFD),
          surfaceContainer: AppColors.lightCard,
          surfaceContainerHigh: AppColors.lightSurfaceHigh,
          outline: Color(0xFFB7C4BA),
          outlineVariant: Color(0xFFDCE4DD),
        );

  final baseText = isDark
      ? ThemeData.dark().textTheme
      : ThemeData.light().textTheme;
  final textTheme = GoogleFonts.beVietnamProTextTheme(baseText).apply(
    bodyColor: colorScheme.onSurface,
    displayColor: colorScheme.onSurface,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: colorScheme.surface,
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: colorScheme.surface,
      foregroundColor: colorScheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        color: colorScheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      color: colorScheme.surfaceContainerLowest,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
    ),
    chipTheme: ChipThemeData(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      labelPadding: const EdgeInsets.symmetric(horizontal: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      side: BorderSide(color: colorScheme.outlineVariant),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        textStyle: textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colorScheme.surfaceContainerLowest,
      indicatorColor: colorScheme.primaryContainer,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    ),
  );
}

