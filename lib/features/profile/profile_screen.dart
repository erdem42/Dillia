import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/account_session_controller.dart';
import '../../core/database/database_providers.dart';
import '../../core/sync/sync_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/digital_time_picker_sheet.dart';
import '../../l10n/app_localizations.dart';
import '../exercises/exercise_playground_screen.dart';
import '../onboarding/onboarding_flow_screen.dart';

final _availableLevelsProvider = FutureProvider<List<String>>((ref) async {
  try {
    final levels = await ref.watch(contentRepositoryProvider).getAvailableLevels();
    if (levels.isNotEmpty) return levels;
  } catch (_) {}
  return const ['A1', 'A2', 'B1', 'B2'];
});

/// Profil ve ayarlar ekranı:
/// - Hesapsızken yalnızca "Hesap oluştur" ve "Giriş yap" ("Hesap yok" başlığı yok).
/// - Premium ve "Tüm içeriği indir" kaldırıldı.
/// - Günlük hatırlatma yalnızca dijital 24 saat (`HH:mm`) saat ayarlaması içerir.
/// - "Koyu tema" anahtarı kaldırıldı; 5 tema: Koyu, Gece, Bordo, Krem, Açık.
/// - Seviye ve Dil seçenekleri eklendi.
/// - "İlerlemeyi sil" ve "Hesabı sil" seçenekleri eklendi.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  String? _statusNote;

  Future<void> _openAuthEntry(OnboardingEntryMode mode) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => OnboardingFlowScreen(
          initialMode: mode,
          skipPostAuthOnboarding: true,
          onGoogleSignUp: () =>
              ref.read(accountSessionControllerProvider).signUpAndMerge(),
          onGoogleSignIn: () =>
              ref.read(accountSessionControllerProvider).signInExistingAndLoad(),
          onComplete: () => Navigator.of(ctx).pop(),
        ),
      ),
    );
  }

  Future<void> _handleSignOut() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (ctx) => _FullScreenConfirmPage(
          icon: Icons.logout,
          iconColor: AppColors.accentLight,
          title: l10n.profileSignOutConfirmTitle,
          body: l10n.profileSignOutConfirmBody,
          primaryKey: const Key('confirm_sign_out_button'),
          primaryLabel: l10n.profileSignOutButton,
          primaryColor: AppColors.accent,
          cancelLabel: l10n.actionCancel,
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    await _attemptSignOutWithUnsyncedCheck();
  }

  Future<void> _attemptSignOutWithUnsyncedCheck() async {
    final outcome =
        await ref.read(accountSessionControllerProvider).signOut(force: false);
    if (!mounted) return;

    if (outcome == SignOutOutcome.blockedUnsynced) {
      final action = await Navigator.of(context).push<_UnsyncedAction>(
        MaterialPageRoute<_UnsyncedAction>(
          builder: (_) => const _UnsyncedSignOutPage(),
        ),
      );
      if (action == null || action == _UnsyncedAction.cancel || !mounted) {
        return;
      }
      if (action == _UnsyncedAction.retry) {
        await _attemptSignOutWithUnsyncedCheck();
        return;
      }
      await ref.read(accountSessionControllerProvider).signOut(force: true);
    }

    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _handleResetProgress() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (ctx) => _FullScreenConfirmPage(
          icon: Icons.restart_alt_rounded,
          iconColor: AppColors.wrong,
          title: l10n.profileResetProgressConfirmTitle,
          body: l10n.profileResetProgressConfirmBody,
          primaryKey: const Key('confirm_reset_progress_button'),
          primaryLabel: l10n.profileResetProgressButton,
          primaryColor: AppColors.wrong,
          cancelLabel: l10n.actionCancel,
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    await ref.read(accountSessionControllerProvider).resetProgress();
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _handleDeleteAccount(String? activeUid) async {
    final l10n = AppLocalizations.of(context);
    if (activeUid == null) {
      setState(() => _statusNote = l10n.profileNoAccountToDeleteNotice);
      return;
    }
    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (ctx) => _FullScreenConfirmPage(
          icon: Icons.delete_outline,
          iconColor: AppColors.wrong,
          title: l10n.profileDeleteConfirmTitle,
          body: l10n.profileDeleteConfirmBody,
          primaryKey: const Key('confirm_delete_account_button'),
          primaryLabel: l10n.profileDeleteAccountButton,
          primaryColor: AppColors.wrong,
          cancelLabel: l10n.actionCancel,
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    await ref.read(accountSessionControllerProvider).deleteAccount();
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _selectThemePreset(AppThemePreset preset) async {
    AppColors.applyPreset(preset);
    await ref.read(settingsRepositoryProvider).setThemePreset(preset);
    ref.invalidate(themePresetProvider);
  }

  Future<void> _selectLevel(String? level) async {
    await ref.read(settingsRepositoryProvider).setPreferredLevel(level);
    ref.invalidate(preferredLevelProvider);
  }

  Future<void> _pickDigitalReminderTime(String currentHour) async {
    final picked = await showDigitalTimePickerSheet(
      context,
      initialHourString: currentHour,
    );
    if (picked == null || !mounted) return;
    final settings = ref.read(settingsRepositoryProvider);
    await settings.setReminderHour(picked);
    await settings.setReminderEnabled(true);
    ref
      ..invalidate(reminderHourProvider)
      ..invalidate(reminderEnabledProvider);
  }

  Future<void> _showLanguageSheet() async {
    final l10n = AppLocalizations.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.profileSettingLanguage,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.accent, width: 1.6),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.onboardingLanguageTurkish,
                        style: const TextStyle(
                          fontSize: 16,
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
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final activeUid = ref.watch(activeAccountUidProvider);
    final soundEnabled =
        ref.watch(soundEnabledProvider).asData?.value ?? true;
    final reminderEnabled =
        ref.watch(reminderEnabledProvider).asData?.value ?? false;
    final reminderHour =
        ref.watch(reminderHourProvider).asData?.value ?? '20:00';
    final currentPreset =
        ref.watch(themePresetProvider).asData?.value ?? AppColors.currentPreset;
    final preferredLevel = ref.watch(preferredLevelProvider).asData?.value;
    final availableLevels =
        ref.watch(_availableLevelsProvider).asData?.value ??
            const ['A1', 'A2', 'B1', 'B2'];

    return Scaffold(
      key: const Key('screen_profile'),
      appBar: AppBar(
        title: Text(
          l10n.profileTitle,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // 1. Hesap kartı ("Hesap yok" yazısı kaldırıldı; Hesap oluştur ve Giriş yap yan yana)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: activeUid == null
                  ? Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            key: const Key('profile_create_account_button'),
                            onPressed: () =>
                                _openAuthEntry(OnboardingEntryMode.createAccount),
                            style: FilledButton.styleFrom(
                              overlayColor: Colors.transparent,
                              splashFactory: NoSplash.splashFactory,
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Text(l10n.backupCardButton),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton(
                            key: const Key('profile_sign_in_button'),
                            onPressed: () =>
                                _openAuthEntry(OnboardingEntryMode.signIn),
                            style: OutlinedButton.styleFrom(
                              overlayColor: Colors.transparent,
                              splashFactory: NoSplash.splashFactory,
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Text(l10n.onboardingSignInButton),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.profileSignedInTitle,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                l10n.profileSignedInBody,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 13,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton(
                          key: const Key('profile_sign_out_button'),
                          onPressed: _handleSignOut,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(110, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(l10n.profileSignOutButton),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 14),

          // 2. Ayarlar kartı: Ses, Dijital Günlük hatırlatma, Seviye, Dil, 5 Tema
          Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  key: const Key('profile_sound_switch'),
                  title: Text(
                    l10n.profileSettingSound,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  activeTrackColor: AppColors.accent,
                  activeThumbColor: AppColors.onAccent,
                  value: soundEnabled,
                  onChanged: (v) async {
                    await ref
                        .read(settingsRepositoryProvider)
                        .setSoundEnabled(v);
                    ref.invalidate(soundEnabledProvider);
                  },
                ),
                Divider(height: 1, color: AppColors.divider),

                // Günlük hatırlatma: yalnızca dijital (24s HH:mm) saat ayarlama
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.profileSettingReminder,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      GestureDetector(
                        key: const Key('profile_reminder_digital_time_button'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _pickDigitalReminderTime(reminderHour),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: reminderEnabled
                                ? AppColors.accent.withValues(alpha: 0.16)
                                : AppColors.background,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: reminderEnabled
                                  ? AppColors.accent
                                  : AppColors.divider,
                              width: reminderEnabled ? 1.6 : 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.schedule_rounded,
                                size: 17,
                                color: reminderEnabled
                                    ? AppColors.accentLight
                                    : AppColors.textSecondary,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                reminderHour,
                                key: const Key('profile_reminder_digital_value'),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                  color: reminderEnabled
                                      ? AppColors.accentLight
                                      : AppColors.textPrimary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Switch(
                        key: const Key('profile_reminder_switch'),
                        activeTrackColor: AppColors.accent,
                        activeThumbColor: AppColors.onAccent,
                        value: reminderEnabled,
                        onChanged: (v) async {
                          await ref
                              .read(settingsRepositoryProvider)
                              .setReminderEnabled(v);
                          ref.invalidate(reminderEnabledProvider);
                        },
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: AppColors.divider),

                // Seviye seçimi
                Padding(
                  key: const Key('profile_level_selector'),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.profileSettingLevel,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _OptionPill(
                            key: const Key('profile_level_all'),
                            label: l10n.levelFilterAll,
                            selected: preferredLevel == null,
                            onTap: () => _selectLevel(null),
                          ),
                          for (final lvl in availableLevels)
                            _OptionPill(
                              key: Key('profile_level_$lvl'),
                              label: lvl,
                              selected: preferredLevel == lvl,
                              onTap: () => _selectLevel(lvl),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: AppColors.divider),

                // Dil seçimi
                ListTile(
                  key: const Key('profile_language_tile'),
                  onTap: _showLanguageSheet,
                  title: Text(
                    l10n.profileSettingLanguage,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.onboardingLanguageTurkish,
                        style: TextStyle(
                          color: AppColors.accentLight,
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.chevron_right,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: AppColors.divider),

                // Tema seçimi ("Koyu tema" anahtarı yok; Koyu, Gece, Bordo, Krem, Açık)
                Padding(
                  key: const Key('profile_theme_selector'),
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
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final (preset, label) in [
                            (AppThemePreset.koyu, l10n.themeDarkName),
                            (AppThemePreset.gece, l10n.themeMidnightName),
                            (AppThemePreset.bordo, l10n.themeBordoName),
                            (AppThemePreset.krem, l10n.themeCreamName),
                            (AppThemePreset.acik, l10n.themeLightName),
                          ])
                            _ThemePresetChip(
                              key: Key('theme_chip_${preset.id}'),
                              preset: preset,
                              label: label,
                              selected: currentPreset == preset,
                              onTap: () => _selectThemePreset(preset),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. Veri ve hesap yönetimi kartı: İlerlemeyi sil & Hesabı sil
          Card(
            child: Column(
              children: [
                ListTile(
                  key: const Key('profile_reset_progress_button'),
                  leading: Icon(
                    Icons.restart_alt_rounded,
                    color: AppColors.wrong,
                  ),
                  title: Text(
                    l10n.profileResetProgressButton,
                    style: TextStyle(
                      color: AppColors.wrong,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: _handleResetProgress,
                ),
                Divider(height: 1, color: AppColors.divider),
                ListTile(
                  key: const Key('profile_delete_account_button'),
                  leading: Icon(
                    Icons.delete_outline,
                    color: activeUid != null
                        ? AppColors.wrong
                        : AppColors.textSecondary,
                  ),
                  title: Text(
                    l10n.profileDeleteAccountButton,
                    style: TextStyle(
                      color: activeUid != null
                          ? AppColors.wrong
                          : AppColors.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () => _handleDeleteAccount(activeUid),
                ),
              ],
            ),
          ),

          if (_statusNote != null) ...[
            const SizedBox(height: 10),
            Text(
              _statusNote!,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          ],

          if (kDebugMode) ...[
            const SizedBox(height: 18),
            TextButton(
              key: const Key('profile_playground_button'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ExercisePlaygroundScreen(),
                ),
              ),
              child: Text(
                l10n.exercisePlaygroundOpen,
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OptionPill extends StatelessWidget {
  const _OptionPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.accent.withValues(alpha: 0.16)
              : AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.divider,
            width: selected ? 1.7 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.accentLight : AppColors.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }
}

/// Sayfa 41 ve 42: Tam ekran onay ekranı.
class _FullScreenConfirmPage extends StatelessWidget {
  const _FullScreenConfirmPage({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.body,
    required this.primaryKey,
    required this.primaryLabel,
    required this.primaryColor,
    required this.cancelLabel,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String body;
  final Key primaryKey;
  final String primaryLabel;
  final Color primaryColor;
  final String cancelLabel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Center(
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 38, color: iconColor),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 12),
              Text(
                body,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 16,
                  height: 1.45,
                ),
              ),
              const Spacer(),
              FilledButton(
                key: primaryKey,
                style: FilledButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: AppColors.onAccent,
                  overlayColor: Colors.transparent,
                  splashFactory: NoSplash.splashFactory,
                ),
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(primaryLabel),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    overlayColor: Colors.transparent,
                    splashFactory: NoSplash.splashFactory,
                    side: BorderSide(color: AppColors.divider),
                  ),
                  child: Text(cancelLabel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _UnsyncedAction { retry, forceSignOut, cancel }

class _UnsyncedSignOutPage extends StatelessWidget {
  const _UnsyncedSignOutPage();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Center(
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.warning_amber_rounded,
                    size: 40,
                    color: AppColors.reviewAccent,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                l10n.profileUnsyncedWarningTitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.profileUnsyncedWarningBody,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 16,
                  height: 1.45,
                ),
              ),
              const Spacer(),
              FilledButton(
                key: const Key('retry_unsynced_sign_out_button'),
                onPressed: () =>
                    Navigator.of(context).pop(_UnsyncedAction.retry),
                child: Text(l10n.actionRetry),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                child: OutlinedButton(
                  key: const Key('force_unsynced_sign_out_button'),
                  onPressed: () =>
                      Navigator.of(context).pop(_UnsyncedAction.forceSignOut),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.wrong,
                    overlayColor: Colors.transparent,
                    splashFactory: NoSplash.splashFactory,
                    side: BorderSide(color: AppColors.wrong),
                  ),
                  child: Text(l10n.profileForceSignOutButton),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                child: OutlinedButton(
                  key: const Key('cancel_unsynced_sign_out_button'),
                  onPressed: () =>
                      Navigator.of(context).pop(_UnsyncedAction.cancel),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    overlayColor: Colors.transparent,
                    splashFactory: NoSplash.splashFactory,
                    side: BorderSide(color: AppColors.divider),
                  ),
                  child: Text(l10n.actionCancel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemePresetChip extends StatelessWidget {
  const _ThemePresetChip({
    super.key,
    required this.preset,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final AppThemePreset preset;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.forPreset(preset);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.accent.withValues(alpha: 0.16)
              : AppColors.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.divider,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: p.background,
                shape: BoxShape.circle,
                border: Border.all(color: p.accent, width: 3),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: selected ? AppColors.accentLight : AppColors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
