import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../database/user_database.dart';

/// Olay kaynağı (spec bölüm 17).
enum WordSource {
  sistem('sistem'),
  kendi('kendi');

  const WordSource(this.value);
  final String value;
}

/// Tekrar olayı türü (spec bölüm 17, 22).
enum ReviewEventType {
  ilkOgrenmeTamam('ilk_ogrenme_tamam'),
  tekrar('tekrar'),
  reklamOdulu('reklam_odulu');

  const ReviewEventType(this.value);
  final String value;
}

/// Cevap sonucu (spec bölüm 17).
enum AnswerResult {
  dogru('dogru'),
  yanlis('yanlis'),
  bilmiyorum('bilmiyorum');

  const AnswerResult(this.value);
  final String value;
}

/// FSRS notu (spec bölüm 17): dogru → good, yanlis/bilmiyorum → again.
enum FsrsGrade {
  good('good'),
  again('again');

  const FsrsGrade(this.value);
  final String value;

  static FsrsGrade fromResult(AnswerResult result) =>
      result == AnswerResult.dogru ? FsrsGrade.good : FsrsGrade.again;
}

/// Tek transaction ile yazılacak cevap kaydı girdisi.
class AnswerRecordInput {
  const AnswerRecordInput({
    this.olayId,
    required this.cihazId,
    required this.cihazZamaniMs,
    required this.yerelGun,
    required this.kelimeId,
    required this.kaynak,
    required this.tur,
    this.egzersiz,
    required this.sonuc,
    required this.fsrsNotu,
    required this.fsrsSurumu,
    required this.ilkOgrenmeBitti,
    required this.dogruSayaci,
    required this.yanlisSayisi,
    required this.zor,
    this.dinlenmeBitisMs,
    this.fsrsDurumu,
    this.siradakiTekrarMs,
    this.sonEgzersiz,
  });

  final String? olayId;
  final String cihazId;
  final int cihazZamaniMs;
  final String yerelGun;
  final String kelimeId;
  final WordSource kaynak;
  final ReviewEventType tur;
  final String? egzersiz;
  final AnswerResult sonuc;
  final FsrsGrade fsrsNotu;
  final String fsrsSurumu;

  // Güncel önbellek durumu (word_progress)
  final bool ilkOgrenmeBitti;
  final int dogruSayaci;
  final int yanlisSayisi;
  final bool zor;
  final int? dinlenmeBitisMs;
  final String? fsrsDurumu;
  final int? siradakiTekrarMs;
  final String? sonEgzersiz;
}

/// Tekrar olayları, kelime ilerlemesi ve eşitleme kuyruğu repository'si.
///
/// Kural (spec bölüm 16-17):
/// - `tekrar_olaylari` sadece eklenir; bu sınıf güncelleme veya silme metodu
///   sunmaz (veritabanı da tetikleyicilerle engeller).
/// - Her cevap kaydı tek transaction'da yazılır: olay + ilerleme + kuyruk.
class ReviewRepository {
  ReviewRepository(this._db, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final UserDatabase _db;
  final Uuid _uuid;

  /// Cevap kaydını tek transaction içinde yazar:
  /// 1. `tekrar_olaylari` satırı (ekleme)
  /// 2. `word_progress` satırı (ekle veya güncelle)
  /// 3. `sync_queue` satırı (`durum = 'bekliyor'`)
  ///
  /// [onBeforeCommit] sadece testlerde transaction ortasında yapay hata
  /// fırlatıp geri almayı (rollback) doğrulamak için kullanılır.
  Future<String> recordAnswer(
    AnswerRecordInput input, {
    @visibleForTesting void Function()? onBeforeCommit,
  }) async {
    assert(
      input.tur != ReviewEventType.reklamOdulu,
      'Reklam ödülü için recordAdReward kullanılmalı',
    );

    final olayId = input.olayId ?? _uuid.v4();

    await _db.transaction(() async {
      final nextSira = await _nextCihazSira(input.cihazId);

      await _db.into(_db.tekrarOlaylari).insert(
            TekrarOlaylariCompanion.insert(
              olayId: olayId,
              cihazId: input.cihazId,
              cihazSira: nextSira,
              cihazZamani: input.cihazZamaniMs,
              yerelGun: input.yerelGun,
              sunucuZamani: const Value.absent(),
              kelimeId: Value(input.kelimeId),
              kaynak: Value(input.kaynak.value),
              tur: input.tur.value,
              egzersiz: Value(input.egzersiz),
              sonuc: Value(input.sonuc.value),
              fsrsNotu: Value(input.fsrsNotu.value),
              fsrsSurumu: Value(input.fsrsSurumu),
            ),
          );

      await _db.into(_db.wordProgress).insertOnConflictUpdate(
            WordProgressCompanion.insert(
              kelimeId: input.kelimeId,
              kaynak: input.kaynak.value,
              ilkOgrenmeBitti: Value(input.ilkOgrenmeBitti),
              dogruSayaci: Value(input.dogruSayaci),
              yanlisSayisi: Value(input.yanlisSayisi),
              zor: Value(input.zor),
              dinlenmeBitis: Value(input.dinlenmeBitisMs),
              fsrsDurumu: Value(input.fsrsDurumu),
              siradakiTekrar: Value(input.siradakiTekrarMs),
              sonEgzersiz: Value(input.sonEgzersiz),
              guncellemeZamani: input.cihazZamaniMs,
            ),
          );

      await _db.into(_db.syncQueue).insert(
            SyncQueueCompanion.insert(
              olayId: olayId,
              denemeSayisi: const Value(0),
              durum: const Value('bekliyor'),
            ),
          );

      onBeforeCommit?.call();
    });

    return olayId;
  }

  /// Ödüllü reklam izlenince `tur = 'reklam_odulu'` olayını (`kelime_id` boş)
  /// ve eşitleme kuyruğu satırını tek transaction'da yazar (spec bölüm 17, 22).
  Future<String> recordAdReward({
    String? olayId,
    required String cihazId,
    required int cihazZamaniMs,
    required String yerelGun,
  }) async {
    final id = olayId ?? _uuid.v4();

    await _db.transaction(() async {
      final nextSira = await _nextCihazSira(cihazId);

      await _db.into(_db.tekrarOlaylari).insert(
            TekrarOlaylariCompanion.insert(
              olayId: id,
              cihazId: cihazId,
              cihazSira: nextSira,
              cihazZamani: cihazZamaniMs,
              yerelGun: yerelGun,
              tur: ReviewEventType.reklamOdulu.value,
            ),
          );

      await _db.into(_db.syncQueue).insert(
            SyncQueueCompanion.insert(
              olayId: id,
              denemeSayisi: const Value(0),
              durum: const Value('bekliyor'),
            ),
          );
    });

    return id;
  }

  Future<int> _nextCihazSira(String cihazId) async {
    final maxExp = _db.tekrarOlaylari.cihazSira.max();
    final query = _db.selectOnly(_db.tekrarOlaylari)
      ..addColumns([maxExp])
      ..where(_db.tekrarOlaylari.cihazId.equals(cihazId));
    final row = await query.getSingle();
    return (row.read(maxExp) ?? 0) + 1;
  }

  Future<WordProgressRow?> getProgress(String kelimeId) =>
      (_db.select(_db.wordProgress)..where((t) => t.kelimeId.equals(kelimeId)))
          .getSingleOrNull();

  Future<Map<String, WordProgressRow>> getAllProgressMap() async {
    final rows = await _db.select(_db.wordProgress).get();
    return {for (final r in rows) r.kelimeId: r};
  }

  Stream<Map<String, WordProgressRow>> watchAllProgressMap() =>
      _db.select(_db.wordProgress).watch().map(
            (rows) => {for (final r in rows) r.kelimeId: r},
          );

  Future<List<TekrarOlayiRow>> getEventsForWord(String kelimeId) =>
      (_db.select(_db.tekrarOlaylari)
            ..where((t) => t.kelimeId.equals(kelimeId))
            ..orderBy([
              (t) => OrderingTerm.asc(t.cihazZamani),
              (t) => OrderingTerm.asc(t.cihazSira),
              (t) => OrderingTerm.asc(t.olayId),
            ]))
          .get();

  Future<List<TekrarOlayiRow>> getAllEvents() =>
      (_db.select(_db.tekrarOlaylari)
            ..orderBy([
              (t) => OrderingTerm.asc(t.cihazZamani),
              (t) => OrderingTerm.asc(t.cihazSira),
              (t) => OrderingTerm.asc(t.olayId),
            ]))
          .get();

  Stream<List<TekrarOlayiRow>> watchAllEvents() =>
      (_db.select(_db.tekrarOlaylari)
            ..orderBy([
              (t) => OrderingTerm.asc(t.cihazZamani),
              (t) => OrderingTerm.asc(t.cihazSira),
              (t) => OrderingTerm.asc(t.olayId),
            ]))
          .watch();

  Stream<List<TekrarOlayiRow>> watchLearnedEvents() =>
      (_db.select(_db.tekrarOlaylari)
            ..where(
              (t) => t.tur.equals(ReviewEventType.ilkOgrenmeTamam.value),
            )
            ..orderBy([
              (t) => OrderingTerm.asc(t.cihazZamani),
              (t) => OrderingTerm.asc(t.cihazSira),
              (t) => OrderingTerm.asc(t.olayId),
            ]))
          .watch();

  Future<List<SyncQueueRow>> getPendingSyncQueue() =>
      (_db.select(_db.syncQueue)..where((t) => t.durum.equals('bekliyor')))
          .get();

  /// Kullanıcının öğrenilen kelimelerinden sildiği bir kelimenin önbellek
  /// ilerlemesini (`word_progress`) kaldırır.
  Future<void> deleteLearnedWordProgress(String kelimeId) async {
    await (_db.delete(_db.wordProgress)
          ..where((t) => t.kelimeId.equals(kelimeId)))
        .go();
  }

  /// Kelimenin `word_progress` satırı varsa `zor` bayrağını günceller.
  Future<void> setWordDifficultFlag(
    String kelimeId, {
    required bool zor,
    DateTime? nowUtc,
  }) async {
    final ms = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    await (_db.update(_db.wordProgress)
          ..where((t) => t.kelimeId.equals(kelimeId)))
        .write(
      WordProgressCompanion(
        zor: Value(zor),
        guncellemeZamani: Value(ms),
      ),
    );
  }
}
