import 'dart:io';

import 'package:dillia/core/config/app_config.dart';
import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/error/app_failure.dart';
import 'package:dillia/core/learning/review_session.dart';
import 'package:dillia/core/learning/word_state.dart';
import 'package:dillia/core/repositories/first_learning_repository.dart';
import 'package:dillia/core/repositories/review_repository.dart';
import 'package:dillia/core/repositories/review_session_repository.dart';
import 'package:dillia/core/repositories/user_words_repository.dart';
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
  });

  group('P12 Kendi kelimeleri, liste esigi ve medya guvenligi', () {
    test('4 kelimelik listede Calis kapali, 5 kelimede acilir', () async {
      final repo = UserWordsRepository(db, config);
      final list = await repo.createList('Mutfak');

      for (var i = 1; i <= 4; i++) {
        await repo.addWord(listeId: list.id, en: 'word$i', tr: 'kelime$i');
      }
      var summaries = await repo.getListSummaries();
      expect(summaries.single.canStudy, isFalse);
      expect(summaries.single.missingForStudy, 1);

      await repo.addWord(listeId: list.id, en: 'word5', tr: 'kelime5');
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
