import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/analytics/analytics_service.dart';
import '../core/auth/account_session_controller.dart';
import '../core/database/database_providers.dart';
import '../core/error/app_error_boundary.dart';
import '../core/navigation/navigation_providers.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/dillia_logo.dart';
import '../features/onboarding/onboarding_flow_screen.dart';
import '../features/shell/app_shell.dart';
import '../features/splash/splash_screen.dart';
import '../l10n/app_localizations.dart';

class DilliaApp extends ConsumerStatefulWidget {
  const DilliaApp({super.key});

  @override
  ConsumerState<DilliaApp> createState() => _DilliaAppState();
}

class _DilliaAppState extends ConsumerState<DilliaApp> {
  bool _splashCompleted = false;

  @override
  Widget build(BuildContext context) {
    final requireGate = ref.watch(requireOnboardingGateProvider);
    final showSplash = ref.watch(showSplashOnLaunchProvider);
    final preset =
        ref.watch(themePresetProvider).asData?.value ?? AppThemePreset.koyu;
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    AppColors.applyPreset(preset, platformBrightness: platformBrightness);

    final lightTheme = preset == AppThemePreset.sistem
        ? AppTheme.forPreset(AppThemePreset.acik)
        : AppTheme.forPreset(preset, platformBrightness: platformBrightness);
    final darkTheme = preset == AppThemePreset.sistem
        ? AppTheme.forPreset(AppThemePreset.koyu)
        : AppTheme.forPreset(preset, platformBrightness: platformBrightness);
    final themeMode = preset == AppThemePreset.sistem
        ? ThemeMode.system
        : (preset.isDark ? ThemeMode.dark : ThemeMode.light);

    final Widget activeHome;
    if (showSplash && !_splashCompleted) {
      activeHome = SplashScreen(
        onFinished: () {
          if (mounted) {
            setState(() => _splashCompleted = true);
          }
        },
      );
    } else if (requireGate) {
      activeHome = const _OnboardingGate();
    } else {
      activeHome = const AppShell();
    }

    final analyticsObserver =
        ref.watch(analyticsServiceProvider).navigatorObserver;

    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: themeMode,
      // Şimdilik sadece Türkçe (bölüm 16, v1 hazırlığı).
      locale: const Locale('tr'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      navigatorKey: ref.watch(appNavigatorKeyProvider),
      navigatorObservers: [
        ?analyticsObserver,
      ],
      builder: (context, child) => KeyedSubtree(
        key: ValueKey<String>('${preset.id}_${platformBrightness.name}'),
        child: AppErrorBoundary(child: child ?? const SizedBox.shrink()),
      ),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 320),
        child: activeHome,
      ),
    );
  }
}

class _OnboardingGate extends ConsumerWidget {
  const _OnboardingGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeUid = ref.watch(activeAccountUidProvider);
    if (activeUid != null && activeUid.isNotEmpty) {
      return const AppShell();
    }
    final onboardingDoneAsync = ref.watch(onboardingCompletedProvider);
    return onboardingDoneAsync.when(
      loading: () => const Scaffold(
        backgroundColor: DilliaBrandColors.splashBackground,
        body: Center(
          child: DilliaBrandLogo(
            iconSize: 72,
            textColor: Colors.white,
          ),
        ),
      ),
      error: (_, _) => const AppShell(),
      data: (done) {
        if (done) return const AppShell();
        return OnboardingFlowScreen(
          onGoogleSignUp: () =>
              ref.read(accountSessionControllerProvider).signUpAndMerge(),
          onGoogleSignIn: () =>
              ref.read(accountSessionControllerProvider).signInExistingAndLoad(),
          onComplete: () {},
        );
      },
    );
  }
}
