import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/analytics/analytics_service.dart';
import '../../core/auth/account_session_controller.dart';
import '../../core/auth/google_auth_service.dart';
import '../../core/config/app_config.dart';
import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/error/app_failure.dart';
import '../../core/error/error_reporter.dart';
import '../../core/notifications/reminder_notification_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/digital_time_picker_sheet.dart';
import '../../core/widgets/dillia_logo.dart';
import '../../l10n/app_localizations.dart';
import '../profile/profile_widgets.dart';

enum OnboardingEntryMode { welcome, createAccount, signIn }

/// Başlangıç (onboarding) akışı:
/// - Marka karşılama ekranı (Dillia logo + isim)
/// - 1/5 Dil seçimi (`uygulama_dili`)
/// - 2/5 İngilizce dil seviyesi (`tercih_seviye`: A1, A2, B1, B2 veya Tümü)
/// - 3/5 Günlük kelime sayısı hedefi (`gunluk_kelime_hedefi`: 5–50)
/// - 4/5 Çalışma tercihleri (`tercih_yeni_kelime_sayisi`, `tercih_tekrar_kelime_sayisi`, `ses_acik`, `tema_secimi`)
/// - 5/5 Günlük hatırlatma (`hatirlatma_acik`, `hatirlatma_saati`)
/// - Nasıl çalışır özeti & İsteğe bağlı Google hesap yedekleme
/// Tüm seçimler `SettingsRepository` üzerinden `app_settings` tablosuna kaydedilir
/// ve Profil ve Ayarlar ekranında anında görünür.
class OnboardingFlowScreen extends ConsumerStatefulWidget {
  const OnboardingFlowScreen({
    super.key,
    required this.onComplete,
    this.onGoogleSignUp,
    this.onGoogleSignIn,
    this.initialMode = OnboardingEntryMode.welcome,
    this.skipPostAuthOnboarding = false,
    this.skipAccountStep = false,
  });

  final VoidCallback onComplete;

  /// `true` = yeni hesap açıldı, `false` = bu hesapla zaten kayıt var.
  final Future<bool> Function()? onGoogleSignUp;

  /// `true` = kayıt bulundu ve yüklendi, `false` = kayıt bulunamadı.
  final Future<bool> Function()? onGoogleSignIn;

  final OnboardingEntryMode initialMode;

  /// Profil veya Yedekle kartından açıldığında hesap açılınca doğrudan döner.
  final bool skipPostAuthOnboarding;

  /// Ayarlardan tekrar açıldığında veya zaten giriş yapılmışsa hesap adımını atlar.
  final bool skipAccountStep;

  @override
  ConsumerState<OnboardingFlowScreen> createState() =>
      _OnboardingFlowScreenState();
}

enum _Step {
  welcome,
  language,
  level,
  dailyGoal,
  preferences,
  reminder,
  howItWorks,
  createAccount,
  accountExists,
  signIn,
  accountNotFound,
  offlineAccount,
  loadingProgress,
}

class _OnboardingFlowScreenState extends ConsumerState<OnboardingFlowScreen> {
  static const int _totalSetupSteps = 5;

  late _Step _step;
  _Step _returnAfterOffline = _Step.createAccount;
  bool _authBusy = false;

  // Kullanıcı onboarding seçimleri (Ayarlar'a kaydedilir)
  String _selectedLanguage = 'tr';
  String? _selectedLevel = 'A1';
  int _dailyWordGoal = 10;
  int _preferredNewWords = 5;
  int _preferredReviewWords = 10;
  bool _customSessionCountsTouched = false;
  bool _soundEnabled = true;
  AppThemePreset _themePreset = AppThemePreset.koyu;
  bool _reminderEnabled = false;
  String _reminderHour = '20:00';

  int get _minNewWords {
    try {
      return ref.read(appConfigProvider).kelimeSecimMin;
    } catch (_) {
      return 2;
    }
  }

  int get _maxNewWords {
    try {
      return ref.read(appConfigProvider).kelimeSecimMax;
    } catch (_) {
      return 10;
    }
  }

  @override
  void initState() {
    super.initState();
    _step = switch (widget.initialMode) {
      OnboardingEntryMode.welcome => _Step.welcome,
      OnboardingEntryMode.createAccount => _Step.createAccount,
      OnboardingEntryMode.signIn => _Step.signIn,
    };
    _themePreset = AppColors.currentPreset;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadInitialSettingsIfAvailable();
      try {
        unawaited(ref.read(googleAuthServiceProvider).warmUp());
      } catch (_) {}
    });
  }

  Future<void> _loadInitialSettingsIfAvailable() async {
    try {
      final settings = ref.read(settingsRepositoryProvider);
      final lang = await settings.getAppLanguage();
      final existingLevelRaw =
          await settings.getString('tercih_seviye');
      final goal = await settings.getDailyWordGoal();
      final newWords = await settings.getPreferredNewWordsCount();
      final reviewWords = await settings.getPreferredReviewWordsCount();
      final sound = await settings.isSoundEnabled();
      final preset = await settings.getThemePreset();
      final remEnabled = await settings.isReminderEnabled();
      final remHour = await settings.getReminderHour();
      if (!mounted) return;
      setState(() {
        _selectedLanguage = lang;
        if (existingLevelRaw != null) {
          _selectedLevel =
              existingLevelRaw.trim().isEmpty ? null : existingLevelRaw.trim();
        }
        _dailyWordGoal = goal;
        _preferredNewWords = newWords;
        _preferredReviewWords = reviewWords;
        _soundEnabled = sound;
        _themePreset = preset;
        _reminderEnabled = remEnabled;
        _reminderHour = remHour;
      });
    } catch (_) {
      // Yalıtılmış widget testlerinde veritabanı override edilmemiş olabilir.
    }
  }

  List<String> _watchAvailableLevels() {
    try {
      return ref.watch(_onboardingLevelsProvider).asData?.value ??
          const ['A1', 'A2', 'B1', 'B2'];
    } catch (_) {
      return const ['A1', 'A2', 'B1', 'B2'];
    }
  }

  void _updateDailyGoal(int newGoal) {
    final clamped = newGoal.clamp(5, 50);
    setState(() {
      _dailyWordGoal = clamped;
      if (!_customSessionCountsTouched) {
        _preferredNewWords = (clamped ~/ 2).clamp(_minNewWords, _maxNewWords);
        if (clamped == 5) {
          _preferredNewWords = 5.clamp(_minNewWords, _maxNewWords);
        }
        _preferredReviewWords = clamped.clamp(5, 50);
      }
    });
  }

  Future<void> _persistSelectedPreferences({bool? reminderOverride}) async {
    if (widget.skipPostAuthOnboarding) return;
    final effectiveReminder = reminderOverride ?? _reminderEnabled;
    _reminderEnabled = effectiveReminder;
    try {
      final settings = ref.read(settingsRepositoryProvider);
      await settings.setAppLanguage(_selectedLanguage);
      await settings.setPreferredLevel(_selectedLevel);
      await settings.setDailyWordGoal(_dailyWordGoal);
      await settings.setPreferredNewWordsCount(_preferredNewWords);
      await settings.setPreferredReviewWordsCount(_preferredReviewWords);
      await settings.setSoundEnabled(_soundEnabled);
      await settings.setThemePreset(_themePreset);
      await settings.setReminderHour(_reminderHour);
      await settings.setReminderEnabled(effectiveReminder);
    } catch (_) {
      // Widget testlerinde veritabanı override edilmemiş olabilir.
    }
  }

  Future<void> _applyReminderSchedule(bool enableReminder) async {
    _reminderEnabled = enableReminder;
    try {
      final settings = ref.read(settingsRepositoryProvider);
      await settings.setReminderHour(_reminderHour);
      await settings.setReminderEnabled(enableReminder);
      await ref.read(reminderNotificationServiceProvider).syncWithSettings(
            settings,
            requestPermissionIfNeeded: enableReminder,
          );
    } catch (_) {}
  }

  Future<void> _finishFlow({bool? enableReminder}) async {
    try {
      if (!widget.skipPostAuthOnboarding) {
        await _persistSelectedPreferences(reminderOverride: enableReminder);
        if (enableReminder != null) {
          await _applyReminderSchedule(enableReminder);
        }
      }
      final settings = ref.read(settingsRepositoryProvider);
      await settings.setOnboardingCompleted(true);
      if (!widget.skipPostAuthOnboarding && !widget.skipAccountStep) {
        await ref.read(analyticsServiceProvider).logOnboardingCompleted(
              level: _selectedLevel,
              dailyGoal: _dailyWordGoal,
            );
      }
    } catch (_) {
      // Widget testlerinde veritabanı override edilmemiş olabilir.
    }
    widget.onComplete();
  }

  void _showSignInErrorSnack(Object error, StackTrace stackTrace) {
    try {
      ref.read(errorReporterProvider).record(error, stackTrace);
    } catch (_) {}
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final msg = (error is AppFailure ? error.userMessage(l10n) : null) ??
        l10n.errorSignInFailed;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _trySignUp() async {
    if (_authBusy) return;
    setState(() => _authBusy = true);
    try {
      await _persistSelectedPreferences();
      final signUpAction = widget.onGoogleSignUp ??
          () => ref.read(accountSessionControllerProvider).signUpAndMerge();
      final created = await signUpAction();
      if (!mounted) return;
      if (created) {
        setState(() => _authBusy = false);
        await _finishFlow();
      } else {
        setState(() {
          _authBusy = false;
          _step = _Step.accountExists;
        });
      }
    } on GoogleSignInCancelledException {
      // Kullanıcı iptalinde hata penceresi gösterilmez (debug log GoogleAuthService'te yazılır).
      if (mounted) setState(() => _authBusy = false);
    } catch (e, st) {
      if (!mounted) return;
      if (GoogleAuthService.isNetworkOrOfflineError(e)) {
        setState(() {
          _authBusy = false;
          _returnAfterOffline = _Step.createAccount;
          _step = _Step.offlineAccount;
        });
      } else {
        setState(() => _authBusy = false);
        _showSignInErrorSnack(e, st);
      }
    }
  }

  Future<void> _trySignIn() async {
    if (_authBusy) return;
    final fallbackStep =
        _step == _Step.loadingProgress ? _Step.signIn : _step;
    setState(() => _authBusy = true);
    final signInAction = widget.onGoogleSignIn ??
        () => ref.read(accountSessionControllerProvider).signInExistingAndLoad();
    try {
      final found = await signInAction();
      if (!mounted) return;
      if (found) {
        setState(() => _authBusy = false);
        try {
          await ref
              .read(settingsRepositoryProvider)
              .setOnboardingCompleted(true);
        } catch (_) {}
        widget.onComplete();
      } else {
        setState(() {
          _authBusy = false;
          _step = _Step.accountNotFound;
        });
      }
    } on GoogleSignInCancelledException {
      // Kullanıcı iptalinde hata penceresi gösterilmez, aynı ekranda kalınır.
      if (mounted) setState(() => _authBusy = false);
    } catch (e, st) {
      if (!mounted) return;
      if (GoogleAuthService.isNetworkOrOfflineError(e)) {
        setState(() {
          _authBusy = false;
          _returnAfterOffline = fallbackStep;
          _step = _Step.offlineAccount;
        });
      } else {
        setState(() {
          _authBusy = false;
          _step = fallbackStep;
        });
        _showSignInErrorSnack(e, st);
      }
    }
  }

  void _dismissOfflineScreen() {
    if (widget.skipPostAuthOnboarding) {
      Navigator.of(context).pop();
    } else if (_returnAfterOffline == _Step.createAccount) {
      _finishFlow();
    } else {
      setState(() => _step = _returnAfterOffline);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stepContent = switch (_step) {
      _Step.welcome => _buildWelcome(context),
      _Step.language => _buildLanguage(context),
      _Step.level => _buildLevel(context),
      _Step.dailyGoal => _buildDailyGoal(context),
      _Step.preferences => _buildPreferences(context),
      _Step.reminder => _buildReminder(context),
      _Step.howItWorks => _buildHowItWorks(context),
      _Step.createAccount => _buildCreateAccount(context),
      _Step.accountExists => _buildAccountExists(context),
      _Step.signIn => _buildSignIn(context),
      _Step.accountNotFound => _buildAccountNotFound(context),
      _Step.offlineAccount => _buildOfflineAccount(context),
      _Step.loadingProgress => _buildLoading(context),
    };

    return Scaffold(
      key: Key('onboarding_${_step.name}'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: KeyedSubtree(
              key: ValueKey<_Step>(_step),
              child: stepContent,
            ),
          ),
        ),
      ),
    );
  }

  // Karşılama ekranı: Dillia logo + isim + flashcard önizlemesi + Başla / Zaten hesabım var
  Widget _buildWelcome(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    int dailyCount = 5;
    var monetizationEnabled = false;
    try {
      final AppConfig cfg = ref.watch(appConfigProvider);
      dailyCount = cfg.gunlukYeniKelimeHakki;
      monetizationEnabled = cfg.monetizationEnabled;
    } catch (_) {}

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Spacer(),
        Center(
          child: DilliaBrandLogo(
            key: const Key('onboarding_brand_logo'),
            iconSize: 54,
            textColor: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 26),
        const Center(child: _WelcomeFlashcardHero()),
        const SizedBox(height: 26),
        Text(
          l10n.onboardingTagline,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 10),
        Text(
          monetizationEnabled
              ? l10n.onboardingDailyInfo(dailyCount)
              : l10n.onboardingUnlimitedInfo,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 15.5,
            height: 1.4,
          ),
        ),
        const Spacer(),
        FilledButton(
          key: const Key('onboarding_learn_button'),
          onPressed: () => setState(() => _step = _Step.language),
          child: Text(l10n.wordSelectionLearn),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 54,
          child: OutlinedButton(
            key: const Key('onboarding_existing_button'),
            onPressed: () => setState(() => _step = _Step.signIn),
            child: Text(l10n.onboardingAlreadyHaveAccount),
          ),
        ),
      ],
    );
  }

  // Adım 1 / 5: Arayüz ve çeviri dili
  Widget _buildLanguage(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepHeader(
          currentStep: 1,
          totalSteps: _totalSetupSteps,
          onBack: () => setState(() => _step = _Step.welcome),
        ),
        const SizedBox(height: 16),
        Text(
          l10n.onboardingLanguageTitle,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.onboardingLanguageBody,
          style: TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
        const SizedBox(height: 24),
        GestureDetector(
          key: const Key('onboarding_lang_tr'),
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _selectedLanguage = 'tr'),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _selectedLanguage == 'tr'
                    ? AppColors.accent
                    : AppColors.divider,
                width: _selectedLanguage == 'tr' ? 1.8 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'TR',
                    style: TextStyle(
                      color: AppColors.accentLight,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    l10n.onboardingLanguageTurkish,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(Icons.check_circle_rounded, color: AppColors.accentLight),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.onboardingOtherLanguagesSoon,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        const Spacer(),
        FilledButton(
          key: const Key('onboarding_lang_continue'),
          onPressed: () async {
            await _persistSelectedPreferences();
            if (mounted) setState(() => _step = _Step.level);
          },
          child: Text(l10n.exerciseSpeakContinue),
        ),
      ],
    );
  }

  // Adım 2 / 5: İngilizce Dil Seviyesi (A1, A2, B1, B2, Tümü)
  Widget _buildLevel(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final available = _watchAvailableLevels();

    (String, String) metaForLevel(String lvl) {
      return switch (lvl.toUpperCase()) {
        'A1' => (l10n.onboardingLevelA1Title, l10n.onboardingLevelA1Desc),
        'A2' => (l10n.onboardingLevelA2Title, l10n.onboardingLevelA2Desc),
        'B1' => (l10n.onboardingLevelB1Title, l10n.onboardingLevelB1Desc),
        'B2' => (l10n.onboardingLevelB2Title, l10n.onboardingLevelB2Desc),
        _ => (lvl, l10n.onboardingLevelBody),
      };
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepHeader(
          currentStep: 2,
          totalSteps: _totalSetupSteps,
          onBack: () => setState(() => _step = _Step.language),
        ),
        const SizedBox(height: 14),
        Text(
          l10n.onboardingLevelTitle,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.onboardingLevelBody,
          style: TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final lvl in available) ...[
                  Builder(
                    builder: (_) {
                      final (title, desc) = metaForLevel(lvl);
                      return _SelectableOptionCard(
                        cardKey: Key('onboarding_level_$lvl'),
                        badge: lvl,
                        title: title,
                        subtitle: desc,
                        selected: _selectedLevel == lvl,
                        onTap: () => setState(() => _selectedLevel = lvl),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                _SelectableOptionCard(
                  cardKey: const Key('onboarding_level_all'),
                  badge: '★',
                  title: l10n.onboardingLevelAllTitle,
                  subtitle: l10n.onboardingLevelAllDesc,
                  selected: _selectedLevel == null,
                  onTap: () => setState(() => _selectedLevel = null),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          key: const Key('onboarding_level_continue'),
          onPressed: () async {
            await _persistSelectedPreferences();
            if (mounted) setState(() => _step = _Step.dailyGoal);
          },
          child: Text(l10n.exerciseSpeakContinue),
        ),
      ],
    );
  }

  // Adım 3 / 5: Günlük kelime sayısı hedefi (5, 10, 15, 20, 30 + özel sayaç 5–50)
  Widget _buildDailyGoal(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final presets = <(int, String, String, bool)>[
      (5, l10n.onboardingGoalPreset5Title, l10n.onboardingGoalPreset5Desc, false),
      (10, l10n.onboardingGoalPreset10Title, l10n.onboardingGoalPreset10Desc, true),
      (15, l10n.onboardingGoalPreset15Title, l10n.onboardingGoalPreset15Desc, false),
      (20, l10n.onboardingGoalPreset20Title, l10n.onboardingGoalPreset20Desc, false),
      (30, l10n.onboardingGoalPreset30Title, l10n.onboardingGoalPreset30Desc, false),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepHeader(
          currentStep: 3,
          totalSteps: _totalSetupSteps,
          onBack: () => setState(() => _step = _Step.level),
        ),
        const SizedBox(height: 14),
        Text(
          l10n.onboardingGoalTitle,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.onboardingGoalBody,
          style: TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (count, title, desc, recommended) in presets) ...[
                  _SelectableOptionCard(
                    cardKey: Key('onboarding_goal_$count'),
                    badge: '$count',
                    title: title,
                    subtitle: desc,
                    trailingTag:
                        recommended ? l10n.onboardingGoalRecommendedBadge : null,
                    selected: _dailyWordGoal == count,
                    onTap: () => _updateDailyGoal(count),
                  ),
                  const SizedBox(height: 10),
                ],
                Card(
                  child: CounterPreferenceRow(
                    rowKey: const Key('onboarding_goal_custom_row'),
                    title: l10n.onboardingGoalCustomLabel,
                    value: _dailyWordGoal,
                    min: 5,
                    max: 50,
                    step: 5,
                    minusKey: const Key('onboarding_goal_minus'),
                    plusKey: const Key('onboarding_goal_plus'),
                    onChanged: _updateDailyGoal,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          key: const Key('onboarding_goal_continue'),
          onPressed: () async {
            await _persistSelectedPreferences();
            if (mounted) setState(() => _step = _Step.preferences);
          },
          child: Text(l10n.exerciseSpeakContinue),
        ),
      ],
    );
  }

  // Adım 4 / 5: Oturum kelime sayıları, Ses ve Tema tercihleri
  Widget _buildPreferences(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepHeader(
          currentStep: 4,
          totalSteps: _totalSetupSteps,
          onBack: () => setState(() => _step = _Step.dailyGoal),
        ),
        const SizedBox(height: 14),
        Text(
          l10n.onboardingPrefsTitle,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.onboardingPrefsBody,
          style: TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CounterPreferenceRow(
                      rowKey: const Key('onboarding_pref_new_words_row'),
                      title: l10n.profilePreferredNewWordsTitle,
                      value: _preferredNewWords,
                      min: _minNewWords,
                      max: _maxNewWords,
                      step: 1,
                      minusKey: const Key('onboarding_new_words_minus'),
                      plusKey: const Key('onboarding_new_words_plus'),
                      onChanged: (v) => setState(() {
                        _customSessionCountsTouched = true;
                        _preferredNewWords = v;
                      }),
                    ),
                    Divider(height: 1, color: AppColors.divider),
                    CounterPreferenceRow(
                      rowKey: const Key('onboarding_pref_review_words_row'),
                      title: l10n.profilePreferredReviewWordsTitle,
                      value: _preferredReviewWords,
                      min: 5,
                      max: 50,
                      step: 5,
                      minusKey: const Key('onboarding_review_words_minus'),
                      plusKey: const Key('onboarding_review_words_plus'),
                      onChanged: (v) => setState(() {
                        _customSessionCountsTouched = true;
                        _preferredReviewWords = v;
                      }),
                    ),
                    Divider(height: 1, color: AppColors.divider),
                    SwitchListTile(
                      key: const Key('onboarding_sound_switch'),
                      title: Text(
                        l10n.profileSettingSound,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        l10n.onboardingPrefsSoundSubtitle,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                      activeTrackColor: AppColors.accent,
                      activeThumbColor: AppColors.onAccent,
                      value: _soundEnabled,
                      onChanged: (v) => setState(() => _soundEnabled = v),
                    ),
                    Divider(height: 1, color: AppColors.divider),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.profileSettingTheme,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 14,
                            runSpacing: 12,
                            children: [
                              for (final (preset, label) in [
                                (AppThemePreset.sistem, l10n.themeSystemName),
                                (AppThemePreset.koyu, l10n.themeDarkName),
                                (AppThemePreset.gece, l10n.themeMidnightName),
                                (AppThemePreset.bej, l10n.themeBeigeName),
                                (AppThemePreset.acik, l10n.themeLightName),
                              ])
                                ThemeCircleOption(
                                  key: Key('onboarding_theme_${preset.id}'),
                                  preset: preset,
                                  label: label,
                                  selected: _themePreset == preset,
                                  onTap: () async {
                                    setState(() => _themePreset = preset);
                                    AppColors.applyPreset(preset);
                                    try {
                                      await ref
                                          .read(settingsRepositoryProvider)
                                          .setThemePreset(preset);
                                    } catch (_) {}
                                  },
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.check_circle_outline_rounded,
                    size: 16,
                    color: AppColors.accentLight,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.onboardingPrefsSavedHint,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          key: const Key('onboarding_prefs_continue'),
          onPressed: () async {
            await _persistSelectedPreferences();
            if (mounted) setState(() => _step = _Step.reminder);
          },
          child: Text(l10n.exerciseSpeakContinue),
        ),
      ],
    );
  }

  // Adım 5 / 5: Günlük hatırlatma saati
  Widget _buildReminder(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepHeader(
          currentStep: 5,
          totalSteps: _totalSetupSteps,
          onBack: () => setState(() => _step = _Step.preferences),
          trailing: TextButton(
            onPressed: () async {
              await _persistSelectedPreferences(reminderOverride: false);
              if (mounted) setState(() => _step = _Step.howItWorks);
            },
            child: Text(
              l10n.actionSkip,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
        ),
        const Spacer(),
        const _CircleHeroIcon(icon: Icons.notifications_none),
        const SizedBox(height: 22),
        Text(
          l10n.onboardingReminderTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.onboardingReminderBody,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
        const SizedBox(height: 24),
        Center(
          child: GestureDetector(
            key: const Key('onboarding_reminder_digital_picker'),
            behavior: HitTestBehavior.opaque,
            onTap: () async {
              final picked = await showDigitalTimePickerSheet(
                context,
                initialHourString: _reminderHour,
              );
              if (picked != null && mounted) {
                setState(() => _reminderHour = picked);
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.accent, width: 1.8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    color: AppColors.accentLight,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    _reminderHour,
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2,
                      color: AppColors.accentLight,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          l10n.onboardingReminderChangeHint,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        const Spacer(),
        FilledButton(
          key: const Key('onboarding_remind_continue'),
          onPressed: () async {
            await _persistSelectedPreferences(reminderOverride: true);
            await _applyReminderSchedule(true);
            if (mounted) setState(() => _step = _Step.howItWorks);
          },
          child: Text(l10n.onboardingRemindButton),
        ),
        const SizedBox(height: 10),
        TextButton(
          key: const Key('onboarding_remind_skip'),
          onPressed: () async {
            await _persistSelectedPreferences(reminderOverride: false);
            await _applyReminderSchedule(false);
            if (mounted) setState(() => _step = _Step.howItWorks);
          },
          child: Text(
            l10n.actionNotNow,
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }

  // Nasıl çalışır? (3 adımlı özet)
  Widget _buildHowItWorks(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => setState(() => _step = _Step.reminder),
              icon: const Icon(Icons.chevron_left),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => _finishFlow(),
              child: Text(
                l10n.actionSkip,
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          ],
        ),
        const Spacer(),
        Text(
          l10n.onboardingHowItWorksTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 24),
        _HowCard(
          icon: Icons.notes,
          title: l10n.onboardingHowStep1Title,
          subtitle: l10n.onboardingHowStep1Body,
        ),
        const SizedBox(height: 12),
        _HowCard(
          icon: Icons.crop_landscape_outlined,
          title: l10n.onboardingHowStep2Title,
          subtitle: l10n.onboardingHowStep2Body,
        ),
        const SizedBox(height: 12),
        _HowCard(
          icon: Icons.sync,
          title: l10n.onboardingHowStep3Title,
          subtitle: l10n.onboardingHowStep3Body,
        ),
        const Spacer(),
        FilledButton(
          key: const Key('onboarding_how_next'),
          onPressed: () {
            bool signedIn = false;
            try {
              signedIn = ref.read(activeAccountUidProvider) != null;
            } catch (_) {}
            if (widget.skipAccountStep || signedIn) {
              _finishFlow();
            } else {
              setState(() => _step = _Step.createAccount);
            }
          },
          child: Text(l10n.actionNext),
        ),
      ],
    );
  }

  // Hesabını oluştur (isteğe bağlı Google yedekleme veya hemen başla)
  Widget _buildCreateAccount(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            onPressed: () {
              if (widget.skipPostAuthOnboarding) {
                Navigator.of(context).pop();
              } else {
                setState(() => _step = _Step.howItWorks);
              }
            },
            icon: const Icon(Icons.chevron_left),
          ),
        ),
        const Spacer(),
        const _CircleHeroIcon(icon: Icons.person_outline),
        const SizedBox(height: 24),
        Text(
          l10n.onboardingCreateAccountTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.onboardingCreateAccountBody,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, height: 1.45),
        ),
        const Spacer(),
        _GoogleAuthButton(
          buttonKey: const Key('onboarding_google_signup'),
          label: l10n.onboardingContinueWithGoogle,
          busy: _authBusy,
          onPressed: _trySignUp,
        ),
        const SizedBox(height: 12),
        if (widget.skipPostAuthOnboarding)
          TextButton(
            key: const Key('onboarding_skip_account'),
            onPressed: _authBusy ? null : () => Navigator.of(context).pop(),
            child: Text(
              l10n.actionNotNow,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          )
        else
          FilledButton(
            key: const Key('onboarding_finish_button'),
            onPressed: _authBusy ? null : () => _finishFlow(),
            child: Text(l10n.onboardingStartWithoutAccount),
          ),
      ],
    );
  }

  // Bu hesapla kayıt var
  Widget _buildAccountExists(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            onPressed: () => setState(() => _step = _Step.createAccount),
            icon: const Icon(Icons.chevron_left),
          ),
        ),
        const Spacer(),
        const _CircleHeroIcon(icon: Icons.person_outline),
        const SizedBox(height: 24),
        Text(
          l10n.onboardingAccountExistsTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.onboardingAccountExistsBody,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, height: 1.45),
        ),
        const Spacer(),
        _GoogleAuthButton(
          buttonKey: const Key('account_exists_signin'),
          label: l10n.onboardingSignInButton,
          busy: _authBusy,
          filled: true,
          onPressed: _trySignIn,
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 56,
          child: OutlinedButton(
            onPressed: _authBusy
                ? null
                : () => setState(() => _step = _Step.createAccount),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              overlayColor: Colors.transparent,
              splashFactory: NoSplash.splashFactory,
              side: BorderSide(color: AppColors.divider),
            ),
            child: Text(l10n.onboardingChooseAnotherAccount),
          ),
        ),
      ],
    );
  }

  // Tekrar hoş geldin
  Widget _buildSignIn(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            onPressed: () {
              if (widget.skipPostAuthOnboarding) {
                Navigator.of(context).pop();
              } else {
                setState(() => _step = _Step.welcome);
              }
            },
            icon: const Icon(Icons.chevron_left),
          ),
        ),
        const Spacer(),
        const _CircleHeroIcon(icon: Icons.person_outline),
        const SizedBox(height: 24),
        Text(
          l10n.onboardingWelcomeBackTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.onboardingWelcomeBackBody,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
        const Spacer(),
        _GoogleAuthButton(
          buttonKey: const Key('onboarding_google_signin'),
          label: l10n.onboardingSignInWithGoogle,
          busy: _authBusy,
          onPressed: _trySignIn,
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed:
              _authBusy ? null : () => setState(() => _step = _Step.language),
          child: Text(
            l10n.onboardingNoAccountStartLearn,
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }

  // Bu hesapla kayıt bulunamadı
  Widget _buildAccountNotFound(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            onPressed: () => setState(() => _step = _Step.signIn),
            icon: const Icon(Icons.chevron_left),
          ),
        ),
        const Spacer(),
        const _CircleHeroIcon(icon: Icons.search),
        const SizedBox(height: 24),
        Text(
          l10n.onboardingAccountNotFoundTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.onboardingAccountNotFoundBody,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, height: 1.45),
        ),
        const Spacer(),
        FilledButton(
          onPressed: () => setState(() => _step = _Step.language),
          child: Text(l10n.wordSelectionLearn),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 56,
          child: OutlinedButton(
            onPressed: () => setState(() => _step = _Step.signIn),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              overlayColor: Colors.transparent,
              splashFactory: NoSplash.splashFactory,
              side: BorderSide(color: AppColors.divider),
            ),
            child: Text(l10n.onboardingTryAnotherAccount),
          ),
        ),
      ],
    );
  }

  // İnternet yok (hesap bağlama hatası)
  Widget _buildOfflineAccount(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            onPressed: _dismissOfflineScreen,
            icon: const Icon(Icons.close),
          ),
        ),
        const Spacer(),
        _CircleHeroIcon(
          icon: Icons.cloud_off_outlined,
          iconColor: AppColors.textSecondary,
        ),
        const SizedBox(height: 24),
        Text(
          l10n.offlineAccountTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.offlineAccountBody,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, height: 1.45),
        ),
        const Spacer(),
        _GoogleAuthButton(
          label: l10n.onboardingContinueWithGoogle,
          busy: false,
          onPressed: null,
        ),
        const SizedBox(height: 12),
        TextButton(
          key: const Key('offline_account_ok_button'),
          onPressed: _dismissOfflineScreen,
          child: Text(
            l10n.flashcardDone,
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }

  // İlerlemen yükleniyor
  Widget _buildLoading(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Center(
          child: Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: AppColors.card,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: SizedBox(
              width: 38,
              height: 38,
              child: CircularProgressIndicator(
                color: AppColors.accent,
                strokeWidth: 3.5,
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          l10n.onboardingLoadingTitle,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.onboardingLoadingBody,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
      ],
    );
  }
}

final _onboardingLevelsProvider = StreamProvider<List<String>>((ref) {
  return ref.watch(contentRepositoryProvider).watchAvailableLevels().map(
        (levels) => (<String>{
          'A1',
          'A2',
          'B1',
          'B2',
          ...levels,
        }.toList()
          ..sort()),
      );
});

class _StepHeader extends StatelessWidget {
  const _StepHeader({
    required this.currentStep,
    required this.totalSteps,
    required this.onBack,
    this.trailing,
  });

  final int currentStep;
  final int totalSteps;
  final VoidCallback onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final progress = (currentStep / totalSteps).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: onBack,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: AppColors.card,
                    valueColor: AlwaysStoppedAnimation<Color>(AppColors.accent),
                  ),
                ),
              ),
            ),
            if (trailing != null)
              trailing!
            else
              Padding(
                padding: const EdgeInsets.only(left: 4, right: 8),
                child: Text(
                  l10n.onboardingStepCounter(currentStep, totalSteps),
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _SelectableOptionCard extends StatelessWidget {
  const _SelectableOptionCard({
    required this.cardKey,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.trailingTag,
  });

  final Key cardKey;
  final String badge;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  final String? trailingTag;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: title,
      child: GestureDetector(
        key: cardKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.accent.withValues(alpha: 0.12)
                : AppColors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? AppColors.accent : AppColors.divider,
              width: selected ? 1.8 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.accent.withValues(alpha: 0.22)
                      : AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Text(
                  badge,
                  style: TextStyle(
                    color:
                        selected ? AppColors.accentLight : AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (trailingTag != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accent.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              trailingTag!,
                              style: TextStyle(
                                color: AppColors.accentLight,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? AppColors.accentLight : AppColors.divider,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomeFlashcardHero extends StatelessWidget {
  const _WelcomeFlashcardHero();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 196,
      height: 196,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.rotate(
            angle: 0.14,
            child: Container(
              width: 168,
              height: 176,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: AppColors.divider.withValues(alpha: 0.55),
                ),
              ),
            ),
          ),
          Transform.rotate(
            angle: -0.06,
            child: Container(
              width: 172,
              height: 180,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.coffee_outlined,
                        size: 50,
                        color: AppColors.accentLight,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'coffee',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleHeroIcon extends StatelessWidget {
  const _CircleHeroIcon({
    required this.icon,
    this.iconColor,
  });

  final IconData icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 88,
        height: 88,
        decoration: BoxDecoration(
          color: AppColors.card,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 38,
          color: iconColor ?? AppColors.accentLight,
        ),
      ),
    );
  }
}

class _HowCard extends StatelessWidget {
  const _HowCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: AppColors.accentLight, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoogleAuthButton extends StatelessWidget {
  const _GoogleAuthButton({
    this.buttonKey,
    required this.label,
    required this.busy,
    this.filled = false,
    required this.onPressed,
  });

  final Key? buttonKey;
  final String label;
  final bool busy;
  final bool filled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null;
    final leading = busy
        ? SizedBox(
            width: 19,
            height: 19,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: filled ? AppColors.onAccent : AppColors.accentLight,
            ),
          )
        : Container(
            width: 28,
            height: 28,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: disabled ? 0.55 : 0.96),
              shape: BoxShape.circle,
            ),
            child: GoogleLogoMark(
              size: 20,
              opacity: disabled ? 0.45 : 1.0,
            ),
          );

    final content = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        leading,
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );

    if (filled) {
      return SizedBox(
        height: 56,
        child: FilledButton(
          key: buttonKey,
          onPressed: busy ? null : onPressed,
          child: content,
        ),
      );
    }

    return SizedBox(
      height: 56,
      child: OutlinedButton(
        key: buttonKey,
        onPressed: busy ? null : onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: disabled
              ? Colors.transparent
              : AppColors.card.withValues(alpha: 0.45),
          foregroundColor: AppColors.textPrimary,
          disabledForegroundColor:
              AppColors.textSecondary.withValues(alpha: 0.6),
          overlayColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          side: BorderSide(
            color: disabled
                ? AppColors.divider.withValues(alpha: 0.6)
                : AppColors.divider,
          ),
        ),
        child: content,
      ),
    );
  }
}
