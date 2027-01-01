import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';

part 'user_database.g.dart';

/// Kullanıcının kendi listeleri / setleri (spec bölüm 13, 22).
/// Silme gerçek silme değil `silindi` işaretidir.
@DataClassName('UserListRow')
class UserLists extends Table {
  @override
  String get tableName => 'user_lists';

  TextColumn get id => text()();
  TextColumn get ad => text()();
  IntColumn get olusturmaZamani => integer().named('olusturma_zamani')();
  IntColumn get guncellemeZamani => integer().named('guncelleme_zamani')();
  BoolColumn get silindi => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Kullanıcının kendi kelimeleri (spec bölüm 13, 17, 22).
/// `id` uuid v4'tür, sistem kelime id'leriyle (`w0001`) çakışmaz.
/// `gorsel_yolu` ve `ses_yolu` sadece telefonda kalır, yedeğe girmez.
@DataClassName('UserWordRow')
class UserWords extends Table {
  @override
  String get tableName => 'user_words';

  TextColumn get id => text()();
  TextColumn get listeId => text().named('liste_id').nullable()();
  TextColumn get en => text()();
  TextColumn get tr => text()();
  TextColumn get ornekEn => text().named('ornek_en').nullable()();
  TextColumn get ornekTr => text().named('ornek_tr').nullable()();
  TextColumn get notMetni => text().named('not_metni').nullable()();
  TextColumn get gorselYolu => text().named('gorsel_yolu').nullable()();
  TextColumn get sesYolu => text().named('ses_yolu').nullable()();
  TextColumn get sesTuru => text().named('ses_turu').nullable()();
  IntColumn get olusturmaZamani => integer().named('olusturma_zamani')();
  IntColumn get guncellemeZamani => integer().named('guncelleme_zamani')();
  BoolColumn get silindi => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Kelime ilerlemesi önbelleği (spec bölüm 4, 6, 17).
/// Gerçek kaynak `tekrar_olaylari`dır; bu tablo olaylardan yeniden hesaplanır.
/// `kelime_id` kalıcıdır; content.db değişince burası korunur.
@DataClassName('WordProgressRow')
class WordProgress extends Table {
  @override
  String get tableName => 'word_progress';

  TextColumn get kelimeId => text().named('kelime_id')();
  TextColumn get kaynak => text()();
  BoolColumn get ilkOgrenmeBitti =>
      boolean().named('ilk_ogrenme_bitti').withDefault(const Constant(false))();
  IntColumn get dogruSayaci =>
      integer().named('dogru_sayaci').withDefault(const Constant(0))();
  IntColumn get yanlisSayisi =>
      integer().named('yanlis_sayisi').withDefault(const Constant(0))();
  BoolColumn get zor => boolean().withDefault(const Constant(false))();
  IntColumn get dinlenmeBitis => integer().named('dinlenme_bitis').nullable()();
  TextColumn get fsrsDurumu => text().named('fsrs_durumu').nullable()();
  IntColumn get siradakiTekrar =>
      integer().named('siradaki_tekrar').nullable()();
  TextColumn get sonEgzersiz => text().named('son_egzersiz').nullable()();
  IntColumn get guncellemeZamani => integer().named('guncelleme_zamani')();

  @override
  Set<Column<Object>> get primaryKey => {kelimeId};
}

/// Tekrar olay günlüğü (spec bölüm 16, 17, 22).
/// Sadece eklenir; güncelleme ve silme hem repository'de yoktur hem de
/// SQLite tetikleyicileriyle engellenir.
/// `kullanici_id` alanı yoktur (hesap Firestore yolundan gelir: `users/{uid}`).
@DataClassName('TekrarOlayiRow')
class TekrarOlaylari extends Table {
  @override
  String get tableName => 'tekrar_olaylari';

  TextColumn get olayId => text().named('olay_id')();
  TextColumn get cihazId => text().named('cihaz_id')();
  IntColumn get cihazSira => integer().named('cihaz_sira')();
  IntColumn get cihazZamani => integer().named('cihaz_zamani')();
  TextColumn get yerelGun => text().named('yerel_gun')();
  IntColumn get sunucuZamani => integer().named('sunucu_zamani').nullable()();
  TextColumn get kelimeId => text().named('kelime_id').nullable()();
  TextColumn get kaynak => text().nullable()();
  TextColumn get tur => text()();
  TextColumn get egzersiz => text().nullable()();
  TextColumn get sonuc => text().nullable()();
  TextColumn get fsrsNotu => text().named('fsrs_notu').nullable()();
  TextColumn get fsrsSurumu => text().named('fsrs_surumu').nullable()();

  @override
  Set<Column<Object>> get primaryKey => {olayId};
}

/// Eşitleme kuyruğu (spec bölüm 18).
@DataClassName('SyncQueueRow')
class SyncQueue extends Table {
  @override
  String get tableName => 'sync_queue';

  TextColumn get olayId => text().named('olay_id')();
  IntColumn get denemeSayisi =>
      integer().named('deneme_sayisi').withDefault(const Constant(0))();
  IntColumn get sonDeneme => integer().named('son_deneme').nullable()();
  TextColumn get durum => text().withDefault(const Constant('bekliyor'))();

  @override
  Set<Column<Object>> get primaryKey => {olayId};
}

/// Uygulama ve kullanıcı ayarları (cihaz_id, en büyük tarih, ses vb.).
@DataClassName('AppSettingRow')
class AppSettings extends Table {
  @override
  String get tableName => 'app_settings';

  TextColumn get anahtar => text()();
  TextColumn get deger => text()();
  IntColumn get guncellemeZamani => integer().named('guncelleme_zamani')();

  @override
  Set<Column<Object>> get primaryKey => {anahtar};
}

/// Kullanıcı verisi (spec bölüm 17). Her hesap için ayrı dosya:
/// - hesapsız: `user_local.db`
/// - girişli: `user_{uid}.db`
///
/// Şema değişikliği sadece `schemaVersion` artırımı ve `onUpgrade` migration
/// ile yapılır.
@DriftDatabase(
  tables: [
    UserLists,
    UserWords,
    WordProgress,
    TekrarOlaylari,
    SyncQueue,
    AppSettings,
  ],
)
class UserDatabase extends _$UserDatabase {
  /// Testlerde bellek içi veya yönetici üzerinden açılan dosya bağlantısı.
  UserDatabase(super.executor);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _ensureTriggersAndIndexes();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            final existingTables = await customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table'",
            ).get();
            final tableNames =
                existingTables.map((r) => r.read<String>('name')).toSet();

            if (!tableNames.contains('word_progress')) {
              // Boş P1 v1 şemasından yükseltme.
              await m.createAll();
            } else {
              // Dolu v1 şemasından v2'ye geçiş: son_egzersiz sütununu ekle.
              final cols = await customSelect(
                'PRAGMA table_info(word_progress)',
              ).get();
              final colNames =
                  cols.map((r) => r.read<String>('name')).toSet();
              if (!colNames.contains('son_egzersiz')) {
                await m.addColumn(wordProgress, wordProgress.sonEgzersiz);
              }
            }
            await _ensureTriggersAndIndexes();
          }
          if (from < 3) {
            final cols = await customSelect(
              'PRAGMA table_info(user_words)',
            ).get();
            final colNames =
                cols.map((r) => r.read<String>('name')).toSet();
            if (colNames.isNotEmpty && !colNames.contains('not_metni')) {
              await customStatement(
                'ALTER TABLE user_words ADD COLUMN not_metni TEXT;',
              );
            }
          }
        },
      );

  Future<void> _ensureTriggersAndIndexes() async {
    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS prevent_tekrar_olaylari_update
      BEFORE UPDATE ON tekrar_olaylari
      BEGIN
        SELECT RAISE(ABORT, 'tekrar_olaylari guncellenemez');
      END;
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS prevent_tekrar_olaylari_delete
      BEFORE DELETE ON tekrar_olaylari
      BEGIN
        SELECT RAISE(ABORT, 'tekrar_olaylari silinemez');
      END;
    ''');

    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_tekrar_olaylari_kelime
      ON tekrar_olaylari (kelime_id, cihaz_zamani, cihaz_sira, olay_id);
    ''');

    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_tekrar_olaylari_yerel_gun
      ON tekrar_olaylari (yerel_gun, tur);
    ''');

    await customStatement('''
      CREATE INDEX IF NOT EXISTS idx_sync_queue_durum
      ON sync_queue (durum);
    ''');
  }

  static const String progressResetAtSettingKey = 'ilerleme_sifirlama_zamani';
  static const String pendingCloudResetAtSettingKey =
      'bekleyen_bulut_sifirlama_zamani';

  /// Kullanıcının "İlerlemeyi sil" onayıyla tüm öğrenme ilerlemesini, tekrar
  /// olaylarını ve bekleyen eşitleme kuyruğunu tek transaction'da sıfırlar;
  /// kendi kelime listeleri ile tema/ses/dil/seviye ayarlarını korur.
  Future<void> resetLearningProgress({int? resetAtMs}) async {
    final nowMs = resetAtMs ?? DateTime.now().toUtc().millisecondsSinceEpoch;
    await transaction(() async {
      await customStatement(
        'DROP TRIGGER IF EXISTS prevent_tekrar_olaylari_delete;',
      );
      await customUpdate(
        'DELETE FROM tekrar_olaylari;',
        updates: {tekrarOlaylari},
        updateKind: UpdateKind.delete,
      );
      await customUpdate(
        'DELETE FROM word_progress;',
        updates: {wordProgress},
        updateKind: UpdateKind.delete,
      );
      await customUpdate(
        'DELETE FROM sync_queue;',
        updates: {syncQueue},
        updateKind: UpdateKind.delete,
      );
      await customUpdate(
        '''
        DELETE FROM app_settings
        WHERE anahtar IN (
          'aktif_ilk_ogrenme_oturumu',
          'aktif_tekrar_oturumu',
          'son_esitleme_olay_sunucu_zamani'
        );
        ''',
        updates: {appSettings},
        updateKind: UpdateKind.delete,
      );
      await into(appSettings).insertOnConflictUpdate(
        AppSettingsCompanion.insert(
          anahtar: 'bilinen_sistem_kelimeleri',
          deger: '[]',
          guncellemeZamani: nowMs,
        ),
      );
      await into(appSettings).insertOnConflictUpdate(
        AppSettingsCompanion.insert(
          anahtar: progressResetAtSettingKey,
          deger: '$nowMs',
          guncellemeZamani: nowMs,
        ),
      );
      await _ensureTriggersAndIndexes();
    });
  }

  /// Veritabanının alt SQLite bağlantısını (`executor`) anında kapatır, varsa
  /// yerel dosya ve `-wal` / `-shm` yan dosyalarını siler; akış temizliğini
  /// (`super.close()`) arka planda tamamlar.
  ///
  /// Not: Arka plandaki rotalarda (`Navigator.push` altındaki `HomeScreen` vb.)
  /// `TickerMode(enabled: false)` nedeniyle Riverpod 3.x `StreamSubscription`ları
  /// duraklatılmış (`paused`) durumdayken doğrudan `await close()` çağrılırsa
  /// Drift'in `StreamQueryStore.close()` metodu duraklatılmış akışların
  /// kapanmasını sonsuza dek bekler (deadlock). Önce `executor.close()`
  /// çağrılması SQLite dosya kilidini kilitlenmeden serbest bırakır.
  Future<void> closeForRemoval([File? dbFile]) async {
    try {
      await executor.close();
    } catch (_) {}
    unawaited(close().catchError((_) {}));

    if (dbFile != null) {
      for (final path in [
        dbFile.path,
        '${dbFile.path}-wal',
        '${dbFile.path}-shm',
      ]) {
        final f = File(path);
        try {
          if (f.existsSync()) f.deleteSync();
        } catch (_) {}
      }
    }
  }
}
