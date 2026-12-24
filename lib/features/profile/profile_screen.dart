import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/account_session_controller.dart';
import '../../core/auth/google_auth_service.dart';
import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/entitlements/entitlements_provider.dart';
import '../../core/sync/sync_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/digital_time_picker_sheet.dart';
import '../../l10n/app_localizations.dart';
import '../exercises/exercise_playground_screen.dart';
import '../monetization/monetization_navigation.dart';
import '../onboarding/onboarding_flow_screen.dart';

const String kAppVersionString = '0.1.0+1';

final availableLevelsProvider = StreamProvider<List<String>>((ref) {
  return ref.watch(contentRepositoryProvider).watchAvailableLevels().map(
        (levels) =>
            levels.isNotEmpty ? levels : const ['A1', 'A2', 'B1', 'B2'],
      );
});

/// Profil ve ayarlar ekranı:
/// - Kullanıcı adı, e-posta, kopyalanabilir ID ve Oturumu kapat
/// - Abonelik bilgisi, Satın alımları geri yükle ve geçici "Premium aç/kapat" anahtarı
/// - Ses, Bildirimler + dijital hatırlatma saati, Günlük kelime sayısı,
///   Yeni kelime sayısı tercihi, Tekrar kelime sayısı tercihi, Seviye, Dil
/// - 7 tema (Sistem, Koyu, Gece, Bordo, Bej, Krem, Açık) — daire şeklinde ve tema rengi dolgulu
/// - ❤️ Dillia'ya destek ol, İyileştirme önerisi, Arkadaş daveti, Play Store'da değerlendir
/// - Açık Kaynak Lisansları (`showLicensePage()` + `LicenseRegistry`)
/// - İlerlemeyi sil, Hesabı sil ve en altta Logo + Sürüm numarası.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  String? _statusNote;

  void _showSnack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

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
          primaryLabel: l10n.profileSignOutAction,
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
  }

  Future<void> _selectLevel(String? level) async {
    await ref.read(settingsRepositoryProvider).setPreferredLevel(level);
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
  }

  Future<void> _copyUserId(String displayId) async {
    final l10n = AppLocalizations.of(context);
    await Clipboard.setData(ClipboardData(text: displayId));
    _showSnack(l10n.profileIdCopiedNotice);
  }

  Future<void> _handleRestorePurchases() async {
    final l10n = AppLocalizations.of(context);
    final restored =
        await ref.read(entitlementStatusSourceProvider).restorePurchases();
    _showSnack(
      restored
          ? l10n.profileRestorePurchasesSuccess
          : l10n.profileRestorePurchasesEmpty,
    );
  }

  Future<void> _showSupportSheet() async {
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
                l10n.profileSupportDilliaTitle,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.profileSupportDilliaBody,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                key: const Key('support_open_paywall_button'),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  openPaywall(context);
                },
                child: Text(l10n.paywallTitle),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                key: const Key('support_rate_button'),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _showSnack(l10n.profileRatePlayStoreNotice);
                },
                child: Text(l10n.profileRatePlayStoreTitle),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showSuggestionSheet() async {
    final l10n = AppLocalizations.of(context);
    final ctrl = TextEditingController();
    final submitted = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.profileSuggestionTitle,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('profile_suggestion_input'),
                  controller: ctrl,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: l10n.profileSuggestionHint,
                    filled: true,
                    fillColor: AppColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: AppColors.divider),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  key: const Key('profile_suggestion_send_button'),
                  onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
                  child: Text(l10n.actionSend),
                ),
              ],
            ),
          ),
        );
      },
    );
    ctrl.dispose();
    if (submitted != null && submitted.isNotEmpty) {
      await ref
          .read(settingsRepositoryProvider)
          .setString('son_iyilestirme_onerisi', submitted);
      _showSnack(l10n.profileSuggestionSentNotice);
    }
  }

  Future<void> _handleInviteFriend() async {
    final l10n = AppLocalizations.of(context);
    await Clipboard.setData(
      ClipboardData(text: l10n.profileInviteFriendShareText),
    );
    _showSnack(l10n.profileInviteCopiedNotice);
  }

  void _openLicensesPage() {
    final l10n = AppLocalizations.of(context);
    showLicensePage(
      context: context,
      applicationName: l10n.appTitle,
      applicationVersion: kAppVersionString,
      applicationIcon: const Padding(
        padding: EdgeInsets.only(top: 8, bottom: 8),
        child: DilliaLogoMark(size: 52),
      ),
    );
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
    final config = ref.watch(appConfigProvider);
    final activeUid = ref.watch(activeAccountUidProvider);
    String deviceId = 'local';
    try {
      deviceId = ref.watch(deviceIdProvider);
    } catch (_) {}
    final displayId = activeUid ?? deviceId;

    AuthUserProfile? userProfile;
    if (activeUid != null) {
      try {
        userProfile = ref.watch(googleAuthServiceProvider).currentUserProfile;
      } catch (_) {}
    }
    final userName = (userProfile?.displayName?.trim().isNotEmpty ?? false)
        ? userProfile!.displayName!.trim()
        : (activeUid != null ? l10n.profileSignedInTitle : l10n.profileGuestName);
    final userEmail = (userProfile?.email?.trim().isNotEmpty ?? false)
        ? userProfile!.email!.trim()
        : (activeUid != null ? l10n.profileSignedInBody : l10n.profileGuestEmail);

    final entitlements = ref.watch(entitlementsProvider);
    final soundEnabled =
        ref.watch(soundEnabledProvider).asData?.value ?? true;
    final reminderEnabled =
        ref.watch(reminderEnabledProvider).asData?.value ?? false;
    final reminderHour =
        ref.watch(reminderHourProvider).asData?.value ?? '20:00';
    final dailyWordGoal =
        ref.watch(dailyWordGoalProvider).asData?.value ?? 10;
    final preferredNewWords =
        ref.watch(preferredNewWordsCountProvider).asData?.value ??
            config.kelimeSecimOnerilen;
    final preferredReviewWords =
        ref.watch(preferredReviewWordsCountProvider).asData?.value ?? 10;
    final currentPreset =
        ref.watch(themePresetProvider).asData?.value ?? AppColors.currentPreset;
    final preferredLevel = ref.watch(preferredLevelProvider).asData?.value;
    final availableLevels =
        ref.watch(availableLevelsProvider).asData?.value ??
            const ['A1', 'A2', 'B1', 'B2'];

    final subscriptionUnlocked = entitlements.hasUnlimitedDailyNewWords;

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
          // 1. Hesap kartı: Kullanıcı adı, E-posta, ID ve Giriş / Oturumu kapat
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: AppColors.accent.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.person_outline,
                          color: AppColors.accentLight,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              userName,
                              key: const Key('profile_user_name_text'),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              userEmail,
                              key: const Key('profile_user_email_text'),
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    key: const Key('profile_user_id_tile'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _copyUserId(displayId),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.profileUserIdLabel(displayId),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.copy_rounded,
                            size: 15,
                            color: AppColors.accentLight,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (activeUid == null)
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
                  else
                    OutlinedButton.icon(
                      key: const Key('profile_sign_out_button'),
                      onPressed: _handleSignOut,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.logout, size: 18),
                      label: Text(l10n.profileSignOutAction),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 2. Abonelik kartı: Abonelik bilgisi, Geçici Premium aç/kapat (mock) ve Satın alımları geri yükle
          Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  key: const Key('profile_subscription_info_tile'),
                  leading: Icon(
                    Icons.workspace_premium_outlined,
                    color: AppColors.accentLight,
                  ),
                  title: Text(
                    l10n.profileSubscriptionStatusLabel,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    subscriptionUnlocked
                        ? l10n.profileSubscriptionPremiumValue
                        : l10n.profileSubscriptionFreeValue(
                            entitlements.dailyNewWords ?? 5,
                          ),
                    style: TextStyle(
                      color: subscriptionUnlocked
                          ? AppColors.correct
                          : AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: AppColors.textSecondary,
                  ),
                  onTap: () => openPaywall(context),
                ),
                Divider(height: 1, color: AppColors.divider),
                SwitchListTile(
                  key: const Key('profile_mock_premium_switch'),
                  title: Text(
                    l10n.profileMockPremiumSwitchTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    l10n.profileMockPremiumSwitchSubtitle,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                  activeTrackColor: AppColors.accent,
                  activeThumbColor: AppColors.onAccent,
                  value: subscriptionUnlocked,
                  onChanged: (v) async {
                    await ref
                        .read(entitlementStatusSourceProvider)
                        .setSubscriptionActive(v);
                  },
                ),
                Divider(height: 1, color: AppColors.divider),
                ListTile(
                  key: const Key('profile_restore_purchases_tile'),
                  leading: Icon(
                    Icons.restore_rounded,
                    color: AppColors.accentLight,
                  ),
                  title: Text(
                    l10n.profileRestorePurchasesTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onTap: _handleRestorePurchases,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. Ayarlar ve Tercihler kartı: Ses, Bildirimler, Günlük/Yeni/Tekrar kelime sayıları, Seviye, Dil, 7 Daire Tema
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
                  },
                ),
                Divider(height: 1, color: AppColors.divider),

                // Bildirim seçeneği & dijital hatırlatma saati
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.profileNotificationsTitle,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              l10n.profileSettingReminder,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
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
                        },
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: AppColors.divider),

                // Günlük kelime sayısı
                _CounterPreferenceRow(
                  rowKey: const Key('profile_daily_word_goal_row'),
                  title: l10n.profileDailyWordGoalTitle,
                  value: dailyWordGoal,
                  min: 5,
                  max: 50,
                  step: 5,
                  minusKey: const Key('profile_daily_goal_minus'),
                  plusKey: const Key('profile_daily_goal_plus'),
                  onChanged: (v) => ref
                      .read(settingsRepositoryProvider)
                      .setDailyWordGoal(v),
                ),
                Divider(height: 1, color: AppColors.divider),

                // Yeni kelime sayısı tercihi
                _CounterPreferenceRow(
                  rowKey: const Key('profile_preferred_new_words_row'),
                  title: l10n.profilePreferredNewWordsTitle,
                  value: preferredNewWords,
                  min: config.kelimeSecimMin,
                  max: config.kelimeSecimMax,
                  step: 1,
                  minusKey: const Key('profile_new_words_pref_minus'),
                  plusKey: const Key('profile_new_words_pref_plus'),
                  onChanged: (v) => ref
                      .read(settingsRepositoryProvider)
                      .setPreferredNewWordsCount(v),
                ),
                Divider(height: 1, color: AppColors.divider),

                // Tekrar kelime sayısı tercihi
                _CounterPreferenceRow(
                  rowKey: const Key('profile_preferred_review_words_row'),
                  title: l10n.profilePreferredReviewWordsTitle,
                  value: preferredReviewWords,
                  min: 5,
                  max: 50,
                  step: 5,
                  minusKey: const Key('profile_review_words_pref_minus'),
                  plusKey: const Key('profile_review_words_pref_plus'),
                  onChanged: (v) => ref
                      .read(settingsRepositoryProvider)
                      .setPreferredReviewWordsCount(v),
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

                // Tema seçimi: Sistem, Koyu, Gece, Bordo, Bej, Krem, Açık — daire şeklinde ve tema rengi dolgulu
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
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 14,
                        runSpacing: 12,
                        children: [
                          for (final (preset, label) in [
                            (AppThemePreset.sistem, l10n.themeSystemName),
                            (AppThemePreset.koyu, l10n.themeDarkName),
                            (AppThemePreset.gece, l10n.themeMidnightName),
                            (AppThemePreset.bordo, l10n.themeBordoName),
                            (AppThemePreset.bej, l10n.themeBeigeName),
                            (AppThemePreset.krem, l10n.themeCreamName),
                            (AppThemePreset.acik, l10n.themeLightName),
                          ])
                            _ThemeCircleOption(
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

          // 4. Destek, Topluluk ve Hakkında kartı
          Card(
            child: Column(
              children: [
                ListTile(
                  key: const Key('profile_support_dillia_tile'),
                  leading: const Icon(
                    Icons.favorite_rounded,
                    color: Color(0xFFF43F5E),
                  ),
                  title: Text(
                    l10n.profileSupportDilliaTitle,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: AppColors.textSecondary,
                  ),
                  onTap: _showSupportSheet,
                ),
                Divider(height: 1, color: AppColors.divider),
                ListTile(
                  key: const Key('profile_suggestion_tile'),
                  leading: Icon(
                    Icons.lightbulb_outline_rounded,
                    color: AppColors.accentLight,
                  ),
                  title: Text(
                    l10n.profileSuggestionTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: AppColors.textSecondary,
                  ),
                  onTap: _showSuggestionSheet,
                ),
                Divider(height: 1, color: AppColors.divider),
                ListTile(
                  key: const Key('profile_invite_friend_tile'),
                  leading: Icon(
                    Icons.group_add_outlined,
                    color: AppColors.accentLight,
                  ),
                  title: Text(
                    l10n.profileInviteFriendTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: Icon(
                    Icons.share_outlined,
                    size: 19,
                    color: AppColors.textSecondary,
                  ),
                  onTap: _handleInviteFriend,
                ),
                Divider(height: 1, color: AppColors.divider),
                ListTile(
                  key: const Key('profile_rate_play_store_tile'),
                  leading: Icon(
                    Icons.star_outline_rounded,
                    color: AppColors.reviewAccent,
                  ),
                  title: Text(
                    l10n.profileRatePlayStoreTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: Icon(
                    Icons.open_in_new_rounded,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                  onTap: () => _showSnack(l10n.profileRatePlayStoreNotice),
                ),
                Divider(height: 1, color: AppColors.divider),
                ListTile(
                  key: const Key('profile_open_source_licenses_tile'),
                  leading: Icon(
                    Icons.description_outlined,
                    color: AppColors.textSecondary,
                  ),
                  title: Text(
                    l10n.profileOpenSourceLicensesTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: AppColors.textSecondary,
                  ),
                  onTap: _openLicensesPage,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 5. Veri ve hesap yönetimi kartı: İlerlemeyi sil, Oturumu kapat (varsa) & Hesabı sil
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
            const SizedBox(height: 12),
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

          // 6. En altta Logo ve Sürüm numarası
          const SizedBox(height: 22),
          Center(
            child: Column(
              children: [
                const DilliaLogoMark(
                  key: Key('profile_footer_logo'),
                  size: 46,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.appTitle,
                  style: TextStyle(
                    color: AppColors.accentLight,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.profileVersionLabel(kAppVersionString),
                  key: const Key('profile_footer_version'),
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

/// Dillia uygulama logosu rozeti.
class DilliaLogoMark extends StatelessWidget {
  const DilliaLogoMark({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.accent,
            AppColors.accentLight,
          ],
        ),
        borderRadius: BorderRadius.circular(size * 0.30),
      ),
      alignment: Alignment.center,
      child: Text(
        'D',
        style: TextStyle(
          color: AppColors.onAccent,
          fontSize: size * 0.52,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _CounterPreferenceRow extends StatelessWidget {
  const _CounterPreferenceRow({
    required this.rowKey,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.minusKey,
    required this.plusKey,
    required this.onChanged,
  });

  final Key rowKey;
  final String title;
  final int value;
  final int min;
  final int max;
  final int step;
  final Key minusKey;
  final Key plusKey;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final canDec = value - step >= min;
    final canInc = value + step <= max;

    return Padding(
      key: rowKey,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  key: minusKey,
                  behavior: HitTestBehavior.opaque,
                  onTap: canDec ? () => onChanged(value - step) : null,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Icon(
                      Icons.remove,
                      size: 16,
                      color: canDec
                          ? AppColors.textPrimary
                          : AppColors.textSecondary.withValues(alpha: 0.35),
                    ),
                  ),
                ),
                SizedBox(
                  width: 32,
                  child: Text(
                    '$value',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                      color: AppColors.accentLight,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                GestureDetector(
                  key: plusKey,
                  behavior: HitTestBehavior.opaque,
                  onTap: canInc ? () => onChanged(value + step) : null,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    child: Icon(
                      Icons.add,
                      size: 16,
                      color: canInc
                          ? AppColors.textPrimary
                          : AppColors.textSecondary.withValues(alpha: 0.35),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Daire şeklinde ve tema rengi dolgulu tema seçeneği.
class _ThemeCircleOption extends StatelessWidget {
  const _ThemeCircleOption({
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
    final isSystem = preset == AppThemePreset.sistem;
    final palette = AppPalette.forPreset(
      preset,
      platformBrightness: MediaQuery.platformBrightnessOf(context),
    );
    final fillColor = switch (preset) {
      AppThemePreset.koyu => AppPalette.koyu.background,
      AppThemePreset.gece => AppPalette.gece.background,
      AppThemePreset.bordo => AppPalette.bordo.accent,
      AppThemePreset.bej => AppPalette.bej.background,
      AppThemePreset.krem => AppPalette.krem.background,
      AppThemePreset.acik => AppPalette.acik.background,
      AppThemePreset.sistem => palette.accent,
    };
    final checkColor =
        preset.isDark || preset == AppThemePreset.bordo ? Colors.white : Colors.black87;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? AppColors.accent : AppColors.divider,
                width: selected ? 2.4 : 1.2,
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSystem ? null : fillColor,
                gradient: isSystem
                    ? LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          AppPalette.koyu.background,
                          AppPalette.acik.background,
                        ],
                        stops: const [0.5, 0.5],
                      )
                    : null,
              ),
              child: selected
                  ? Icon(
                      Icons.check_rounded,
                      size: 20,
                      color: isSystem ? AppColors.accent : checkColor,
                    )
                  : (isSystem
                      ? Icon(
                          Icons.brightness_auto_rounded,
                          size: 17,
                          color: AppColors.accent,
                        )
                      : null),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.accentLight : AppColors.textSecondary,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              fontSize: 12,
            ),
          ),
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
