import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../database/user_database.dart';
import '../error/app_failure.dart';
import '../learning/fsrs_engine.dart';
import '../learning/review_session.dart';
import '../learning/word_state.dart';
import '../quota/local_day.dart';
import 'review_repository.dart';

/// Ana sayfa özet sayıları (gerçek SQLite verisi).
class HomeDashboardStats {
  const HomeDashboardStats({
    required this.learnedSystemCount,
    this.learnedOwnCount = 0,
    this.totalOwnCount = 0,
    required this.dueSystemCount,
    required this.dueOwnCount,
    required this.pendingOwnNewCount,
    required this.todayLearnedCount,
    required this.tomorrowDueCount,
    required this.totalLearnedWords,
  });

  final int learnedSystemCount;
  final int learnedOwnCount;
  final int totalOwnCount;
  final int dueSystemCount;
  final int dueOwnCount;
  final int pendingOwnNewCount;
  final int todayLearnedCount;
  final int tomorrowDueCount;
  final int totalLearnedWords;
}

/// Tekrar oturumu cevap kaydı, yarıda bırakma/devam etme ve ana sayfa
/// istatistiklerini yöneten repository (spec bölüm 11, 17, 19, P11).
class ReviewSessionRepository {
  ReviewSessionRepository(
    this._db,
    this._config, {
    FsrsEngine? fsrsEngine,
  })  : _fsrs = fsrsEngine ?? FsrsEngine(),
        _reviewRepo = ReviewRepository(_db),
        _calculator = WordStateCalculator(
          config: _config,
          fsrsEngine: fsrsEngine ?? FsrsEngine(),
        );

  static const String activeReviewKey = 'aktif_tekrar_oturumu';

  final UserDatabase _db;
  final AppConfig _config;
  final FsrsEngine _fsrs;
  final ReviewRepository _reviewRepo;
  final WordStateCalculator _calculator;

  Future<void> saveInProgress(
    ReviewSessionState state, {
    required DateTime nowUtc,
  }) async {
    await _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            anahtar: activeReviewKey,
            deger: state.toJsonString(),
            guncellemeZamani: nowUtc.millisecondsSinceEpoch,
          ),
        );
  }

  Future<ReviewSessionState?> loadInProgress() async {
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.anahtar.equals(activeReviewKey)))
        .getSingleOrNull();
    return _parseReviewRow(row);
  }

  Stream<ReviewSessionState?> watchInProgress() =>
      (_db.select(_db.appSettings)
            ..where((t) => t.anahtar.equals(activeReviewKey)))
          .watchSingleOrNull()
          .map(_parseReviewRow);

  static ReviewSessionState? _parseReviewRow(AppSettingRow? row) {
    if (row == null || row.deger.isEmpty) return null;
    try {
      final parsed = ReviewSessionState.fromJsonString(row.deger);
      return parsed.isCompleted ? null : parsed;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearInProgress() async {
    await (_db.delete(_db.appSettings)
          ..where((t) => t.anahtar.equals(activeReviewKey)))
        .go();
  }

  /// Puanlı tekrar cevabını tek transaction'da kaydeder.
  /// Spec bölüm 19: kayıt başarısız olursa bir kez otomatik dener; yine
  /// başarısızsa [AppFailure(AppErrorKind.saveFailed)] fırlatır ve soru ilerlemez.
  Future<WordState> submitScoredAnswer({
    required String kelimeId,
    required WordSource kaynak,
    required String cihazId,
    required String egzersiz,
    required AnswerResult sonuc,
    required DateTime nowLocal,
    @visibleForTesting void Function()? onBeforeCommit,
  }) async {
    Object? lastError;
    StackTrace? lastStack;

    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final existing = await _reviewRepo.getProgress(kelimeId);
        final currentState = existing != null
            ? WordState(
                kelimeId: existing.kelimeId,
                kaynak: existing.kaynak == WordSource.kendi.value
                    ? WordSource.kendi
                    : WordSource.sistem,
                ilkOgrenmeBitti: existing.ilkOgrenmeBitti,
                dogruSayaci: existing.dogruSayaci,
                yanlisSayisi: existing.yanlisSayisi,
                zor: existing.zor,
                dinlenmeBitisMs: existing.dinlenmeBitis,
                fsrsCard: existing.fsrsDurumu != null
                    ? _fsrs.deserializeCard(existing.fsrsDurumu!)
                    : null,
                sonEgzersiz: existing.sonEgzersiz,
              )
            : WordState.initial(kelimeId: kelimeId, kaynak: kaynak);

        final nowMs = nowLocal.toUtc().millisecondsSinceEpoch;
        final yerelGun = LocalDay.fromDateTime(nowLocal).iso;
        final grade = FsrsGrade.fromResult(sonuc);

        final tempEvent = WordReviewEvent(
          olayId: 'pending',
          cihazZamaniMs: nowMs,
          cihazSira: 0,
          kelimeId: kelimeId,
          kaynak: kaynak,
          tur: ReviewEventType.tekrar,
          sonuc: sonuc,
          egzersiz: egzersiz,
        );
        final nextState = _calculator.applyEvent(currentState, tempEvent);

        await _reviewRepo.recordAnswer(
          AnswerRecordInput(
            cihazId: cihazId,
            cihazZamaniMs: nowMs,
            yerelGun: yerelGun,
            kelimeId: kelimeId,
            kaynak: kaynak,
            tur: ReviewEventType.tekrar,
            egzersiz: egzersiz,
            sonuc: sonuc,
            fsrsNotu: grade,
            fsrsSurumu: FsrsEngine.versionTag,
            ilkOgrenmeBitti: nextState.ilkOgrenmeBitti,
            dogruSayaci: nextState.dogruSayaci,
            yanlisSayisi: nextState.yanlisSayisi,
            zor: nextState.zor,
            dinlenmeBitisMs: nextState.dinlenmeBitisMs,
            fsrsDurumu: nextState.fsrsCard != null
                ? _fsrs.serializeCard(nextState.fsrsCard!)
                : null,
            siradakiTekrarMs: nextState.siradakiTekrarUtc?.millisecondsSinceEpoch,
            sonEgzersiz: egzersiz,
          ),
          // ignore: invalid_use_of_visible_for_testing_member
          onBeforeCommit: onBeforeCommit,
        );

        return nextState;
      } catch (e, st) {
        lastError = e;
        lastStack = st;
      }
    }

    throw AppFailure(
      AppErrorKind.saveFailed,
      cause: lastError,
      stackTrace: lastStack,
    );
  }

  /// Zamanı gelen kelimeleri kaynağa göre toplar.
  /// Kendi kelimelerinde `silindi = true` olan kayıtlar oturuma dahil edilmez.
  Future<List<String>> buildDueSessionWordIds({
    required WordSource kaynak,
    required DateTime nowUtc,
    int? maxWordsLimit,
  }) async {
    var rows = await (_db.select(_db.wordProgress)
          ..where(
            (t) =>
                t.kaynak.equals(kaynak.value) & t.ilkOgrenmeBitti.equals(true),
          ))
        .get();

    if (kaynak == WordSource.kendi) {
      final activeOwn = await (_db.select(_db.userWords)
            ..where((t) => t.silindi.equals(false)))
          .get();
      final activeIds = {for (final w in activeOwn) w.id};
      rows = rows.where((r) => activeIds.contains(r.kelimeId)).toList();
    }

    final builder = ReviewSessionBuilder(_config);
    final ids = builder.buildSessionWordIds(
      kaynak: kaynak,
      learnedWords: rows
          .map(
            (r) => (
              kelimeId: r.kelimeId,
              zor: r.zor,
              siradakiTekrarMs: r.siradakiTekrar,
              dinlenmeBitisMs: r.dinlenmeBitis,
            ),
          )
          .toList(),
      nowUtc: nowUtc,
    );
    if (maxWordsLimit != null && maxWordsLimit > 0 && ids.length > maxWordsLimit) {
      return ids.sublist(0, maxWordsLimit);
    }
    return ids;
  }

  /// Ana sayfa kartları için gerçek sayıları hesaplar.
  Future<HomeDashboardStats> loadHomeStats({required DateTime nowLocal}) async {
    final nowUtc = nowLocal.toUtc();
    final nowMs = nowUtc.millisecondsSinceEpoch;
    final tomorrowEndMs =
        nowUtc.add(const Duration(days: 1)).millisecondsSinceEpoch;
    final todayIso = LocalDay.fromDateTime(nowLocal).iso;

    final allProgress = await _db.select(_db.wordProgress).get();
    final ownWords = await (_db.select(_db.userWords)
          ..where((t) => t.silindi.equals(false)))
        .get();
    final activeOwnIds = {for (final w in ownWords) w.id};

    var learnedSystem = 0;
    var learnedOwn = 0;
    var dueSystem = 0;
    var dueOwn = 0;
    var tomorrowDue = 0;
    var totalLearned = 0;

    for (final p in allProgress) {
      if (!p.ilkOgrenmeBitti) continue;
      if (p.kaynak == WordSource.kendi.value &&
          !activeOwnIds.contains(p.kelimeId)) {
        continue;
      }
      totalLearned++;
      final isResting = p.dinlenmeBitis != null && p.dinlenmeBitis! > nowMs;
      final isDue =
          !isResting && p.siradakiTekrar != null && p.siradakiTekrar! <= nowMs;
      final isTomorrow = !isResting &&
          p.siradakiTekrar != null &&
          p.siradakiTekrar! > nowMs &&
          p.siradakiTekrar! <= tomorrowEndMs;

      if (p.kaynak == WordSource.sistem.value) {
        learnedSystem++;
        if (isDue) dueSystem++;
      } else {
        learnedOwn++;
        if (isDue) dueOwn++;
      }
      if (isTomorrow) tomorrowDue++;
    }

    // Kendi kelimelerinden henüz öğrenilmemiş olanlar.
    final learnedIds = {
      for (final p in allProgress)
        if (p.ilkOgrenmeBitti) p.kelimeId,
    };
    final pendingOwnNew =
        ownWords.where((w) => !learnedIds.contains(w.id)).length;

    // Bugün ilk öğrenmesi tamamlanan kelimeler.
    final todayLearnEvents = await (_db.select(_db.tekrarOlaylari)
          ..where(
            (t) =>
                t.yerelGun.equals(todayIso) &
                t.tur.equals(ReviewEventType.ilkOgrenmeTamam.value),
          ))
        .get();

    return HomeDashboardStats(
      learnedSystemCount: learnedSystem,
      learnedOwnCount: learnedOwn,
      totalOwnCount: ownWords.length,
      dueSystemCount: dueSystem,
      dueOwnCount: dueOwn,
      pendingOwnNewCount: pendingOwnNew,
      todayLearnedCount: todayLearnEvents.length,
      tomorrowDueCount: tomorrowDue,
      totalLearnedWords: totalLearned,
    );
  }

  /// Ana sayfa kartları için canlı istatistik akışı (`word_progress`,
  /// `user_words` ve `tekrar_olaylari` tablolarından biri değiştiğinde yayar).
  Stream<HomeDashboardStats> watchHomeStats({
    DateTime Function()? nowProvider,
  }) {
    late StreamController<HomeDashboardStats> controller;
    StreamSubscription<Set<TableUpdate>>? sub;
    var emitting = false;
    var needsAnother = false;

    Future<void> emitLatest() async {
      if (emitting) {
        needsAnother = true;
        return;
      }
      emitting = true;
      try {
        do {
          needsAnother = false;
          final stats = await loadHomeStats(
            nowLocal: nowProvider != null ? nowProvider() : DateTime.now(),
          );
          if (!controller.isClosed) {
            controller.add(stats);
          }
        } while (needsAnother && !controller.isClosed);
      } catch (e, st) {
        if (!controller.isClosed) {
          controller.addError(e, st);
        }
      } finally {
        emitting = false;
      }
    }

    controller = StreamController<HomeDashboardStats>(
      onListen: () {
        sub = _db
            .tableUpdates(
              TableUpdateQuery.onAllTables([
                _db.wordProgress,
                _db.userWords,
                _db.tekrarOlaylari,
              ]),
            )
            .listen((_) => emitLatest());
        emitLatest();
      },
      onCancel: () async {
        await sub?.cancel();
      },
    );
    return controller.stream;
  }
}
