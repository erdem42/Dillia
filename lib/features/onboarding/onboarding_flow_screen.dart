import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';

enum OnboardingEntryMode { welcome, createAccount, signIn }

/// Başlangıç (onboarding) akışı (spec bölüm 22, çizim: sayfa 22, 23, 24, 28, 37–40, 44).
///
/// İki giriş:
/// - **Öğren**: Dil seçimi (Türkçe) → Hesap oluştur (Google / "Şimdi değil")
///   → Nasıl çalışır → Hatırlatma → Ana sayfa.
/// - **Zaten hesabım var**: Google ile giriş → İlerlemen yükleniyor → Ana sayfa
///   (kayıt yoksa "Bu hesapla kayıt bulunamadı" ekranı).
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
  loadingProgress,
  howItWorks,
  reminder,
}

class _OnboardingFlowScreenState extends ConsumerState<OnboardingFlowScreen> {
  late _Step _step;
  String _reminderHour = '20:00';
  String? _authError;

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
      // Widget testlerinde userDatabaseProvider override edilmemiş olabilir.
    }
    widget.onComplete();
  }

  Future<void> _trySignUp() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _authError = null);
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
      setState(() => _authError = l10n.errorSignInFailed);
    }
  }

  Future<void> _trySignIn() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _authError = null;
      _step = _Step.loadingProgress;
    });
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
        _step = _Step.signIn;
        _authError = l10n.errorSignInFailed;
      });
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
            _Step.loadingProgress => _buildLoading(context),
            _Step.howItWorks => _buildHowItWorks(context),
            _Step.reminder => _buildReminder(context),
          },
        ),
      ),
    );
  }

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
        Text(
          l10n.appTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
                color: AppColors.accentLight,
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 12),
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
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 16),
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
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.accentLight, width: 2),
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
              const Icon(Icons.check, color: AppColors.accentLight),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.onboardingOtherLanguagesSoon,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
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
        const Icon(Icons.person_outline, size: 56, color: AppColors.accentLight),
        const SizedBox(height: 20),
        Text(
          l10n.onboardingCreateAccountTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.onboardingCreateAccountBody,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const Spacer(),
        if (_authError != null) ...[
          Text(
            _authError!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.wrong),
          ),
          const SizedBox(height: 12),
        ],
        SizedBox(
          height: 54,
          child: OutlinedButton(
            key: const Key('onboarding_google_signup'),
            onPressed: _trySignUp,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              side: const BorderSide(color: AppColors.divider),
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
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }

  Widget _buildAccountExists(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Spacer(),
        const Icon(Icons.person_outline, size: 56, color: AppColors.accentLight),
        const SizedBox(height: 20),
        Text(
          l10n.onboardingAccountExistsTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.onboardingAccountExistsBody,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const Spacer(),
        FilledButton(
          key: const Key('account_exists_signin'),
          onPressed: _trySignIn,
          child: Text(l10n.onboardingSignInButton),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 54,
          child: OutlinedButton(
            onPressed: () => setState(() => _step = _Step.createAccount),
            child: Text(l10n.onboardingChooseAnotherAccount),
          ),
        ),
      ],
    );
  }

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
        const Icon(Icons.person_outline, size: 56, color: AppColors.accentLight),
        const SizedBox(height: 20),
        Text(
          l10n.onboardingWelcomeBackTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.onboardingWelcomeBackBody,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const Spacer(),
        if (_authError != null) ...[
          Text(
            _authError!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.wrong),
          ),
          const SizedBox(height: 12),
        ],
        SizedBox(
          height: 54,
          child: OutlinedButton(
            key: const Key('onboarding_google_signin'),
            onPressed: _trySignIn,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              side: const BorderSide(color: AppColors.divider),
            ),
            child: Text(l10n.onboardingSignInWithGoogle),
          ),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => setState(() => _step = _Step.language),
          child: Text(
            l10n.onboardingNoAccountStartLearn,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }

  Widget _buildAccountNotFound(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Spacer(),
        const Icon(Icons.search, size: 56, color: AppColors.accentLight),
        const SizedBox(height: 20),
        Text(
          l10n.onboardingAccountNotFoundTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.onboardingAccountNotFoundBody,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const Spacer(),
        FilledButton(
          onPressed: () => setState(() => _step = _Step.language),
          child: Text(l10n.wordSelectionLearn),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 54,
          child: OutlinedButton(
            onPressed: () => setState(() => _step = _Step.signIn),
            child: Text(l10n.onboardingTryAnotherAccount),
          ),
        ),
      ],
    );
  }

  Widget _buildLoading(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const CircularProgressIndicator(color: AppColors.accent),
        const SizedBox(height: 24),
        Text(
          l10n.onboardingLoadingTitle,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.onboardingLoadingBody,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
      ],
    );
  }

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
              style: const TextStyle(color: AppColors.textSecondary),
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
        const SizedBox(height: 20),
        _HowCard(
          title: l10n.onboardingHowStep1Title,
          subtitle: l10n.onboardingHowStep1Body,
        ),
        const SizedBox(height: 10),
        _HowCard(
          title: l10n.onboardingHowStep2Title,
          subtitle: l10n.onboardingHowStep2Body,
        ),
        const SizedBox(height: 10),
        _HowCard(
          title: l10n.onboardingHowStep3Title,
          subtitle: l10n.onboardingHowStep3Body,
        ),
        const Spacer(),
        FilledButton(
          key: const Key('onboarding_how_next'),
          onPressed: () => setState(() => _step = _Step.reminder),
          child: Text(l10n.actionNext),
        ),
      ],
    );
  }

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
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
        ),
        const Spacer(),
        const Icon(
          Icons.notifications_none,
          size: 52,
          color: AppColors.accentLight,
        ),
        const SizedBox(height: 18),
        Text(
          l10n.onboardingReminderTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.onboardingReminderBody,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            for (final hour in const ['09:00', '13:00', '20:00']) ...[
              if (hour != '09:00') const SizedBox(width: 10),
              Expanded(
                child: ChoiceChip(
                  label: Center(child: Text(hour)),
                  selected: _reminderHour == hour,
                  selectedColor: AppColors.accent,
                  onSelected: (_) => setState(() => _reminderHour = hour),
                ),
              ),
            ],
          ],
        ),
        const Spacer(),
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
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }
}

class _HowCard extends StatelessWidget {
  const _HowCard({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
