import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Çoklu tema üreticisi (Koyu, Gece, Bordo, Krem, Açık) ve kayarak sayfa geçişi.
class _HorizontalSlidePageTransitionsBuilder extends PageTransitionsBuilder {
  const _HorizontalSlidePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (route.isFirst) return child;
    final primaryCurve = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final secondaryCurve = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return SlideTransition(
      position: Tween<Offset>(
        begin: Offset.zero,
        end: const Offset(-0.22, 0),
      ).animate(secondaryCurve),
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(primaryCurve),
        child: child,
      ),
    );
  }
}

abstract final class AppTheme {
  static const double cardRadius = 20;
  static const double buttonRadius = 16;
  static const String primaryFontFamily = 'Inter';
  static const String emojiFontFamily = 'NotoColorEmoji';
  static const List<String> emojiFontFallback = [emojiFontFamily];

  static ThemeData dark() => forPreset(AppThemePreset.koyu);

  static ThemeData forPreset(
    AppThemePreset preset, {
    Brightness platformBrightness = Brightness.dark,
  }) {
    final resolved = preset.resolveForBrightness(platformBrightness);
    final p = AppPalette.forPreset(
      resolved,
      platformBrightness: platformBrightness,
    );
    final brightness = resolved.isDark ? Brightness.dark : Brightness.light;

    final scheme = (resolved.isDark ? ColorScheme.dark : ColorScheme.light)(
      primary: p.accent,
      onPrimary: p.onAccent,
      secondary: p.accentLight,
      onSecondary: p.onAccent,
      surface: p.background,
      onSurface: p.textPrimary,
      onSurfaceVariant: p.textSecondary,
      surfaceContainer: p.card,
      outline: p.divider,
      outlineVariant: p.divider,
      error: p.wrong,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: primaryFontFamily,
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
    );

    final interTextTheme = base.textTheme.apply(
      fontFamily: primaryFontFamily,
      bodyColor: p.textPrimary,
      displayColor: p.textPrimary,
    );

    return base.copyWith(
      scaffoldBackgroundColor: p.background,
      canvasColor: p.background,
      dividerColor: p.divider,
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
      textTheme: interTextTheme.copyWith(
        displayLarge: interTextTheme.displayLarge?.copyWith(
          color: p.textPrimary,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
        displayMedium: interTextTheme.displayMedium?.copyWith(
          color: p.textPrimary,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
        displaySmall: interTextTheme.displaySmall?.copyWith(
          color: p.textPrimary,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        headlineMedium: interTextTheme.headlineMedium?.copyWith(
          color: p.textPrimary,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        headlineSmall: interTextTheme.headlineSmall?.copyWith(
          color: p.textPrimary,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        titleLarge: interTextTheme.titleLarge?.copyWith(
          color: p.textPrimary,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        titleMedium: interTextTheme.titleMedium?.copyWith(
          color: p.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: interTextTheme.bodyLarge?.copyWith(
          color: p.textPrimary,
        ),
        bodyMedium: interTextTheme.bodyMedium?.copyWith(
          color: p.textPrimary,
        ),
        bodySmall: interTextTheme.bodySmall?.copyWith(
          color: p.textSecondary,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        foregroundColor: p.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: p.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(cardRadius)),
          side: resolved.isDark
              ? BorderSide.none
              : BorderSide(color: p.divider, width: 1),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: p.background,
        selectedItemColor: p.accentLight,
        unselectedItemColor: p.textSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        showSelectedLabels: false,
        showUnselectedLabels: false,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.accent,
          foregroundColor: p.onAccent,
          overlayColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          minimumSize: const Size.fromHeight(56),
          textStyle: const TextStyle(
            fontFamily: primaryFontFamily,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(buttonRadius)),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.accentLight,
          overlayColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          side: BorderSide(color: p.accentLight),
          textStyle: const TextStyle(
            fontFamily: primaryFontFamily,
            fontWeight: FontWeight.w700,
          ),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(buttonRadius)),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.textSecondary,
          overlayColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          textStyle: const TextStyle(
            fontFamily: primaryFontFamily,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          overlayColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          overlayColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
        ),
      ),
      switchTheme: const SwitchThemeData(
        overlayColor: WidgetStatePropertyAll(Colors.transparent),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: p.textSecondary,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _HorizontalSlidePageTransitionsBuilder(),
          TargetPlatform.iOS: _HorizontalSlidePageTransitionsBuilder(),
          TargetPlatform.windows: _HorizontalSlidePageTransitionsBuilder(),
          TargetPlatform.macOS: _HorizontalSlidePageTransitionsBuilder(),
          TargetPlatform.linux: _HorizontalSlidePageTransitionsBuilder(),
          TargetPlatform.fuchsia: _HorizontalSlidePageTransitionsBuilder(),
        },
      ),
    );
  }
}
