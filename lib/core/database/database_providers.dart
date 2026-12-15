import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'user_database.dart';

/// Kullanıcı veritabanı. Ekranlar bunu doğrudan okumaz; sadece
/// repository'ler kullanır (bölüm 16: ekran → Riverpod → repository → Drift).
final userDatabaseProvider = Provider<UserDatabase>((ref) {
  final db = UserDatabase.local();
  ref.onDispose(db.close);
  return db;
});
