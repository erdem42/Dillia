import 'dart:convert';

import 'package:fsrs/fsrs.dart' as fsrs;

import '../repositories/review_repository.dart';

/// FSRS hesaplama katmanı (spec bölüm 16-17).
/// İleride başka bir tekrar algoritması eklenebilsin diye ayrı sınıfta durur.
///
/// `enableFuzzing: false` ile çalışır: aynı olay listesi her seferinde
/// birebir aynı FSRS durumunu üretir (deterministik yeniden hesaplama).
class FsrsEngine {
  FsrsEngine({fsrs.Scheduler? scheduler})
      : _scheduler = scheduler ??
            fsrs.Scheduler(
              desiredRetention: 0.94,
              learningSteps: const [
                Duration(minutes: 1),
                Duration(days: 1),
              ],
              relearningSteps: const [
                Duration(days: 1),
              ],
              maximumInterval: 180,
              enableFuzzing: false,
            );

  /// `tekrar_olaylari.fsrs_surumu` alanına yazılan sürüm ve parametre etiketi.
  static const String versionTag =
      'fsrs:2.0.1|r=0.94|l=1m,1d|rl=1d|max=180|fuzz=0';

  final fsrs.Scheduler _scheduler;

  /// Kelime id'sinden kararlı (deterministik) tam sayı `cardId` üretir.
  static int stableCardId(String kelimeId) {
    // 32-bit FNV-1a
    var hash = 0x811c9dc5;
    for (final unit in kelimeId.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  /// Kartı verilen FSRS notuyla (`good` veya `again`) değerlendirir.
  /// `reviewTimeUtc` UTC olmalıdır (dart-fsrs yalnızca UTC kabul eder).
  fsrs.Card review({
    required fsrs.Card? currentCard,
    required FsrsGrade grade,
    required DateTime reviewTimeUtc,
    required int cardId,
  }) {
    final utc = reviewTimeUtc.isUtc ? reviewTimeUtc : reviewTimeUtc.toUtc();
    final card = currentCard ?? fsrs.Card(cardId: cardId, due: utc);
    final rating =
        grade == FsrsGrade.good ? fsrs.Rating.good : fsrs.Rating.again;

    final result = _scheduler.reviewCard(
      card,
      rating,
      reviewDateTime: utc,
    );
    return result.card;
  }

  String serializeCard(fsrs.Card card) => jsonEncode(card.toMap());

  fsrs.Card deserializeCard(String rawJson) =>
      fsrs.Card.fromMap(jsonDecode(rawJson) as Map<String, dynamic>);
}
