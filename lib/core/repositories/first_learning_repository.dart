import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../config/app_config.dart';
import '../database/user_database.dart';
import '../learning/first_learning_session.dart';
import '../learning/fsrs_engine.dart';
import '../learning/word_state.dart';
import '../quota/local_day.dart';
import 'review_repository.dart';
import 'settings_repository.dart';

/// İlk öğrenme oturumunun yarıda bırakılıp devam ettirilmesi ve tamamlanınca
/// tek transaction'da kalıcı kaydı (spec bölüm 3, 5, 17, P10).
class FirstLearningRepository {
  FirstLearningRepository(
    this._db,
    AppConfig config, {
    FsrsEngine? fsrsEngine,
    Uuid? uuid,
  })  : _fsrs = fsrsEngine ?? FsrsEngine(),
        _calculator = WordStateCalculator(
          config: config,
          fsrsEngine: fsrsEngine ?? FsrsEngine(),
        ),
        _uuid = uuid ?? const Uuid();

  static const String activeSessionKey = 'aktif_ilk_ogrenme_oturumu';

  final UserDatabase _db;
  final FsrsEngine _fsrs;
  final WordStateCalculator _calculator;
  final Uuid _uuid;

  /// Yarıda kalan oturumu `app_settings`'e kaydeder. Hak harcanmaz, olay yazılmaz.
  Future<void> saveInProgress(
    FirstLearningProgress progress, {
    required DateTime nowUtc,
  }) async {
    await _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            anahtar: activeSessionKey,
            deger: progress.toJsonString(),
            guncellemeZamani: nowUtc.millisecondsSinceEpoch,
          ),
        );
  }

  Future<FirstLearningProgress?> loadInProgress() async {
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.anahtar.equals(activeSessionKey)))
        .getSingleOrNull();
    return _parseProgressRow(row);
  }

  Stream<FirstLearningProgress?> watchInProgress() =>
      (_db.select(_db.appSettings)
            ..where((t) => t.anahtar.equals(activeSessionKey)))
          .watchSingleOrNull()
          .map(_parseProgressRow);

  static FirstLearningProgress? _parseProgressRow(AppSettingRow? row) {
    if (row == null || row.deger.isEmpty) return null;
    try {
      final parsed = FirstLearningProgress.fromJsonString(row.deger);
      return parsed.isCompleted ? null : parsed;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearInProgress() async {
    await (_db.delete(_db.appSettings)
          ..where((t) => t.anahtar.equals(activeSessionKey)))
        .go();
  }

  /// İlk öğrenme grubu bitince **tek transaction** içinde:
  /// - her kelime için `ilk_ogrenme_tamam` olayı (`fsrs_notu = 'good'`),
  /// - `word_progress` FSRS kaydı (`dogru_sayaci = 0`, `ilk_ogrenme_bitti = true`),
  /// - `sync_queue` satırı (`durum = 'bekliyor'`),
  /// - yarıda kalan oturum kaydının silinmesi.
  ///
  /// Transaction ortasında hata olursa hiçbir tablo yazılmaz ve hak düşmez.
  Future<List<String>> completeGroup({
    required List<String> groupWordIds,
    required WordSource kaynak,
    required String cihazId,
    required DateTime nowLocal,
    @visibleForTesting void Function()? onBeforeCommit,
  }) async {
    final nowUtc = nowLocal.toUtc();
    final nowMs = nowUtc.millisecondsSinceEpoch;
    final yerelGun = LocalDay.fromDateTime(nowLocal).iso;
    final createdEventIds = <String>[];

    await _db.transaction(() async {
      final maxExp = _db.tekrarOlaylari.cihazSira.max();
      final maxRow = await (_db.selectOnly(_db.tekrarOlaylari)
            ..addColumns([maxExp])
            ..where(_db.tekrarOlaylari.cihazId.equals(cihazId)))
          .getSingle();
      var nextSira = (maxRow.read(maxExp) ?? 0) + 1;

      for (final kelimeId in groupWordIds) {
        final olayId = _uuid.v4();
        final event = WordReviewEvent(
          olayId: olayId,
          cihazZamaniMs: nowMs,
          cihazSira: nextSira,
          kelimeId: kelimeId,
          kaynak: kaynak,
          tur: ReviewEventType.ilkOgrenmeTamam,
        );

        final nextState = _calculator.applyEvent(
          WordState.initial(kelimeId: kelimeId, kaynak: kaynak),
          event,
        );
        final cardJson = nextState.fsrsCard != null
            ? _fsrs.serializeCard(nextState.fsrsCard!)
            : null;
        final dueMs = nextState.siradakiTekrarUtc?.millisecondsSinceEpoch;

        await _db.into(_db.tekrarOlaylari).insert(
              TekrarOlaylariCompanion.insert(
                olayId: olayId,
                cihazId: cihazId,
                cihazSira: nextSira,
                cihazZamani: nowMs,
                yerelGun: yerelGun,
                kelimeId: Value(kelimeId),
                kaynak: Value(kaynak.value),
                tur: ReviewEventType.ilkOgrenmeTamam.value,
                sonuc: Value(AnswerResult.dogru.value),
                fsrsNotu: Value(FsrsGrade.good.value),
                fsrsSurumu: const Value(FsrsEngine.versionTag),
              ),
            );

        await _db.into(_db.wordProgress).insertOnConflictUpdate(
              WordProgressCompanion.insert(
                kelimeId: kelimeId,
                kaynak: kaynak.value,
                ilkOgrenmeBitti: const Value(true),
                dogruSayaci: Value(nextState.dogruSayaci),
                yanlisSayisi: Value(nextState.yanlisSayisi),
                zor: Value(nextState.zor),
                dinlenmeBitis: Value(nextState.dinlenmeBitisMs),
                fsrsDurumu: Value(cardJson),
                siradakiTekrar: Value(dueMs),
                guncellemeZamani: nowMs,
              ),
            );

        await _db.into(_db.syncQueue).insert(
              SyncQueueCompanion.insert(
                olayId: olayId,
                denemeSayisi: const Value(0),
                durum: const Value('bekliyor'),
              ),
            );

        createdEventIds.add(olayId);
        nextSira++;
      }

      await (_db.delete(_db.appSettings)
            ..where((t) => t.anahtar.equals(activeSessionKey)))
          .go();

      // Daha önce silinmiş bir sistem kelimesi yeniden öğrenildiyse silinme kaydını temizle.
      if (kaynak == WordSource.sistem) {
        final delRow = await (_db.select(_db.appSettings)
              ..where(
                (t) => t.anahtar.equals(
                  SettingsRepository.keyDeletedLearnedSystemWords,
                ),
              ))
            .getSingleOrNull();
        if (delRow != null && delRow.deger.isNotEmpty) {
          try {
            final decoded = jsonDecode(delRow.deger);
            if (decoded is Map) {
              var changed = false;
              for (final wid in groupWordIds) {
                if (decoded.remove(wid) != null) changed = true;
              }
              if (changed) {
                await _db.into(_db.appSettings).insertOnConflictUpdate(
                      AppSettingsCompanion.insert(
                        anahtar:
                            SettingsRepository.keyDeletedLearnedSystemWords,
                        deger: jsonEncode(decoded),
                        guncellemeZamani: nowMs,
                      ),
                    );
              }
            }
          } catch (_) {}
        }
      }

      onBeforeCommit?.call();
    });

    return createdEventIds;
  }
}
