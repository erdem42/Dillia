import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/digital_time_picker_sheet.dart';
import '../../l10n/app_localizations.dart';

enum OnboardingEntryMode { welcome, createAccount, signIn }

/// Başlangıç (onboarding) akışı (spec bölüm 22, çizim: sayfa 22, 23, 24, 28, 33, 37–40, 44).
class OnboardingFlowScreen extends ConsumerStatefulWidget {
  const OnboardingFlowScreen({
    super.key,
    required this.onComplete,
    this.onGoogleSignUp,
    this.onGoogleSignIn,
    this.initialMode = OnboardingEntryMode.welcome,
    this.skipPostAuthOnboarding = false,
  });

  final VoidCallback onComplete;

  /// `true` = yeni hesap açıldı, `false` = bu hesapla zaten kayıt var.
  final Future<bool> Function()? onGoogleSignUp;

  /// `true` = kayıt bulundu ve yüklendi, `false` = kayıt bulunamadı.
  final Future<bool> Function()? onGoogleSignIn;

  final OnboardingEntryMode initialMode;

  /// Profil veya Yedekle kartından açıldığında hesap açılınca doğrudan döner.
  final bool skipPostAuthOnboarding;

  @override
  ConsumerState<OnboardingFlowScreen> createState() =>
      _OnboardingFlowScreenState();
}

enum _Step {
  welcome,
  language,
  createAccount,
  accountExists,
  signIn,
  accountNotFound,
  offlineAccount,
  loadingProgress,
  howItWorks,
  reminder,
}

class _OnboardingFlowScreenState extends ConsumerState<OnboardingFlowScreen> {
  late _Step _step;
  _Step _returnAfterOffline = _Step.createAccount;
  String _reminderHour = '20:00';

  @override
  void initState() {
    super.initState();
    _step = switch (widget.initialMode) {
      OnboardingEntryMode.welcome => _Step.welcome,
      OnboardingEntryMode.createAccount => _Step.createAccount,
      OnboardingEntryMode.signIn => _Step.signIn,
    };
  }

  Future<void> _finishFlow({required bool enableReminder}) async {
    try {
      final settings = ref.read(settingsRepositoryProvider);
      if (enableReminder) {
        await settings.setReminderEnabled(true);
        await settings.setReminderHour(_reminderHour);
      }
      await settings.setOnboardingCompleted(true);
      ref
        ..invalidate(reminderEnabledProvider)
        ..invalidate(onboardingCompletedProvider);
    } catch (_) {
      // Widget testlerinde veritabanı override edilmemiş olabilir.
    }
    widget.onComplete();
  }

  Future<void> _trySignUp() async {
    if (widget.onGoogleSignUp == null) {
      if (widget.skipPostAuthOnboarding) {
        await _finishFlow(enableReminder: false);
      } else {
        setState(() => _step = _Step.howItWorks);
      }
      return;
    }
    try {
      final created = await widget.onGoogleSignUp!();
      if (!mounted) return;
      if (created) {
        if (widget.skipPostAuthOnboarding) {
          await _finishFlow(enableReminder: false);
        } else {
          setState(() => _step = _Step.howItWorks);
        }
      } else {
        setState(() => _step = _Step.accountExists);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _returnAfterOffline = _Step.createAccount;
        _step = _Step.offlineAccount;
      });
    }
  }

  Future<void> _trySignIn() async {
    final prevStep = _step;
    setState(() => _step = _Step.loadingProgress);
    if (widget.onGoogleSignIn == null) {
      await _finishFlow(enableReminder: false);
      return;
    }
    try {
      final found = await widget.onGoogleSignIn!();
      if (!mounted) return;
      if (found) {
        await _finishFlow(enableReminder: false);
      } else {
        setState(() => _step = _Step.accountNotFound);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _returnAfterOffline = prevStep == _Step.loadingProgress
            ? _Step.signIn
            : prevStep;
        _step = _Step.offlineAccount;
      });
    }
  }

  void _dismissOfflineScreen() {
    if (widget.skipPostAuthOnboarding) {
      Navigator.of(context).pop();
    } else if (_returnAfterOffline == _Step.createAccount) {
      setState(() => _step = _Step.howItWorks);
    } else {
      setState(() => _step = _returnAfterOffline);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: Key('onboarding_${_step.name}'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: switch (_step) {
            _Step.welcome => _buildWelcome(context),
            _Step.language => _buildLanguage(context),
            _Step.createAccount => _buildCreateAccount(context),
            _Step.accountExists => _buildAccountExists(context),
            _Step.signIn => _buildSignIn(context),
            _Step.accountNotFound => _buildAccountNotFound(context),
            _Step.offlineAccount => _buildOfflineAccount(context),
            _Step.loadingProgress => _buildLoading(context),
            _Step.howItWorks => _buildHowItWorks(context),
            _Step.reminder => _buildReminder(context),
          },
        ),
      ),
    );
  }

  // Sayfa 22: Eğik flash kart görseli + Dillia + Öğren / Zaten hesabım var
  Widget _buildWelcome(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    int dailyCount;
    try {
      dailyCount = ref.watch(appConfigProvider).gunlukYeniKelimeHakki;
    } catch (_) {
      dailyCount = 5;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Spacer(),
        const Center(child: _WelcomeFlashcardHero()),
        const SizedBox(height: 28),
        Text(
          l10n.appTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
                color: AppColors.accentLight,
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.onboardingTagline,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.onboardingDailyInfo(dailyCount),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 16,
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
          height: 56,
          child: OutlinedButton(
            key: const Key('onboarding_existing_button'),
            onPressed: () => setState(() => _step = _Step.signIn),
            child: Text(l10n.onboardingAlreadyHaveAccount),
          ),
        ),
      ],
    );
  }

  // Sayfa 37: Dil seçimi
  Widget _buildLanguage(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            onPressed: () => setState(() => _step = _Step.welcome),
            icon: const Icon(Icons.chevron_left),
          ),
        ),
        const SizedBox(height: 12),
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
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.accent, width: 1.8),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.onboardingLanguageTurkish,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Icon(Icons.check, color: AppColors.accentLight),
            ],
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
          onPressed: () => setState(() => _step = _Step.createAccount),
          child: Text(l10n.exerciseSpeakContinue),
        ),
      ],
    );
  }

  // Sayfa 28: Hesabını oluştur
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
                setState(() => _step = _Step.language);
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
        SizedBox(
          height: 56,
          child: OutlinedButton(
            key: const Key('onboarding_google_signup'),
            onPressed: _trySignUp,
            style: OutlinedButton.styleFrom(
              backgroundColor: AppColors.card.withValues(alpha: 0.45),
              foregroundColor: AppColors.textPrimary,
              overlayColor: Colors.transparent,
              splashFactory: NoSplash.splashFactory,
              side: BorderSide(color: AppColors.divider),
            ),
            child: Text(l10n.onboardingContinueWithGoogle),
          ),
        ),
        const SizedBox(height: 12),
        TextButton(
          key: const Key('onboarding_skip_account'),
          onPressed: () {
            if (widget.skipPostAuthOnboarding) {
              Navigator.of(context).pop();
            } else {
              setState(() => _step = _Step.howItWorks);
            }
          },
          child: Text(
            l10n.actionNotNow,
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }

  // Sayfa 39: Bu hesapla kayıt var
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
        FilledButton(
          key: const Key('account_exists_signin'),
          onPressed: _trySignIn,
          child: Text(l10n.onboardingSignInButton),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 56,
          child: OutlinedButton(
            onPressed: () => setState(() => _step = _Step.createAccount),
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

  // Sayfa 38: Tekrar hoş geldin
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
        SizedBox(
          height: 56,
          child: OutlinedButton(
            key: const Key('onboarding_google_signin'),
            onPressed: _trySignIn,
            style: OutlinedButton.styleFrom(
              backgroundColor: AppColors.card.withValues(alpha: 0.45),
              foregroundColor: AppColors.textPrimary,
              overlayColor: Colors.transparent,
              splashFactory: NoSplash.splashFactory,
              side: BorderSide(color: AppColors.divider),
            ),
            child: Text(l10n.onboardingSignInWithGoogle),
          ),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => setState(() => _step = _Step.language),
          child: Text(
            l10n.onboardingNoAccountStartLearn,
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }

  // Sayfa 40: Bu hesapla kayıt bulunamadı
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

  // Sayfa 33: İnternet yok (hesap bağlama hatası)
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
        SizedBox(
          height: 56,
          child: OutlinedButton(
            onPressed: null,
            style: OutlinedButton.styleFrom(
              overlayColor: Colors.transparent,
              splashFactory: NoSplash.splashFactory,
              disabledForegroundColor:
                  AppColors.textSecondary.withValues(alpha: 0.6),
              side: BorderSide(
                color: AppColors.divider.withValues(alpha: 0.6),
              ),
            ),
            child: Text(l10n.onboardingContinueWithGoogle),
          ),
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

  // Sayfa 44: İlerlemen yükleniyor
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

  // Sayfa 23: Nasıl çalışır? (sol ikonlu kartlar + 2 nokta göstergesi)
  Widget _buildHowItWorks(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => _finishFlow(enableReminder: false),
            child: Text(
              l10n.actionSkip,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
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
        const _PageDots(activeIndex: 0),
        const SizedBox(height: 18),
        FilledButton(
          key: const Key('onboarding_how_next'),
          onPressed: () => setState(() => _step = _Step.reminder),
          child: Text(l10n.actionNext),
        ),
      ],
    );
  }

  // Sayfa 24: Her gün hatırlatalım mı? (3 yuvarlatılmış saat kutusu + 2 nokta)
  Widget _buildReminder(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => _finishFlow(enableReminder: false),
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
        const _PageDots(activeIndex: 1),
        const SizedBox(height: 18),
        FilledButton(
          key: const Key('onboarding_finish_button'),
          onPressed: () => _finishFlow(enableReminder: true),
          child: Text(l10n.onboardingRemindButton),
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => _finishFlow(enableReminder: false),
          child: Text(
            l10n.actionNotNow,
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }
}

class _WelcomeFlashcardHero extends StatelessWidget {
  const _WelcomeFlashcardHero();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      height: 230,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.rotate(
            angle: 0.14,
            child: Container(
              width: 192,
              height: 204,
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
              width: 196,
              height: 210,
              padding: const EdgeInsets.all(14),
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
                        size: 56,
                        color: AppColors.accentLight,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'coffee',
                    style: TextStyle(
                      fontSize: 24,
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

class _PageDots extends StatelessWidget {
  const _PageDots({required this.activeIndex});
  final int activeIndex;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < 2; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Container(
            width: i == activeIndex ? 24 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i == activeIndex ? AppColors.accent : AppColors.divider,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      ],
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
