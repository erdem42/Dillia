import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/content_repository.dart';
import '../repositories/review_repository.dart';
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

/// Sistem kelimelerinin toplam sayısı (`content.db` üzerinden).
final contentWordCountProvider = FutureProvider<int>(
  (ref) => ref.watch(contentRepositoryProvider).countWords(),
);
