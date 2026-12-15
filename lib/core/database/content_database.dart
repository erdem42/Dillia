import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

part 'content_database.g.dart';

/// Sistem kelimeleri tablosu (spec bölüm 9: words.csv).
/// Okunuş sütunu yoktur; telaffuz sadece sesle verilir.
@DataClassName('ContentWord')
class Words extends Table {
  TextColumn get id => text()();
  TextColumn get en => text()();
  TextColumn get tr => text()();
  TextColumn get pos => text()();
  TextColumn get gorselTip => text().named('gorsel_tip').nullable()();
  TextColumn get gorsel => text().nullable()();
  TextColumn get kategori => text()();
  TextColumn get seviye => text()();
  TextColumn get ornekEn => text().named('ornek_en').nullable()();
  TextColumn get ornekTr => text().named('ornek_tr').nullable()();
  TextColumn get ornekForm => text().named('ornek_form').nullable()();
  TextColumn get altSiralar => text().named('alt_siralar').nullable()();
  TextColumn get sesKelime => text().named('ses_kelime')();
  TextColumn get sesOrnek => text().named('ses_ornek').nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Sistem içeriği (spec bölüm 17): salt okunur content.db.
/// Sadece indirilen paketle değişir, kullanıcı verisine (user.db) dokunmaz.
@DriftDatabase(tables: [Words])
class ContentDatabase extends _$ContentDatabase {
  ContentDatabase(super.executor);

  /// content.db dosyasını SQLite düzeyinde salt okunur açar.
  factory ContentDatabase.readOnlyFile(File file) => ContentDatabase(
        NativeDatabase(
          file,
          setup: (rawDb) {
            rawDb.execute('PRAGMA query_only = ON;');
          },
        ),
      );

  @override
  int get schemaVersion => 1;
}
