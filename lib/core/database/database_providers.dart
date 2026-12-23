import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config_provider.dart';
import '../monetization/ad_service.dart';
import '../monetization/premium_service.dart';
import '../quota/daily_quota_calculator.dart';
import '../quota/debug_premium_override.dart';
import '../quota/quota_repository.dart';
import '../repositories/content_repository.dart';
import '../repositories/first_learning_repository.dart';
import '../repositories/review_repository.dart';
import '../repositories/review_session_repository.dart';
import '../repositories/settings_repository.dart';
import '../repositories/user_words_repository.dart';
import '../sync/firestore_cloud_sync_store.dart';
import '../sync/sync_service.dart';
import '../theme/app_colors.dart';
import 'content_database.dart';
import 'user_database.dart';
import 'user_database_manager.dart';

/// Uygulama destek klasörü (`main` içinde override edilir).
final appSupportDirectoryProvider = Provider<Directory?>(
  (ref) => null,
);

/// Hesap başına `user.db` yöneticisi (`main` içinde override edilir).
final userDatabaseManagerProvider = Provider<UserDatabaseManager?>(
  (ref) {
    final dir = ref.watch(appSupportDirectoryProvider);
    return dir != null ? UserDatabaseManager(dir) : null;
  },
);

/// Salt okunur sistem içeriği (`content.db`). `main` içinde override edilir.
/// Ekranlar doğrudan veritabanına erişmez; [contentRepositoryProvider] kullanılır.
final contentDatabaseProvider = Provider<ContentDatabase>(
  (ref) => throw StateError(
    'contentDatabaseProvider main içinde override edilmeli',
  ),
);

/// Çalışma zamanında hesap geçişi yapıldığında güncellenen aktif `UserDatabase`.
class ActiveUserDbNotifier extends Notifier<UserDatabase?> {
  @override
  UserDatabase? build() => null;

  void switchDatabase(UserDatabase? db) => state = db;
}

final activeUserDbOverrideProvider =
    NotifierProvider<ActiveUserDbNotifier, UserDatabase?>(
  ActiveUserDbNotifier.new,
);

/// `main` içinde başlangıç kullanıcı veritabanını sağlar.
final initialUserDatabaseProvider = Provider<UserDatabase?>(
  (ref) => null,
);

/// Aktif kullanıcının veritabanı (`user_local.db` veya `user_{uid}.db`).
/// Testlerde `userDatabaseProvider.overrideWithValue(...)` ile doğrudan
/// geçersiz kılınabilir; gerçek uygulamada hesap değişince reaktif güncellenir.
final userDatabaseProvider = Provider<UserDatabase>((ref) {
  final dynamicDb = ref.watch(activeUserDbOverrideProvider);
  if (dynamicDb != null) return dynamicDb;
  final initial = ref.watch(initialUserDatabaseProvider);
  if (initial != null) return initial;
  throw StateError(
    'userDatabaseProvider main içinde override edilmeli',
  );
});

/// Aktif giriş yapmış hesap kimliği (`null` = hesapsız).
class ActiveAccountUidNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setUid(String? uid) => state = uid;
}

final activeAccountUidProvider =
    NotifierProvider<ActiveAccountUidNotifier, String?>(
  ActiveAccountUidNotifier.new,
);

/// İlk açılışta üretilen cihaz kimliği (UUID v4). `main` içinde override edilir.
final deviceIdProvider = Provider<String>(
  (ref) => throw StateError('deviceIdProvider main içinde override edilmeli'),
);

final contentRepositoryProvider = Provider<ContentRepository>(
  (ref) => ContentRepository(ref.watch(contentDatabaseProvider)),
);

final reviewRepositoryProvider = Provider<ReviewRepository>(
  (ref) => ReviewRepository(ref.watch(userDatabaseProvider)),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(
    ref.watch(userDatabaseProvider),
    ref.watch(appConfigProvider),
  ),
);

final quotaRepositoryProvider = Provider<QuotaRepository>(
  (ref) => QuotaRepository(
    ref.watch(userDatabaseProvider),
    ref.watch(appConfigProvider),
  ),
);

final firstLearningRepositoryProvider = Provider<FirstLearningRepository>(
  (ref) => FirstLearningRepository(
    ref.watch(userDatabaseProvider),
    ref.watch(appConfigProvider),
  ),
);

final reviewSessionRepositoryProvider = Provider<ReviewSessionRepository>(
  (ref) => ReviewSessionRepository(
    ref.watch(userDatabaseProvider),
    ref.watch(appConfigProvider),
  ),
);

final userWordsRepositoryProvider = Provider<UserWordsRepository>(
  (ref) => UserWordsRepository(
    ref.watch(userDatabaseProvider),
    ref.watch(appConfigProvider),
  ),
);

final revenueCatGatewayProvider = Provider<RevenueCatGateway>(
  (ref) => const LiveRevenueCatGateway(),
);

final premiumServiceProvider = Provider<PremiumService>(
  (ref) => PremiumService(
    userDb: ref.watch(userDatabaseProvider),
    gateway: ref.watch(revenueCatGatewayProvider),
  ),
);

final rewardedAdServiceProvider = Provider<RewardedAdService>(
  (ref) => AdMobRewardedAdService(),
);

final cloudSyncStoreProvider = Provider<CloudSyncStore>(
  (ref) => FirestoreCloudSyncStore(),
);

final syncServiceProvider = Provider<SyncService>(
  (ref) => SyncService(
    cloud: ref.watch(cloudSyncStoreProvider),
    config: ref.watch(appConfigProvider),
  ),
);

final allWordProgressMapProvider =
    FutureProvider<Map<String, WordProgressRow>>(
  (ref) => ref.watch(reviewRepositoryProvider).getAllProgressMap(),
);

final soundEnabledProvider = FutureProvider<bool>(
  (ref) => ref.watch(settingsRepositoryProvider).isSoundEnabled(),
);

final reminderEnabledProvider = FutureProvider<bool>(
  (ref) => ref.watch(settingsRepositoryProvider).isReminderEnabled(),
);

final reminderHourProvider = FutureProvider<String>(
  (ref) => ref.watch(settingsRepositoryProvider).getReminderHour(),
);

final themePresetProvider = FutureProvider<AppThemePreset>(
  (ref) => ref.watch(settingsRepositoryProvider).getThemePreset(),
);

final preferredLevelProvider = FutureProvider<String?>(
  (ref) => ref.watch(settingsRepositoryProvider).getPreferredLevel(),
);

final appLanguageProvider = FutureProvider<String>(
  (ref) => ref.watch(settingsRepositoryProvider).getAppLanguage(),
);

final onboardingCompletedProvider = FutureProvider<bool>(
  (ref) => ref.watch(settingsRepositoryProvider).isOnboardingCompleted(),
);

/// İlk açılış akışının gösterilip gösterilmeyeceğini belirleyen üst bayrak.
/// Testlerde `requireOnboardingGateProvider.overrideWithValue(true)` ile açılır;
/// `main.dart` gerçek uygulamada `true` olarak verir.
final requireOnboardingGateProvider = Provider<bool>((ref) => false);

final homeDashboardStatsProvider = FutureProvider<HomeDashboardStats>(
  (ref) => ref
      .watch(reviewSessionRepositoryProvider)
      .loadHomeStats(nowLocal: DateTime.now()),
);

final userListSummariesProvider = FutureProvider<List<UserListSummary>>(
  (ref) => ref.watch(userWordsRepositoryProvider).getListSummaries(),
);

/// Sistem kelimelerinin toplam sayısı (`content.db` üzerinden).
final contentWordCountProvider = FutureProvider<int>(
  (ref) => ref.watch(contentRepositoryProvider).countWords(),
);

/// Sistem kelimelerinin tamamı (`content.db` üzerinden).
final contentWordsProvider = FutureProvider<List<ContentWord>>(
  (ref) => ref.watch(contentRepositoryProvider).getAllWords(),
);

/// Bugünün günlük hak durumu (`user.db` olaylarından hesaplanır).
final dailyQuotaProvider = FutureProvider<DailyQuotaStatus>((ref) async {
  final debugOrStatePremium = ref.watch(isPremiumProvider);
  final cachedRcPremium =
      await ref.watch(premiumServiceProvider).getLastKnownPremium();
  final effectivePremium = debugOrStatePremium || cachedRcPremium;
  return ref.watch(quotaRepositoryProvider).loadTodayStatus(
        nowLocal: DateTime.now(),
        isPremium: effectivePremium,
      );
});
