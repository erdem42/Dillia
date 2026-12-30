import 'dart:io';

import 'package:dillia/core/database/content_database.dart';
import 'package:dillia/core/database/device_id_store.dart';
import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/database/user_database_manager.dart';
import 'package:dillia/core/repositories/content_repository.dart';
import 'package:dillia/core/repositories/review_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

AnswerRecordInput _sampleInput({
  String? olayId,
  String cihazId = 'device-uuid-1',
  String kelimeId = 'w0001',
  int cihazZamaniMs = 1765800000000,
  String yerelGun = '2026-12-16',
  int dogruSayaci = 1,
}) =>
    AnswerRecordInput(
      olayId: olayId,
      cihazId: cihazId,
      cihazZamaniMs: cihazZamaniMs,
      yerelGun: yerelGun,
      kelimeId: kelimeId,
      kaynak: WordSource.sistem,
      tur: ReviewEventType.tekrar,
      egzersiz: 'secmeli_en_tr',
      sonuc: AnswerResult.dogru,
      fsrsNotu: FsrsGrade.good,
      fsrsSurumu: 'fsrs:2.0.1',
      ilkOgrenmeBitti: true,
      dogruSayaci: dogruSayaci,
      yanlisSayisi: 0,
      zor: false,
      fsrsDurumu: '{"state":2}',
      siradakiTekrarMs: cihazZamaniMs + 86400000,
      sonEgzersiz: 'secmeli_en_tr',
    );

void main() {
  group('UserDatabase bellek ici SQLite kurallari', () {
    late UserDatabase db;
    late ReviewRepository repo;

    setUp(() {
      db = UserDatabase(NativeDatabase.memory());
      repo = ReviewRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('tekrar_olaylari guncelleme ve silme tetikleyiciyle reddedilir',
        () async {
      final olayId = await repo.recordAnswer(_sampleInput(olayId: 'evt-1'));

      await expectLater(
        () => db.customStatement(
          'UPDATE tekrar_olaylari SET sonuc = ? WHERE olay_id = ?',
          ['yanlis', olayId],
        ),
        throwsA(isA<sqlite.SqliteException>()),
      );

      await expectLater(
        () => db.customStatement(
          'DELETE FROM tekrar_olaylari WHERE olay_id = ?',
          [olayId],
        ),
        throwsA(isA<sqlite.SqliteException>()),
      );

      final events = await repo.getAllEvents();
      expect(events, hasLength(1));
      expect(events.single.sonuc, 'dogru');
    });

    test('ayni olay_id iki kez eklenemez', () async {
      await repo.recordAnswer(_sampleInput(olayId: 'evt-dup'));

      await expectLater(
        () => repo.recordAnswer(_sampleInput(olayId: 'evt-dup')),
        throwsA(isA<sqlite.SqliteException>()),
      );

      expect(await repo.getAllEvents(), hasLength(1));
      expect(await repo.getPendingSyncQueue(), hasLength(1));
    });

    test(
        'transaction ortasinda yapay hata verilince hicbir tablo yazilmaz',
        () async {
      await expectLater(
        () => repo.recordAnswer(
          _sampleInput(olayId: 'evt-rollback'),
          onBeforeCommit: () => throw StateError('yapay transaction hatasi'),
        ),
        throwsStateError,
      );

      expect(await repo.getAllEvents(), isEmpty);
      expect(await repo.getProgress('w0001'), isNull);
      expect(await repo.getPendingSyncQueue(), isEmpty);
    });

    test('reklam_odulu olayi kelime_id bos olarak yazilir ve cihaz_sira artar',
        () async {
      await repo.recordAnswer(_sampleInput(olayId: 'evt-1'));
      await repo.recordAdReward(
        olayId: 'evt-ad-1',
        cihazId: 'device-uuid-1',
        cihazZamaniMs: 1765800005000,
        yerelGun: '2026-12-16',
      );

      final events = await repo.getAllEvents();
      expect(events, hasLength(2));
      expect(events[0].cihazSira, 1);
      expect(events[1].cihazSira, 2);
      expect(events[1].tur, 'reklam_odulu');
      expect(events[1].kelimeId, isNull);
      expect(await repo.getPendingSyncQueue(), hasLength(2));
    });
  });

  group('Migration, icerik bagimsizligi, hesap ayrimi ve bozuk dosya', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('dillia_user_db_');
    });

    tearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    test('eski semadan (v1) guncel semaya (v3) geciste kullanici verisi korunur',
        () async {
      final dbFile = File(p.join(tempDir.path, 'user_migrate.db'));

      // Eski v1 semasini (word_progress.son_egzersiz yok) ham SQLite ile kur.
      final raw = sqlite.sqlite3.open(dbFile.path);
      try {
        raw.execute('PRAGMA user_version = 1;');
        raw.execute('''
          CREATE TABLE user_lists (
            id TEXT NOT NULL PRIMARY KEY,
            ad TEXT NOT NULL,
            olusturma_zamani INTEGER NOT NULL,
            guncelleme_zamani INTEGER NOT NULL,
            silindi INTEGER NOT NULL DEFAULT 0
          );
          CREATE TABLE user_words (
            id TEXT NOT NULL PRIMARY KEY,
            liste_id TEXT,
            en TEXT NOT NULL,
            tr TEXT NOT NULL,
            ornek_en TEXT,
            ornek_tr TEXT,
            gorsel_yolu TEXT,
            ses_yolu TEXT,
            ses_turu TEXT,
            olusturma_zamani INTEGER NOT NULL,
            guncelleme_zamani INTEGER NOT NULL,
            silindi INTEGER NOT NULL DEFAULT 0
          );
          CREATE TABLE word_progress (
            kelime_id TEXT NOT NULL PRIMARY KEY,
            kaynak TEXT NOT NULL,
            ilk_ogrenme_bitti INTEGER NOT NULL DEFAULT 0,
            dogru_sayaci INTEGER NOT NULL DEFAULT 0,
            yanlis_sayisi INTEGER NOT NULL DEFAULT 0,
            zor INTEGER NOT NULL DEFAULT 0,
            dinlenme_bitis INTEGER,
            fsrs_durumu TEXT,
            siradaki_tekrar INTEGER,
            guncelleme_zamani INTEGER NOT NULL
          );
          CREATE TABLE tekrar_olaylari (
            olay_id TEXT NOT NULL PRIMARY KEY,
            cihaz_id TEXT NOT NULL,
            cihaz_sira INTEGER NOT NULL,
            cihaz_zamani INTEGER NOT NULL,
            yerel_gun TEXT NOT NULL,
            sunucu_zamani INTEGER,
            kelime_id TEXT,
            kaynak TEXT,
            tur TEXT NOT NULL,
            egzersiz TEXT,
            sonuc TEXT,
            fsrs_notu TEXT,
            fsrs_surumu TEXT
          );
          CREATE TABLE sync_queue (
            olay_id TEXT NOT NULL PRIMARY KEY,
            deneme_sayisi INTEGER NOT NULL DEFAULT 0,
            son_deneme INTEGER,
            durum TEXT NOT NULL DEFAULT 'bekliyor'
          );
          CREATE TABLE app_settings (
            anahtar TEXT NOT NULL PRIMARY KEY,
            deger TEXT NOT NULL,
            guncelleme_zamani INTEGER NOT NULL
          );
        ''');

        raw.execute(
          "INSERT INTO user_lists VALUES ('list-1', 'Mutfak', 100, 100, 0);",
        );
        raw.execute(
          "INSERT INTO word_progress VALUES ('w0001', 'sistem', 1, 2, 0, 0, NULL, '{}', 200, 100);",
        );
        raw.execute(
          "INSERT INTO tekrar_olaylari VALUES ('evt-v1', 'dev-1', 1, 100, '2026-12-15', NULL, 'w0001', 'sistem', 'tekrar', 'secmeli', 'dogru', 'good', 'fsrs:2.0.1');",
        );
        raw.execute(
          "INSERT INTO sync_queue VALUES ('evt-v1', 0, NULL, 'bekliyor');",
        );
      } finally {
        raw.close();
      }

      // Yeni v3 UserDatabase ile ac: migration calisir ve veriler korunur.
      final upgraded = UserDatabase(NativeDatabase(dbFile));
      try {
        final version = (await upgraded
                .customSelect('PRAGMA user_version;')
                .getSingle())
            .read<int>('user_version');
        expect(version, 3);

        final wordCols = (await upgraded
                .customSelect('PRAGMA table_info(user_words);')
                .get())
            .map((r) => r.read<String>('name'))
            .toSet();
        expect(wordCols, contains('not_metni'));

        final repo = ReviewRepository(upgraded);
        final progress = await repo.getProgress('w0001');
        expect(progress, isNotNull);
        expect(progress!.dogruSayaci, 2);
        expect(progress.sonEgzersiz, isNull);

        final events = await repo.getAllEvents();
        expect(events, hasLength(1));
        expect(events.single.olayId, 'evt-v1');

        final lists = await upgraded.select(upgraded.userLists).get();
        expect(lists.single.ad, 'Mutfak');

        // Migration sonrasi append-only tetikleyicisi aktif.
        await expectLater(
          () => upgraded.customStatement(
            "DELETE FROM tekrar_olaylari WHERE olay_id = 'evt-v1'",
          ),
          throwsA(isA<sqlite.SqliteException>()),
        );
      } finally {
        await upgraded.close();
      }
    });

    test('content.db degistirilince user.db ilerlemesi durur', () async {
      final contentFile = File(p.join(tempDir.path, 'content.db'));
      File('assets/content/content.db').copySync(contentFile.path);

      final manager = UserDatabaseManager(tempDir);
      final userOpen = await manager.openForUid('uid_user1');
      final reviewRepo = ReviewRepository(userOpen.database);

      // w0001 icin ilerleme kaydet.
      await reviewRepo.recordAnswer(
        _sampleInput(olayId: 'evt-keep', kelimeId: 'w0001', dogruSayaci: 3),
      );

      // content.db'yi yeni bir surumle degistir.
      final contentDb1 = ContentDatabase.readOnlyFile(contentFile);
      expect(await ContentRepository(contentDb1).countWords(), 100);
      await contentDb1.close();

      final newContent = sqlite.sqlite3.open(contentFile.path);
      try {
        newContent.execute(
          "UPDATE words SET tr = 'türk kahvesi' WHERE id = 'w0001'",
        );
      } finally {
        newContent.close();
      }

      final contentDb2 = ContentDatabase.readOnlyFile(contentFile);
      try {
        final updatedWord =
            await ContentRepository(contentDb2).getWordById('w0001');
        expect(updatedWord?.tr, 'türk kahvesi');

        // user.db'deki ilerleme ve olay aynen duruyor.
        final progress = await reviewRepo.getProgress('w0001');
        expect(progress?.dogruSayaci, 3);
        expect(await reviewRepo.getEventsForWord('w0001'), hasLength(1));
      } finally {
        await contentDb2.close();
        await userOpen.database.close();
      }
    });

    test('iki farkli uid icin acilan user dosyalari birbirinin verisini gormez',
        () async {
      final manager = UserDatabaseManager(tempDir);
      final alice = await manager.openForUid('alice_123');
      final bob = await manager.openForUid('bob_456');

      try {
        expect(p.basename(alice.file.path), 'user_alice_123.db');
        expect(p.basename(bob.file.path), 'user_bob_456.db');

        final aliceRepo = ReviewRepository(alice.database);
        final bobRepo = ReviewRepository(bob.database);

        await aliceRepo.recordAnswer(
          _sampleInput(olayId: 'alice-evt', kelimeId: 'w0001', dogruSayaci: 2),
        );

        expect(await aliceRepo.getProgress('w0001'), isNotNull);
        expect(await bobRepo.getProgress('w0001'), isNull);
        expect(await bobRepo.getAllEvents(), isEmpty);
      } finally {
        await alice.database.close();
        await bob.database.close();
      }
    });

    test('bozuk user.db .bozuk olarak saklanir ve yeni bos db acilir',
        () async {
      final manager = UserDatabaseManager(tempDir);
      final target = manager.fileForUid(null);
      expect(p.basename(target.path), 'user_local.db');
      target.writeAsStringSync('bozuk-sqlite-icerigi');

      final opened = await manager.openForUid(null);
      try {
        expect(opened.recoveredFromCorruption, isTrue);
        expect(opened.corruptBackupFile?.existsSync(), isTrue);
        expect(p.basename(opened.corruptBackupFile!.path), 'user_local.db.bozuk');

        final repo = ReviewRepository(opened.database);
        expect(await repo.getAllEvents(), isEmpty);
        await repo.recordAnswer(_sampleInput(olayId: 'fresh-evt'));
        expect(await repo.getAllEvents(), hasLength(1));
      } finally {
        await opened.database.close();
      }
    });

    test('DeviceIdStore ilk acilista uuid uretir ve sonraki acilista korur',
        () async {
      final store = DeviceIdStore(tempDir);
      final id1 = await store.getOrCreate();
      final id2 = await store.getOrCreate();

      expect(id1, isNotEmpty);
      expect(id1, equals(id2));
    });
  });
}
