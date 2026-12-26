import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'sync_service.dart';

/// Gerçek Firestore `CloudSyncStore` uygulaması (spec bölüm 18, 20, 22).
///
/// - Tüm yazımlar yalnızca `users/{uid}` altına yapılır.
/// - Her ağ çağrısı zaman aşımıyla (`operationTimeout`) sınırlandırılır;
///   çevrimdışı durumda arayüz sonsuza dek beklemez.
/// - `olaylar` koleksiyonunda `update` yasak olduğu için `putEvent` önce
///   sunucuda belgenin varlığını kontrol eder (idempotent yeniden gönderim).
/// - Çoklu yazma ve silme işlemleri `WriteBatch` (400'lü gruplar) ile yapılır.
class FirestoreCloudSyncStore extends CloudSyncStore {
  FirestoreCloudSyncStore({
    FirebaseFirestore? firestore,
    this.operationTimeout = const Duration(seconds: 15),
  }) : _instance = firestore;

  static const int _maxBatchSize = 400;

  final FirebaseFirestore? _instance;
  final Duration operationTimeout;

  FirebaseFirestore get _db => _instance ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);

  @override
  Future<bool> hasAccount(String uid) async {
    final snap = await _userDoc(uid)
        .get(const GetOptions(source: Source.server))
        .timeout(operationTimeout);
    return snap.exists;
  }

  @override
  Future<void> createAccountRecord(
    String uid, {
    required String destekDili,
  }) async {
    await _userDoc(uid).set({
      'olusturma_zamani': DateTime.now().toUtc().millisecondsSinceEpoch,
      'destek_dili': destekDili,
    }).timeout(operationTimeout);
  }

  @override
  Future<int?> fetchProgressResetTimestamp(String uid) async {
    final snap = await _userDoc(uid)
        .get(const GetOptions(source: Source.server))
        .timeout(operationTimeout);
    final raw = snap.data()?['sifirlama_zamani'];
    return raw is int ? raw : null;
  }

  @override
  Future<int> putEvent(String uid, Map<String, Object?> eventData) async {
    final olayId = eventData['olay_id'] as String;
    final docRef = _userDoc(uid).collection('olaylar').doc(olayId);

    // Olaylar değiştirilemez (allow update: if false). Daha önce sunucuya
    // ulaştıysa üzerine yazmaya çalışmadan mevcut sunucu zamanını döner.
    final existing = await docRef
        .get(const GetOptions(source: Source.server))
        .timeout(operationTimeout);
    if (existing.exists) {
      return _extractServerTimeMs(existing.data());
    }

    final payload = Map<String, dynamic>.from(eventData)
      ..['sunucu_zamani'] = FieldValue.serverTimestamp();

    try {
      await docRef.set(payload).timeout(operationTimeout);
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied' || e.code == 'already-exists') {
        final verify = await docRef
            .get(const GetOptions(source: Source.server))
            .timeout(operationTimeout);
        if (verify.exists) {
          return _extractServerTimeMs(verify.data());
        }
      }
      rethrow;
    }

    return DateTime.now().toUtc().millisecondsSinceEpoch;
  }

  int _extractServerTimeMs(Map<String, dynamic>? data) {
    final ts = data?['sunucu_zamani'];
    if (ts is Timestamp) return ts.millisecondsSinceEpoch;
    if (ts is int) return ts;
    return DateTime.now().toUtc().millisecondsSinceEpoch;
  }

  @override
  Future<List<Map<String, Object?>>> fetchEvents(String uid) =>
      fetchEventsSince(uid);

  @override
  Future<List<Map<String, Object?>>> fetchEventsSince(
    String uid, {
    int? sinceServerMs,
  }) async {
    Query<Map<String, dynamic>> query = _userDoc(uid).collection('olaylar');
    if (sinceServerMs != null && sinceServerMs > 0) {
      query = query.where(
        'sunucu_zamani',
        isGreaterThan: Timestamp.fromMillisecondsSinceEpoch(sinceServerMs),
      );
    }
    final snap = await query
        .get(const GetOptions(source: Source.server))
        .timeout(operationTimeout);
    return snap.docs.map((d) {
      final data = Map<String, Object?>.from(d.data());
      final ts = data['sunucu_zamani'];
      if (ts is Timestamp) {
        data['sunucu_zamani'] = ts.millisecondsSinceEpoch;
      }
      return data;
    }).toList();
  }

  @override
  Future<void> putUserWord(String uid, Map<String, Object?> wordData) async {
    final id = wordData['id'] as String;
    await _userDoc(uid)
        .collection('kelimeler')
        .doc(id)
        .set(Map<String, dynamic>.from(wordData))
        .timeout(operationTimeout);
  }

  @override
  Future<void> putUserWordsBatch(
    String uid,
    List<Map<String, Object?>> words,
  ) async {
    if (words.isEmpty) return;
    await _commitChunked(words, (batch, wordData) {
      final id = wordData['id'] as String;
      batch.set(
        _userDoc(uid).collection('kelimeler').doc(id),
        Map<String, dynamic>.from(wordData),
      );
    });
  }

  @override
  Future<List<Map<String, Object?>>> fetchUserWords(String uid) async {
    final snap = await _userDoc(uid)
        .collection('kelimeler')
        .get(const GetOptions(source: Source.server))
        .timeout(operationTimeout);
    return snap.docs.map((d) => Map<String, Object?>.from(d.data())).toList();
  }

  @override
  Future<void> putUserList(String uid, Map<String, Object?> listData) async {
    final id = listData['id'] as String;
    await _userDoc(uid)
        .collection('listeler')
        .doc(id)
        .set(Map<String, dynamic>.from(listData))
        .timeout(operationTimeout);
  }

  @override
  Future<void> putUserListsBatch(
    String uid,
    List<Map<String, Object?>> lists,
  ) async {
    if (lists.isEmpty) return;
    await _commitChunked(lists, (batch, listData) {
      final id = listData['id'] as String;
      batch.set(
        _userDoc(uid).collection('listeler').doc(id),
        Map<String, dynamic>.from(listData),
      );
    });
  }

  @override
  Future<List<Map<String, Object?>>> fetchUserLists(String uid) async {
    final snap = await _userDoc(uid)
        .collection('listeler')
        .get(const GetOptions(source: Source.server))
        .timeout(operationTimeout);
    return snap.docs.map((d) => Map<String, Object?>.from(d.data())).toList();
  }

  @override
  Future<void> putSetting(String uid, Map<String, Object?> settingData) async {
    final key = settingData['anahtar'] as String;
    await _userDoc(uid)
        .collection('ayarlar')
        .doc(key)
        .set(Map<String, dynamic>.from(settingData))
        .timeout(operationTimeout);
  }

  @override
  Future<void> putSettingsBatch(
    String uid,
    List<Map<String, Object?>> settings,
  ) async {
    if (settings.isEmpty) return;
    await _commitChunked(settings, (batch, settingData) {
      final key = settingData['anahtar'] as String;
      batch.set(
        _userDoc(uid).collection('ayarlar').doc(key),
        Map<String, dynamic>.from(settingData),
      );
    });
  }

  @override
  Future<List<Map<String, Object?>>> fetchSettings(String uid) async {
    final snap = await _userDoc(uid)
        .collection('ayarlar')
        .get(const GetOptions(source: Source.server))
        .timeout(operationTimeout);
    return snap.docs.map((d) => Map<String, Object?>.from(d.data())).toList();
  }

  @override
  Future<void> resetCloudProgress(
    String uid, {
    required int resetAtMs,
  }) async {
    final userRef = _userDoc(uid);
    // 1. Kök belgede sıfırlama bayrağını aç (olay silme güvenlik kuralını yetkilendirir).
    await userRef
        .set(
          {
            'sifirlama_aktif': true,
            'sifirlama_zamani': resetAtMs,
          },
          SetOptions(merge: true),
        )
        .timeout(operationTimeout);

    try {
      // 2. Yalnızca tekrar olaylarını temizle; kendi kelimeleri, listeler ve ayarlar korunur!
      final eventsSnap = await userRef
          .collection('olaylar')
          .get(const GetOptions(source: Source.server))
          .timeout(operationTimeout);
      await _commitChunked(
        eventsSnap.docs,
        (batch, doc) => batch.delete(doc.reference),
      );
    } finally {
      // 3. Sıfırlama bayrağını kapat.
      await userRef
          .set(
            {
              'sifirlama_aktif': false,
              'sifirlama_zamani': resetAtMs,
            },
            SetOptions(merge: true),
          )
          .timeout(operationTimeout);
    }
  }

  @override
  Future<void> deleteUserTree(String uid) async {
    final userRef = _userDoc(uid);
    // 1. Önce kök belgeyi sil ki firestore.rules olay silmeye izin versin
    //    (!exists(/databases/.../users/{uid})).
    await userRef.delete().timeout(operationTimeout);

    // 2. Tüm alt koleksiyonları 400'lü WriteBatch ile temizle.
    for (final col in const ['olaylar', 'kelimeler', 'listeler', 'ayarlar']) {
      final snap = await userRef
          .collection(col)
          .get(const GetOptions(source: Source.server))
          .timeout(operationTimeout);
      await _commitChunked(
        snap.docs,
        (batch, doc) => batch.delete(doc.reference),
      );
    }
  }

  Future<void> _commitChunked<T>(
    List<T> items,
    void Function(WriteBatch batch, T item) apply,
  ) async {
    for (var i = 0; i < items.length; i += _maxBatchSize) {
      final end =
          (i + _maxBatchSize) < items.length ? (i + _maxBatchSize) : items.length;
      final batch = _db.batch();
      for (var j = i; j < end; j++) {
        apply(batch, items[j]);
      }
      await batch.commit().timeout(operationTimeout);
    }
  }
}
