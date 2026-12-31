import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config_provider.dart';
import '../config/app_environment.dart';
import '../entitlements/entitlements_provider.dart';
import '../monetization/ad_service.dart';
import '../monetization/premium_service.dart';
import '../quota/daily_quota_calculator.dart';
import '../quota/quota_repository.dart';
import '../quota/server_clock_tracker.dart';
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

/// Çalışma zamanında yeni R2 içerik sürümü indiğinde aktif `content.db`
/// dosyasını reaktif olarak değiştiren sağlayıcı.
class ActiveContentDbFileNotifier extends Notifier<File?> {
  @override
  File? build() => null;

  void switchFile(File? file) => state = file;
}

final activeContentDbFileOverrideProvider =
    NotifierProvider<ActiveContentDbFileNotifier, File?>(
  ActiveContentDbFileNotifier.new,
);

/// Salt okunur sistem içeriği (`content.db`). `main` içinde dosya yoluyla
/// veya doğrudan örnek ile sağlanır; `ref.onDispose` ile kapatılır.
final contentDatabaseFileProvider = Provider<File?>((ref) => null);

final contentDatabaseProvider = Provider<ContentDatabase>((ref) {
  final dynamicFile = ref.watch(activeContentDbFileOverrideProvider);
  final file = dynamicFile ?? ref.watch(contentDatabaseFileProvider);
  if (file != null) {
    final db = ContentDatabase.readOnlyFile(file);
    ref.onDispose(() async {
      try {
        await db.close();
      } catch (_) {}
    });
    return db;
  }
  throw StateError(
    'contentDatabaseProvider main içinde override edilmeli',
  );
});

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

/// `main` içinde başlangıç kullanıcı veritabanı dosyasını veya örneğini sağlar.
final initialUserDatabaseFileProvider = Provider<File?>((ref) => null);

final initialUserDatabaseProvider = Provider<UserDatabase?>(
  (ref) => null,
);

/// Tek kullanıcı veritabanı örneği (`dbProvider` / `userDatabaseProvider`).
/// `ref.onDispose` ile bağlantıyı otomatik kapatır; hesap geçişinde yeni örnek
/// bağlandığında eski örnek kapatılır.
final dbProvider = Provider<UserDatabase>((ref) {
  final dynamicDb = ref.watch(activeUserDbOverrideProvider);
  if (dynamicDb != null) {
    ref.onDispose(() async {
      try {
        await dynamicDb.close();
      } catch (_) {}
    });
    return dynamicDb;
  }
  final initial = ref.watch(initialUserDatabaseProvider);
  if (initial != null) {
    ref.onDispose(() async {
      try {
        await initial.close();
      } catch (_) {}
    });
    return initial;
  }
  final initialFile = ref.watch(initialUserDatabaseFileProvider);
  if (initialFile != null) {
    final db = UserDatabase(NativeDatabase(initialFile));
    ref.onDispose(() async {
      try {
        await db.close();
      } catch (_) {}
    });
    return db;
  }
  final manager = ref.watch(userDatabaseManagerProvider);
  final uid = ref.watch(activeAccountUidProvider);
  if (manager != null) {
    final dbFile = manager.prepareHealthyFileForUid(uid);
    final db = UserDatabase(NativeDatabase(dbFile));
    ref.onDispose(() async {
      try {
        await db.close();
      } catch (_) {}
    });
    return db;
  }
  throw StateError(
    'userDatabaseProvider main içinde override edilmeli',
  );
});

/// Aktif kullanıcının veritabanı (`user_local.db` veya `user_{uid}.db`).
/// Testlerde `userDatabaseProvider.overrideWithValue(...)` ile doğrudan
/// geçersiz kılınabilir; gerçek uygulamada [dbProvider] üzerinden tek örnek
/// olarak yönetilir ve hesap değişince reaktif güncellenir.
final userDatabaseProvider = Provider<UserDatabase>(
  (ref) => ref.watch(dbProvider),
);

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
    serverClockTracker: ref.watch(serverClockTrackerProvider),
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
  (ref) => LiveRevenueCatGateway(),
);

final premiumServiceProvider = Provider<PremiumService>(
  (ref) => PremiumService(
    userDb: ref.watch(userDatabaseProvider),
    gateway: ref.watch(revenueCatGatewayProvider),
  ),
);

final rewardedAdServiceProvider = Provider<RewardedAdService>(
  (ref) => AdMobRewardedAdService(
    environment: ref.watch(appEnvironmentProvider),
  ),
);

final cloudSyncStoreProvider = Provider<CloudSyncStore>(
  (ref) => FirestoreCloudSyncStore(),
);

final syncServiceProvider = Provider<SyncService>(
  (ref) => SyncService(
    cloud: ref.watch(cloudSyncStoreProvider),
    config: ref.watch(appConfigProvider),
    serverClockTracker: ref.watch(serverClockTrackerProvider),
  ),
);

final allWordProgressMapProvider =
    StreamProvider<Map<String, WordProgressRow>>(
  (ref) => ref.watch(reviewRepositoryProvider).watchAllProgressMap(),
);

final soundEnabledProvider = StreamProvider<bool>(
  (ref) => ref.watch(settingsRepositoryProvider).watchSoundEnabled(),
);

final reminderEnabledProvider = StreamProvider<bool>(
  (ref) => ref.watch(settingsRepositoryProvider).watchReminderEnabled(),
);

final reminderHourProvider = StreamProvider<String>(
  (ref) => ref.watch(settingsRepositoryProvider).watchReminderHour(),
);

final themePresetProvider = StreamProvider<AppThemePreset>(
  (ref) => ref.watch(settingsRepositoryProvider).watchThemePreset(),
);

final preferredLevelProvider = StreamProvider<String?>(
  (ref) => ref.watch(settingsRepositoryProvider).watchPreferredLevel(),
);

final appLanguageProvider = StreamProvider<String>(
  (ref) => ref.watch(settingsRepositoryProvider).watchAppLanguage(),
);

final onboardingCompletedProvider = StreamProvider<bool>(
  (ref) => ref.watch(settingsRepositoryProvider).watchOnboardingCompleted(),
);

final knownSystemWordIdsProvider = StreamProvider<Set<String>>(
  (ref) => ref.watch(settingsRepositoryProvider).watchKnownSystemWordIds(),
);

final markedDifficultWordIdsProvider = StreamProvider<Set<String>>(
  (ref) => ref.watch(settingsRepositoryProvider).watchMarkedDifficultWordIds(),
);

final unmarkedAutoDifficultWordIdsProvider = StreamProvider<Set<String>>(
  (ref) => ref
      .watch(settingsRepositoryProvider)
      .watchUnmarkedAutoDifficultWordIds(),
);

final deletedLearnedSystemWordsProvider = StreamProvider<Map<String, int>>(
  (ref) =>
      ref.watch(settingsRepositoryProvider).watchDeletedLearnedSystemWords(),
);

final systemWordNotesProvider = StreamProvider<Map<String, String>>(
  (ref) => ref.watch(settingsRepositoryProvider).watchSystemWordNotes(),
);

final allActiveOwnWordsStreamProvider = StreamProvider<List<UserWordRow>>(
  (ref) => ref.watch(userWordsRepositoryProvider).watchAllActiveWords(),
);

/// Hem sistem kelimelerine hem de kullanıcının kendi kelimelerine eklenmiş
/// tüm aktif notları (`kelimeId -> notMetni`) tek haritada sunar.
final effectiveWordNotesMapProvider = Provider<Map<String, String>>((ref) {
  final sysNotes =
      ref.watch(systemWordNotesProvider).asData?.value ?? const {};
  final ownWords =
      ref.watch(allActiveOwnWordsStreamProvider).asData?.value ?? const [];
  final map = <String, String>{...sysNotes};
  for (final w in ownWords) {
    final note = w.notMetni?.trim();
    if (note != null && note.isNotEmpty) {
      map[w.id] = note;
    } else {
      map.remove(w.id);
    }
  }
  return map;
});

final customReviewFoldersProvider = StreamProvider<List<CustomReviewFolder>>(
  (ref) => ref.watch(settingsRepositoryProvider).watchCustomReviewFolders(),
);

/// Hem kullanıcının elle işaretlediği hem de sistemin otomatik `zor` işaretlediği
/// (kullanıcı tarafından kaldırılmamış) tüm aktif zorlanılan kelime kimlikleri.
final effectiveDifficultWordIdsProvider = Provider<Set<String>>((ref) {
  final manual =
      ref.watch(markedDifficultWordIdsProvider).asData?.value ?? const {};
  final unmarkedAuto =
      ref.watch(unmarkedAutoDifficultWordIdsProvider).asData?.value ??
          const {};
  final progressMap =
      ref.watch(allWordProgressMapProvider).asData?.value ?? const {};
  final deletedSys =
      ref.watch(deletedLearnedSystemWordsProvider).asData?.value ?? const {};

  final result = <String>{...manual};
  for (final entry in progressMap.entries) {
    if (entry.value.zor && !unmarkedAuto.contains(entry.key)) {
      result.add(entry.key);
    }
  }
  result.removeWhere((id) {
    if (deletedSys.containsKey(id)) return true;
    final row = progressMap[id];
    // 8. yanlışla 7 gün dinlenmeye alınmış (ilkOgrenmeBitti == false) kelimeler
    // aktif zorlanılan kelimeler listesinde yer almaz.
    if (row != null && !row.ilkOgrenmeBitti && row.dinlenmeBitis != null) {
      return true;
    }
    return false;
  });
  return result;
});

final dailyWordGoalProvider = StreamProvider<int>(
  (ref) => ref.watch(settingsRepositoryProvider).watchDailyWordGoal(),
);

final preferredNewWordsCountProvider = StreamProvider<int>(
  (ref) => ref.watch(settingsRepositoryProvider).watchPreferredNewWordsCount(),
);

final preferredReviewWordsCountProvider = StreamProvider<int>(
  (ref) =>
      ref.watch(settingsRepositoryProvider).watchPreferredReviewWordsCount(),
);

/// İlk açılış akışının gösterilip gösterilmeyeceğini belirleyen üst bayrak.
/// Testlerde `requireOnboardingGateProvider.overrideWithValue(true)` ile açılır;
/// `main.dart` gerçek uygulamada `true` olarak verir.
final requireOnboardingGateProvider = Provider<bool>((ref) => false);

/// Uygulama başlangıcında animasyonlu Splash ekranının gösterilip gösterilmeyeceği.
/// `main.dart` gerçek uygulamada `true` olarak verir.
final showSplashOnLaunchProvider = Provider<bool>((ref) => false);

/// Uygulama açıkken bir kelimenin tekrar vadesi (`siradakiTekrar` / `dinlenmeBitis`)
/// geldiği anda istatistik akışını otomatik tetikleyen zamanlayıcı bayrağı.
/// `main.dart` içinde `true` verilir; widget testlerinde açık Timer bırakmamak
/// için varsayılanı `false`'tur.
final enableLiveDueTimerProvider = Provider<bool>((ref) => false);

final homeDashboardStatsProvider = StreamProvider<HomeDashboardStats>(
  (ref) => ref.watch(reviewSessionRepositoryProvider).watchHomeStats(
        enableDueTimer: ref.watch(enableLiveDueTimerProvider),
      ),
);

final userListSummariesProvider = StreamProvider<List<UserListSummary>>(
  (ref) => ref.watch(userWordsRepositoryProvider).watchListSummaries(),
);

/// Sistem kelimelerinin toplam sayısı (`content.db` üzerinden).
final contentWordCountProvider = StreamProvider<int>(
  (ref) => ref.watch(contentRepositoryProvider).watchCountWords(),
);

/// Sistem kelimelerinin tamamı (`content.db` üzerinden).
final contentWordsProvider = StreamProvider<List<ContentWord>>(
  (ref) => ref.watch(contentRepositoryProvider).watchAllWords(),
);

final lastKnownPremiumStreamProvider = StreamProvider<bool>(
  (ref) => ref.watch(premiumServiceProvider).watchLastKnownPremium(),
);

/// Bugünün günlük ortak yeni kelime hak durumu (`user.db` olaylarından ve
/// `entitlementsProvider` üzerinden reaktif hesaplanır).
final dailyQuotaProvider = StreamProvider<DailyQuotaStatus>((ref) {
  final entitlements = ref.watch(entitlementsProvider);
  return ref
      .watch(quotaRepositoryProvider)
      .watchTodayStatus(entitlements: entitlements);
});
