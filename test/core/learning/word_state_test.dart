import 'dart:io';
import 'dart:math';

import 'package:dillia/core/config/app_config.dart';
import 'package:dillia/core/learning/fsrs_engine.dart';
import 'package:dillia/core/learning/word_state.dart';
import 'package:dillia/core/repositories/review_repository.dart';
import 'package:flutter_test/flutter_test.dart';

AppConfig _loadConfig() =>
    AppConfig.fromJsonString(File(AppConfig.assetPath).readAsStringSync());

void main() {
  late AppConfig config;
  late WordStateCalculator calc;

  setUp(() {
    config = _loadConfig();
    calc = WordStateCalculator(config: config, fsrsEngine: FsrsEngine());
  });

  WordReviewEvent makeEvent({
    required String id,
    required int timeMs,
    required int sira,
    String kelimeId = 'w0001',
    WordSource kaynak = WordSource.sistem,
    required ReviewEventType tur,
    AnswerResult? sonuc,
  }) =>
      WordReviewEvent(
        olayId: id,
        cihazZamaniMs: timeMs,
        cihazSira: sira,
        kelimeId: kelimeId,
        kaynak: kaynak,
        tur: tur,
        sonuc: sonuc,
        egzersiz: 'secmeli',
      );

  test('ilk_ogrenme_tamam FSRS Good yazar, sayac 0 kalir', () {
    final t0 = DateTime.utc(2026, 12, 16, 10).millisecondsSinceEpoch;
    final state = calc.replay(
      kelimeId: 'w0001',
      kaynak: WordSource.sistem,
      events: [
        makeEvent(
          id: 'e0',
          timeMs: t0,
          sira: 1,
          tur: ReviewEventType.ilkOgrenmeTamam,
        ),
      ],
    );

    expect(state.ilkOgrenmeBitti, isTrue);
    expect(state.dogruSayaci, 0);
    expect(state.basamak, WordStage.yeni);
    expect(state.fsrsCard, isNotNull);
    expect(state.siradakiTekrarUtc, isNotNull);
  });

  test('3 dogru sonrasi Oturmus, bir yanlis sonrasi Pekisiyor, sonra Yeni', () {
    final base = DateTime.utc(2026, 12, 16, 10);
    var state = WordState.initial(
      kelimeId: 'w0001',
      kaynak: WordSource.sistem,
    );

    state = calc.applyEvent(
      state,
      makeEvent(
        id: 'e0',
        timeMs: base.millisecondsSinceEpoch,
        sira: 1,
        tur: ReviewEventType.ilkOgrenmeTamam,
      ),
    );
    expect(state.basamak, WordStage.yeni);

    for (var i = 1; i <= 3; i++) {
      state = calc.applyEvent(
        state,
        makeEvent(
          id: 'ok-$i',
          timeMs: base.add(Duration(days: i)).millisecondsSinceEpoch,
          sira: i + 1,
          tur: ReviewEventType.tekrar,
          sonuc: AnswerResult.dogru,
        ),
      );
    }
    expect(state.dogruSayaci, 3);
    expect(state.basamak, WordStage.oturmus);

    // Oturmus (3) -> yanlis -> sayac 1 (Pekisiyor)
    state = calc.applyEvent(
      state,
      makeEvent(
        id: 'w-1',
        timeMs: base.add(const Duration(days: 4)).millisecondsSinceEpoch,
        sira: 5,
        tur: ReviewEventType.tekrar,
        sonuc: AnswerResult.yanlis,
      ),
    );
    expect(state.dogruSayaci, 1);
    expect(state.basamak, WordStage.pekisiyor);

    // Pekisiyor (1) -> bilmiyorum -> sayac 0 (Yeni)
    state = calc.applyEvent(
      state,
      makeEvent(
        id: 'w-2',
        timeMs: base.add(const Duration(days: 5)).millisecondsSinceEpoch,
        sira: 6,
        tur: ReviewEventType.tekrar,
        sonuc: AnswerResult.bilmiyorum,
      ),
    );
    expect(state.dogruSayaci, 0);
    expect(state.basamak, WordStage.yeni);

    // Yeni (0) -> yanlis -> 0 kalir
    state = calc.applyEvent(
      state,
      makeEvent(
        id: 'w-3',
        timeMs: base.add(const Duration(days: 6)).millisecondsSinceEpoch,
        sira: 7,
        tur: ReviewEventType.tekrar,
        sonuc: AnswerResult.yanlis,
      ),
    );
    expect(state.dogruSayaci, 0);
    expect(state.basamak, WordStage.yeni);
  });

  test('sistem kelimesi 4. yanlista zor, 8. yanlista 7 gun dinlenir ve sifirlanir',
      () {
    final base = DateTime.utc(2026, 12, 16, 10);
    var state = WordState.initial(
      kelimeId: 'w0001',
      kaynak: WordSource.sistem,
    );

    state = calc.applyEvent(
      state,
      makeEvent(
        id: 'init',
        timeMs: base.millisecondsSinceEpoch,
        sira: 1,
        tur: ReviewEventType.ilkOgrenmeTamam,
      ),
    );

    for (var i = 1; i <= 3; i++) {
      state = calc.applyEvent(
        state,
        makeEvent(
          id: 'err-$i',
          timeMs: base.add(Duration(hours: i)).millisecondsSinceEpoch,
          sira: i + 1,
          tur: ReviewEventType.tekrar,
          sonuc: AnswerResult.yanlis,
        ),
      );
      expect(state.zor, isFalse);
    }

    // 4. yanlis -> zor isaretlenir
    state = calc.applyEvent(
      state,
      makeEvent(
        id: 'err-4',
        timeMs: base.add(const Duration(hours: 4)).millisecondsSinceEpoch,
        sira: 5,
        tur: ReviewEventType.tekrar,
        sonuc: AnswerResult.yanlis,
      ),
    );
    expect(state.yanlisSayisi, 4);
    expect(state.zor, isTrue);
    expect(state.dinlenmeBitisMs, isNull);

    // 5..7. yanlis -> hala zor, dinlenme yok
    for (var i = 5; i <= 7; i++) {
      state = calc.applyEvent(
        state,
        makeEvent(
          id: 'err-$i',
          timeMs: base.add(Duration(hours: i)).millisecondsSinceEpoch,
          sira: i + 1,
          tur: ReviewEventType.tekrar,
          sonuc: AnswerResult.yanlis,
        ),
      );
      expect(state.zor, isTrue);
      expect(state.dinlenmeBitisMs, isNull);
    }

    // 8. yanlis -> 7 gun dinlenme, sayaclar ve FSRS sifirlanir
    final eighthTime = base.add(const Duration(hours: 8));
    state = calc.applyEvent(
      state,
      makeEvent(
        id: 'err-8',
        timeMs: eighthTime.millisecondsSinceEpoch,
        sira: 9,
        tur: ReviewEventType.tekrar,
        sonuc: AnswerResult.yanlis,
      ),
    );
    expect(state.dogruSayaci, 0);
    expect(state.yanlisSayisi, 0);
    expect(state.zor, isFalse);
    expect(state.ilkOgrenmeBitti, isFalse);
    expect(state.fsrsCard, isNull);
    expect(
      state.dinlenmeBitisMs,
      eighthTime.add(const Duration(days: 7)).millisecondsSinceEpoch,
    );
    expect(state.isRestingAt(eighthTime.add(const Duration(days: 6))), isTrue);
    expect(state.isRestingAt(eighthTime.add(const Duration(days: 7))), isFalse);
  });

  test('kendi kelimelerinde zor kelime ve dinlenme kurali islemez', () {
    final base = DateTime.utc(2026, 12, 16, 10);
    var state = WordState.initial(
      kelimeId: 'own-uuid-1',
      kaynak: WordSource.kendi,
    );

    state = calc.applyEvent(
      state,
      makeEvent(
        id: 'init',
        kelimeId: 'own-uuid-1',
        kaynak: WordSource.kendi,
        timeMs: base.millisecondsSinceEpoch,
        sira: 1,
        tur: ReviewEventType.ilkOgrenmeTamam,
      ),
    );

    for (var i = 1; i <= 10; i++) {
      state = calc.applyEvent(
        state,
        makeEvent(
          id: 'own-err-$i',
          kelimeId: 'own-uuid-1',
          kaynak: WordSource.kendi,
          timeMs: base.add(Duration(hours: i)).millisecondsSinceEpoch,
          sira: i + 1,
          tur: ReviewEventType.tekrar,
          sonuc: AnswerResult.yanlis,
        ),
      );
      expect(state.zor, isFalse);
      expect(state.dinlenmeBitisMs, isNull);
      expect(state.fsrsCard, isNotNull);
    }
  });

  test(
      '200 rastgele olayla canli durum yeniden hesaplanan durumla ayni ve karisik sirada da deterministik',
      () {
    final rng = Random(42);
    final baseMs = DateTime.utc(2026, 1, 1, 8).millisecondsSinceEpoch;
    final events = <WordReviewEvent>[];

    var liveState = WordState.initial(
      kelimeId: 'w0042',
      kaynak: WordSource.sistem,
    );

    var currentMs = baseMs;
    for (var i = 1; i <= 200; i++) {
      // Bazen ayni zaman damgasiyla (cihaz_sira ve olay_id siralamasini test etmek icin)
      if (i > 1 && rng.nextInt(5) != 0) {
        currentMs += (rng.nextInt(72) + 1) * 3600 * 1000;
      }

      late final WordReviewEvent event;
      if (!liveState.ilkOgrenmeBitti) {
        event = makeEvent(
          id: 'evt-${i.toString().padLeft(4, '0')}',
          kelimeId: 'w0042',
          timeMs: currentMs,
          sira: i,
          tur: ReviewEventType.ilkOgrenmeTamam,
        );
      } else {
        final pick = rng.nextInt(10);
        final sonuc = pick < 6
            ? AnswerResult.dogru
            : (pick < 9 ? AnswerResult.yanlis : AnswerResult.bilmiyorum);
        event = makeEvent(
          id: 'evt-${i.toString().padLeft(4, '0')}',
          kelimeId: 'w0042',
          timeMs: currentMs,
          sira: i,
          tur: ReviewEventType.tekrar,
          sonuc: sonuc,
        );
      }

      events.add(event);
      liveState = calc.applyEvent(liveState, event);
    }

    // 1. Sirali yeniden hesaplama == canli durum
    final replayed1 = calc.replay(
      kelimeId: 'w0042',
      kaynak: WordSource.sistem,
      events: events,
    );
    expect(replayed1, equals(liveState));

    // 2. Ayni liste tekrar calistirilinca birebir ayni durum
    final replayed2 = calc.replay(
      kelimeId: 'w0042',
      kaynak: WordSource.sistem,
      events: events,
    );
    expect(replayed2, equals(replayed1));

    // 3. Karisik sirada gelse de dogru siralanir ve ayni durumu uretir
    final shuffled = List<WordReviewEvent>.from(events)..shuffle(Random(99));
    final replayedShuffled = calc.replay(
      kelimeId: 'w0042',
      kaynak: WordSource.sistem,
      events: shuffled,
    );
    expect(replayedShuffled, equals(liveState));
  });
}
