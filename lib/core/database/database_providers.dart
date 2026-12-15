import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config_provider.dart';
import '../quota/daily_quota_calculator.dart';
import '../quota/debug_premium_override.dart';
import '../quota/quota_repository.dart';
import '../repositories/content_repository.dart';
import '../repositories/first_learning_repository.dart';
import '../repositories/review_repository.dart';
import '../repositories/review_session_repository.dart';
import '../repositories/user_words_repository.dart';
import 'content_database.dart';
import 'user_database.dart';

/// Salt okunur sistem içeriği (`content.db`). `main` içinde override edilir.
/// Ekranlar doğrudan veritabanına erişmez; [contentRepositoryProvider] kullanılır.
final contentDatabaseProvider = Provider<ContentDatabase>(
  (ref) => throw StateError(
    'contentDatabaseProvider main içinde override edilmeli',
  ),
);

/// Aktif kullanıcının veritabanı (`user_local.db` veya `user_{uid}.db`).
/// `main` içinde override edilir.
final userDatabaseProvider = Provider<UserDatabase>(
  (ref) => throw StateError(
    'userDatabaseProvider main içinde override edilmeli',
  ),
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
final dailyQuotaProvider = FutureProvider<DailyQuotaStatus>((ref) {
  final isPremium = ref.watch(isPremiumProvider);
  return ref.watch(quotaRepositoryProvider).loadTodayStatus(
        nowLocal: DateTime.now(),
        isPremium: isPremium,
      );
});
