import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Koyu tema. v1'de tek tema var.
abstract final class AppTheme {
  static const double cardRadius = 20;
  static const double buttonRadius = 16;
  static const String emojiFontFamily = 'NotoColorEmoji';
  static const List<String> emojiFontFallback = [emojiFontFamily];

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: AppColors.accent,
      onPrimary: AppColors.onAccent,
      secondary: AppColors.accentLight,
      onSecondary: AppColors.onAccent,
      surface: AppColors.background,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      surfaceContainer: AppColors.card,
      outline: AppColors.divider,
      outlineVariant: AppColors.divider,
      error: AppColors.wrong,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      canvasColor: AppColors.background,
      dividerColor: AppColors.divider,
      textTheme: base.textTheme
          .apply(
            bodyColor: AppColors.textPrimary,
            displayColor: AppColors.textPrimary,
          )
          .copyWith(
            displayLarge: base.textTheme.displayLarge?.copyWith(
              color: AppColors.textPrimary,
              fontFamilyFallback: emojiFontFallback,
            ),
            displayMedium: base.textTheme.displayMedium?.copyWith(
              color: AppColors.textPrimary,
              fontFamilyFallback: emojiFontFallback,
            ),
            displaySmall: base.textTheme.displaySmall?.copyWith(
              color: AppColors.textPrimary,
              fontFamilyFallback: emojiFontFallback,
            ),
            bodyLarge: base.textTheme.bodyLarge?.copyWith(
              color: AppColors.textPrimary,
              fontFamilyFallback: emojiFontFallback,
            ),
            bodyMedium: base.textTheme.bodyMedium?.copyWith(
              color: AppColors.textPrimary,
              fontFamilyFallback: emojiFontFallback,
            ),
          ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: const CardThemeData(
        color: AppColors.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(cardRadius)),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.background,
        selectedItemColor: AppColors.accentLight,
        unselectedItemColor: AppColors.textSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: TextStyle(fontWeight: FontWeight.w700),
        showUnselectedLabels: true,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: AppColors.onAccent,
          minimumSize: const Size.fromHeight(56),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(buttonRadius)),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.accentLight,
          side: const BorderSide(color: AppColors.accentLight),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(buttonRadius)),
          ),
        ),
      ),
    );
  }
}
