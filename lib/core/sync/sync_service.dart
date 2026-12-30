import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:firebase_core/firebase_core.dart';

import '../config/app_config.dart';
import '../database/user_database.dart';
import '../learning/fsrs_engine.dart';
import '../learning/word_state.dart';
import '../quota/server_clock_tracker.dart';
import '../repositories/review_repository.dart';
import '../repositories/settings_repository.dart';

/// Bulut eşitleme deposu soyutlaması (Firestore + testlerde bellek içi sahte).
/// Sunucu tarafı birleştirme veya Cloud Functions yoktur; istemci sadece
/// kendi `users/{uid}` altına yazar (spec bölüm 22).
abstract class CloudSyncStore {
  /// Yıkıcı bulut işlemlerinden (örn. hesap silme) önce internet ve sunucu
  /// erişiminin açık olduğunu doğrular; çevrimdışıysa istisna fırlatır.
  Future<void> verifyServerReachable(String uid) async {}

  Future<bool> hasAccount(String uid);
  Future<void> createAccountRecord(String uid, {required String destekDili});
  Future<int> putEvent(String uid, Map<String, Object?> eventData);
  Future<List<Map<String, Object?>>> fetchEvents(String uid);

  /// Artımlı olay çekme; varsayılan olarak [fetchEvents] çağırır.
  /// Gerçek Firestore uygulaması `sunucu_zamani` imleciyle filtreler.
  Future<List<Map<String, Object?>>> fetchEventsSince(
    String uid, {
    int? sinceServerMs,
  }) =>
      fetchEvents(uid);

  Future<void> putUserWord(String uid, Map<String, Object?> wordData);

  Future<void> putUserWordsBatch(
    String uid,
    List<Map<String, Object?>> words,
  ) async {
    for (final w in words) {
      await putUserWord(uid, w);
    }
  }

  Future<List<Map<String, Object?>>> fetchUserWords(String uid);
  Future<void> putUserList(String uid, Map<String, Object?> listData);

  Future<void> putUserListsBatch(
    String uid,
    List<Map<String, Object?>> lists,
  ) async {
    for (final l in lists) {
      await putUserList(uid, l);
    }
  }

  Future<List<Map<String, Object?>>> fetchUserLists(String uid);
  Future<void> putSetting(String uid, Map<String, Object?> settingData) async {}

  Future<void> putSettingsBatch(
    String uid,
    List<Map<String, Object?>> settings,
  ) async {
    for (final s in settings) {
      await putSetting(uid, s);
    }
  }

  Future<List<Map<String, Object?>>> fetchSettings(String uid) async =>
      const [];

  /// Kullanıcının kendi kelimelerini, listelerini ve hesabını KORUYARAK
  /// yalnızca buluttaki tekrar olaylarını sıfırlar ("İlerlemeyi sil").
  Future<void> resetCloudProgress(
    String uid, {
    required int resetAtMs,
  }) async {}

  /// Başka bir cihazda "İlerlemeyi sil" yapıldıysa sıfırlama zaman damgasını döner.
  Future<int?> fetchProgressResetTimestamp(String uid) async => null;

  /// Kullanıcı iyileştirme önerisi / geri bildirimini buluta gönderir.
  Future<bool> submitFeedback(Map<String, Object?> feedbackData) async => false;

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

/// İki yönlü eşitleme, hesap birleştirme, çıkış, ilerleme sıfırlama ve hesap
/// silme motoru (spec bölüm 17, 18, 22, P15).
class SyncService {
  SyncService({
    required this.cloud,
    required AppConfig config,
    FsrsEngine? fsrsEngine,
    this.serverClockTracker,
  })  : _fsrs = fsrsEngine ?? FsrsEngine(),
        _calculator = WordStateCalculator(
          config: config,
          fsrsEngine: fsrsEngine ?? FsrsEngine(),
        );

  static const String keyLastServerTimeMs = 'son_sunucu_zamani_ms';
  static const String keyLastServerCheckDeviceMs =
      'son_sunucu_kontrol_cihaz_ms';
  static const String keyLastSyncedEventsCursorMs =
      'son_esitleme_olay_sunucu_zamani';
  static const String keyLastPushedEntitiesMs =
      'son_yuklenen_kayit_guncelleme_zamani';

  final CloudSyncStore cloud;
  final FsrsEngine _fsrs;
  final ServerClockTracker? serverClockTracker;
  final WordStateCalculator _calculator;

  /// Kuyruktaki olayları ve değişen kendi kelimelerini buluta yükler, ardından
  /// buluttaki yeni olayları indirip etkilenen kelimeleri yeniden hesaplar.
  ///
  /// - Çevrimdışıyken yapılmış bekleyen bir "İlerlemeyi sil" varsa önce onu uygular.
  /// - Kuyruk satırı yalnızca bulut onayı gelince `'gonderildi'` yapılır.
  /// - Sunucu zaman damgasını kaydederek günlük kota saat doğrulamasını besler.
  Future<bool> syncAccount({
    required String uid,
    required UserDatabase db,
    DateTime? nowUtc,
  }) async {
    final nowMs = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    var allUploaded = true;

    // 0. Çevrimdışıyken yapılmış bekleyen bulut ilerleme sıfırlaması varsa önce uygula.
    final pendingResetMs = await _getIntSetting(
      db,
      UserDatabase.pendingCloudResetAtSettingKey,
    );
    if (pendingResetMs != null) {
      try {
        await cloud.resetCloudProgress(uid, resetAtMs: pendingResetMs);
        await _deleteSetting(db, UserDatabase.pendingCloudResetAtSettingKey);
      } catch (_) {
        return false;
      }
    }

    // 1. Uzak sıfırlama damgasını kontrol et (başka cihazda ilerleme sıfırlandıysa
    // eski olayların tekrar yüklenmesini ve geri gelmesini engeller).
    int? effectiveResetMs = await _getIntSetting(
      db,
      UserDatabase.progressResetAtSettingKey,
    );
    var networkUnreachable = false;
    try {
      final remoteResetMs = await cloud.fetchProgressResetTimestamp(uid);
      if (remoteResetMs != null &&
          (effectiveResetMs == null || remoteResetMs > effectiveResetMs)) {
        await db.resetLearningProgress(resetAtMs: remoteResetMs);
        effectiveResetMs = remoteResetMs;
      }
    } catch (e) {
      // Ağ hatasında mevcut yerel durum korunur.
      if (_isTransientNetworkOrTimeout(e)) {
        networkUnreachable = true;
        allUploaded = false;
      }
    }

    // 2. Bekleyen tekrar olaylarını yükle (olay_id belge kimliği).
    final pendingQueue = await (db.select(db.syncQueue)
          ..where((t) => t.durum.equals('bekliyor')))
        .get();

    int? latestObservedServerMs;

    if (!networkUnreachable) {
      for (final q in pendingQueue) {
        final event = await (db.select(db.tekrarOlaylari)
              ..where((t) => t.olayId.equals(q.olayId)))
            .getSingleOrNull();
        if (event == null) {
          await (db.delete(db.syncQueue)
                ..where((t) => t.olayId.equals(q.olayId)))
              .go();
          continue;
        }

        if (effectiveResetMs != null && event.cihazZamani <= effectiveResetMs) {
          await (db.update(db.syncQueue)
                ..where((t) => t.olayId.equals(q.olayId)))
              .write(
            SyncQueueCompanion(
              durum: const Value('gonderildi'),
              sonDeneme: Value(nowMs),
            ),
          );
          continue;
        }

        try {
          final serverMs = await cloud.putEvent(uid, _eventToMap(event));
          if (serverMs > 0) {
            latestObservedServerMs = math.max(
              latestObservedServerMs ?? 0,
              serverMs,
            );
          }
          await (db.update(db.syncQueue)
                ..where((t) => t.olayId.equals(q.olayId)))
              .write(
            SyncQueueCompanion(
              durum: const Value('gonderildi'),
              sonDeneme: Value(nowMs),
            ),
          );
        } catch (e) {
          allUploaded = false;
          await (db.update(db.syncQueue)
                ..where((t) => t.olayId.equals(q.olayId)))
              .write(
            SyncQueueCompanion(
              denemeSayisi: Value(q.denemeSayisi + 1),
              sonDeneme: Value(nowMs),
            ),
          );
          // İnternet yokken veya zaman aşımında kalan tüm olayları sync_queue'da
          // 'bekliyor' bırakıp her biri için ayrı zaman aşımı beklemekten kaçın.
          if (_isTransientNetworkOrTimeout(e)) {
            networkUnreachable = true;
            break;
          }
        }
      }
    }

    if (networkUnreachable) {
      return false;
    }

    // 3. Önce buluttaki yeni olayları, listeleri ve kelimeleri indirip LWW birleştir
    // ki eski yerel kopya başka cihazdaki yeni silme (tombstone) kaydını ezmesin.
    final lastPushedBeforeMerge =
        await _getIntSetting(db, keyLastPushedEntitiesMs) ?? 0;

    try {
      final eventsCursor =
          await _getIntSetting(db, keyLastSyncedEventsCursorMs);
      // Güvenlik payı: saat farkı/gecikmeli indekslemeye karşı imleci 60 sn geriden oku.
      final querySince =
          (eventsCursor != null && eventsCursor > 60000)
              ? eventsCursor - 60000
              : null;

      final fetchResults = await Future.wait<Object?>([
        cloud.fetchEventsSince(uid, sinceServerMs: querySince),
        cloud.fetchUserLists(uid),
        cloud.fetchUserWords(uid),
        cloud.fetchSettings(uid),
      ]);
      final remoteEvents = fetchResults[0]! as List<Map<String, Object?>>;
      final remoteLists = fetchResults[1]! as List<Map<String, Object?>>;
      final remoteWords = fetchResults[2]! as List<Map<String, Object?>>;
      final remoteSettings = fetchResults[3]! as List<Map<String, Object?>>;

      final maxRemoteEventServerMs = await _mergeRemoteEvents(
        db,
        remoteEvents,
        ignoreBeforeOrAtMs: effectiveResetMs,
      );
      if (maxRemoteEventServerMs != null && maxRemoteEventServerMs > 0) {
        await _setIntSetting(
          db,
          keyLastSyncedEventsCursorMs,
          maxRemoteEventServerMs,
          nowMs,
        );
        latestObservedServerMs = math.max(
          latestObservedServerMs ?? 0,
          maxRemoteEventServerMs,
        );
      }

      await _mergeRemoteLists(db, remoteLists);
      await _mergeRemoteWords(db, remoteWords);
      await _mergeRemoteSettings(db, remoteSettings);
    } catch (_) {
      allUploaded = false;
    }

    if (latestObservedServerMs != null && latestObservedServerMs > 0) {
      await _recordVerifiedServerTime(
        db: db,
        serverUtcMs: latestObservedServerMs,
        deviceUtcMs: nowMs,
      );
    }

    // 4. Yalnızca son yüklemeden bu yana değişmiş yerel liste, kelime ve ayarları
    // toplu (batch) olarak buluta yükle (yerel medya yolları HARİÇ).
    try {
      var maxPushedMs = lastPushedBeforeMerge;

      final lists = await (db.select(db.userLists)
            ..where((t) => t.guncellemeZamani.isBiggerThanValue(lastPushedBeforeMerge)))
          .get();
      final listPayloads = <Map<String, Object?>>[];
      for (final l in lists) {
        maxPushedMs = math.max(maxPushedMs, l.guncellemeZamani);
        listPayloads.add({
          'id': l.id,
          'ad': l.ad,
          'olusturma_zamani': l.olusturmaZamani,
          'guncelleme_zamani': l.guncellemeZamani,
          'silindi': l.silindi,
        });
      }
      await cloud.putUserListsBatch(uid, listPayloads);

      final words = await (db.select(db.userWords)
            ..where((t) => t.guncellemeZamani.isBiggerThanValue(lastPushedBeforeMerge)))
          .get();
      final wordPayloads = <Map<String, Object?>>[];
      for (final w in words) {
        maxPushedMs = math.max(maxPushedMs, w.guncellemeZamani);
        wordPayloads.add({
          'id': w.id,
          'liste_id': w.listeId,
          'en': w.en,
          'tr': w.tr,
          'ornek_en': w.ornekEn,
          'ornek_tr': w.ornekTr,
          if (w.notMetni != null) 'not_metni': w.notMetni,
          'olusturma_zamani': w.olusturmaZamani,
          'guncelleme_zamani': w.guncellemeZamani,
          'silindi': w.silindi,
        });
      }
      await cloud.putUserWordsBatch(uid, wordPayloads);

      final settings = await (db.select(db.appSettings)
            ..where((t) => t.guncellemeZamani.isBiggerThanValue(lastPushedBeforeMerge)))
          .get();
      final settingPayloads = <Map<String, Object?>>[];
      for (final s in settings) {
        if (!SettingsRepository.syncableSettingKeys.contains(s.anahtar)) {
          continue;
        }
        if (s.deger.length > 500) continue;
        maxPushedMs = math.max(maxPushedMs, s.guncellemeZamani);
        settingPayloads.add({
          'anahtar': s.anahtar,
          'deger': s.deger,
          'guncelleme_zamani': s.guncellemeZamani,
        });
      }
      await cloud.putSettingsBatch(uid, settingPayloads);

      if (maxPushedMs > lastPushedBeforeMerge) {
        await _setIntSetting(db, keyLastPushedEntitiesMs, maxPushedMs, nowMs);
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
  /// - Giriş yapılan hesabın buluttaki mevcut ayarları korunur, telefondaki
  ///   varsayılan ayarlar onu ezmez (spec bölüm 22).
  Future<bool> mergeLocalIntoAccount({
    required String uid,
    required UserDatabase localDb,
    required UserDatabase accountDb,
  }) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final localEvents = await localDb.select(localDb.tekrarOlaylari).get();
    final localLists = await localDb.select(localDb.userLists).get();
    final localWords = await localDb.select(localDb.userWords).get();

    int? latestServerMs;

    // 1. Önce yerel olayları paralel gruplar halinde buluta yükle (olay_id belge kimliği -> çift olmaz).
    const eventChunkSize = 8;
    for (var i = 0; i < localEvents.length; i += eventChunkSize) {
      final end = math.min(i + eventChunkSize, localEvents.length);
      final chunk = localEvents.sublist(i, end);
      final times = await Future.wait<int>([
        for (final e in chunk) cloud.putEvent(uid, _eventToMap(e)),
      ]);
      for (final sMs in times) {
        if (sMs > 0) {
          latestServerMs = math.max(latestServerMs ?? 0, sMs);
        }
      }
    }

    await Future.wait<void>([
      if (localLists.isNotEmpty)
        cloud.putUserListsBatch(
          uid,
          [
            for (final l in localLists)
              {
                'id': l.id,
                'ad': l.ad,
                'olusturma_zamani': l.olusturmaZamani,
                'guncelleme_zamani': l.guncellemeZamani,
                'silindi': l.silindi,
              },
          ],
        ),
      if (localWords.isNotEmpty)
        cloud.putUserWordsBatch(
          uid,
          [
            for (final w in localWords)
              {
                'id': w.id,
                'liste_id': w.listeId,
                'en': w.en,
                'tr': w.tr,
                'ornek_en': w.ornekEn,
                'ornek_tr': w.ornekTr,
                if (w.notMetni != null) 'not_metni': w.notMetni,
                'olusturma_zamani': w.olusturmaZamani,
                'guncelleme_zamani': w.guncellemeZamani,
                'silindi': w.silindi,
              },
          ],
        ),
    ]);

    // 2. Hesabın tüm bulut verisini tek paralel turda indirip accountDb'ye birleştir.
    final remoteResults = await Future.wait<Object?>([
      cloud.fetchProgressResetTimestamp(uid),
      cloud.fetchEvents(uid),
      cloud.fetchUserLists(uid),
      cloud.fetchUserWords(uid),
      cloud.fetchSettings(uid),
    ]);
    final remoteResetMs = remoteResults[0] as int?;
    final remoteEvents = remoteResults[1]! as List<Map<String, Object?>>;
    final remoteLists = remoteResults[2]! as List<Map<String, Object?>>;
    final remoteWords = remoteResults[3]! as List<Map<String, Object?>>;
    final remoteSettings = remoteResults[4]! as List<Map<String, Object?>>;

    final maxEventServerMs = await _mergeRemoteEvents(
      accountDb,
      remoteEvents,
      ignoreBeforeOrAtMs: remoteResetMs,
    );
    if (maxEventServerMs != null && maxEventServerMs > 0) {
      await _setIntSetting(
        accountDb,
        keyLastSyncedEventsCursorMs,
        maxEventServerMs,
        nowMs,
      );
      latestServerMs = math.max(latestServerMs ?? 0, maxEventServerMs);
    }

    await _mergeRemoteLists(accountDb, remoteLists);
    await _mergeRemoteWords(accountDb, remoteWords);

    // Yerel medya yollarını aynı kelime id'si için koru.
    for (final w in localWords) {
      if (w.gorselYolu != null || w.sesYolu != null) {
        await (accountDb.update(accountDb.userWords)
              ..where((t) => t.id.equals(w.id)))
            .write(
          UserWordsCompanion(
            gorselYolu: Value(w.gorselYolu),
            sesYolu: Value(w.sesYolu),
            sesTuru: Value(w.sesTuru),
          ),
        );
      }
    }

    // Spec bölüm 22: "Ayarlar: giriş yapılan hesabın ayarları korunur,
    // telefondaki ayarlar onu ezmez." Yalnızca bulutta olmayan ayarlar yüklenir.
    final remoteSettingKeys = {
      for (final m in remoteSettings) m['anahtar'] as String,
    };
    final localSettings = await localDb.select(localDb.appSettings).get();
    final missingOnCloud = <Map<String, Object?>>[];
    for (final s in localSettings) {
      if (!SettingsRepository.syncableSettingKeys.contains(s.anahtar)) continue;
      if (s.deger.length > 500) continue;
      if (remoteSettingKeys.contains(s.anahtar)) continue;
      missingOnCloud.add({
        'anahtar': s.anahtar,
        'deger': s.deger,
        'guncelleme_zamani': s.guncellemeZamani,
      });
    }
    await cloud.putSettingsBatch(uid, missingOnCloud);
    await _mergeRemoteSettings(
      accountDb,
      [...missingOnCloud, ...remoteSettings],
    );

    final mergedLists = await accountDb.select(accountDb.userLists).get();
    final mergedWords = await accountDb.select(accountDb.userWords).get();
    final mergedSettings = await accountDb.select(accountDb.appSettings).get();
    var maxMergedEntityMs = nowMs;
    for (final l in mergedLists) {
      maxMergedEntityMs = math.max(maxMergedEntityMs, l.guncellemeZamani);
    }
    for (final w in mergedWords) {
      maxMergedEntityMs = math.max(maxMergedEntityMs, w.guncellemeZamani);
    }
    for (final s in mergedSettings) {
      if (SettingsRepository.syncableSettingKeys.contains(s.anahtar)) {
        maxMergedEntityMs = math.max(maxMergedEntityMs, s.guncellemeZamani);
      }
    }
    await _setIntSetting(
      accountDb,
      keyLastPushedEntitiesMs,
      maxMergedEntityMs,
      nowMs,
    );

    if (latestServerMs != null && latestServerMs > 0) {
      await _recordVerifiedServerTime(
        db: accountDb,
        serverUtcMs: latestServerMs,
        deviceUtcMs: nowMs,
      );
    }

    return true;
  }

  /// "İlerlemeyi sil": yerel ilerlemeyi ve buluttaki tekrar olaylarını sıfırlar,
  /// kullanıcının kendi kelimelerini, listelerini, ayarlarını ve hesabını korur.
  /// Çevrimdışıysa bulut sıfırlama bayrağını saklar ve bağlantı gelince uygular.
  Future<void> resetProgress({
    required UserDatabase db,
    String? uid,
    int? resetAtMs,
  }) async {
    final ts = resetAtMs ?? DateTime.now().toUtc().millisecondsSinceEpoch;
    await db.resetLearningProgress(resetAtMs: ts);

    if (uid != null) {
      try {
        await cloud.resetCloudProgress(uid, resetAtMs: ts);
      } catch (_) {
        await _setIntSetting(
          db,
          UserDatabase.pendingCloudResetAtSettingKey,
          ts,
          ts,
        );
      }
    }
  }

  /// Çıkış öncesi yalnızca henüz buluta yüklenmemiş yerel değişiklikler varsa
  /// onları göndermeyi dener; zaten her şey eşitlenmişse ağ çağrısı yapmaz.
  /// `force == false` iken eşitlenmemiş tekrar olayı kalırsa
  /// [SignOutOutcome.blockedUnsynced] döner.
  Future<SignOutOutcome> prepareSignOut({
    required String uid,
    required UserDatabase db,
    bool force = false,
  }) async {
    if (force) {
      return SignOutOutcome.signedOut;
    }

    final pendingResetMs = await _getIntSetting(
      db,
      UserDatabase.pendingCloudResetAtSettingKey,
    );
    final pendingQueue = await (db.select(db.syncQueue)
          ..where((t) => t.durum.equals('bekliyor')))
        .get();
    final lastPushed =
        await _getIntSetting(db, keyLastPushedEntitiesMs) ?? 0;

    final unpushedLists = await (db.select(db.userLists)
          ..where((t) => t.guncellemeZamani.isBiggerThanValue(lastPushed)))
        .get();
    final unpushedWords = await (db.select(db.userWords)
          ..where((t) => t.guncellemeZamani.isBiggerThanValue(lastPushed)))
        .get();
    final rawSettings = await (db.select(db.appSettings)
          ..where((t) => t.guncellemeZamani.isBiggerThanValue(lastPushed)))
        .get();
    final unpushedSettings = [
      for (final s in rawSettings)
        if (SettingsRepository.syncableSettingKeys.contains(s.anahtar) &&
            s.deger.length <= 500)
          s,
    ];

    final hasAnythingToPush = pendingResetMs != null ||
        pendingQueue.isNotEmpty ||
        unpushedLists.isNotEmpty ||
        unpushedWords.isNotEmpty ||
        unpushedSettings.isNotEmpty;

    if (!hasAnythingToPush) {
      return SignOutOutcome.signedOut;
    }

    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    var networkAborted = false;

    if (pendingResetMs != null) {
      try {
        await cloud.resetCloudProgress(uid, resetAtMs: pendingResetMs);
        await _deleteSetting(db, UserDatabase.pendingCloudResetAtSettingKey);
      } catch (_) {
        networkAborted = true;
      }
    }

    final effectiveResetMs = await _getIntSetting(
      db,
      UserDatabase.progressResetAtSettingKey,
    );

    if (!networkAborted) {
      for (final q in pendingQueue) {
        final event = await (db.select(db.tekrarOlaylari)
              ..where((t) => t.olayId.equals(q.olayId)))
            .getSingleOrNull();
        if (event == null) {
          await (db.delete(db.syncQueue)
                ..where((t) => t.olayId.equals(q.olayId)))
              .go();
          continue;
        }
        if (effectiveResetMs != null && event.cihazZamani <= effectiveResetMs) {
          await (db.update(db.syncQueue)
                ..where((t) => t.olayId.equals(q.olayId)))
              .write(
            SyncQueueCompanion(
              durum: const Value('gonderildi'),
              sonDeneme: Value(nowMs),
            ),
          );
          continue;
        }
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
        } catch (e) {
          await (db.update(db.syncQueue)
                ..where((t) => t.olayId.equals(q.olayId)))
              .write(
            SyncQueueCompanion(
              denemeSayisi: Value(q.denemeSayisi + 1),
              sonDeneme: Value(nowMs),
            ),
          );
          if (_isTransientNetworkOrTimeout(e)) {
            networkAborted = true;
            break;
          }
        }
      }
    }

    if (!networkAborted) {
      try {
        await Future.wait<void>([
          if (unpushedLists.isNotEmpty)
            cloud.putUserListsBatch(
              uid,
              [
                for (final l in unpushedLists)
                  {
                    'id': l.id,
                    'ad': l.ad,
                    'olusturma_zamani': l.olusturmaZamani,
                    'guncelleme_zamani': l.guncellemeZamani,
                    'silindi': l.silindi,
                  },
              ],
            ),
          if (unpushedWords.isNotEmpty)
            cloud.putUserWordsBatch(
              uid,
              [
                for (final w in unpushedWords)
                  {
                    'id': w.id,
                    'liste_id': w.listeId,
                    'en': w.en,
                    'tr': w.tr,
                    'ornek_en': w.ornekEn,
                    'ornek_tr': w.ornekTr,
                    if (w.notMetni != null) 'not_metni': w.notMetni,
                    'olusturma_zamani': w.olusturmaZamani,
                    'guncelleme_zamani': w.guncellemeZamani,
                    'silindi': w.silindi,
                  },
              ],
            ),
          if (unpushedSettings.isNotEmpty)
            cloud.putSettingsBatch(
              uid,
              [
                for (final s in unpushedSettings)
                  {
                    'anahtar': s.anahtar,
                    'deger': s.deger,
                    'guncelleme_zamani': s.guncellemeZamani,
                  },
              ],
            ),
        ]);
      } catch (_) {}
    }

    final remainingPending = await (db.select(db.syncQueue)
          ..where((t) => t.durum.equals('bekliyor')))
        .get();
    if (remainingPending.isNotEmpty) {
      return SignOutOutcome.blockedUnsynced;
    }
    return SignOutOutcome.signedOut;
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
    final outcome = await prepareSignOut(uid: uid, db: db, force: force);
    if (outcome == SignOutOutcome.blockedUnsynced) {
      return SignOutOutcome.blockedUnsynced;
    }

    await db.closeForRemoval(dbFile);
    return SignOutOutcome.signedOut;
  }

  /// Hesabı kalıcı olarak siler (spec bölüm 18):
  /// 0. İnternet yoksa silme hiç başlamaz (`verifyServerReachable`).
  /// 1. Yeniden giriş gerekiyorsa `a` adımından ÖNCE istenir (`prepareAuthDeletion`).
  /// 2. Bulut ağacı silme (`deleteUserTree`):
  ///    a. `users/{uid}` belgesinde `sifirlama_aktif = true` yap
  ///    b. `olaylar`, `kelimeler`, `listeler`, `ayarlar` belgelerini sil
  ///    c. `users/{uid}` kök belgesini sil
  /// 3. `d.` Firebase Auth hesabını sil (`deleteFirebaseUser`).
  /// 4. Yerel `user_{uid}.db` dosyasını kapatıp sil (yarıda kesilirse korunur ve tekrar denenebilir).
  Future<void> deleteAccount({
    required String uid,
    required UserDatabase db,
    required File dbFile,
    Future<void> Function()? prepareAuthDeletion,
    Future<void> Function()? deleteFirebaseUser,
    bool removeLocalDatabase = true,
  }) async {
    await cloud.verifyServerReachable(uid);
    await prepareAuthDeletion?.call();
    await cloud.deleteUserTree(uid);
    await deleteFirebaseUser?.call();
    if (removeLocalDatabase) {
      await db.closeForRemoval(dbFile);
    }
  }

  static bool _isTransientNetworkOrTimeout(Object error) {
    if (error is SocketException ||
        error is TimeoutException ||
        error is HttpException ||
        error is HandshakeException) {
      return true;
    }
    if (error is FirebaseException) {
      return error.code == 'unavailable' ||
          error.code == 'network-request-failed' ||
          error.code == 'deadline-exceeded';
    }
    return false;
  }

  Future<int?> _mergeRemoteEvents(
    UserDatabase db,
    List<Map<String, Object?>> remoteEvents, {
    int? ignoreBeforeOrAtMs,
  }) async {
    if (remoteEvents.isEmpty) return null;

    final affectedWords = <String, WordSource>{};
    int? maxServerMs;

    await db.transaction(() async {
      final existingRows = await db
          .customSelect(
            'SELECT olay_id FROM tekrar_olaylari;',
            readsFrom: {db.tekrarOlaylari},
          )
          .get();
      final existingIds = {
        for (final r in existingRows) r.read<String>('olay_id'),
      };

      for (final map in remoteEvents) {
        final cihazZamani = map['cihaz_zamani'] as int;
        if (ignoreBeforeOrAtMs != null && cihazZamani <= ignoreBeforeOrAtMs) {
          continue;
        }

        final serverTs = map['sunucu_zamani'];
        if (serverTs is int && serverTs > 0) {
          maxServerMs = math.max(maxServerMs ?? 0, serverTs);
        }

        final olayId = map['olay_id'] as String;
        if (!existingIds.add(olayId)) continue;

        await db.into(db.tekrarOlaylari).insert(
              TekrarOlaylariCompanion.insert(
                olayId: olayId,
                cihazId: map['cihaz_id'] as String,
                cihazSira: map['cihaz_sira'] as int,
                cihazZamani: cihazZamani,
                yerelGun: map['yerel_gun'] as String,
                sunucuZamani: Value(serverTs is int ? serverTs : null),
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
      final delSysRow = await (db.select(db.appSettings)
            ..where(
              (t) => t.anahtar.equals(
                SettingsRepository.keyDeletedLearnedSystemWords,
              ),
            ))
          .getSingleOrNull();
      final deletedSysMap = <String, int>{};
      if (delSysRow != null && delSysRow.deger.isNotEmpty) {
        try {
          final parsed = jsonDecode(delSysRow.deger);
          if (parsed is Map) {
            for (final e in parsed.entries) {
              if (e.key is String && e.value is int) {
                deletedSysMap[e.key as String] = e.value as int;
              }
            }
          }
        } catch (_) {}
      }

      for (final entry in affectedWords.entries) {
        final kelimeId = entry.key;
        final kaynak = entry.value;
        final rows = await (db.select(db.tekrarOlaylari)
              ..where((t) => t.kelimeId.equals(kelimeId)))
            .get();

        if (kaynak == WordSource.sistem && deletedSysMap.containsKey(kelimeId)) {
          final deletedAt = deletedSysMap[kelimeId]!;
          final hasNewerEvent = rows.any((r) => r.cihazZamani > deletedAt);
          if (!hasNewerEvent) {
            continue;
          }
        }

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

    return maxServerMs;
  }

  /// Son yazan kazanır (LWW `guncelleme_zamani`) + `silindi` işareti korunur.
  Future<void> _mergeRemoteLists(
    UserDatabase db,
    List<Map<String, Object?>> remoteLists,
  ) async {
    if (remoteLists.isEmpty) return;
    await db.transaction(() async {
      final existing = {
        for (final row in await db.select(db.userLists).get()) row.id: row,
      };
      for (final m in remoteLists) {
        final id = m['id'] as String;
        final remoteUpdated = m['guncelleme_zamani'] as int;
        final local = existing[id];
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
    });
  }

  /// Son yazan kazanır (LWW `guncelleme_zamani`) + `silindi` işareti korunur.
  Future<void> _mergeRemoteWords(
    UserDatabase db,
    List<Map<String, Object?>> remoteWords,
  ) async {
    if (remoteWords.isEmpty) return;
    await db.transaction(() async {
      final existing = {
        for (final row in await db.select(db.userWords).get()) row.id: row,
      };
      for (final m in remoteWords) {
        final id = m['id'] as String;
        final remoteUpdated = m['guncelleme_zamani'] as int;
        final local = existing[id];
        if (local != null && local.guncellemeZamani >= remoteUpdated) continue;

        await db.into(db.userWords).insertOnConflictUpdate(
              UserWordsCompanion.insert(
                id: id,
                listeId: Value(m['liste_id'] as String?),
                en: m['en'] as String,
                tr: m['tr'] as String,
                ornekEn: Value(m['ornek_en'] as String?),
                ornekTr: Value(m['ornek_tr'] as String?),
                notMetni: Value(
                  m.containsKey('not_metni')
                      ? m['not_metni'] as String?
                      : local?.notMetni,
                ),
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
    });
  }

  Future<void> _mergeRemoteSettings(
    UserDatabase db,
    List<Map<String, Object?>> remoteSettings,
  ) async {
    if (remoteSettings.isEmpty) return;
    await db.transaction(() async {
      final existing = {
        for (final row in await db.select(db.appSettings).get())
          row.anahtar: row,
      };
      for (final m in remoteSettings) {
        final key = m['anahtar'] as String;
        if (!SettingsRepository.syncableSettingKeys.contains(key)) continue;
        final remoteUpdated = m['guncelleme_zamani'] as int;
        final local = existing[key];
        if (local != null && local.guncellemeZamani >= remoteUpdated) continue;

        await db.into(db.appSettings).insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                anahtar: key,
                deger: m['deger'] as String,
                guncellemeZamani: remoteUpdated,
              ),
            );
      }
    });
  }

  Future<int?> _getIntSetting(UserDatabase db, String key) async {
    final row = await (db.select(db.appSettings)
          ..where((t) => t.anahtar.equals(key)))
        .getSingleOrNull();
    return row != null ? int.tryParse(row.deger) : null;
  }

  Future<void> _setIntSetting(
    UserDatabase db,
    String key,
    int value,
    int nowMs,
  ) async {
    await db.into(db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            anahtar: key,
            deger: '$value',
            guncellemeZamani: nowMs,
          ),
        );
  }

  Future<void> _deleteSetting(UserDatabase db, String key) async {
    await (db.delete(db.appSettings)..where((t) => t.anahtar.equals(key))).go();
  }

  Future<void> _recordVerifiedServerTime({
    required UserDatabase db,
    required int serverUtcMs,
    required int deviceUtcMs,
  }) async {
    serverClockTracker?.recordVerifiedServerUtcMs(serverUtcMs);
    await _setIntSetting(db, keyLastServerTimeMs, serverUtcMs, deviceUtcMs);
    await _setIntSetting(
      db,
      keyLastServerCheckDeviceMs,
      deviceUtcMs,
      deviceUtcMs,
    );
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
