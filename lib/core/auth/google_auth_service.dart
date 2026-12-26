import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../database/database_providers.dart';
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

  Future<AuthCredential> _obtainGoogleCredential() async {
    if (!isFirebaseConfigured) {
      throw const AppFailure(AppErrorKind.signInFailed);
    }
    if (!_googleInitialized) {
      await GoogleSignIn.instance.initialize();
      _googleInitialized = true;
    }
    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const AppFailure(AppErrorKind.signInFailed);
    }
    return GoogleAuthProvider.credential(idToken: idToken);
  }

  Future<UserCredential> _authenticateWithGoogle() async {
    try {
      final cred = await _obtainGoogleCredential();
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
  /// - `false`: kayıt yok -> YALNIZCA bu giriş çağrısında yeni oluşmuş boş bir
  ///   Firebase Auth kaydıysa (`additionalUserInfo.isNewUser == true`) silinir;
  ///   daha önceden var olan Auth kaydıysa veri kaybı riskine karşı sadece
  ///   oturum kapatılır (Y10 düzeltmesi).
  Future<bool> signInExistingWithGoogle() async {
    final cred = await _authenticateWithGoogle();
    final user = cred.user;
    if (user == null) throw const AppFailure(AppErrorKind.signInFailed);

    final exists = await _cloudStore.hasAccount(user.uid);
    if (!exists) {
      final isBrandNewAuthUser = cred.additionalUserInfo?.isNewUser ?? false;
      if (isBrandNewAuthUser) {
        try {
          await user.delete();
        } catch (_) {
          await signOut();
        }
      } else {
        await signOut();
      }
      return false;
    }
    return true;
  }

  /// Hesap silmeden ÖNCE oturumun taze olduğunu doğrular; oturum eskiyse
  /// (`requires-recent-login` riski, >4 dk) Google kimlik doğrulamasını yeniler.
  /// Böylece Firestore verisi silindikten sonra Auth silmenin başarısız olması önlenir.
  Future<void> ensureFreshAuthForDeletion() async {
    final user = currentUser;
    if (user == null) return;

    final lastSignIn = user.metadata.lastSignInTime;
    final needsRefresh = lastSignIn == null ||
        DateTime.now().toUtc().difference(lastSignIn.toUtc()) >
            const Duration(minutes: 4);
    if (!needsRefresh) return;

    try {
      final cred = await _obtainGoogleCredential();
      await user.reauthenticateWithCredential(cred);
    } on AppFailure {
      rethrow;
    } catch (e, st) {
      throw AppFailure(AppErrorKind.signInFailed, cause: e, stackTrace: st);
    }
  }

  /// Firebase Auth kullanıcısını siler; `requires-recent-login` dönerse
  /// Google ile yeniden doğrulayıp bir kez daha dener.
  Future<void> deleteCurrentFirebaseUser() async {
    final user = currentUser;
    if (user == null) return;
    try {
      await user.delete();
    } on FirebaseAuthException catch (e, st) {
      if (e.code == 'requires-recent-login') {
        final cred = await _obtainGoogleCredential();
        await user.reauthenticateWithCredential(cred);
        await user.delete();
        return;
      }
      throw AppFailure(AppErrorKind.signInFailed, cause: e, stackTrace: st);
    }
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
  (ref) => GoogleAuthService(
    cloudStore: ref.watch(cloudSyncStoreProvider),
  ),
);
