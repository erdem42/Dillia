import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../error/app_failure.dart';
import '../sync/firestore_cloud_sync_store.dart';
import '../sync/sync_service.dart';

/// Giriş yapmış kullanıcının profil özeti.
class AuthUserProfile {
  const AuthUserProfile({
    required this.uid,
    this.displayName,
    this.email,
  });

  final String uid;
  final String? displayName;
  final String? email;
}

/// Sadece Google ile giriş (spec bölüm 2, 11, 22).
/// Firebase anonim hesap ve e-posta/parola girişi yoktur.
class GoogleAuthService {
  GoogleAuthService({CloudSyncStore? cloudStore})
      : _cloudStore = cloudStore ?? FirestoreCloudSyncStore();

  final CloudSyncStore _cloudStore;
  bool _googleInitialized = false;

  bool get isFirebaseConfigured => Firebase.apps.isNotEmpty;

  User? get currentUser =>
      isFirebaseConfigured ? FirebaseAuth.instance.currentUser : null;

  AuthUserProfile? get currentUserProfile {
    final u = currentUser;
    if (u == null) return null;
    return AuthUserProfile(
      uid: u.uid,
      displayName: u.displayName,
      email: u.email,
    );
  }

  Future<UserCredential> _authenticateWithGoogle() async {
    if (!isFirebaseConfigured) {
      throw const AppFailure(AppErrorKind.signInFailed);
    }
    try {
      if (!_googleInitialized) {
        await GoogleSignIn.instance.initialize();
        _googleInitialized = true;
      }
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AppFailure(AppErrorKind.signInFailed);
      }
      final cred = GoogleAuthProvider.credential(idToken: idToken);
      return await FirebaseAuth.instance.signInWithCredential(cred);
    } on AppFailure {
      rethrow;
    } catch (e, st) {
      throw AppFailure(AppErrorKind.signInFailed, cause: e, stackTrace: st);
    }
  }

  /// "Öğren" akışındaki hesap oluşturma:
  /// - `true`: yeni hesap açıldı (`users/{uid}` oluşturuldu).
  /// - `false`: bu hesapla daha önce kayıt var (`Bu hesapla kayıt var` ekranı).
  Future<bool> signUpWithGoogle() async {
    final cred = await _authenticateWithGoogle();
    final uid = cred.user?.uid;
    if (uid == null) throw const AppFailure(AppErrorKind.signInFailed);

    final exists = await _cloudStore.hasAccount(uid);
    if (exists) return false;

    await _cloudStore.createAccountRecord(uid, destekDili: 'tr');
    return true;
  }

  /// "Zaten hesabım var" akışı:
  /// - `true`: kayıt bulundu, giriş tamam.
  /// - `false`: kayıt yok → o girişte oluşan boş Firebase hesabı silinir
  ///   (spec bölüm 22) ve `Bu hesapla kayıt bulunamadı` ekranı açılır.
  Future<bool> signInExistingWithGoogle() async {
    final cred = await _authenticateWithGoogle();
    final user = cred.user;
    if (user == null) throw const AppFailure(AppErrorKind.signInFailed);

    final exists = await _cloudStore.hasAccount(user.uid);
    if (!exists) {
      try {
        await user.delete();
      } catch (_) {
        await FirebaseAuth.instance.signOut();
      }
      return false;
    }
    return true;
  }

  Future<void> signOut() async {
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    if (isFirebaseConfigured) {
      await FirebaseAuth.instance.signOut();
    }
  }
}

final googleAuthServiceProvider = Provider<GoogleAuthService>(
  (ref) => GoogleAuthService(),
);
