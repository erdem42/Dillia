import 'package:drift/drift.dart';

part 'content_database.g.dart';

/// Sistem içeriği (bölüm 17): salt okunur content.db. Sadece indirilen
/// paketle değişir, kullanıcı verisine (user.db) hiç dokunmaz.
///
/// P1: sadece kurulum. words tablosu ve dosyanın açılacağı yer içerik
/// paketi adımında eklenecek.
@DriftDatabase(tables: [])
class ContentDatabase extends _$ContentDatabase {
  ContentDatabase(super.executor);

  @override
  int get schemaVersion => 1;
}
