import 'dart:io';

import 'package:dillia/core/config/app_config.dart';
import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/error/app_failure.dart';
import 'package:dillia/core/learning/fsrs_engine.dart';
import 'package:dillia/core/learning/review_session.dart';
import 'package:dillia/core/learning/word_state.dart';
import 'package:dillia/core/repositories/first_learning_repository.dart';
import 'package:dillia/core/repositories/review_repository.dart';
import 'package:dillia/core/repositories/review_session_repository.dart';
import 'package:dillia/core/repositories/settings_repository.dart';
import 'package:dillia/core/repositories/user_words_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

AppConfig _loadConfig() =>
    AppConfig.fromJsonString(File(AppConfig.assetPath).readAsStringSync());

void main() {
  late AppConfig config;
  late UserDatabase db;

  setUp(() {
    config = _loadConfig();
    db = UserDatabase(NativeDatabase.memory());
  });

  tearDown(() async => db.close());

  group('P11 Tekrar oturumu ve kayit guvenligi', () {
    test('oturum ortasinda uygulama kapaninca kaydedilen cevaplar korunur ve oturum devam eder',
        () async {
      final firstRepo = FirstLearningRepository(db, config);
      final sessionRepo = ReviewSessionRepository(db, config);
      final reviewRepo = ReviewRepository(db);

      final t0 = DateTime(2026, 12, 10, 10);
      await firstRepo.completeGroup(
        groupWordIds: const ['w0001', 'w0002', 'w0003', 'w0004', 'w0005'],
        kaynak: WordSource.sistem,
        cihazId: 'dev-1',
        nowLocal: t0,
      );

      final t1 = DateTime(2026, 12, 16, 10);
      var state = ReviewSessionState.start(
        kaynak: WordSource.sistem,
        wordIds: const ['w0001', 'w0002', 'w0003', 'w0004', 'w0005'],
      );
      await sessionRepo.saveInProgress(state, nowUtc: t1.toUtc());

      // Ilk 2 kelimeyi cevapla ve kaydet.
      for (final id in const ['w0001', 'w0002']) {
        await sessionRepo.submitScoredAnswer(
          kelimeId: id,
          kaynak: WordSource.sistem,
          cihazId: 'dev-1',
          egzersiz: 'secmeliEnToTr',
          sonuc: AnswerResult.dogru,
          nowLocal: t1,
        );
        state = state.advance(
          wasCorrect: true,
          stageBeforeAnswer: WordStage.yeni,
        );
        await sessionRepo.saveInProgress(state, nowUtc: t1.toUtc());
      }

      // Zorla kapanma simulasyonu: kaydedilen cevaplar ve kalan oturum durur.
      final resumed = await sessionRepo.loadInProgress();
      expect(resumed, isNotNull);
      expect(resumed!.queueWordIds, ['w0003', 'w0004', 'w0005']);
      expect((await reviewRepo.getProgress('w0001'))!.dogruSayaci, 1);
      expect((await reviewRepo.getProgress('w0002'))!.dogruSayaci, 1);
      expect((await reviewRepo.getProgress('w0003'))!.dogruSayaci, 0);
    });

    test('kayit hatasinda AppFailure(saveFailed) firlatilir ve ilerleme degismez',
        () async {
      final sessionRepo = ReviewSessionRepository(db, config);
      final reviewRepo = ReviewRepository(db);

      await expectLater(
        () => sessionRepo.submitScoredAnswer(
          kelimeId: 'w0001',
          kaynak: WordSource.sistem,
          cihazId: 'dev-1',
          egzersiz: 'yazmaSade',
          sonuc: AnswerResult.dogru,
          nowLocal: DateTime(2026, 12, 16, 10),
          onBeforeCommit: () => throw StateError('disk hatasi'),
        ),
        throwsA(
          isA<AppFailure>().having((e) => e.kind, 'kind', AppErrorKind.saveFailed),
        ),
      );

      expect(await reviewRepo.getProgress('w0001'), isNull);
      expect(await reviewRepo.getAllEvents(), isEmpty);
    });

    test(
        'sirasi gelmeyen kelimeler 5e tamamlamak icin tekrar oturumuna eklenmez',
        () async {
      final builder = ReviewSessionBuilder(config);
      final now = DateTime.utc(2026, 12, 31, 12);
      final pastMs = now.subtract(const Duration(hours: 2)).millisecondsSinceEpoch;
      final futureMs = now.add(const Duration(days: 2)).millisecondsSinceEpoch;

      final ids = builder.buildSessionWordIds(
        kaynak: WordSource.sistem,
        nowUtc: now,
        learnedWords: [
          (
            kelimeId: 'w0001',
            zor: false,
            siradakiTekrarMs: pastMs,
            dinlenmeBitisMs: null,
          ),
          (
            kelimeId: 'w0002',
            zor: false,
            siradakiTekrarMs: pastMs + 1000,
            dinlenmeBitisMs: null,
          ),
          for (var i = 3; i <= 8; i++)
            (
              kelimeId: 'w000$i',
              zor: false,
              siradakiTekrarMs: futureMs + i * 1000,
              dinlenmeBitisMs: null,
            ),
        ],
      );

      expect(ids, ['w0001', 'w0002']);
    });

    test(
        'vadesi gelenlerin tamami zor kelimeyse 3 siniri yuzunden disarida kalmaz ve vadesiz kelime alinmaz',
        () async {
      final builder = ReviewSessionBuilder(config);
      final now = DateTime.utc(2026, 12, 31, 12);
      final pastMs = now.subtract(const Duration(hours: 3)).millisecondsSinceEpoch;
      final futureMs = now.add(const Duration(days: 3)).millisecondsSinceEpoch;

      // 4 zor kelimenin vadesi gelmis, 3 normal kelimenin vadesi gelmemis -> 4 zor kelime donmeli.
      final onlyHardDue = builder.buildSessionWordIds(
        kaynak: WordSource.sistem,
        nowUtc: now,
        maxWordsLimit: 10,
        learnedWords: [
          for (var i = 1; i <= 4; i++)
            (
              kelimeId: 'hard_$i',
              zor: true,
              siradakiTekrarMs: pastMs + i * 100,
              dinlenmeBitisMs: null,
            ),
          for (var i = 1; i <= 3; i++)
            (
              kelimeId: 'future_$i',
              zor: false,
              siradakiTekrarMs: futureMs + i * 100,
              dinlenmeBitisMs: null,
            ),
        ],
      );
      expect(onlyHardDue, ['hard_1', 'hard_2', 'hard_3', 'hard_4']);

      // Yeterince normal vadesi gelen kelime varken tek oturuma en fazla 3 zor kelime alinir.
      final mixedDue = builder.buildSessionWordIds(
        kaynak: WordSource.sistem,
        nowUtc: now,
        maxWordsLimit: 6,
        learnedWords: [
          for (var i = 1; i <= 5; i++)
            (
              kelimeId: 'hard_$i',
              zor: true,
              siradakiTekrarMs: pastMs + i * 10,
              dinlenmeBitisMs: null,
            ),
          for (var i = 1; i <= 5; i++)
            (
              kelimeId: 'norm_$i',
              zor: false,
              siradakiTekrarMs: pastMs + 1000 + i * 10,
              dinlenmeBitisMs: null,
            ),
        ],
      );
      expect(mixedDue, ['hard_1', 'hard_2', 'hard_3', 'norm_1', 'norm_2', 'norm_3']);
    });

    test(
        'yarida kalan tekrar oturumunda baska yerden tekrar edilen veya silinen kelimeler otomatik dusurulur',
        () async {
      final firstRepo = FirstLearningRepository(db, config);
      final sessionRepo = ReviewSessionRepository(db, config);
      final reviewRepo = ReviewRepository(db);
      final settingsRepo = SettingsRepository(db, config);

      final learnTime = DateTime.now().subtract(const Duration(days: 5));
      await firstRepo.completeGroup(
        groupWordIds: const ['w0001', 'w0002', 'w0003'],
        kaynak: WordSource.sistem,
        cihazId: 'dev-1',
        nowLocal: learnTime,
      );

      final pauseTime = DateTime.now().subtract(const Duration(minutes: 10));
      await sessionRepo.saveInProgress(
        ReviewSessionState.start(
          kaynak: WordSource.sistem,
          wordIds: const ['w0001', 'w0002', 'w0003'],
        ),
        nowUtc: pauseTime.toUtc(),
      );

      // w0001 baska ekrandan tekrar edildi -> vadesi ileri tasindi.
      await sessionRepo.submitScoredAnswer(
        kelimeId: 'w0001',
        kaynak: WordSource.sistem,
        cihazId: 'dev-1',
        egzersiz: 'secmeliEnToTr',
        sonuc: AnswerResult.dogru,
        nowLocal: DateTime.now(),
      );

      // w0002 ogrenilen sistem kelimelerinden silindi.
      await reviewRepo.deleteLearnedWordProgress('w0002');
      await settingsRepo.recordDeletedLearnedSystemWord('w0002');

      final cleaned = await sessionRepo.loadInProgress();
      expect(cleaned, isNotNull);
      expect(cleaned!.queueWordIds, ['w0003']);

      // Son kalan w0003 de tekrar edilince yarida kalan oturum tamamen temiz gorunur.
      await sessionRepo.submitScoredAnswer(
        kelimeId: 'w0003',
        kaynak: WordSource.sistem,
        cihazId: 'dev-1',
        egzersiz: 'secmeliEnToTr',
        sonuc: AnswerResult.dogru,
        nowLocal: DateTime.now(),
      );
      expect(await sessionRepo.loadInProgress(), isNull);
    });

    test(
        'watchHomeStats enableDueTimer acikken veritabani yazimi olmadan vade gelince sayaci yeniler',
        () async {
      final sessionRepo = ReviewSessionRepository(db, config);
      final nowUtc = DateTime.now().toUtc();
      final dueSoonMs =
          nowUtc.add(const Duration(milliseconds: 220)).millisecondsSinceEpoch;

      await db.into(db.wordProgress).insert(
            WordProgressCompanion.insert(
              kelimeId: 'w0001',
              kaynak: WordSource.sistem.value,
              ilkOgrenmeBitti: const Value(true),
              siradakiTekrar: Value(dueSoonMs),
              guncellemeZamani: nowUtc.millisecondsSinceEpoch,
            ),
          );

      final observedDueCounts = <int>[];
      final sub = sessionRepo
          .watchHomeStats(enableDueTimer: true)
          .listen((s) => observedDueCounts.add(s.dueSystemCount));
      addTearDown(sub.cancel);

      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(observedDueCounts, contains(0));

      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(observedDueCounts.last, 1);
    });

    test(
        'zor isareti kaldirilan kelime yeni yanlista tekrar zor olur; 8. yanlista dinlenmeye girince zor isaretleri temizlenir',
        () async {
      final firstRepo = FirstLearningRepository(db, config);
      final sessionRepo = ReviewSessionRepository(db, config);
      final settingsRepo = SettingsRepository(db, config);

      final t0 = DateTime.now().subtract(const Duration(days: 10));
      await firstRepo.completeGroup(
        groupWordIds: const ['w0001'],
        kaynak: WordSource.sistem,
        cihazId: 'dev-1',
        nowLocal: t0,
      );

      // 4 yanlis -> otomatik zor.
      for (var i = 1; i <= 4; i++) {
        await sessionRepo.submitScoredAnswer(
          kelimeId: 'w0001',
          kaynak: WordSource.sistem,
          cihazId: 'dev-1',
          egzersiz: 'secmeliEnToTr',
          sonuc: AnswerResult.yanlis,
          nowLocal: t0.add(Duration(hours: i)),
        );
      }

      // Kullanici otomatik zor isaretini kaldirdi.
      await settingsRepo.setWordDifficultMarked('w0001', marked: false);
      expect(
        await settingsRepo.getUnmarkedAutoDifficultWordIds(),
        contains('w0001'),
      );

      // 5. yanlista tekrar zorlandigi icin cikarilan istisnasi temizlenir!
      await sessionRepo.submitScoredAnswer(
        kelimeId: 'w0001',
        kaynak: WordSource.sistem,
        cihazId: 'dev-1',
        egzersiz: 'secmeliEnToTr',
        sonuc: AnswerResult.yanlis,
        nowLocal: t0.add(const Duration(hours: 6)),
      );
      expect(
        await settingsRepo.getUnmarkedAutoDifficultWordIds(),
        isNot(contains('w0001')),
      );

      // Kullanici elle de zor isaretlesin; 8. yanlista 7 gun dinlenmeye girince elle zor isareti de temizlenir!
      await settingsRepo.setWordDifficultMarked('w0001', marked: true);
      for (var i = 6; i <= 8; i++) {
        await sessionRepo.submitScoredAnswer(
          kelimeId: 'w0001',
          kaynak: WordSource.sistem,
          cihazId: 'dev-1',
          egzersiz: 'secmeliEnToTr',
          sonuc: AnswerResult.yanlis,
          nowLocal: t0.add(Duration(hours: 6 + i)),
        );
      }
      expect(
        await settingsRepo.getMarkedDifficultWordIds(),
        isNot(contains('w0001')),
      );
    });

    test(
        'FSRS r=0.94, 10dk yerine ertesi gun, max=180 gun ve >=1 gun vadeler takvim gunune gore sabah acilir',
        () async {
      final firstRepo = FirstLearningRepository(db, config);
      final sessionRepo = ReviewSessionRepository(db, config);
      final reviewRepo = ReviewRepository(db);

      // 1. Gece 22:30'da yeni kelime ogrenildi -> vadesi 1 gun (ertesi gun).
      final nightLearn = DateTime(2026, 12, 30, 22, 30);
      await firstRepo.completeGroup(
        groupWordIds: const ['w0001'],
        kaynak: WordSource.sistem,
        cihazId: 'dev-cal',
        nowLocal: nightLearn,
      );

      // Ayni gece 23:45'te (1 saat 15 dk sonra) HENUZ acilmamali, yarin bekleyen=1 olmali!
      final sameNight = DateTime(2026, 12, 30, 23, 45);
      final nightStats = await sessionRepo.loadHomeStats(nowLocal: sameNight);
      expect(nightStats.dueSystemCount, 0);
      expect(nightStats.tomorrowDueCount, 1);
      expect(
        await sessionRepo.buildDueSessionWordIds(
          kaynak: WordSource.sistem,
          nowUtc: sameNight.toUtc(),
        ),
        isEmpty,
      );

      // Ertesi sabah 08:00'de (henuz 9.5 saat gecmis olmasina ragmen takvim gunu degistigi icin) ACILMALI!
      // Ustelik 07:30'da yer imi degistirilip guncellemeZamani guncellense bile bozulmamali.
      await reviewRepo.setWordDifficultFlag(
        'w0001',
        zor: true,
        nowUtc: DateTime(2026, 12, 31, 7, 30).toUtc(),
      );
      final nextMorning = DateTime(2026, 12, 31, 8, 0);
      final morningStats =
          await sessionRepo.loadHomeStats(nowLocal: nextMorning);
      expect(morningStats.dueSystemCount, 1);
      expect(
        await sessionRepo.buildDueSessionWordIds(
          kaynak: WordSource.sistem,
          nowUtc: nextMorning.toUtc(),
        ),
        ['w0001'],
      );

      // 2. 1. tekrarda YANLIS yapilirsa < 1 gun (1 dakika) adimi saate gore calisir (30 sn sonra kapali, 65 sn sonra acik).
      await sessionRepo.submitScoredAnswer(
        kelimeId: 'w0001',
        kaynak: WordSource.sistem,
        cihazId: 'dev-cal',
        egzersiz: 'secmeliEnToTr',
        sonuc: AnswerResult.yanlis,
        nowLocal: nextMorning,
      );
      expect(
        (await sessionRepo.loadHomeStats(
          nowLocal: nextMorning.add(const Duration(seconds: 30)),
        ))
            .dueSystemCount,
        0,
      );
      expect(
        (await sessionRepo.loadHomeStats(
          nowLocal: nextMorning.add(const Duration(seconds: 65)),
        ))
            .dueSystemCount,
        1,
      );

      // 3. Review asamasinda yanlis yapilinca (relearning) 10 dk degil ertesi gun acilir; uzun dogru serisinde max 180 gunde sinirlanir.
      final engine = FsrsEngine();
      var card = engine.review(
        currentCard: null,
        grade: FsrsGrade.good,
        reviewTimeUtc: DateTime.utc(2026, 1, 1, 12),
        cardId: 1,
      );
      var cursor = card.due;
      for (var i = 0; i < 12; i++) {
        final next = engine.review(
          currentCard: card,
          grade: FsrsGrade.good,
          reviewTimeUtc: cursor,
          cardId: 1,
        );
        final intervalDays = next.due.difference(cursor).inDays;
        expect(intervalDays, lessThanOrEqualTo(180));
        card = next;
        cursor = card.due;
      }
      expect(card.due.difference(card.lastReview!).inDays, 180);

      // Review durumunda yanlis (Again) -> 10 dk degil tam 1 gun (ertesi gun)!
      final lapsed = engine.review(
        currentCard: card,
        grade: FsrsGrade.again,
        reviewTimeUtc: cursor,
        cardId: 1,
      );
      expect(lapsed.due.difference(cursor), const Duration(days: 1));
    });
  });

  group('P12 Kendi kelimeleri, liste esigi ve medya guvenligi', () {
    test('1 kelimelik listede Calis kapali, 2 kelimede acilir', () async {
      final repo = UserWordsRepository(db, config);
      final list = await repo.createList('Mutfak');

      await repo.addWord(listeId: list.id, en: 'word1', tr: 'kelime1');
      var summaries = await repo.getListSummaries();
      expect(summaries.single.canStudy, isFalse);
      expect(summaries.single.missingForStudy, 1);

      await repo.addWord(listeId: list.id, en: 'word2', tr: 'kelime2');
      summaries = await repo.getListSummaries();
      expect(summaries.single.canStudy, isTrue);
      expect(summaries.single.missingForStudy, 0);
    });

    test('uzunluk siniri (60 kelime, 200 cumle) asilinca kayit reddedilir',
        () async {
      final repo = UserWordsRepository(db, config);

      await expectLater(
        () => repo.addWord(en: 'a' * 61, tr: 'kisa'),
        throwsA(
          isA<WordValidationException>().having(
            (e) => e.error,
            'error',
            WordValidationError.wordTooLong,
          ),
        ),
      );

      await expectLater(
        () => repo.addWord(en: 'coffee', tr: 'kahve', ornekEn: 'x' * 201),
        throwsA(
          isA<WordValidationException>().having(
            (e) => e.error,
            'error',
            WordValidationError.sentenceTooLong,
          ),
        ),
      );

      expect(await repo.getAllActiveWords(), isEmpty);
    });

    test('silinen ses dosyasi uygulamayi cokertmez, dosyasiz gibi davranir',
        () async {
      final tempDir = Directory.systemTemp.createTempSync('dillia_media_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final audioFile = File(p.join(tempDir.path, 'custom.m4a'))
        ..writeAsBytesSync([1, 2, 3, 4]);

      final repo = UserWordsRepository(db, config);
      final word = await repo.addWord(en: 'kettle', tr: 'çaydanlık');
      await repo.attachLocalAudio(
        wordId: word.id,
        localPath: audioFile.path,
        sesTuru: 'kendi',
      );

      var loaded = (await repo.getWordById(word.id))!;
      expect(UserWordsRepository.capabilitiesFor(loaded).hasAudio, isTrue);

      // Dosya sonradan siliniyor -> cokmeden hasAudio false doner.
      audioFile.deleteSync();
      loaded = (await repo.getWordById(word.id))!;
      expect(UserWordsRepository.capabilitiesFor(loaded).hasAudio, isFalse);
    });
  });
}
