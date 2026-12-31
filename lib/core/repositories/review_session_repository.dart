import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../database/user_database.dart';
import '../error/app_failure.dart';
import '../learning/due_schedule.dart';
import '../learning/fsrs_engine.dart';
import '../learning/review_session.dart';
import '../learning/word_state.dart';
import '../quota/local_day.dart';
import 'review_repository.dart';
import 'settings_repository.dart';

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
        _settingsRepo = SettingsRepository(_db, _config),
        _calculator = WordStateCalculator(
          config: _config,
          fsrsEngine: fsrsEngine ?? FsrsEngine(),
        );

  static const String activeReviewKey = 'aktif_tekrar_oturumu';

  final UserDatabase _db;
  final AppConfig _config;
  final FsrsEngine _fsrs;
  final ReviewRepository _reviewRepo;
  final SettingsRepository _settingsRepo;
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

  Future<ReviewSessionState?> loadInProgress({DateTime? nowUtc}) async {
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.anahtar.equals(activeReviewKey)))
        .getSingleOrNull();
    return _sanitizeInProgressRow(row, nowUtc: nowUtc);
  }

  Stream<ReviewSessionState?> watchInProgress({
    DateTime Function()? nowProvider,
  }) {
    late StreamController<ReviewSessionState?> controller;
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
          final nowUtc =
              (nowProvider != null ? nowProvider() : DateTime.now()).toUtc();
          final state = await loadInProgress(nowUtc: nowUtc);
          if (!controller.isClosed) {
            controller.add(state);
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

    controller = StreamController<ReviewSessionState?>(
      onListen: () {
        sub = _db
            .tableUpdates(
              TableUpdateQuery.onAllTables([
                _db.appSettings,
                _db.wordProgress,
                _db.userWords,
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

  Future<ReviewSessionState?> _sanitizeInProgressRow(
    AppSettingRow? row, {
    DateTime? nowUtc,
  }) async {
    final parsed = _parseReviewRow(row);
    if (parsed == null || row == null) return null;

    final nowMs = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    final savedAtMs = row.guncellemeZamani;

    final deletedSys = await _settingsRepo.getDeletedLearnedSystemWords();
    final allOwn = await _db.select(_db.userWords).get();
    final deletedOwnIds = {
      for (final w in allOwn)
        if (w.silindi) w.id,
    };
    final progressRows = await _db.select(_db.wordProgress).get();
    final progressById = {for (final p in progressRows) p.kelimeId: p};

    bool isInvalidCommon(String wid) {
      if (deletedSys.containsKey(wid) || deletedOwnIds.contains(wid)) {
        return true;
      }
      final p = progressById[wid];
      if (p != null) {
        if (!parsed.scoreOnlyWhenDue && !p.ilkOgrenmeBitti) return true;
        if (DueSchedule.isRowResting(p, nowUtcMs: nowMs)) return true;
      }
      return false;
    }

    final filteredQueue = <String>[];
    for (final wid in parsed.queueWordIds) {
      if (isInvalidCommon(wid)) continue;
      final p = progressById[wid];
      final effDue = p != null ? DueSchedule.effectiveDueUtcMsForRow(p) : null;
      // Oturum yarıda bırakıldıktan sonra başka ekrandan veya bulut eşitlemesiyle
      // tekrar edilip vadesi ileri taşınan kelimeleri kuyruktan düşür.
      if (!parsed.scoreOnlyWhenDue &&
          p != null &&
          p.guncellemeZamani > savedAtMs &&
          effDue != null &&
          effDue > nowMs) {
        continue;
      }
      filteredQueue.add(wid);
    }

    final filteredRetry = [
      for (final wid in parsed.endRetryWordIds)
        if (!isInvalidCommon(wid)) wid,
    ];
    final filteredCompleted = [
      for (final wid in parsed.completedWordIds)
        if (!deletedSys.containsKey(wid) && !deletedOwnIds.contains(wid)) wid,
    ];

    if (filteredQueue.isEmpty && filteredRetry.isEmpty) {
      return null;
    }

    if (filteredQueue.length == parsed.queueWordIds.length &&
        filteredRetry.length == parsed.endRetryWordIds.length &&
        filteredCompleted.length == parsed.completedWordIds.length) {
      return parsed;
    }

    final removedMainCount =
        (parsed.queueWordIds.length - filteredQueue.length) +
            (parsed.completedWordIds.length - filteredCompleted.length);
    final minTotal = filteredCompleted.length + filteredQueue.length;
    final adjustedTotal = (parsed.totalOriginalCount - removedMainCount).clamp(
      minTotal > 0 ? minTotal : 1,
      parsed.totalOriginalCount > 0 ? parsed.totalOriginalCount : 1,
    );

    return ReviewSessionState(
      kaynak: parsed.kaynak,
      queueWordIds: List<String>.unmodifiable(filteredQueue),
      completedWordIds: List<String>.unmodifiable(filteredCompleted),
      endRetryWordIds: List<String>.unmodifiable(filteredRetry),
      matchingShown: parsed.matchingShown,
      inEndRetryPhase: filteredQueue.isEmpty && filteredRetry.isNotEmpty,
      totalOriginalCount: adjustedTotal,
      wordSourcesByWordId: parsed.wordSourcesByWordId,
      scoreOnlyWhenDue: parsed.scoreOnlyWhenDue,
    );
  }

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

        if (kaynak == WordSource.sistem && sonuc != AnswerResult.dogru) {
          if (!nextState.ilkOgrenmeBitti && nextState.dinlenmeBitisMs != null) {
            // 8. yanlışla 7 gün dinlenmeye alındı -> eski zor işaretlerini sıfırla.
            await _settingsRepo.clearWordDifficultOverrides(kelimeId);
          } else if (nextState.zor) {
            // Yeni yanlışla tekrar zor eşiğindeyse eski "zor değil" istisnasını kaldır.
            await _settingsRepo.clearUnmarkedAutoDifficult(kelimeId);
          }
        }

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
  /// Kendi kelimelerinde `silindi = true` olan kayıtlar, sistem kelimelerinde
  /// silinmiş öğrenilen kelimeler oturuma dahil edilmez.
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
    } else {
      final deletedSys = await _settingsRepo.getDeletedLearnedSystemWords();
      if (deletedSys.isNotEmpty) {
        rows =
            rows.where((r) => !deletedSys.containsKey(r.kelimeId)).toList();
      }
    }

    final manualHard = await _settingsRepo.getMarkedDifficultWordIds();
    final unmarkedAutoHard =
        await _settingsRepo.getUnmarkedAutoDifficultWordIds();

    final builder = ReviewSessionBuilder(_config);
    return builder.buildSessionWordIds(
      kaynak: kaynak,
      learnedWords: rows
          .map(
            (r) => (
              kelimeId: r.kelimeId,
              zor: manualHard.contains(r.kelimeId) ||
                  (r.zor && !unmarkedAutoHard.contains(r.kelimeId)),
              siradakiTekrarMs: DueSchedule.effectiveDueUtcMsForRow(r),
              dinlenmeBitisMs: DueSchedule.effectiveRestUntilUtcMsForRow(r),
            ),
          )
          .toList(),
      nowUtc: nowUtc,
      maxWordsLimit: maxWordsLimit,
    );
  }

  /// Ana sayfa kartları için gerçek sayıları hesaplar.
  Future<HomeDashboardStats> loadHomeStats({required DateTime nowLocal}) async {
    final result = await _loadHomeStatsInternal(nowLocal: nowLocal);
    return result.stats;
  }

  Future<({HomeDashboardStats stats, int? nextTransitionUtcMs})>
      _loadHomeStatsInternal({required DateTime nowLocal}) async {
    final nowUtc = nowLocal.toUtc();
    final nowMs = nowUtc.millisecondsSinceEpoch;
    final todayIso = LocalDay.fromDateTime(nowLocal).iso;

    final allProgress = await _db.select(_db.wordProgress).get();
    final deletedSys = await _settingsRepo.getDeletedLearnedSystemWords();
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
    int? nextTransitionMs;

    void considerTransition(int? candidateMs) {
      if (candidateMs == null || candidateMs <= nowMs) return;
      if (nextTransitionMs == null || candidateMs < nextTransitionMs!) {
        nextTransitionMs = candidateMs;
      }
    }

    for (final p in allProgress) {
      final effRest = DueSchedule.effectiveRestUntilUtcMsForRow(p);
      final effDue = DueSchedule.effectiveDueUtcMsForRow(p);

      if (!p.ilkOgrenmeBitti) {
        if (effRest != null && effRest > nowMs) {
          considerTransition(effRest);
        }
        continue;
      }
      if (p.kaynak == WordSource.sistem.value &&
          deletedSys.containsKey(p.kelimeId)) {
        continue;
      }
      if (p.kaynak == WordSource.kendi.value &&
          !activeOwnIds.contains(p.kelimeId)) {
        continue;
      }
      totalLearned++;
      final isResting = effRest != null && effRest > nowMs;
      if (isResting) {
        considerTransition(effRest);
      } else if (effDue != null && effDue > nowMs) {
        considerTransition(effDue);
      }

      final isDue = !isResting && effDue != null && effDue <= nowMs;
      final isTomorrow =
          DueSchedule.isRowDueTomorrow(p, nowLocal: nowLocal);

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

    return (
      stats: HomeDashboardStats(
        learnedSystemCount: learnedSystem,
        learnedOwnCount: learnedOwn,
        totalOwnCount: ownWords.length,
        dueSystemCount: dueSystem,
        dueOwnCount: dueOwn,
        pendingOwnNewCount: pendingOwnNew,
        todayLearnedCount: todayLearnEvents.length,
        tomorrowDueCount: tomorrowDue,
        totalLearnedWords: totalLearned,
      ),
      nextTransitionUtcMs: nextTransitionMs,
    );
  }

  /// Ana sayfa kartları için canlı istatistik akışı (`word_progress`,
  /// `user_words`, `tekrar_olaylari` ve `app_settings` tablolarından biri
  /// değiştiğinde veya [enableDueTimer] açıkken sıradaki kelimenin tekrar
  /// zamanı geldiğinde otomatik yayar).
  Stream<HomeDashboardStats> watchHomeStats({
    DateTime Function()? nowProvider,
    bool enableDueTimer = false,
  }) {
    late StreamController<HomeDashboardStats> controller;
    StreamSubscription<Set<TableUpdate>>? sub;
    Timer? dueTimer;
    var emitting = false;
    var needsAnother = false;

    DateTime currentNowLocal() =>
        nowProvider != null ? nowProvider() : DateTime.now();

    Future<void> emitLatest() async {
      if (emitting) {
        needsAnother = true;
        return;
      }
      emitting = true;
      dueTimer?.cancel();
      dueTimer = null;
      try {
        int? scheduledNextUtcMs;
        do {
          needsAnother = false;
          final nowLocal = currentNowLocal();
          final result = await _loadHomeStatsInternal(nowLocal: nowLocal);
          scheduledNextUtcMs = result.nextTransitionUtcMs;
          if (!controller.isClosed) {
            controller.add(result.stats);
          }
        } while (needsAnother && !controller.isClosed);

        if (enableDueTimer &&
            !controller.isClosed &&
            scheduledNextUtcMs != null) {
          final nowMs = currentNowLocal().toUtc().millisecondsSinceEpoch;
          final rawDelayMs = scheduledNextUtcMs - nowMs;
          final clampedDelayMs = rawDelayMs.clamp(
            150,
            const Duration(hours: 1).inMilliseconds,
          );
          dueTimer = Timer(
            Duration(milliseconds: clampedDelayMs),
            emitLatest,
          );
        }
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
                _db.appSettings,
              ]),
            )
            .listen((_) => emitLatest());
        emitLatest();
      },
      onCancel: () async {
        dueTimer?.cancel();
        dueTimer = null;
        await sub?.cancel();
      },
    );
    return controller.stream;
  }
}
