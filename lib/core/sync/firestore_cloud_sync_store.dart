import 'package:cloud_firestore/cloud_firestore.dart';

import 'sync_service.dart';

/// Gerçek Firestore `CloudSyncStore` uygulaması (spec bölüm 18, 20, 22).
/// Tüm yazımlar yalnızca `users/{uid}` altına yapılır.
class FirestoreCloudSyncStore implements CloudSyncStore {
  FirestoreCloudSyncStore({FirebaseFirestore? firestore})
      : _instance = firestore;

  final FirebaseFirestore? _instance;

  FirebaseFirestore get _db => _instance ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);

  @override
  Future<bool> hasAccount(String uid) async {
    final snap = await _userDoc(uid).get();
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
    });
  }

  @override
  Future<int> putEvent(String uid, Map<String, Object?> eventData) async {
    final olayId = eventData['olay_id'] as String;
    final payload = Map<String, dynamic>.from(eventData)
      ..['sunucu_zamani'] = FieldValue.serverTimestamp();
    await _userDoc(uid).collection('olaylar').doc(olayId).set(payload);
    return DateTime.now().toUtc().millisecondsSinceEpoch;
  }

  @override
  Future<List<Map<String, Object?>>> fetchEvents(String uid) async {
    final snap = await _userDoc(uid).collection('olaylar').get();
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
        .set(Map<String, dynamic>.from(wordData));
  }

  @override
  Future<List<Map<String, Object?>>> fetchUserWords(String uid) async {
    final snap = await _userDoc(uid).collection('kelimeler').get();
    return snap.docs.map((d) => Map<String, Object?>.from(d.data())).toList();
  }

  @override
  Future<void> putUserList(String uid, Map<String, Object?> listData) async {
    final id = listData['id'] as String;
    await _userDoc(uid)
        .collection('listeler')
        .doc(id)
        .set(Map<String, dynamic>.from(listData));
  }

  @override
  Future<List<Map<String, Object?>>> fetchUserLists(String uid) async {
    final snap = await _userDoc(uid).collection('listeler').get();
    return snap.docs.map((d) => Map<String, Object?>.from(d.data())).toList();
  }

  @override
  Future<void> putSetting(String uid, Map<String, Object?> settingData) async {
    final key = settingData['anahtar'] as String;
    await _userDoc(uid)
        .collection('ayarlar')
        .doc(key)
        .set(Map<String, dynamic>.from(settingData));
  }

  @override
  Future<List<Map<String, Object?>>> fetchSettings(String uid) async {
    final snap = await _userDoc(uid).collection('ayarlar').get();
    return snap.docs.map((d) => Map<String, Object?>.from(d.data())).toList();
  }

  @override
  Future<void> deleteUserTree(String uid) async {
    for (final col in const ['olaylar', 'kelimeler', 'listeler', 'ayarlar']) {
      final snap = await _userDoc(uid).collection(col).get();
      for (final doc in snap.docs) {
        await doc.reference.delete();
      }
    }
    await _userDoc(uid).delete();
  }
}
