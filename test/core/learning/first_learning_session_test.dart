import 'dart:io';

import 'package:dillia/core/config/app_config.dart';
import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/entitlements/entitlements.dart';
import 'package:dillia/core/learning/first_learning_session.dart';
import 'package:dillia/core/quota/quota_repository.dart';
import 'package:dillia/core/repositories/first_learning_repository.dart';
import 'package:dillia/core/repositories/review_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

AppConfig _loadConfig() =>
    AppConfig.fromJsonString(File(AppConfig.assetPath).readAsStringSync());

void main() {
  late AppConfig config;

  setUp(() {
    config = _loadConfig();
  });

  group('Grup bolme ve sabit tur sirasi (P10)', () {
    test('Premium grup bolme: 12=5+7, 14=5+9, 15=5+5+5; ucretsiz hakka gore',
        () {
      List<int> sizes(
        int total, {
        required Entitlements entitlements,
        int? freeQuotaOverride,
      }) {
        final list = List.generate(total, (i) => 'w$i');
        return splitIntoLearningGroups(
          list,
          entitlements: entitlements,
          freeQuotaOverride: freeQuotaOverride,
          config: config,
        ).map((g) => g.length).toList();
      }

      expect(sizes(12, entitlements: Entitlements.premium), [5, 7]);
      expect(sizes(14, entitlements: Entitlements.premium), [5, 9]);
      expect(sizes(15, entitlements: Entitlements.premium), [5, 5, 5]);
      expect(sizes(9, entitlements: Entitlements.premium), [9]);
      expect(sizes(12, entitlements: Entitlements.free), [5]);
      expect(
        sizes(12, entitlements: Entitlements.free, freeQuotaOverride: 10),
        [10],
      );
    });

    test('Tur 1 yanlis cevaplanan kelime tur sonunda bir kez daha sorulur', () {
      var p = FirstLearningProgress.start(
        groupWordIds: const ['w1', 'w2'],
        speechAvailable: false,
        exampleWordIds: const ['w1'],
      );

      expect(p.round, FirstLearningRound.tur1Choice2);
      expect(p.currentWordId, 'w1');

      // w1 yanlis -> kuyruk sonuna bir kez eklenir
      p = p.advance(wasCorrect: false);
      expect(p.currentWordId, 'w2');
      expect(p.roundQueue, ['w2', 'w1']);

      // w2 dogru
      p = p.advance(wasCorrect: true);
      expect(p.currentWordId, 'w1');

      // w1 tekrar soruldu -> dogru -> Tur 2 baslar
      p = p.advance(wasCorrect: true);
      expect(p.round, FirstLearningRound.tur2Choice3);

      // Tur 2 bitince Tur 3 (Eslestirme)
      p = p.advance(wasCorrect: true).advance(wasCorrect: true);
      expect(p.round, FirstLearningRound.tur3Matching);

      // speechAvailable=false oldugu icin Tur 4 atlanir, ornek cumleye gecer
      p = p.advance(wasCorrect: true);
      expect(p.round, FirstLearningRound.finalExamples);

      // Ornek cumle bitince completed
      p = p.advance(wasCorrect: true);
      expect(p.isCompleted, isTrue);
    });
  });

  group('FirstLearningRepository kalicilik ve atomik tamamlama (P10)', () {
    late UserDatabase db;
    late FirstLearningRepository firstRepo;
    late ReviewRepository reviewRepo;
    late QuotaRepository quotaRepo;

    setUp(() {
      db = UserDatabase(NativeDatabase.memory());
      firstRepo = FirstLearningRepository(db, config);
      reviewRepo = ReviewRepository(db);
      quotaRepo = QuotaRepository(db, config);
    });

    tearDown(() async => db.close());

    test('5 kelimelik grup bitince 5 kelime FSRSde, hak 0 olur', () async {
      final now = DateTime(2026, 12, 16, 12);
      const group = ['w0001', 'w0002', 'w0003', 'w0004', 'w0005'];

      await firstRepo.completeGroup(
        groupWordIds: group,
        kaynak: WordSource.sistem,
        cihazId: 'dev-1',
        nowLocal: now,
      );

      final events = await reviewRepo.getAllEvents();
      expect(events, hasLength(5));
      expect(
        events.every(
          (e) => e.tur == 'ilk_ogrenme_tamam' && e.fsrsNotu == 'good',
        ),
        isTrue,
      );

      for (final id in group) {
        final prog = await reviewRepo.getProgress(id);
        expect(prog, isNotNull);
        expect(prog!.ilkOgrenmeBitti, isTrue);
        expect(prog.dogruSayaci, 0);
        expect(prog.fsrsDurumu, isNotNull);
        expect(prog.siradakiTekrar, isNotNull);
      }

      expect(await reviewRepo.getPendingSyncQueue(), hasLength(5));

      final quota = await quotaRepo.loadTodayStatus(
        nowLocal: now,
        entitlements: Entitlements.free,
      );
      expect(quota.remaining, 0);
    });

    test('yarida kapatilan grup kaldigi yerden devam eder ve hak dusmez',
        () async {
      final now = DateTime(2026, 12, 16, 12);
      var progress = FirstLearningProgress.start(
        groupWordIds: const ['w0001', 'w0002', 'w0003', 'w0004', 'w0005'],
        speechAvailable: false,
        exampleWordIds: const ['w0001'],
      );
      // 2 soru ilerleyip yarida birak.
      progress = progress.advance(wasCorrect: true).advance(wasCorrect: true);

      await firstRepo.saveInProgress(progress, nowUtc: now.toUtc());

      final restored = await firstRepo.loadInProgress();
      expect(restored, isNotNull);
      expect(restored!.round, FirstLearningRound.tur1Choice2);
      expect(restored.currentWordId, 'w0003');
      expect(restored.roundQueue, ['w0003', 'w0004', 'w0005']);

      // Hak dusmemis ve olay yazilmamis olmali.
      expect(await reviewRepo.getAllEvents(), isEmpty);
      final quota = await quotaRepo.loadTodayStatus(
        nowLocal: now,
        entitlements: Entitlements.free,
      );
      expect(quota.remaining, 5);
    });

    test('transaction ortasinda hata olursa ne hak duser ne olay yazilir',
        () async {
      final now = DateTime(2026, 12, 16, 12);
      const group = ['w0001', 'w0002', 'w0003', 'w0004', 'w0005'];

      await expectLater(
        () => firstRepo.completeGroup(
          groupWordIds: group,
          kaynak: WordSource.sistem,
          cihazId: 'dev-1',
          nowLocal: now,
          onBeforeCommit: () => throw StateError('yapay hata'),
        ),
        throwsStateError,
      );

      expect(await reviewRepo.getAllEvents(), isEmpty);
      expect(await reviewRepo.getPendingSyncQueue(), isEmpty);
      expect(await reviewRepo.getProgress('w0001'), isNull);

      final quota = await quotaRepo.loadTodayStatus(
        nowLocal: now,
        entitlements: Entitlements.free,
      );
      expect(quota.remaining, 5);
    });
  });
}
