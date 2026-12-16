import 'dart:io';

import 'package:drift/drift.dart';

import '../config/app_config.dart';
import '../database/user_database.dart';
import '../learning/fsrs_engine.dart';
import '../learning/word_state.dart';
import '../repositories/review_repository.dart';
import '../repositories/settings_repository.dart';

/// Bulut eşitleme deposu soyutlaması (Firestore + testlerde bellek içi sahte).
/// Sunucu tarafı birleştirme veya Cloud Functions yoktur; istemci sadece
/// kendi `users/{uid}` altına yazar (spec bölüm 22).
abstract class CloudSyncStore {
  Future<bool> hasAccount(String uid);
  Future<void> createAccountRecord(String uid, {required String destekDili});
  Future<int> putEvent(String uid, Map<String, Object?> eventData);
  Future<List<Map<String, Object?>>> fetchEvents(String uid);
  Future<void> putUserWord(String uid, Map<String, Object?> wordData);
  Future<List<Map<String, Object?>>> fetchUserWords(String uid);
  Future<void> putUserList(String uid, Map<String, Object?> listData);
  Future<List<Map<String, Object?>>> fetchUserLists(String uid);
  Future<void> putSetting(String uid, Map<String, Object?> settingData) async {}
  Future<List<Map<String, Object?>>> fetchSettings(String uid) async =>
      const [];
  Future<void> deleteUserTree(String uid);
}

enum SignOutOutcome { signedOut, blockedUnsynced }

/// Spec bölüm 18 artan bekleme süreleri: 30 sn, 2 dk, 10 dk, en çok 1 saat.
const List<Duration> kSyncBackoffSchedule = [
  Duration(seconds: 30),
  Duration(minutes: 2),
  Duration(minutes: 10),
  Duration(hours: 1),
];

Duration syncBackoffForAttempt(int attempt) {
  if (attempt <= 0) return kSyncBackoffSchedule.first;
  final idx = (attempt - 1).clamp(0, kSyncBackoffSchedule.length - 1);
  return kSyncBackoffSchedule[idx];
}

/// İki yönlü eşitleme, hesap birleştirme, çıkış ve hesap silme motoru
/// (spec bölüm 17, 18, 22, P15).
class SyncService {
  SyncService({
    required this.cloud,
    required AppConfig config,
    FsrsEngine? fsrsEngine,
  })  : _fsrs = fsrsEngine ?? FsrsEngine(),
        _calculator = WordStateCalculator(
          config: config,
          fsrsEngine: fsrsEngine ?? FsrsEngine(),
        );

  final CloudSyncStore cloud;
  final FsrsEngine _fsrs;
  final WordStateCalculator _calculator;

  /// Kuyruktaki olayları ve kendi kelimelerini buluta yükler, ardından
  /// buluttaki yeni olayları indirip etkilenen kelimeleri yeniden hesaplar.
  ///
  /// - Kuyruk satırı yalnızca bulut onayı gelince `'gonderildi'` yapılır.
  /// - Hata olursa satır `'bekliyor'` kalır ve `deneme_sayisi` artar.
  Future<bool> syncAccount({
    required String uid,
    required UserDatabase db,
    DateTime? nowUtc,
  }) async {
    final nowMs = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    var allUploaded = true;

    // 1. Bekleyen tekrar olaylarını yükle (olay_id belge kimliği).
    final pendingQueue = await (db.select(db.syncQueue)
          ..where((t) => t.durum.equals('bekliyor')))
        .get();

    for (final q in pendingQueue) {
      final event = await (db.select(db.tekrarOlaylari)
            ..where((t) => t.olayId.equals(q.olayId)))
          .getSingleOrNull();
      if (event == null) continue;

      try {
        await cloud.putEvent(uid, _eventToMap(event));
        await (db.update(db.syncQueue)
              ..where((t) => t.olayId.equals(q.olayId)))
            .write(
          SyncQueueCompanion(
            durum: const Value('gonderildi'),
            sonDeneme: Value(nowMs),
          ),
        );
      } catch (_) {
        allUploaded = false;
        await (db.update(db.syncQueue)
              ..where((t) => t.olayId.equals(q.olayId)))
            .write(
          SyncQueueCompanion(
            denemeSayisi: Value(q.denemeSayisi + 1),
            sonDeneme: Value(nowMs),
          ),
        );
      }
    }

    // 2. Önce buluttaki listeler ve kelimeleri indirip LWW birleştir ki
    // eski yerel kopya başka cihazdaki yeni silme (tombstone) kaydını ezmesin.
    try {
      final remoteEvents = await cloud.fetchEvents(uid);
      await _mergeRemoteEvents(db, remoteEvents);

      final remoteLists = await cloud.fetchUserLists(uid);
      await _mergeRemoteLists(db, remoteLists);

      final remoteWords = await cloud.fetchUserWords(uid);
      await _mergeRemoteWords(db, remoteWords);

      final remoteSettings = await cloud.fetchSettings(uid);
      await _mergeRemoteSettings(db, remoteSettings);
    } catch (_) {
      allUploaded = false;
    }

    // 3. Birleşmiş güncel kendi listeleri, kelimeleri ve ayarlarını buluta yükle
    // (yerel medya yolları ve geçici oturum kayıtları HARİÇ).
    try {
      final lists = await db.select(db.userLists).get();
      for (final l in lists) {
        await cloud.putUserList(uid, {
          'id': l.id,
          'ad': l.ad,
          'olusturma_zamani': l.olusturmaZamani,
          'guncelleme_zamani': l.guncellemeZamani,
          'silindi': l.silindi,
        });
      }

      final words = await db.select(db.userWords).get();
      for (final w in words) {
        await cloud.putUserWord(uid, {
          'id': w.id,
          'liste_id': w.listeId,
          'en': w.en,
          'tr': w.tr,
          'ornek_en': w.ornekEn,
          'ornek_tr': w.ornekTr,
          'olusturma_zamani': w.olusturmaZamani,
          'guncelleme_zamani': w.guncellemeZamani,
          'silindi': w.silindi,
        });
      }

      final settings = await db.select(db.appSettings).get();
      for (final s in settings) {
        if (!SettingsRepository.syncableSettingKeys.contains(s.anahtar)) {
          continue;
        }
        await cloud.putSetting(uid, {
          'anahtar': s.anahtar,
          'deger': s.deger,
          'guncelleme_zamani': s.guncellemeZamani,
        });
      }
    } catch (_) {
      allUploaded = false;
    }

    return allUploaded;
  }

  /// Hesapsız yerel ilerlemeyi (`localDb`) giriş yapılan hesabın dosyasına
  /// (`accountDb`) ve buluta birleştirir (spec bölüm 22).
  ///
  /// - Her adım tekrar çalıştırılabilir (idempotent).
  /// - Yarıda kesilirse çift kayıt oluşmaz.
  /// - Bulut onayı gelmeden başarı (`true`) dönmez; hatada yerel veri korunur.
  Future<bool> mergeLocalIntoAccount({
    required String uid,
    required UserDatabase localDb,
    required UserDatabase accountDb,
  }) async {
    final localEvents = await localDb.select(localDb.tekrarOlaylari).get();
    final localLists = await localDb.select(localDb.userLists).get();
    final localWords = await localDb.select(localDb.userWords).get();

    // 1. Önce yerel olayları buluta yükle (olay_id belge kimliği -> çift olmaz).
    for (final e in localEvents) {
      await cloud.putEvent(uid, _eventToMap(e));
    }
    for (final l in localLists) {
      await cloud.putUserList(uid, {
        'id': l.id,
        'ad': l.ad,
        'olusturma_zamani': l.olusturmaZamani,
        'guncelleme_zamani': l.guncellemeZamani,
        'silindi': l.silindi,
      });
    }
    for (final w in localWords) {
      await cloud.putUserWord(uid, {
        'id': w.id,
        'liste_id': w.listeId,
        'en': w.en,
        'tr': w.tr,
        'ornek_en': w.ornekEn,
        'ornek_tr': w.ornekTr,
        'olusturma_zamani': w.olusturmaZamani,
        'guncelleme_zamani': w.guncellemeZamani,
        'silindi': w.silindi,
      });
    }

    // 2. Hesabın tüm bulut verisini indirip accountDb'ye birleştir.
    final remoteEvents = await cloud.fetchEvents(uid);
    await _mergeRemoteEvents(accountDb, remoteEvents);

    final remoteLists = await cloud.fetchUserLists(uid);
    await _mergeRemoteLists(accountDb, remoteLists);

    final remoteWords = await cloud.fetchUserWords(uid);
    await _mergeRemoteWords(accountDb, remoteWords);

    final localSettings = await localDb.select(localDb.appSettings).get();
    for (final s in localSettings) {
      if (!SettingsRepository.syncableSettingKeys.contains(s.anahtar)) continue;
      await cloud.putSetting(uid, {
        'anahtar': s.anahtar,
        'deger': s.deger,
        'guncelleme_zamani': s.guncellemeZamani,
      });
    }
    final remoteSettings = await cloud.fetchSettings(uid);
    await _mergeRemoteSettings(accountDb, remoteSettings);

    return true;
  }

  /// Çıkış akışı (spec bölüm 22):
  /// Önce bekleyen kuyruğu eşitlemeyi dener. Eşitlenmemiş olay kalırsa ve
  /// `force == false` ise hiçbir şey silmeden [SignOutOutcome.blockedUnsynced]
  /// döner. Onaylı veya temiz çıkışta yerel veritabanı dosyasını siler.
  Future<SignOutOutcome> signOut({
    required String uid,
    required UserDatabase db,
    required File dbFile,
    bool force = false,
  }) async {
    await syncAccount(uid: uid, db: db);

    final remainingPending = await (db.select(db.syncQueue)
          ..where((t) => t.durum.equals('bekliyor')))
        .get();

    if (remainingPending.isNotEmpty && !force) {
      return SignOutOutcome.blockedUnsynced;
    }

    await db.close();
    if (dbFile.existsSync()) dbFile.deleteSync();
    return SignOutOutcome.signedOut;
  }

  /// Hesabı kalıcı olarak siler (spec bölüm 18): bulut + yerel dosya.
  Future<void> deleteAccount({
    required String uid,
    required UserDatabase db,
    required File dbFile,
    Future<void> Function()? deleteFirebaseUser,
  }) async {
    await cloud.deleteUserTree(uid);
    await deleteFirebaseUser?.call();
    await db.close();
    if (dbFile.existsSync()) dbFile.deleteSync();
  }

  Future<void> _mergeRemoteEvents(
    UserDatabase db,
    List<Map<String, Object?>> remoteEvents,
  ) async {
    if (remoteEvents.isEmpty) return;

    final affectedWords = <String, WordSource>{};

    await db.transaction(() async {
      for (final map in remoteEvents) {
        final olayId = map['olay_id'] as String;
        final exists = await (db.select(db.tekrarOlaylari)
              ..where((t) => t.olayId.equals(olayId)))
            .getSingleOrNull();
        if (exists != null) continue;

        await db.into(db.tekrarOlaylari).insert(
              TekrarOlaylariCompanion.insert(
                olayId: olayId,
                cihazId: map['cihaz_id'] as String,
                cihazSira: map['cihaz_sira'] as int,
                cihazZamani: map['cihaz_zamani'] as int,
                yerelGun: map['yerel_gun'] as String,
                sunucuZamani: Value(map['sunucu_zamani'] as int?),
                kelimeId: Value(map['kelime_id'] as String?),
                kaynak: Value(map['kaynak'] as String?),
                tur: map['tur'] as String,
                egzersiz: Value(map['egzersiz'] as String?),
                sonuc: Value(map['sonuc'] as String?),
                fsrsNotu: Value(map['fsrs_notu'] as String?),
                fsrsSurumu: Value(map['fsrs_surumu'] as String?),
              ),
            );

        final kelimeId = map['kelime_id'] as String?;
        if (kelimeId != null) {
          affectedWords[kelimeId] =
              map['kaynak'] == WordSource.kendi.value
                  ? WordSource.kendi
                  : WordSource.sistem;
        }
      }

      // Etkilenen kelimelerin durumunu olaylardan P3 motoruyla yeniden kur.
      for (final entry in affectedWords.entries) {
        final kelimeId = entry.key;
        final kaynak = entry.value;
        final rows = await (db.select(db.tekrarOlaylari)
              ..where((t) => t.kelimeId.equals(kelimeId)))
            .get();

        final domainEvents = rows.map((r) => WordReviewEvent(
              olayId: r.olayId,
              cihazZamaniMs: r.cihazZamani,
              cihazSira: r.cihazSira,
              kelimeId: r.kelimeId!,
              kaynak: r.kaynak == WordSource.kendi.value
                  ? WordSource.kendi
                  : WordSource.sistem,
              tur: switch (r.tur) {
                'ilk_ogrenme_tamam' => ReviewEventType.ilkOgrenmeTamam,
                'reklam_odulu' => ReviewEventType.reklamOdulu,
                _ => ReviewEventType.tekrar,
              },
              sonuc: switch (r.sonuc) {
                'dogru' => AnswerResult.dogru,
                'yanlis' => AnswerResult.yanlis,
                'bilmiyorum' => AnswerResult.bilmiyorum,
                _ => null,
              },
              egzersiz: r.egzersiz,
            ));

        final rebuilt = _calculator.replay(
          kelimeId: kelimeId,
          kaynak: kaynak,
          events: domainEvents,
        );

        await db.into(db.wordProgress).insertOnConflictUpdate(
              WordProgressCompanion.insert(
                kelimeId: kelimeId,
                kaynak: kaynak.value,
                ilkOgrenmeBitti: Value(rebuilt.ilkOgrenmeBitti),
                dogruSayaci: Value(rebuilt.dogruSayaci),
                yanlisSayisi: Value(rebuilt.yanlisSayisi),
                zor: Value(rebuilt.zor),
                dinlenmeBitis: Value(rebuilt.dinlenmeBitisMs),
                fsrsDurumu: Value(rebuilt.fsrsCard != null
                    ? _fsrs.serializeCard(rebuilt.fsrsCard!)
                    : null),
                siradakiTekrar:
                    Value(rebuilt.siradakiTekrarUtc?.millisecondsSinceEpoch),
                sonEgzersiz: Value(rebuilt.sonEgzersiz),
                guncellemeZamani: DateTime.now().toUtc().millisecondsSinceEpoch,
              ),
            );
      }
    });
  }

  /// Son yazan kazanır (LWW `guncelleme_zamani`) + `silindi` işareti korunur.
  Future<void> _mergeRemoteLists(
    UserDatabase db,
    List<Map<String, Object?>> remoteLists,
  ) async {
    for (final m in remoteLists) {
      final id = m['id'] as String;
      final remoteUpdated = m['guncelleme_zamani'] as int;
      final local = await (db.select(db.userLists)
            ..where((t) => t.id.equals(id)))
          .getSingleOrNull();
      if (local != null && local.guncellemeZamani >= remoteUpdated) continue;

      await db.into(db.userLists).insertOnConflictUpdate(
            UserListsCompanion.insert(
              id: id,
              ad: m['ad'] as String,
              olusturmaZamani: m['olusturma_zamani'] as int,
              guncellemeZamani: remoteUpdated,
              silindi: Value(m['silindi'] as bool? ?? false),
            ),
          );
    }
  }

  /// Son yazan kazanır (LWW `guncelleme_zamani`) + `silindi` işareti korunur.
  Future<void> _mergeRemoteWords(
    UserDatabase db,
    List<Map<String, Object?>> remoteWords,
  ) async {
    for (final m in remoteWords) {
      final id = m['id'] as String;
      final remoteUpdated = m['guncelleme_zamani'] as int;
      final local = await (db.select(db.userWords)
            ..where((t) => t.id.equals(id)))
          .getSingleOrNull();
      if (local != null && local.guncellemeZamani >= remoteUpdated) continue;

      await db.into(db.userWords).insertOnConflictUpdate(
            UserWordsCompanion.insert(
              id: id,
              listeId: Value(m['liste_id'] as String?),
              en: m['en'] as String,
              tr: m['tr'] as String,
              ornekEn: Value(m['ornek_en'] as String?),
              ornekTr: Value(m['ornek_tr'] as String?),
              // Yerel medya yolları korunur, buluttan gelmez.
              gorselYolu: Value(local?.gorselYolu),
              sesYolu: Value(local?.sesYolu),
              sesTuru: Value(local?.sesTuru),
              olusturmaZamani: m['olusturma_zamani'] as int,
              guncellemeZamani: remoteUpdated,
              silindi: Value(m['silindi'] as bool? ?? false),
            ),
          );
    }
  }

  Future<void> _mergeRemoteSettings(
    UserDatabase db,
    List<Map<String, Object?>> remoteSettings,
  ) async {
    for (final m in remoteSettings) {
      final key = m['anahtar'] as String;
      if (!SettingsRepository.syncableSettingKeys.contains(key)) continue;
      final remoteUpdated = m['guncelleme_zamani'] as int;
      final local = await (db.select(db.appSettings)
            ..where((t) => t.anahtar.equals(key)))
          .getSingleOrNull();
      if (local != null && local.guncellemeZamani >= remoteUpdated) continue;

      await db.into(db.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              anahtar: key,
              deger: m['deger'] as String,
              guncellemeZamani: remoteUpdated,
            ),
          );
    }
  }

  static Map<String, Object?> _eventToMap(TekrarOlayiRow e) => {
        'olay_id': e.olayId,
        'cihaz_id': e.cihazId,
        'cihaz_sira': e.cihazSira,
        'cihaz_zamani': e.cihazZamani,
        'yerel_gun': e.yerelGun,
        'sunucu_zamani': e.sunucuZamani,
        'kelime_id': e.kelimeId,
        'kaynak': e.kaynak,
        'tur': e.tur,
        'egzersiz': e.egzersiz,
        'sonuc': e.sonuc,
        'fsrs_notu': e.fsrsNotu,
        'fsrs_surumu': e.fsrsSurumu,
      };
}
