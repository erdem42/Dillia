import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/account_session_controller.dart';
import '../../core/content_update/content_updater.dart';
import '../../core/database/database_providers.dart';
import '../../core/sync/sync_service.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../exercises/exercise_playground_screen.dart';
import '../monetization/monetization_navigation.dart';
import '../onboarding/onboarding_flow_screen.dart';

/// Profil ve ayarlar (çizim: ekran çizimleri MVP, sayfa 16, 41–43 & 46, P15 & P16).
/// Kural: Ayarlardan açılan bir premium test anahtarı yoktur (bölüm 16).
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _downloadingAll = false;
  String? _downloadFeedback;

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
    // Sayfa 42: Tam ekran Çıkış yap onayı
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
      // Sayfa 43: Tam ekran "Bazı cevapların henüz kaydedilmedi" (3 düğmeli)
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

  Future<void> _handleDeleteAccount() async {
    final l10n = AppLocalizations.of(context);
    // Sayfa 41: Tam ekran Hesabı sil onayı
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

  Future<void> _handleDownloadAllContent() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _downloadingAll = true;
      _downloadFeedback = null;
    });
    final updater = ref.read(contentUpdaterProvider);
    final ok =
        updater == null ? true : await updater.downloadAllRemainingPackages();
    if (mounted) {
      setState(() {
        _downloadingAll = false;
        _downloadFeedback =
            ok ? l10n.downloadAllContentDone : l10n.downloadAllContentOffline;
      });
    }
  }

  Future<void> _selectThemePreset(AppThemePreset preset) async {
    AppColors.applyPreset(preset);
    await ref.read(settingsRepositoryProvider).setThemePreset(preset);
    ref.invalidate(themePresetProvider);
  }

  Future<void> _selectReminderHour(String hour) async {
    final settings = ref.read(settingsRepositoryProvider);
    await settings.setReminderHour(hour);
    await settings.setReminderEnabled(true);
    ref
      ..invalidate(reminderHourProvider)
      ..invalidate(reminderEnabledProvider);
  }

  Future<void> _pickCustomReminderTime(String currentHour) async {
    final parts = currentHour.split(':');
    final initialHour = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 20) : 20;
    final initialMin = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;

    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initialHour, minute: initialMin),
      builder: (ctx, child) {
        return MediaQuery(
          data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked == null || !mounted) return;
    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    await _selectReminderHour(formatted);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final activeUid = ref.watch(activeAccountUidProvider);
    final isPremium =
        ref.watch(dailyQuotaProvider).asData?.value.isPremium ?? false;
    final soundEnabled =
        ref.watch(soundEnabledProvider).asData?.value ?? true;
    final reminderEnabled =
        ref.watch(reminderEnabledProvider).asData?.value ?? false;
    final reminderHour =
        ref.watch(reminderHourProvider).asData?.value ?? '20:00';
    final currentPreset =
        ref.watch(themePresetProvider).asData?.value ?? AppColors.currentPreset;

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
          // Hesap kartı: hesapsız (sayfa 46) veya giriş yapılmış (sayfa 16)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: activeUid == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.profileNoAccountTitle,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.profileNoAccountBody,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton(
                                key: const Key('profile_create_account_button'),
                                onPressed: () => _openAuthEntry(
                                  OnboardingEntryMode.createAccount,
                                ),
                                style: FilledButton.styleFrom(
                                  overlayColor: Colors.transparent,
                                  splashFactory: NoSplash.splashFactory,
                                  minimumSize: const Size.fromHeight(46),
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
                                  minimumSize: const Size.fromHeight(46),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: Text(l10n.onboardingSignInButton),
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.profileSignedInTitle,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.profileSignedInBody,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            OutlinedButton(
                              key: const Key('profile_sign_out_button'),
                              onPressed: _handleSignOut,
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(116, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Text(l10n.profileSignOutButton),
                            ),
                            const SizedBox(width: 12),
                            TextButton(
                              key: const Key('profile_delete_account_button'),
                              onPressed: _handleDeleteAccount,
                              child: Text(
                                l10n.profileDeleteAccountButton,
                                style: TextStyle(color: AppColors.wrong),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 14),

          // Premium kartı (çizim sayfa 16 & 46 — düğme sola hizalı hap biçiminde)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.premiumTitle,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (isPremium)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            l10n.premiumActiveBadge,
                            style: TextStyle(
                              color: AppColors.accentLight,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.profilePremiumBody,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  if (!isPremium) ...[
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton(
                        key: const Key('profile_upgrade_premium_button'),
                        onPressed: () => openPremiumFlow(context, ref),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(148, 46),
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(l10n.profileUpgradePremiumButton),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Ayarlar kartı (çizim sayfa 16 & 46)
          Card(
            child: Column(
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
                SwitchListTile(
                  key: const Key('profile_reminder_switch'),
                  title: Text(
                    l10n.profileSettingReminder,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${l10n.profileSettingReminderHour}: $reminderHour',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final presetHour in const ['09:00', '13:00', '20:00'])
                        _ReminderHourChip(
                          key: Key('profile_reminder_hour_$presetHour'),
                          label: presetHour,
                          selected:
                              reminderEnabled && reminderHour == presetHour,
                          onTap: () => _selectReminderHour(presetHour),
                        ),
                      _ReminderHourChip(
                        key: const Key('profile_reminder_custom_hour'),
                        label: !const ['09:00', '13:00', '20:00']
                                .contains(reminderHour)
                            ? reminderHour
                            : l10n.profileChooseCustomHour,
                        icon: Icons.access_time,
                        selected: reminderEnabled &&
                            !const ['09:00', '13:00', '20:00']
                                .contains(reminderHour),
                        onTap: () => _pickCustomReminderTime(reminderHour),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: AppColors.divider),
                SwitchListTile(
                  key: const Key('profile_dark_theme_switch'),
                  title: Text(
                    l10n.profileSettingDarkTheme,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  activeTrackColor: AppColors.accent,
                  activeThumbColor: AppColors.onAccent,
                  value: currentPreset.isDark,
                  onChanged: (wantDark) => _selectThemePreset(
                    wantDark ? AppThemePreset.koyu : AppThemePreset.acik,
                  ),
                ),
                Padding(
                  key: const Key('profile_theme_selector'),
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.profileSettingTheme,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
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
                            (AppThemePreset.orman, l10n.themeForestName),
                            (AppThemePreset.acik, l10n.themeLightName),
                            (AppThemePreset.krem, l10n.themeCreamName),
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
                Divider(height: 1, color: AppColors.divider),
                ListTile(
                  key: const Key('profile_download_all_content_tile'),
                  title: Text(
                    l10n.downloadAllContentTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    _downloadFeedback ?? l10n.downloadAllContentSubtitle,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  trailing: _downloadingAll
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        )
                      : Icon(
                          Icons.download_outlined,
                          color: AppColors.accentLight,
                        ),
                  onTap: _downloadingAll ? null : _handleDownloadAllContent,
                ),
              ],
            ),
          ),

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

/// Sayfa 41 ve 42: Tam ekran Hesabı sil / Çıkış yap onay ekranı.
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

/// Sayfa 43: Tam ekran "Bazı cevapların henüz kaydedilmedi" ekranı.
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
                  child: const Icon(
                    Icons.warning_amber_rounded,
                    size: 40,
                    color: Color(0xFFFCD34D),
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

class _ReminderHourChip extends StatelessWidget {
  const _ReminderHourChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.accent.withValues(alpha: 0.18)
              : AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.divider,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 15,
                color: selected ? AppColors.accentLight : AppColors.textSecondary,
              ),
              const SizedBox(width: 5),
            ],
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
