import 'package:fsrs/fsrs.dart' as fsrs;

import '../config/app_config.dart';
import '../repositories/review_repository.dart';
import 'fsrs_engine.dart';

/// Kelime basamağı (spec bölüm 4).
/// Tek kaynak `dogru_sayaci`dır; basamak ayrıca saklanmaz, hep buradan hesaplanır.
enum WordStage {
  yeni,
  pekisiyor,
  oturmus;

  static WordStage fromDogruSayaci(int dogruSayaci) {
    if (dogruSayaci <= 0) return WordStage.yeni;
    if (dogruSayaci <= 2) return WordStage.pekisiyor;
    return WordStage.oturmus;
  }
}

/// Saf Dart tekrar olayı (ekrandan ve veritabanından bağımsız).
class WordReviewEvent {
  const WordReviewEvent({
    required this.olayId,
    required this.cihazZamaniMs,
    required this.cihazSira,
    required this.kelimeId,
    required this.kaynak,
    required this.tur,
    this.sonuc,
    this.egzersiz,
  });

  final String olayId;
  final int cihazZamaniMs;
  final int cihazSira;
  final String kelimeId;
  final WordSource kaynak;
  final ReviewEventType tur;
  final AnswerResult? sonuc;
  final String? egzersiz;

  /// Spec bölüm 17: fsrs_notu sonuçtan türetilir, kullanıcıya not düğmesi yok.
  FsrsGrade get fsrsNotu {
    if (tur == ReviewEventType.ilkOgrenmeTamam) return FsrsGrade.good;
    final res = sonuc;
    if (res == null) {
      throw StateError('tekrar olayında sonuc boş olamaz ($olayId)');
    }
    return FsrsGrade.fromResult(res);
  }
}

/// Bir kelimenin hesaplanmış durumu (önbellek).
/// Gerçek kaynak olaylardır; canlı güncelleme ve yeniden hesaplama aynı
/// [WordState] değerini üretir.
class WordState {
  const WordState({
    required this.kelimeId,
    required this.kaynak,
    required this.ilkOgrenmeBitti,
    required this.dogruSayaci,
    required this.yanlisSayisi,
    required this.zor,
    required this.dinlenmeBitisMs,
    required this.fsrsCard,
    required this.sonEgzersiz,
  });

  factory WordState.initial({
    required String kelimeId,
    required WordSource kaynak,
  }) =>
      WordState(
        kelimeId: kelimeId,
        kaynak: kaynak,
        ilkOgrenmeBitti: false,
        dogruSayaci: 0,
        yanlisSayisi: 0,
        zor: false,
        dinlenmeBitisMs: null,
        fsrsCard: null,
        sonEgzersiz: null,
      );

  final String kelimeId;
  final WordSource kaynak;
  final bool ilkOgrenmeBitti;
  final int dogruSayaci;
  final int yanlisSayisi;
  final bool zor;
  final int? dinlenmeBitisMs;
  final fsrs.Card? fsrsCard;
  final String? sonEgzersiz;

  /// Basamak sadece `dogruSayaci`ndan hesaplanır (bölüm 4).
  WordStage get basamak => WordStage.fromDogruSayaci(dogruSayaci);

  DateTime? get siradakiTekrarUtc => fsrsCard?.due;

  bool isRestingAt(DateTime nowUtc) {
    final until = dinlenmeBitisMs;
    if (until == null) return false;
    final utcMs = (nowUtc.isUtc ? nowUtc : nowUtc.toUtc()).millisecondsSinceEpoch;
    return utcMs < until;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! WordState) return false;
    return kelimeId == other.kelimeId &&
        kaynak == other.kaynak &&
        ilkOgrenmeBitti == other.ilkOgrenmeBitti &&
        dogruSayaci == other.dogruSayaci &&
        yanlisSayisi == other.yanlisSayisi &&
        zor == other.zor &&
        dinlenmeBitisMs == other.dinlenmeBitisMs &&
        sonEgzersiz == other.sonEgzersiz &&
        _cardsEqual(fsrsCard, other.fsrsCard);
  }

  @override
  int get hashCode => Object.hash(
        kelimeId,
        kaynak,
        ilkOgrenmeBitti,
        dogruSayaci,
        yanlisSayisi,
        zor,
        dinlenmeBitisMs,
        sonEgzersiz,
        fsrsCard?.cardId,
        fsrsCard?.state,
        fsrsCard?.step,
        fsrsCard?.stability,
        fsrsCard?.difficulty,
        fsrsCard?.due,
        fsrsCard?.lastReview,
      );

  static bool _cardsEqual(fsrs.Card? a, fsrs.Card? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    return a.cardId == b.cardId &&
        a.state == b.state &&
        a.step == b.step &&
        a.stability == b.stability &&
        a.difficulty == b.difficulty &&
        a.due == b.due &&
        a.lastReview == b.lastReview;
  }
}

/// Kelime basamak, sayaç, zor kelime ve FSRS kurallarını işleyen saf Dart
/// hesaplayıcı (spec bölüm 4, 6, 13, 17).
///
/// Hem canlı güncelleme (`applyEvent`) hem de olaylardan yeniden hesaplama
/// (`replay`) aynı fonksiyonu kullanır.
class WordStateCalculator {
  WordStateCalculator({
    required this.config,
    FsrsEngine? fsrsEngine,
  }) : _fsrs = fsrsEngine ?? FsrsEngine();

  final AppConfig config;
  final FsrsEngine _fsrs;

  /// Spec bölüm 17 sıralama kuralı: `(cihaz_zamani, cihaz_sira, olay_id)`.
  static int compareEvents(WordReviewEvent a, WordReviewEvent b) {
    final byTime = a.cihazZamaniMs.compareTo(b.cihazZamaniMs);
    if (byTime != 0) return byTime;
    final bySeq = a.cihazSira.compareTo(b.cihazSira);
    if (bySeq != 0) return bySeq;
    return a.olayId.compareTo(b.olayId);
  }

  /// Tek bir olayı mevcut duruma uygular (canlı güncelleme ve yeniden
  /// hesaplama aynı metodu kullanır).
  WordState applyEvent(WordState current, WordReviewEvent event) {
    if (event.tur == ReviewEventType.reklamOdulu) return current;
    if (event.kelimeId != current.kelimeId) return current;

    final reviewTimeUtc =
        DateTime.fromMillisecondsSinceEpoch(event.cihazZamaniMs, isUtc: true);
    final cardId = FsrsEngine.stableCardId(current.kelimeId);

    if (event.tur == ReviewEventType.ilkOgrenmeTamam) {
      // İlk öğrenme tamamlanınca FSRS'e bir kez Good gider, sayaç 0 kalır.
      final nextCard = _fsrs.review(
        currentCard: current.fsrsCard,
        grade: FsrsGrade.good,
        reviewTimeUtc: reviewTimeUtc,
        cardId: cardId,
      );
      return WordState(
        kelimeId: current.kelimeId,
        kaynak: current.kaynak,
        ilkOgrenmeBitti: true,
        dogruSayaci: 0,
        yanlisSayisi: current.yanlisSayisi,
        zor: current.zor,
        dinlenmeBitisMs: null,
        fsrsCard: nextCard,
        sonEgzersiz: event.egzersiz ?? current.sonEgzersiz,
      );
    }

    // Normal tekrar olayı.
    final grade = event.fsrsNotu;
    final sonuc = event.sonuc!;

    if (sonuc == AnswerResult.dogru) {
      final nextCard = _fsrs.review(
        currentCard: current.fsrsCard,
        grade: grade,
        reviewTimeUtc: reviewTimeUtc,
        cardId: cardId,
      );
      return WordState(
        kelimeId: current.kelimeId,
        kaynak: current.kaynak,
        ilkOgrenmeBitti: true,
        dogruSayaci: current.dogruSayaci + 1,
        yanlisSayisi: current.yanlisSayisi,
        zor: current.zor,
        dinlenmeBitisMs: current.dinlenmeBitisMs,
        fsrsCard: nextCard,
        sonEgzersiz: event.egzersiz ?? current.sonEgzersiz,
      );
    }

    // Yanlış veya Bilmiyorum: FSRS'e Again, sayaç düşer (bölüm 4).
    final droppedCounter = switch (current.basamak) {
      WordStage.oturmus => 1,
      WordStage.pekisiyor => 0,
      WordStage.yeni => 0,
    };

    // Zor kelime ve dinlenme kuralı sadece sistem kelimelerinde işler (bölüm 6, 13).
    if (current.kaynak == WordSource.sistem) {
      final nextYanlis = current.yanlisSayisi + 1;

      if (nextYanlis >= config.dinlenmeYanlisEsigi) {
        // 8. yanlışta 7 gün dinlenme: sayaç 0, yanlış 0, zor temiz, FSRS sıfır.
        final restUntil = reviewTimeUtc
            .add(Duration(days: config.dinlenmeGunSayisi))
            .millisecondsSinceEpoch;
        return WordState(
          kelimeId: current.kelimeId,
          kaynak: current.kaynak,
          ilkOgrenmeBitti: false,
          dogruSayaci: 0,
          yanlisSayisi: 0,
          zor: false,
          dinlenmeBitisMs: restUntil,
          fsrsCard: null,
          sonEgzersiz: event.egzersiz ?? current.sonEgzersiz,
        );
      }

      final nextCard = _fsrs.review(
        currentCard: current.fsrsCard,
        grade: grade,
        reviewTimeUtc: reviewTimeUtc,
        cardId: cardId,
      );
      return WordState(
        kelimeId: current.kelimeId,
        kaynak: current.kaynak,
        ilkOgrenmeBitti: current.ilkOgrenmeBitti,
        dogruSayaci: droppedCounter,
        yanlisSayisi: nextYanlis,
        zor: current.zor || nextYanlis >= config.zorKelimeYanlisEsigi,
        dinlenmeBitisMs: current.dinlenmeBitisMs,
        fsrsCard: nextCard,
        sonEgzersiz: event.egzersiz ?? current.sonEgzersiz,
      );
    }

    // Kendi kelimeleri: zor kelime / dinlenme kuralı işlemez.
    final nextCard = _fsrs.review(
      currentCard: current.fsrsCard,
      grade: grade,
      reviewTimeUtc: reviewTimeUtc,
      cardId: cardId,
    );
    return WordState(
      kelimeId: current.kelimeId,
      kaynak: current.kaynak,
      ilkOgrenmeBitti: current.ilkOgrenmeBitti,
      dogruSayaci: droppedCounter,
      yanlisSayisi: current.yanlisSayisi + 1,
      zor: false,
      dinlenmeBitisMs: null,
      fsrsCard: nextCard,
      sonEgzersiz: event.egzersiz ?? current.sonEgzersiz,
    );
  }

  /// Bir kelimenin tüm olaylarını `(cihaz_zamani, cihaz_sira, olay_id)`
  /// sırasıyla baştan işleyerek güncel durumunu yeniden hesaplar (spec bölüm 17).
  WordState replay({
    required String kelimeId,
    required WordSource kaynak,
    required Iterable<WordReviewEvent> events,
  }) {
    final sorted = events
        .where((e) => e.kelimeId == kelimeId && e.tur != ReviewEventType.reklamOdulu)
        .toList()
      ..sort(compareEvents);

    var state = WordState.initial(kelimeId: kelimeId, kaynak: kaynak);
    for (final event in sorted) {
      state = applyEvent(state, event);
    }
    return state;
  }
}
