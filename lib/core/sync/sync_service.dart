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
import '../network/network_checker.dart';
import '../quota/server_clock_tracker.dart';
import '../repositories/review_repository.dart';
import '../repositories/settings_repository.dart';
import 'firestore_cloud_sync_store.dart';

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

enum SignOutOutcome { signedOut, unsyncedKeptLocal }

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
  })  : _config = config,
        _fsrs = fsrsEngine ?? FsrsEngine(),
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

  /// Tek bir Firestore ayar belgesinde saklanacak azami karakter sayısı.
  /// `firestore.rules` üst sınırının (500.000) ve 1 MiB belge sınırının
  /// güvenli biçimde altındadır; bunu aşan değerler parçalara bölünerek saklanır
  /// (hiçbir ayar uzunluğu yüzünden sessizce atlanmaz).
  static const int maxSettingChunkChars = 250000;
  static const String _chunkPartSeparator = '__part_';
  static const String _chunkMarkerKey = '__dillia_chunked__';

  /// Bir ayar kaydını Firestore'a güvenli boyutta 1 veya N belge olarak kodlar.
  static List<Map<String, Object?>> encodeSettingPayloads({
    required String key,
    required String value,
    required int updatedAtMs,
  }) {
    if (value.length <= maxSettingChunkChars) {
      return [
        {
          'anahtar': key,
          'deger': value,
          'guncelleme_zamani': updatedAtMs,
        },
      ];
    }
    final payloads = <Map<String, Object?>>[];
    var partIndex = 0;
    for (var offset = 0; offset < value.length; offset += maxSettingChunkChars) {
      final end = math.min(offset + maxSettingChunkChars, value.length);
      payloads.add({
        'anahtar': '$key$_chunkPartSeparator$partIndex',
        'deger': value.substring(offset, end),
        'guncelleme_zamani': updatedAtMs,
      });
      partIndex++;
    }
    payloads.add({
      'anahtar': key,
      'deger': jsonEncode({_chunkMarkerKey: true, 'parts': partIndex}),
      'guncelleme_zamani': updatedAtMs,
    });
    return payloads;
  }

  /// Buluttan indirilen ayar belgelerini (varsa parçalı kayıtları birleştirerek) çözer.
  static List<Map<String, Object?>> decodeRemoteSettingPayloads(
    List<Map<String, Object?>> rawPayloads,
  ) {
    if (rawPayloads.isEmpty) return const [];
    final partValues = <String, String>{};
    final rootItems = <Map<String, Object?>>[];

    for (final m in rawPayloads) {
      final key = m['anahtar'];
      final val = m['deger'];
      if (key is! String || val is! String) continue;
      if (key.contains(_chunkPartSeparator)) {
        partValues[key] = val;
      } else {
        rootItems.add(m);
      }
    }

    final decoded = <Map<String, Object?>>[];
    for (final m in rootItems) {
      final key = m['anahtar'] as String;
      final val = m['deger'] as String;
      if (val.startsWith('{"$_chunkMarkerKey":')) {
        try {
          final meta = jsonDecode(val);
          if (meta is Map && meta[_chunkMarkerKey] == true) {
            final count = meta['parts'];
            if (count is int && count > 0) {
              final buf = StringBuffer();
              var allFound = true;
              for (var i = 0; i < count; i++) {
                final part = partValues['$key$_chunkPartSeparator$i'];
                if (part == null) {
                  allFound = false;
                  break;
                }
                buf.write(part);
              }
              if (allFound) {
                decoded.add({
                  'anahtar': key,
                  'deger': buf.toString(),
                  'guncelleme_zamani': m['guncelleme_zamani'],
                });
              }
              continue;
            }
          }
        } catch (_) {}
      }
      decoded.add(m);
    }
    return decoded;
  }

  final CloudSyncStore cloud;
  final AppConfig _config;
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
        maxPushedMs = math.max(maxPushedMs, s.guncellemeZamani);
        settingPayloads.addAll(
          encodeSettingPayloads(
            key: s.anahtar,
            value: s.deger,
            updatedAtMs: s.guncellemeZamani,
          ),
        );
      }
      await cloud.putSettingsBatch(uid, settingPayloads);

      if (maxPushedMs > lastPushedBeforeMerge) {
        await _setIntSetting(db, keyLastPushedEntitiesMs, maxPushedMs, nowMs);
      }
    } catch (_) {
      allUploaded = false;
    }

    // 5. Çevrimdışıyken birikmiş geri bildirim kuyruğu varsa onları da gönder.
    await flushPendingFeedback(db: db);
    final remainingFeedback =
        await SettingsRepository(db, _config).getPendingFeedbackQueue();
    if (remainingFeedback.isNotEmpty) {
      allUploaded = false;
    }

    return allUploaded;
  }

  /// Yerel kuyrukta bekleyen geri bildirimleri buluta gönderir ve gönderilenleri
  /// kuyruktan düşer. Ağ yoksa kalan öğeler kuyrukta korunur.
  Future<int> flushPendingFeedback({
    required UserDatabase db,
    NetworkChecker? networkChecker,
  }) async {
    final settings = SettingsRepository(db, _config);
    final pending = await settings.getPendingFeedbackQueue();
    if (pending.isEmpty) return 0;

    if (cloud is FirestoreCloudSyncStore) {
      if (Firebase.apps.isEmpty) return 0;
      if (networkChecker != null &&
          !(await networkChecker.hasInternetAccess())) {
        return 0;
      }
    }

    var sentCount = 0;
    for (final item in pending) {
      final id = item['id'] as String?;
      if (id == null || id.isEmpty) continue;
      try {
        final ok = await cloud.submitFeedback(item);
        if (!ok) break;
        await settings.removePendingFeedback(id);
        sentCount++;
      } catch (_) {
        break;
      }
    }
    return sentCount;
  }

  /// Hesapsız yerel ilerlemeyi (`localDb`) ve varsa önceki çevrimdışı çıkıştan
  /// korunmuş hesap verisini (`accountDb`) giriş yapılan hesabın dosyasına
  /// ve buluta birleştirir (spec bölüm 22).
  ///
  /// - Her adım tekrar çalıştırılabilir (idempotent).
  /// - Yarıda kesilirse çift kayıt oluşmaz.
  /// - Giriş yapılan hesabın buluttaki mevcut ayarları korunur, telefondaki
  ///   misafir varsayılan ayarları onu ezmez (spec bölüm 22); ancak aynı hesapta
  ///   çevrimdışı çıkıştan korunmuş gönderilmemiş ayar/kelime/liste/olaylar
  ///   eksiksiz buluta yüklenir.
  Future<bool> mergeLocalIntoAccount({
    required String uid,
    required UserDatabase localDb,
    required UserDatabase accountDb,
  }) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final sameDb = identical(localDb, accountDb);

    // 0. Önceki çevrimdışı çıkıştan accountDb'de bekleyen bulut sıfırlaması varsa uygula.
    final accountPendingResetMs = await _getIntSetting(
      accountDb,
      UserDatabase.pendingCloudResetAtSettingKey,
    );
    if (accountPendingResetMs != null) {
      await cloud.resetCloudProgress(uid, resetAtMs: accountPendingResetMs);
      await _deleteSetting(
        accountDb,
        UserDatabase.pendingCloudResetAtSettingKey,
      );
    }

    final accountEffectiveResetMs = await _getIntSetting(
      accountDb,
      UserDatabase.progressResetAtSettingKey,
    );
    final accountLastPushed =
        await _getIntSetting(accountDb, keyLastPushedEntitiesMs) ?? 0;

    final accountPendingQueue = await (accountDb.select(accountDb.syncQueue)
          ..where((t) => t.durum.equals('bekliyor')))
        .get();
    final accountUnpushedLists = await (accountDb.select(accountDb.userLists)
          ..where(
            (t) => t.guncellemeZamani.isBiggerThanValue(accountLastPushed),
          ))
        .get();
    final accountUnpushedWords = await (accountDb.select(accountDb.userWords)
          ..where(
            (t) => t.guncellemeZamani.isBiggerThanValue(accountLastPushed),
          ))
        .get();
    final rawAccountUnpushedSettings =
        await (accountDb.select(accountDb.appSettings)
              ..where(
                (t) => t.guncellemeZamani.isBiggerThanValue(accountLastPushed),
              ))
            .get();
    final accountUnpushedSettings = <AppSettingRow>[
      for (final s in rawAccountUnpushedSettings)
        if (SettingsRepository.syncableSettingKeys.contains(s.anahtar)) s,
    ];

    final localEvents = sameDb
        ? const <TekrarOlayiRow>[]
        : await localDb.select(localDb.tekrarOlaylari).get();
    final localLists = sameDb
        ? const <UserListRow>[]
        : await localDb.select(localDb.userLists).get();
    final localWords = sameDb
        ? const <UserWordRow>[]
        : await localDb.select(localDb.userWords).get();

    int? latestServerMs;

    // 1a. accountDb içinde çevrimdışı çıkıştan kalmış bekleyen olayları buluta yükle.
    const eventChunkSize = 8;
    final accountEventsToUpload = <TekrarOlayiRow>[];
    final finalizedQueueIds = <String>[];
    for (final q in accountPendingQueue) {
      final ev = await (accountDb.select(accountDb.tekrarOlaylari)
            ..where((t) => t.olayId.equals(q.olayId)))
          .getSingleOrNull();
      if (ev == null) {
        await (accountDb.delete(accountDb.syncQueue)
              ..where((t) => t.olayId.equals(q.olayId)))
            .go();
        continue;
      }
      if (accountEffectiveResetMs != null &&
          ev.cihazZamani <= accountEffectiveResetMs) {
        finalizedQueueIds.add(q.olayId);
        continue;
      }
      accountEventsToUpload.add(ev);
    }

    for (var i = 0; i < accountEventsToUpload.length; i += eventChunkSize) {
      final end = math.min(i + eventChunkSize, accountEventsToUpload.length);
      final chunk = accountEventsToUpload.sublist(i, end);
      final times = await Future.wait<int>([
        for (final e in chunk) cloud.putEvent(uid, _eventToMap(e)),
      ]);
      for (final sMs in times) {
        if (sMs > 0) {
          latestServerMs = math.max(latestServerMs ?? 0, sMs);
        }
      }
      for (final e in chunk) {
        finalizedQueueIds.add(e.olayId);
      }
    }

    for (final olayId in finalizedQueueIds) {
      await (accountDb.update(accountDb.syncQueue)
            ..where((t) => t.olayId.equals(olayId)))
          .write(
        SyncQueueCompanion(
          durum: const Value('gonderildi'),
          sonDeneme: Value(nowMs),
        ),
      );
    }

    // 1b. Misafir (localDb) olaylarını paralel gruplar halinde buluta yükle (olay_id belge kimliği -> çift olmaz).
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

    // 2. Hesabın mevcut bulut verisini tek paralel turda indir.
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

    // 3. Hem accountDb'deki gönderilmemiş liste/kelimeleri hem de localDb'deki
    // liste/kelimeleri LWW kuralıyla buluta yükle ve accountDb'ye birleştir.
    final remoteListUpdatedById = <String, int>{
      for (final m in remoteLists)
        if (m['id'] is String)
          m['id'] as String: (m['guncelleme_zamani'] as int?) ?? 0,
    };
    final candidateListsById = <String, UserListRow>{};
    for (final l in localLists) {
      candidateListsById[l.id] = l;
    }
    for (final l in accountUnpushedLists) {
      final prev = candidateListsById[l.id];
      if (prev == null || l.guncellemeZamani >= prev.guncellemeZamani) {
        candidateListsById[l.id] = l;
      }
    }
    final listsToUpload = <Map<String, Object?>>[];
    for (final l in candidateListsById.values) {
      final remoteUpdated = remoteListUpdatedById[l.id];
      if (remoteUpdated == null || l.guncellemeZamani >= remoteUpdated) {
        listsToUpload.add({
          'id': l.id,
          'ad': l.ad,
          'olusturma_zamani': l.olusturmaZamani,
          'guncelleme_zamani': l.guncellemeZamani,
          'silindi': l.silindi,
        });
      }
    }

    final remoteWordUpdatedById = <String, int>{
      for (final m in remoteWords)
        if (m['id'] is String)
          m['id'] as String: (m['guncelleme_zamani'] as int?) ?? 0,
    };
    final candidateWordsById = <String, UserWordRow>{};
    for (final w in localWords) {
      candidateWordsById[w.id] = w;
    }
    for (final w in accountUnpushedWords) {
      final prev = candidateWordsById[w.id];
      if (prev == null || w.guncellemeZamani >= prev.guncellemeZamani) {
        candidateWordsById[w.id] = w;
      }
    }
    final wordsToUpload = <Map<String, Object?>>[];
    for (final w in candidateWordsById.values) {
      final remoteUpdated = remoteWordUpdatedById[w.id];
      if (remoteUpdated == null || w.guncellemeZamani >= remoteUpdated) {
        wordsToUpload.add({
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
    }

    await Future.wait<void>([
      if (listsToUpload.isNotEmpty)
        cloud.putUserListsBatch(uid, listsToUpload),
      if (wordsToUpload.isNotEmpty)
        cloud.putUserWordsBatch(uid, wordsToUpload),
    ]);

    final effectiveIgnoreResetMs = (remoteResetMs != null &&
            accountEffectiveResetMs != null)
        ? math.max(remoteResetMs, accountEffectiveResetMs)
        : (remoteResetMs ?? accountEffectiveResetMs);

    final maxEventServerMs = await _mergeRemoteEvents(
      accountDb,
      remoteEvents,
      ignoreBeforeOrAtMs: effectiveIgnoreResetMs,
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

    await _mergeRemoteLists(accountDb, [
      ...remoteLists,
      ...listsToUpload,
    ]);
    await _mergeRemoteWords(accountDb, [
      ...remoteWords,
      ...wordsToUpload,
    ]);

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
    // telefondaki ayarlar onu ezmez."
    // - Önce accountDb'de çevrimdışı çıkıştan kalmış gönderilmemiş hesap ayarları
    //   bulutla LWW / birleşim kuralına göre eşitlenir.
    // - Ardından misafir (localDb) ayarlarından yalnızca bulutta/hesapta olmayanlar
    //   yüklenir; bilinen kelimeler ve özel tekrar klasörleri birleştirilir.
    final decodedRemoteSettings = decodeRemoteSettingPayloads(remoteSettings);
    final remoteSettingsByKey = <String, Map<String, Object?>>{
      for (final m in decodedRemoteSettings) m['anahtar'] as String: m,
    };
    final settingsToUpload = <Map<String, Object?>>[];
    final mergedRemoteForLocalApply = <Map<String, Object?>>[
      ...decodedRemoteSettings,
    ];

    for (final s in accountUnpushedSettings) {
      final remoteEntry = remoteSettingsByKey[s.anahtar];
      if (s.anahtar == SettingsRepository.keyKnownSystemWords &&
          remoteEntry != null) {
        final mergedVal = _unionJsonStringLists(
          remoteEntry['deger'] as String? ?? '[]',
          s.deger,
        );
        if (mergedVal != null && mergedVal != remoteEntry['deger']) {
          final ts = math.max(
            nowMs,
            math.max(
              (remoteEntry['guncelleme_zamani'] as int?) ?? 0,
              s.guncellemeZamani,
            ),
          );
          settingsToUpload.addAll(
            encodeSettingPayloads(
              key: s.anahtar,
              value: mergedVal,
              updatedAtMs: ts,
            ),
          );
          final entry = {
            'anahtar': s.anahtar,
            'deger': mergedVal,
            'guncelleme_zamani': ts,
          };
          remoteSettingsByKey[s.anahtar] = entry;
          mergedRemoteForLocalApply.add(entry);
        }
      } else if (s.anahtar == SettingsRepository.keyCustomReviewFolders &&
          remoteEntry != null) {
        final mergedFolders = _unionCustomFoldersJson(
          remoteEntry['deger'] as String? ?? '[]',
          s.deger,
        );
        if (mergedFolders != null && mergedFolders != remoteEntry['deger']) {
          final ts = math.max(
            nowMs,
            math.max(
              (remoteEntry['guncelleme_zamani'] as int?) ?? 0,
              s.guncellemeZamani,
            ),
          );
          settingsToUpload.addAll(
            encodeSettingPayloads(
              key: s.anahtar,
              value: mergedFolders,
              updatedAtMs: ts,
            ),
          );
          final entry = {
            'anahtar': s.anahtar,
            'deger': mergedFolders,
            'guncelleme_zamani': ts,
          };
          remoteSettingsByKey[s.anahtar] = entry;
          mergedRemoteForLocalApply.add(entry);
        }
      } else {
        final remoteUpdated = (remoteEntry?['guncelleme_zamani'] as int?) ?? 0;
        if (remoteEntry == null || s.guncellemeZamani >= remoteUpdated) {
          settingsToUpload.addAll(
            encodeSettingPayloads(
              key: s.anahtar,
              value: s.deger,
              updatedAtMs: s.guncellemeZamani,
            ),
          );
          final entry = {
            'anahtar': s.anahtar,
            'deger': s.deger,
            'guncelleme_zamani': s.guncellemeZamani,
          };
          remoteSettingsByKey[s.anahtar] = entry;
          mergedRemoteForLocalApply.add(entry);
        }
      }
    }

    final localSettings = sameDb
        ? const <AppSettingRow>[]
        : await localDb.select(localDb.appSettings).get();
    for (final s in localSettings) {
      if (!SettingsRepository.syncableSettingKeys.contains(s.anahtar)) continue;
      final remoteEntry = remoteSettingsByKey[s.anahtar];
      if (remoteEntry == null) {
        settingsToUpload.addAll(
          encodeSettingPayloads(
            key: s.anahtar,
            value: s.deger,
            updatedAtMs: s.guncellemeZamani,
          ),
        );
        mergedRemoteForLocalApply.add({
          'anahtar': s.anahtar,
          'deger': s.deger,
          'guncelleme_zamani': s.guncellemeZamani,
        });
      } else if (s.anahtar == SettingsRepository.keyKnownSystemWords) {
        final mergedVal = _unionJsonStringLists(
          remoteEntry['deger'] as String? ?? '[]',
          s.deger,
        );
        if (mergedVal != null && mergedVal != remoteEntry['deger']) {
          final ts = math.max(
            nowMs,
            math.max(
              (remoteEntry['guncelleme_zamani'] as int?) ?? 0,
              s.guncellemeZamani,
            ),
          );
          settingsToUpload.addAll(
            encodeSettingPayloads(
              key: s.anahtar,
              value: mergedVal,
              updatedAtMs: ts,
            ),
          );
          mergedRemoteForLocalApply.add({
            'anahtar': s.anahtar,
            'deger': mergedVal,
            'guncelleme_zamani': ts,
          });
        }
      } else if (s.anahtar == SettingsRepository.keyCustomReviewFolders) {
        final mergedFolders = _unionCustomFoldersJson(
          remoteEntry['deger'] as String? ?? '[]',
          s.deger,
        );
        if (mergedFolders != null && mergedFolders != remoteEntry['deger']) {
          final ts = math.max(
            nowMs,
            math.max(
              (remoteEntry['guncelleme_zamani'] as int?) ?? 0,
              s.guncellemeZamani,
            ),
          );
          settingsToUpload.addAll(
            encodeSettingPayloads(
              key: s.anahtar,
              value: mergedFolders,
              updatedAtMs: ts,
            ),
          );
          mergedRemoteForLocalApply.add({
            'anahtar': s.anahtar,
            'deger': mergedFolders,
            'guncelleme_zamani': ts,
          });
        }
      }
    }
    await cloud.putSettingsBatch(uid, settingsToUpload);
    await _mergeRemoteSettings(accountDb, mergedRemoteForLocalApply);

    final mergedLists = await accountDb.select(accountDb.userLists).get();
    final mergedWords = await accountDb.select(accountDb.userWords).get();
    final mergedSettings = await accountDb.select(accountDb.appSettings).get();
    var maxMergedEntityMs = 0;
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

    // Misafir veritabanında bekleyen geri bildirim varsa hesap veritabanına taşı ve gönder.
    if (!sameDb) {
      final localFeedbacks =
          await SettingsRepository(localDb, _config).getPendingFeedbackQueue();
      if (localFeedbacks.isNotEmpty) {
        final accountSettings = SettingsRepository(accountDb, _config);
        for (final item in localFeedbacks) {
          await accountSettings.enqueuePendingFeedback(item);
        }
      }
    }
    await flushPendingFeedback(db: accountDb);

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
  /// Bekleyen herhangi bir veri (tekrar olayı, liste, kelime, ayar veya ilerleme
  /// sıfırlama) yüklenemezse [SignOutOutcome.unsyncedKeptLocal] döner ve hesabın
  /// yerel veritabanı silinmez (tekrar aynı hesapla giriş yapınca buluta yüklenir).
  Future<SignOutOutcome> prepareSignOut({
    required String uid,
    required UserDatabase db,
    NetworkChecker? networkChecker,
  }) async {
    await flushPendingFeedback(db: db, networkChecker: networkChecker);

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
        if (SettingsRepository.syncableSettingKeys.contains(s.anahtar)) s,
    ];

    final hasAnythingToPush = pendingResetMs != null ||
        pendingQueue.isNotEmpty ||
        unpushedLists.isNotEmpty ||
        unpushedWords.isNotEmpty ||
        unpushedSettings.isNotEmpty;

    if (!hasAnythingToPush) {
      return SignOutOutcome.signedOut;
    }

    if (cloud is FirestoreCloudSyncStore &&
        networkChecker != null &&
        !(await networkChecker.hasInternetAccess())) {
      return SignOutOutcome.unsyncedKeptLocal;
    }

    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    var networkAborted = false;
    var anyPushFailed = false;

    if (pendingResetMs != null) {
      try {
        await cloud.resetCloudProgress(uid, resetAtMs: pendingResetMs);
        await _deleteSetting(db, UserDatabase.pendingCloudResetAtSettingKey);
      } catch (_) {
        networkAborted = true;
        anyPushFailed = true;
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
          anyPushFailed = true;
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

    final hasUnpushedEntities = unpushedLists.isNotEmpty ||
        unpushedWords.isNotEmpty ||
        unpushedSettings.isNotEmpty;

    if (hasUnpushedEntities) {
      if (networkAborted) {
        anyPushFailed = true;
      } else {
        try {
          var maxPushedMs = lastPushed;
          for (final l in unpushedLists) {
            maxPushedMs = math.max(maxPushedMs, l.guncellemeZamani);
          }
          for (final w in unpushedWords) {
            maxPushedMs = math.max(maxPushedMs, w.guncellemeZamani);
          }
          final settingPayloads = <Map<String, Object?>>[];
          for (final s in unpushedSettings) {
            maxPushedMs = math.max(maxPushedMs, s.guncellemeZamani);
            settingPayloads.addAll(
              encodeSettingPayloads(
                key: s.anahtar,
                value: s.deger,
                updatedAtMs: s.guncellemeZamani,
              ),
            );
          }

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
            if (settingPayloads.isNotEmpty)
              cloud.putSettingsBatch(uid, settingPayloads),
          ]);

          if (maxPushedMs > lastPushed) {
            await _setIntSetting(db, keyLastPushedEntitiesMs, maxPushedMs, nowMs);
          }
        } catch (_) {
          anyPushFailed = true;
        }
      }
    }

    final remainingPending = await (db.select(db.syncQueue)
          ..where((t) => t.durum.equals('bekliyor')))
        .get();
    final remainingReset = await _getIntSetting(
      db,
      UserDatabase.pendingCloudResetAtSettingKey,
    );
    if (anyPushFailed || remainingPending.isNotEmpty || remainingReset != null) {
      return SignOutOutcome.unsyncedKeptLocal;
    }
    return SignOutOutcome.signedOut;
  }

  /// Çıkış akışı:
  /// Önce bekleyen değişiklikleri eşitlemeyi dener. Gönderilmemiş veri kalırsa
  /// hesabın yerel veritabanı dosyasını SİLMEDEN bağlantıyı kapatır ve
  /// [SignOutOutcome.unsyncedKeptLocal] döner; tüm veriler eşitlenmişse yerel
  /// hesap veritabanı dosyasını kapatıp siler ([SignOutOutcome.signedOut]).
  Future<SignOutOutcome> signOut({
    required String uid,
    required UserDatabase db,
    required File dbFile,
    NetworkChecker? networkChecker,
  }) async {
    final outcome = await prepareSignOut(
      uid: uid,
      db: db,
      networkChecker: networkChecker,
    );
    if (outcome == SignOutOutcome.unsyncedKeptLocal) {
      await db.closeForRemoval();
      return SignOutOutcome.unsyncedKeptLocal;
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
    final decoded = decodeRemoteSettingPayloads(remoteSettings);
    if (decoded.isEmpty) return;
    await db.transaction(() async {
      final existing = {
        for (final row in await db.select(db.appSettings).get())
          row.anahtar: row,
      };
      for (final m in decoded) {
        final key = m['anahtar'] as String;
        if (!SettingsRepository.syncableSettingKeys.contains(key)) continue;
        final remoteUpdated = m['guncelleme_zamani'] as int;
        final local = existing[key];
        if (local != null && local.guncellemeZamani >= remoteUpdated) continue;

        final row = AppSettingRow(
          anahtar: key,
          deger: m['deger'] as String,
          guncellemeZamani: remoteUpdated,
        );
        existing[key] = row;
        await db.into(db.appSettings).insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                anahtar: key,
                deger: row.deger,
                guncellemeZamani: remoteUpdated,
              ),
            );
      }
    });
  }

  static String? _unionJsonStringLists(String jsonA, String jsonB) {
    try {
      final listA = (jsonDecode(jsonA) as List<dynamic>)
          .whereType<String>()
          .toList();
      final listB = (jsonDecode(jsonB) as List<dynamic>)
          .whereType<String>()
          .toList();
      final seen = <String>{...listA};
      final merged = <String>[...listA];
      for (final id in listB) {
        if (seen.add(id)) merged.add(id);
      }
      return jsonEncode(merged);
    } catch (_) {
      return null;
    }
  }

  static String? _unionCustomFoldersJson(String remoteJson, String localJson) {
    try {
      final remoteList = (jsonDecode(remoteJson) as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(CustomReviewFolder.fromJson)
          .where((f) => f.id.isNotEmpty && f.name.isNotEmpty)
          .toList();
      final localList = (jsonDecode(localJson) as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(CustomReviewFolder.fromJson)
          .where((f) => f.id.isNotEmpty && f.name.isNotEmpty)
          .toList();
      final seenIds = <String>{for (final f in remoteList) f.id};
      final merged = <CustomReviewFolder>[...remoteList];
      for (final f in localList) {
        if (seenIds.add(f.id)) {
          merged.add(f);
        }
      }
      return jsonEncode([for (final f in merged) f.toJson()]);
    } catch (_) {
      return null;
    }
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
