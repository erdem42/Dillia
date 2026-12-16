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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        title: Text(l10n.profileSignOutConfirmTitle),
        content: Text(l10n.profileSignOutConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            key: const Key('confirm_sign_out_button'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.profileSignOutButton),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final outcome =
        await ref.read(accountSessionControllerProvider).signOut(force: false);
    if (!mounted) return;

    if (outcome == SignOutOutcome.blockedUnsynced) {
      // Çizim sayfa 43 & spec bölüm 22: eşitlenmemiş kayıt varsa veri kaybı
      // riskini açıkça yaz ve açık onay olmadan hiçbir şey silme.
      final forceConfirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.card,
          title: Text(l10n.profileUnsyncedWarningTitle),
          content: Text(l10n.profileUnsyncedWarningBody),
          actions: [
            TextButton(
              key: const Key('cancel_unsynced_sign_out_button'),
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.actionCancel),
            ),
            FilledButton(
              key: const Key('force_unsynced_sign_out_button'),
              style: FilledButton.styleFrom(backgroundColor: AppColors.wrong),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.profileForceSignOutButton),
            ),
          ],
        ),
      );
      if (forceConfirmed != true || !mounted) return;
      await ref.read(accountSessionControllerProvider).signOut(force: true);
    }

    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _handleDeleteAccount() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        title: Text(l10n.profileDeleteConfirmTitle),
        content: Text(l10n.profileDeleteConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            key: const Key('confirm_delete_account_button'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.wrong),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.profileDeleteAccountButton),
          ),
        ],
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
    final ok = updater == null
        ? true
        : await updater.downloadAllRemainingPackages();
    if (mounted) {
      setState(() {
        _downloadingAll = false;
        _downloadFeedback =
            ok ? l10n.downloadAllContentDone : l10n.downloadAllContentOffline;
      });
    }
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
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            OutlinedButton(
                              key: const Key('profile_create_account_button'),
                              onPressed: () => _openAuthEntry(
                                OnboardingEntryMode.createAccount,
                              ),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(128, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: Text(l10n.backupCardButton),
                            ),
                            TextButton(
                              key: const Key('profile_sign_in_button'),
                              onPressed: () =>
                                  _openAuthEntry(OnboardingEntryMode.signIn),
                              child: Text(
                                l10n.onboardingAlreadyHaveAccount,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                ),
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
                          style: const TextStyle(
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
                                style: const TextStyle(color: AppColors.wrong),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 14),

          // Premium kartı (çizim sayfa 16 & 46)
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
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF3E4229),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          isPremium
                              ? l10n.premiumTitle
                              : l10n.profileFreePlanBadge,
                          style: const TextStyle(
                            color: Color(0xFFD9C766),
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
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  if (!isPremium) ...[
                    const SizedBox(height: 16),
                    FilledButton(
                      key: const Key('profile_upgrade_premium_button'),
                      onPressed: () => openPremiumFlow(context, ref),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(148, 46),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(l10n.profileUpgradePremiumButton),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Ayarlar kartı (çizim sayfa 16 & 46 + P16 "Tüm içeriği indir")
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
                const Divider(height: 1, color: AppColors.divider),
                SwitchListTile(
                  key: const Key('profile_reminder_switch'),
                  title: Text(
                    l10n.profileSettingReminder,
                    style: const TextStyle(fontWeight: FontWeight.w600),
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
                const Divider(height: 1, color: AppColors.divider),
                SwitchListTile(
                  title: Text(
                    l10n.profileSettingDarkTheme,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  activeTrackColor: AppColors.accent,
                  activeThumbColor: AppColors.onAccent,
                  value: true,
                  onChanged: null,
                ),
                const Divider(height: 1, color: AppColors.divider),
                ListTile(
                  key: const Key('profile_download_all_content_tile'),
                  title: Text(
                    l10n.downloadAllContentTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    _downloadFeedback ?? l10n.downloadAllContentSubtitle,
                    style: const TextStyle(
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
                      : const Icon(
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
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
