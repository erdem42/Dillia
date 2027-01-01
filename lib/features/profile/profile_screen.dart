import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../core/auth/account_session_controller.dart';
import '../../core/auth/google_auth_service.dart';
import '../../core/config/app_config_provider.dart';
import '../../core/config/app_environment.dart';
import '../../core/database/database_providers.dart';
import '../../core/entitlements/entitlements_provider.dart';
import '../../core/error/app_failure.dart';
import '../../core/error/error_reporter.dart';
import '../../core/navigation/navigation_providers.dart';
import '../../core/network/network_checker.dart';
import '../../core/notifications/reminder_notification_service.dart';
import '../../core/platform/system_settings_launcher.dart';
import '../../core/sync/firestore_cloud_sync_store.dart';
import '../../core/sync/sync_coordinator.dart';
import '../../core/sync/sync_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/digital_time_picker_sheet.dart';
import '../../l10n/app_localizations.dart';
import '../exercises/exercise_playground_screen.dart';
import '../legal/legal_documents_screen.dart';
import '../monetization/monetization_navigation.dart';
import '../onboarding/onboarding_flow_screen.dart';
import 'profile_widgets.dart';

export 'profile_widgets.dart' show DilliaLogoMark;

/// Yedek uygulama sürüm sabiti; çalışma zamanında [appVersionProvider] platform
/// paket bilgisini (`PackageManager` / `Info.plist`) okur.
const String kAppVersionString = SystemSettingsLauncher.fallbackVersion;

final appVersionProvider = FutureProvider<String>(
  (ref) => SystemSettingsLauncher.getAppVersion(),
);

final availableLevelsProvider = StreamProvider<List<String>>((ref) {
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

/// Profil ve ayarlar ekranı:
/// - Kullanıcı adı, e-posta, kopyalanabilir ID ve Oturumu kapat
/// - Abonelik bilgisi, Satın alımları geri yükle (mock anahtarı yalnızca debug geliştirme modunda)
/// - Ses, Bildirimler + dijital hatırlatma saati (gerçek yerel bildirim zamanlamalı)
/// - Günlük kelime sayısı, Yeni/Tekrar kelime sayısı tercihleri, Seviye, Dil
/// - 7 tema (Sistem, Koyu, Gece, Bordo, Bej, Krem, Açık)
/// - Destek, İyileştirme önerisi, Arkadaş daveti, Mağazada değerlendir
/// - Yasal metinler (Gizlilik Politikası, Kullanım Koşulları, KVKK Aydınlatma Metni)
/// - Açık Kaynak Lisansları (`showLicensePage()` + `LicenseRegistry`)
/// - İlerlemeyi sil, Hesabı sil (yarış korumalı ve hata yakalamalı)
/// - En altta Logo ve dinamik uygulama sürümü.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  String? _statusNote;
  bool _accountActionBusy = false;
  bool _reminderPermissionDenied = false;

  void _showSnack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _openAuthEntry(OnboardingEntryMode mode) async {
    if (_accountActionBusy) return;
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
    if (_accountActionBusy) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.logout_rounded,
                      color: AppColors.accentLight,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.profileSignOutConfirmTitle,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: Text(l10n.actionCancel),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: FilledButton(
                        key: const Key('confirm_sign_out_button'),
                        onPressed: () => Navigator.of(ctx).pop(true),
                        child: Text(l10n.profileSignOutAction),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _accountActionBusy = true;
      _statusNote = null;
    });
    try {
      await _attemptSignOutWithUnsyncedCheck();
    } on AppFailure catch (e, st) {
      ref.read(errorReporterProvider).record(e, st);
      _showSnack(e.userMessage(l10n) ?? l10n.errorSignInFailed);
    } catch (e, st) {
      ref.read(errorReporterProvider).record(e, st);
      _showSnack(l10n.errorSignInFailed);
    } finally {
      if (mounted) setState(() => _accountActionBusy = false);
    }
  }

  Future<void> _attemptSignOutWithUnsyncedCheck() async {
    final unsyncedNotice = AppLocalizations.of(context).profileUnsyncedKeptNotice;
    final fallbackMessenger = ScaffoldMessenger.maybeOf(context);
    final rootNavKey = ref.read(appNavigatorKeyProvider);

    final outcome =
        await ref.read(accountSessionControllerProvider).signOut();

    _popToRoot();

    if (outcome == SignOutOutcome.unsyncedKeptLocal) {
      final rootContext = rootNavKey.currentContext;
      final messenger = (rootContext != null && rootContext.mounted
              ? ScaffoldMessenger.maybeOf(rootContext)
              : null) ??
          fallbackMessenger;
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            key: const Key('unsynced_kept_sign_out_snackbar'),
            duration: const Duration(seconds: 5),
            content: Text(unsyncedNotice),
          ),
        );
    }
  }

  void _popToRoot() {
    if (mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }
    ref
        .read(appNavigatorKeyProvider)
        .currentState
        ?.popUntil((route) => route.isFirst);
  }

  Future<void> _handleResetProgress() async {
    if (_accountActionBusy) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (ctx) => FullScreenConfirmPage(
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

    setState(() {
      _accountActionBusy = true;
      _statusNote = null;
    });
    try {
      await ref.read(accountSessionControllerProvider).resetProgress();
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e, st) {
      ref.read(errorReporterProvider).record(e, st);
      _showSnack(l10n.errorResetProgressFailed);
    } finally {
      if (mounted) setState(() => _accountActionBusy = false);
    }
  }

  Future<void> _handleDeleteAccount(String? activeUid) async {
    if (_accountActionBusy) return;
    final l10n = AppLocalizations.of(context);
    if (activeUid == null) {
      setState(() => _statusNote = l10n.profileNoAccountToDeleteNotice);
      return;
    }
    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (ctx) => FullScreenConfirmPage(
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

    setState(() {
      _accountActionBusy = true;
      _statusNote = null;
    });
    try {
      await ref.read(accountSessionControllerProvider).deleteAccount();
      _popToRoot();
    } on GoogleSignInCancelledException {
      // Yeniden giriş adımında kullanıcı iptal ettiyse hata penceresi açılmaz.
    } catch (e, st) {
      ref.read(errorReporterProvider).record(e, st);
      if (mounted) {
        setState(() => _statusNote = l10n.errorAccountDeleteFailed);
      }
      _showSnack(l10n.errorAccountDeleteFailed);
    } finally {
      if (mounted) setState(() => _accountActionBusy = false);
    }
  }

  Future<void> _selectThemePreset(AppThemePreset preset) async {
    AppColors.applyPreset(preset);
    await ref.read(settingsRepositoryProvider).setThemePreset(preset);
  }

  Future<void> _selectLevel(String? level) async {
    await ref.read(settingsRepositoryProvider).setPreferredLevel(level);
  }

  Future<void> _toggleReminderEnabled(bool enabled) async {
    final l10n = AppLocalizations.of(context);
    final settings = ref.read(settingsRepositoryProvider);
    await settings.setReminderEnabled(enabled);
    final outcome = await ref
        .read(reminderNotificationServiceProvider)
        .syncWithSettings(
          settings,
          requestPermissionIfNeeded: enabled,
          title: l10n.reminderNotificationTitle,
          body: l10n.reminderNotificationBody,
        );
    if (!mounted) return;
    setState(() {
      _reminderPermissionDenied =
          outcome == ReminderSyncOutcome.permissionDenied;
    });
  }

  Future<void> _pickDigitalReminderTime(String currentHour) async {
    final l10n = AppLocalizations.of(context);
    final picked = await showDigitalTimePickerSheet(
      context,
      initialHourString: currentHour,
    );
    if (picked == null || !mounted) return;
    final settings = ref.read(settingsRepositoryProvider);
    await settings.setReminderHour(picked);
    await settings.setReminderEnabled(true);
    final outcome = await ref
        .read(reminderNotificationServiceProvider)
        .syncWithSettings(
          settings,
          requestPermissionIfNeeded: true,
          title: l10n.reminderNotificationTitle,
          body: l10n.reminderNotificationBody,
        );
    if (!mounted) return;
    setState(() {
      _reminderPermissionDenied =
          outcome == ReminderSyncOutcome.permissionDenied;
    });
  }

  Future<void> _handleTestNotification() async {
    final l10n = AppLocalizations.of(context);
    final sent = await ref
        .read(reminderNotificationServiceProvider)
        .showTestNotification(
          title: l10n.reminderNotificationTitle,
          body: l10n.reminderNotificationBody,
        );
    if (!mounted) return;
    if (!sent) {
      await ref.read(settingsRepositoryProvider).setReminderEnabled(false);
      if (!mounted) return;
      setState(() => _reminderPermissionDenied = true);
      _showSnack(l10n.reminderPermissionDeniedBanner);
    } else {
      setState(() => _reminderPermissionDenied = false);
      _showSnack(l10n.reminderTestSentNotice);
    }
  }

  Future<void> _copyUserId(String displayId) async {
    final l10n = AppLocalizations.of(context);
    await Clipboard.setData(ClipboardData(text: displayId));
    _showSnack(l10n.profileIdCopiedNotice);
  }

  Future<void> _handleRestorePurchases() async {
    if (_accountActionBusy) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _accountActionBusy = true);
    try {
      final restored =
          await ref.read(entitlementStatusSourceProvider).restorePurchases();
      _showSnack(
        restored
            ? l10n.profileRestorePurchasesSuccess
            : l10n.profileRestorePurchasesEmpty,
      );
    } on AppFailure catch (e, st) {
      ref.read(errorReporterProvider).record(e, st);
      _showSnack(e.userMessage(l10n) ?? l10n.errorPurchaseFailed);
    } catch (e, st) {
      ref.read(errorReporterProvider).record(e, st);
      _showSnack(l10n.errorPurchaseFailed);
    } finally {
      if (mounted) setState(() => _accountActionBusy = false);
    }
  }

  Future<void> _handleRateStore() async {
    final l10n = AppLocalizations.of(context);
    final env = ref.read(appEnvironmentProvider);
    final storeUrl = (!kIsWeb && Platform.isIOS && env.appStoreAppId.isNotEmpty)
        ? 'https://apps.apple.com/app/id${env.appStoreAppId}?action=write-review'
        : 'https://play.google.com/store/apps/details?id=${env.storePackageId}';
    final opened = await SystemSettingsLauncher.openExternalUrl(storeUrl);
    if (!opened && mounted) {
      _showSnack(l10n.profileRatePlayStoreNotice);
    }
  }

  Future<void> _showSupportSheet() async {
    final l10n = AppLocalizations.of(context);
    final monetizationEnabled = ref.read(monetizationEnabledProvider);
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
                monetizationEnabled
                    ? l10n.profileSupportDilliaBody
                    : l10n.supportDilliaFreeBody,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14.5,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              if (monetizationEnabled) ...[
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
                    _handleRateStore();
                  },
                  child: Text(l10n.profileRatePlayStoreTitle),
                ),
              ] else ...[
                FilledButton(
                  key: const Key('support_rate_button'),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _handleRateStore();
                  },
                  child: Text(l10n.profileRatePlayStoreTitle),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  key: const Key('support_invite_button'),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _handleInviteFriend();
                  },
                  child: Text(l10n.profileInviteFriendTitle),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showSuggestionSheet() async {
    final l10n = AppLocalizations.of(context);
    final outcome = await showModalBottomSheet<_FeedbackSubmitResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => const _ImprovementSuggestionSheet(),
    );
    if (!mounted || outcome == null) return;
    final notice = switch (outcome) {
      _FeedbackSubmitResult.openedEmail => l10n.feedbackEmailFallbackNotice,
      _FeedbackSubmitResult.queuedOffline => l10n.feedbackQueuedOfflineNotice,
      _FeedbackSubmitResult.sent => l10n.profileSuggestionSentNotice,
    };
    _showSnack(notice);
  }

  Future<void> _handleInviteFriend() async {
    final l10n = AppLocalizations.of(context);
    await Clipboard.setData(
      ClipboardData(text: l10n.profileInviteFriendShareText),
    );
    _showSnack(l10n.profileInviteCopiedNotice);
  }

  void _openLicensesPage(String versionLabel) {
    final l10n = AppLocalizations.of(context);
    showLicensePage(
      context: context,
      applicationName: l10n.appTitle,
      applicationVersion: versionLabel,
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
    final monetizationEnabled = ref.watch(monetizationEnabledProvider);
    final env = ref.watch(appEnvironmentProvider);
    final showDebugMockSwitch = env.allowDebugMocks && !env.hasRevenueCatKey;
    final versionString =
        ref.watch(appVersionProvider).asData?.value ?? kAppVersionString;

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
      } catch (e, st) {
        ref.read(errorReporterProvider).record(e, st);
      }
    }
    final userName = (userProfile?.displayName?.trim().isNotEmpty ?? false)
        ? userProfile!.displayName!.trim()
        : (activeUid != null
            ? l10n.profileSignedInTitle
            : l10n.profileGuestName);
    final userEmail = (userProfile?.email?.trim().isNotEmpty ?? false)
        ? userProfile!.email!.trim()
        : (activeUid != null
            ? l10n.profileSignedInBody
            : l10n.profileGuestEmail);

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
        bottom: _accountActionBusy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(3),
                child: LinearProgressIndicator(minHeight: 3),
              )
            : null,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
                            onPressed: _accountActionBusy
                                ? null
                                : () => _openAuthEntry(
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
                            onPressed: _accountActionBusy
                                ? null
                                : () => _openAuthEntry(
                                      OnboardingEntryMode.signIn,
                                    ),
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
                      onPressed: _accountActionBusy ? null : _handleSignOut,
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

          // 2. Abonelik kartı (yalnızca ücretlendirme aktif sürümlerde gösterilir)
          if (monetizationEnabled) ...[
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
                  if (showDebugMockSwitch) ...[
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
                  ],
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
                    onTap: _accountActionBusy ? null : _handleRestorePurchases,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // 3. Ayarlar ve Tercihler kartı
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
                      Semantics(
                        button: true,
                        label: '${l10n.profileSettingReminderHour}: $reminderHour',
                        child: GestureDetector(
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
                                  key: const Key(
                                    'profile_reminder_digital_value',
                                  ),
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
                      ),
                      const SizedBox(width: 6),
                      Semantics(
                        label: l10n.profileReminderToggleLabel,
                        child: Switch(
                          key: const Key('profile_reminder_switch'),
                          activeTrackColor: AppColors.accent,
                          activeThumbColor: AppColors.onAccent,
                          value: reminderEnabled,
                          onChanged: _toggleReminderEnabled,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_reminderPermissionDenied)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Container(
                      key: const Key('profile_reminder_permission_banner'),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.wrong.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.wrong.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.reminderPermissionDeniedBanner,
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 12.5,
                              height: 1.35,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: OutlinedButton(
                              key: const Key(
                                'profile_reminder_open_settings_button',
                              ),
                              onPressed: SystemSettingsLauncher.openAppSettings,
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 34),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              child: Text(l10n.actionGoToSettings),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (reminderEnabled)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 16, 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const Key('profile_test_notification_button'),
                        onPressed: _handleTestNotification,
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: AppColors.accentLight,
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        icon: const Icon(
                          Icons.notifications_active_outlined,
                          size: 16,
                        ),
                        label: Text(l10n.reminderTestButton),
                      ),
                    ),
                  ),
                Divider(height: 1, color: AppColors.divider),

                // Günlük kelime sayısı
                CounterPreferenceRow(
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
                CounterPreferenceRow(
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
                CounterPreferenceRow(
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
                          OptionPill(
                            key: const Key('profile_level_all'),
                            label: l10n.levelFilterAll,
                            selected: preferredLevel == null,
                            onTap: () => _selectLevel(null),
                          ),
                          for (final lvl in availableLevels)
                            OptionPill(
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

                // Tema seçimi: Sistem, Koyu, Gece, Bej, Açık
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
                            (AppThemePreset.bej, l10n.themeBeigeName),
                            (AppThemePreset.acik, l10n.themeLightName),
                          ])
                            ThemeCircleOption(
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

          // 4. Destek, Topluluk, Yasal ve Hakkında kartı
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
                  onTap: _handleRateStore,
                ),
                Divider(height: 1, color: AppColors.divider),
                ListTile(
                  key: const Key('profile_privacy_policy_tile'),
                  leading: Icon(
                    Icons.privacy_tip_outlined,
                    color: AppColors.textSecondary,
                  ),
                  title: Text(
                    l10n.legalPrivacyPolicyTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: AppColors.textSecondary,
                  ),
                  onTap: () => openLegalDocument(
                    context,
                    LegalDocumentType.privacyPolicy,
                  ),
                ),
                Divider(height: 1, color: AppColors.divider),
                ListTile(
                  key: const Key('profile_terms_tile'),
                  leading: Icon(
                    Icons.gavel_rounded,
                    color: AppColors.textSecondary,
                  ),
                  title: Text(
                    l10n.legalTermsOfUseTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: AppColors.textSecondary,
                  ),
                  onTap: () => openLegalDocument(
                    context,
                    LegalDocumentType.termsOfUse,
                  ),
                ),
                Divider(height: 1, color: AppColors.divider),
                ListTile(
                  key: const Key('profile_kvkk_tile'),
                  leading: Icon(
                    Icons.verified_user_outlined,
                    color: AppColors.textSecondary,
                  ),
                  title: Text(
                    l10n.legalKvkkTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: Icon(
                    Icons.chevron_right,
                    color: AppColors.textSecondary,
                  ),
                  onTap: () => openLegalDocument(
                    context,
                    LegalDocumentType.kvkkNotice,
                  ),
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
                  onTap: () => _openLicensesPage(versionString),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 5. Veri ve hesap yönetimi kartı: İlerlemeyi sil & Hesabı sil
          Card(
            child: Column(
              children: [
                ListTile(
                  key: const Key('profile_reset_progress_button'),
                  enabled: !_accountActionBusy,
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
                  onTap: _accountActionBusy ? null : _handleResetProgress,
                ),
                Divider(height: 1, color: AppColors.divider),
                ListTile(
                  key: const Key('profile_delete_account_button'),
                  enabled: !_accountActionBusy,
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
                  onTap: _accountActionBusy
                      ? null
                      : () => _handleDeleteAccount(activeUid),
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
                  l10n.profileVersionLabel(versionString),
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
      ),
    );
  }
}

enum _FeedbackSubmitResult { sent, queuedOffline, openedEmail }

class _ImprovementSuggestionSheet extends ConsumerStatefulWidget {
  const _ImprovementSuggestionSheet();

  @override
  ConsumerState<_ImprovementSuggestionSheet> createState() =>
      _ImprovementSuggestionSheetState();
}

class _ImprovementSuggestionSheetState
    extends ConsumerState<_ImprovementSuggestionSheet> {
  final TextEditingController _ctrl = TextEditingController();
  String _category = 'oneri';
  String? _errorText;
  bool _submitting = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<Map<String, Object?>> _persistFeedbackRecord(String message) async {
    final activeUid = ref.read(activeAccountUidProvider);
    String deviceId = 'local';
    try {
      deviceId = ref.read(deviceIdProvider);
    } catch (_) {}
    final version =
        ref.read(appVersionProvider).asData?.value ?? kAppVersionString;
    final record = <String, Object?>{
      'id': const Uuid().v4(),
      'kategori': _category,
      'mesaj': message,
      'uid': activeUid,
      'cihaz_id': deviceId,
      'surum': version,
      'olusturma_zamani': DateTime.now().toUtc().millisecondsSinceEpoch,
    };
    await ref.read(settingsRepositoryProvider).appendFeedbackRecord(record);
    return record;
  }

  Future<void> _submit({required bool viaEmail}) async {
    if (_submitting) return;
    final l10n = AppLocalizations.of(context);
    final text = _ctrl.text.trim();
    if (text.isEmpty) {
      setState(() => _errorText = l10n.feedbackEmptyWarning);
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _submitting = true;
      _errorText = null;
    });

    final record = await _persistFeedbackRecord(text);

    var cloudSent = false;
    try {
      final store = ref.read(cloudSyncStoreProvider);
      if (store is FirestoreCloudSyncStore) {
        if (Firebase.apps.isNotEmpty &&
            await ref.read(networkCheckerProvider).hasInternetAccess()) {
          cloudSent = await store
              .submitFeedback(record)
              .timeout(const Duration(seconds: 4));
        }
      } else {
        cloudSent = await store
            .submitFeedback(record)
            .timeout(const Duration(seconds: 4));
      }
    } catch (_) {
      cloudSent = false;
    }

    if (!cloudSent && !viaEmail) {
      await ref
          .read(settingsRepositoryProvider)
          .enqueuePendingFeedback(record);
      ref.read(syncCoordinatorProvider).scheduleFeedbackRetry();
    }

    var emailOpened = false;
    if (viaEmail) {
      final env = ref.read(appEnvironmentProvider);
      final categoryLabel = switch (_category) {
        'hata' => l10n.feedbackCategoryBug,
        'icerik' => l10n.feedbackCategoryContent,
        _ => l10n.feedbackCategorySuggestion,
      };
      final subject = Uri.encodeComponent('Dillia · $categoryLabel');
      final body = Uri.encodeComponent(
        '$text\n\n---\nSürüm: ${record['surum']}\nID: ${record['uid'] ?? record['cihaz_id']}',
      );
      final mailto = 'mailto:${env.supportEmail}?subject=$subject&body=$body';
      emailOpened = await SystemSettingsLauncher.openExternalUrl(mailto);
      if (!emailOpened && !cloudSent) {
        await ref
            .read(settingsRepositoryProvider)
            .enqueuePendingFeedback(record);
        ref.read(syncCoordinatorProvider).scheduleFeedbackRetry();
        await Clipboard.setData(ClipboardData(text: text));
      }
    }

    if (!mounted) return;
    Navigator.of(context).pop(
      emailOpened
          ? _FeedbackSubmitResult.openedEmail
          : (cloudSent
              ? _FeedbackSubmitResult.sent
              : _FeedbackSubmitResult.queuedOffline),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      key: const Key('profile_suggestion_sheet'),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.lightbulb_outline_rounded,
                  color: AppColors.accentLight,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.profileSuggestionTitle,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed:
                      _submitting ? null : () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.close_rounded,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (catId, label) in [
                  ('oneri', l10n.feedbackCategorySuggestion),
                  ('hata', l10n.feedbackCategoryBug),
                  ('icerik', l10n.feedbackCategoryContent),
                ])
                  OptionPill(
                    key: Key('feedback_category_$catId'),
                    label: label,
                    selected: _category == catId,
                    onTap: () => setState(() => _category = catId),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('profile_suggestion_input'),
              controller: _ctrl,
              maxLines: 4,
              maxLength: 1000,
              onChanged: (_) {
                if (_errorText != null) {
                  setState(() => _errorText = null);
                }
              },
              buildCounter: (
                _, {
                required int currentLength,
                required bool isFocused,
                required int? maxLength,
              }) =>
                  null,
              decoration: InputDecoration(
                hintText: l10n.profileSuggestionHint,
                filled: true,
                fillColor: AppColors.background,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: AppColors.divider),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: AppColors.accent, width: 1.7),
                ),
              ),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                key: const Key('profile_suggestion_error'),
                style: TextStyle(
                  color: AppColors.wrong,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton(
              key: const Key('profile_suggestion_send_button'),
              onPressed: _submitting ? null : () => _submit(viaEmail: false),
              child: Text(l10n.actionSend),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                key: const Key('profile_suggestion_email_button'),
                onPressed: _submitting ? null : () => _submit(viaEmail: true),
                icon: const Icon(Icons.mail_outline_rounded, size: 18),
                label: Text(l10n.feedbackSendViaEmailButton),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
