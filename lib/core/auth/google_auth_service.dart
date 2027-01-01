import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../config/app_environment.dart';
import '../database/database_providers.dart';
import '../error/app_failure.dart';
import '../network/network_checker.dart';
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

/// Kullanıcının Google hesap seçiciyi iptal ettiğini (veya Android Credential
/// Manager'ın `canceled` / `interrupted` döndürdüğünü) belirten özel istisna.
/// Arayüzde hata penceresi açılmaz; debug modda ayrıntısı konsola yazılır.
class GoogleSignInCancelledException implements Exception {
  const GoogleSignInCancelledException({
    required this.code,
    this.description,
    this.details,
  });

  final GoogleSignInExceptionCode code;
  final String? description;
  final Object? details;

  @override
  String toString() =>
      'GoogleSignInCancelledException(code: ${code.name}, description: $description)';
}

/// Sadece Google ile giriş (`google_sign_in` 7.2.0, spec bölüm 2, 11, 22).
/// Firebase anonim hesap ve e-posta/parola girişi yoktur.
class GoogleAuthService {
  GoogleAuthService({
    CloudSyncStore? cloudStore,
    NetworkChecker? networkChecker,
    Future<UserCredential> Function()? authenticateWithGoogleOverride,
    String? clientId,
    String? serverClientId,
  })  : _cloudStore = cloudStore ?? FirestoreCloudSyncStore(),
        _networkChecker = networkChecker ?? const DefaultNetworkChecker(),
        _authenticateOverride = authenticateWithGoogleOverride,
        _clientId = (clientId != null && clientId.trim().isNotEmpty)
            ? clientId.trim()
            : null,
        _serverClientId =
            (serverClientId != null && serverClientId.trim().isNotEmpty)
                ? serverClientId.trim()
                : null;

  final CloudSyncStore _cloudStore;
  final NetworkChecker _networkChecker;
  final Future<UserCredential> Function()? _authenticateOverride;
  final String? _clientId;
  final String? _serverClientId;

  /// `google_sign_in` 7.x kuralı: `GoogleSignIn.instance.initialize` uygulama
  /// ömrü boyunca yalnızca bir kez çağrılmalı ve diğer tüm çağrılardan
  /// (`authenticate`, `signOut`, `disconnect`) önce tamamlanması beklenmelidir.
  static Future<void>? _googleInitFuture;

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

  /// Hatanın çevrimdışı / ağ kaynaklı olup olmadığını belirler.
  static bool isNetworkOrOfflineError(Object error) {
    if (error is AppFailure) {
      if (error.kind == AppErrorKind.noInternetWhileLearning) return true;
      final cause = error.cause;
      return cause != null && isNetworkOrOfflineError(cause);
    }
    if (error is SocketException ||
        error is TimeoutException ||
        error is HttpException ||
        error is HandshakeException ||
        error is TlsException ||
        error is WebSocketException) {
      return true;
    }
    if (error is FirebaseAuthException) {
      return error.code == 'network-request-failed';
    }
    if (error is FirebaseException) {
      return error.code == 'unavailable' ||
          error.code == 'network-request-failed' ||
          error.code == 'deadline-exceeded';
    }
    return false;
  }

  Future<void> _ensureGoogleInitialized() async {
    final existing = _googleInitFuture;
    if (existing != null) {
      await existing;
      return;
    }
    final future = GoogleSignIn.instance.initialize(
      clientId: _clientId,
      serverClientId: _serverClientId,
    );
    _googleInitFuture = future;
    try {
      await future;
    } catch (_) {
      _googleInitFuture = null;
      rethrow;
    }
  }

  /// Giriş ekranı açıldığında Google Credential Manager / Play Services'ı arka
  /// planda ısıtarak butona basıldığı an hesap seçicinin gecikmesiz açılmasını sağlar.
  Future<void> warmUp() async {
    if (!isFirebaseConfigured) return;
    try {
      await _ensureGoogleInitialized();
    } catch (_) {}
  }

  Future<AuthCredential> _obtainGoogleCredential() async {
    if (!isFirebaseConfigured) {
      throw const AppFailure(AppErrorKind.signInFailed);
    }
    try {
      await _ensureGoogleInitialized();
      if (!GoogleSignIn.instance.supportsAuthenticate()) {
        if (kDebugMode) {
          debugPrint('[Dillia GoogleSignIn] Bu platformda authenticate desteklenmiyor.');
        }
        throw const AppFailure(AppErrorKind.signInFailed);
      }

      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        if (kDebugMode) {
          debugPrint('[Dillia GoogleSignIn] Google idToken boş döndü.');
        }
        throw const AppFailure(AppErrorKind.signInFailed);
      }
      return GoogleAuthProvider.credential(idToken: idToken);
    } on GoogleSignInException catch (e, st) {
      // Android Credential Manager yanlış SHA-1 veya OAuth istemci hatasını da
      // "canceled" olarak döndürebilir; iptalde kullanıcıya hata penceresi
      // gösterilmez ancak debug modda kod ve açıklama mutlaka loglanır.
      if (kDebugMode) {
        debugPrint(
          '[Dillia GoogleSignIn] code=${e.code.name}, '
          'description=${e.description}, details=${e.details}',
        );
      }
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        throw GoogleSignInCancelledException(
          code: e.code,
          description: e.description,
          details: e.details,
        );
      }
      if (isNetworkOrOfflineError(e)) {
        throw AppFailure(
          AppErrorKind.noInternetWhileLearning,
          cause: e,
          stackTrace: st,
        );
      }
      throw AppFailure(AppErrorKind.signInFailed, cause: e, stackTrace: st);
    } on GoogleSignInCancelledException {
      rethrow;
    } on AppFailure {
      rethrow;
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('[Dillia GoogleSignIn] Beklenmeyen hata (${e.runtimeType}): $e');
      }
      if (isNetworkOrOfflineError(e)) {
        throw AppFailure(
          AppErrorKind.noInternetWhileLearning,
          cause: e,
          stackTrace: st,
        );
      }
      throw AppFailure(AppErrorKind.signInFailed, cause: e, stackTrace: st);
    }
  }

  /// Google hesap seçme penceresini açmadan ÖNCE internet bağlantısını doğrular;
  /// internet yoksa Google penceresi hiç açılmadan çevrimdışı uyarısı fırlatır.
  Future<void> _ensureOnlineBeforeGooglePicker() async {
    final hasInternet = await _networkChecker.hasInternetAccess();
    if (!hasInternet) {
      throw const AppFailure(AppErrorKind.noInternetWhileLearning);
    }
  }

  Future<UserCredential> _authenticateWithGoogle() async {
    await _ensureOnlineBeforeGooglePicker();
    final override = _authenticateOverride;
    if (override != null) {
      return override();
    }
    try {
      final cred = await _obtainGoogleCredential();
      return await FirebaseAuth.instance.signInWithCredential(cred);
    } on GoogleSignInCancelledException {
      rethrow;
    } on AppFailure {
      rethrow;
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('[Dillia FirebaseAuth] Giriş hatası (${e.runtimeType}): $e');
      }
      if (isNetworkOrOfflineError(e)) {
        throw AppFailure(
          AppErrorKind.noInternetWhileLearning,
          cause: e,
          stackTrace: st,
        );
      }
      throw AppFailure(AppErrorKind.signInFailed, cause: e, stackTrace: st);
    }
  }

  /// "Öğren" akışındaki hesap oluşturma:
  /// - `true`: yeni hesap açıldı (`users/{uid}` oluşturuldu).
  /// - `false`: bu hesapla daha önce kayıt var (`Bu hesapla kayıt var` ekranı).
  Future<bool> signUpWithGoogle() async {
    final cred = await _authenticateWithGoogle();
    final user = cred.user;
    final uid = user?.uid;
    if (user == null || uid == null) {
      throw const AppFailure(AppErrorKind.signInFailed);
    }

    try {
      final exists = await _cloudStore.hasAccount(uid);
      if (exists) {
        // Yarım kalmış Auth oturumu bırakma; kullanıcı "Giriş yap" veya
        // "Başka hesap seç" dediğinde temiz durumdan devam etsin.
        await signOut();
        return false;
      }

      await _cloudStore.createAccountRecord(uid, destekDili: 'tr');
      return true;
    } catch (e, st) {
      final isBrandNewAuthUser = cred.additionalUserInfo?.isNewUser ?? false;
      if (isBrandNewAuthUser) {
        try {
          await user.delete();
        } catch (_) {}
      }
      await signOut();
      if (e is AppFailure) rethrow;
      if (isNetworkOrOfflineError(e)) {
        throw AppFailure(
          AppErrorKind.noInternetWhileLearning,
          cause: e,
          stackTrace: st,
        );
      }
      throw AppFailure(AppErrorKind.signInFailed, cause: e, stackTrace: st);
    }
  }

  /// "Zaten hesabım var" akışı:
  /// - `true`: kayıt bulundu, giriş tamam.
  /// - `false`: kayıt yok -> YALNIZCA bu giriş çağrısında yeni oluşmuş boş bir
  ///   Firebase Auth kaydıysa (`additionalUserInfo.isNewUser == true`) silinir;
  ///   daha önceden var olan Auth kaydıysa veri kaybı riskine karşı sadece
  ///   oturum kapatılır.
  Future<bool> signInExistingWithGoogle() async {
    final cred = await _authenticateWithGoogle();
    final user = cred.user;
    if (user == null) throw const AppFailure(AppErrorKind.signInFailed);

    final bool exists;
    try {
      exists = await _cloudStore.hasAccount(user.uid);
    } catch (e, st) {
      await signOut();
      if (e is AppFailure) rethrow;
      if (isNetworkOrOfflineError(e)) {
        throw AppFailure(
          AppErrorKind.noInternetWhileLearning,
          cause: e,
          stackTrace: st,
        );
      }
      throw AppFailure(AppErrorKind.signInFailed, cause: e, stackTrace: st);
    }

    if (!exists) {
      final isBrandNewAuthUser = cred.additionalUserInfo?.isNewUser ?? false;
      if (isBrandNewAuthUser) {
        try {
          await user.delete();
        } catch (_) {}
      }
      await signOut();
      return false;
    }
    return true;
  }

  /// Hesap silmeden ÖNCE (`a` adımından önce) oturumun taze olduğunu doğrular;
  /// oturum eskiyse (`requires-recent-login` riski, >4 dk) Google kimlik
  /// doğrulamasını yeniler.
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
    } on GoogleSignInCancelledException {
      rethrow;
    } on AppFailure {
      rethrow;
    } catch (e, st) {
      if (isNetworkOrOfflineError(e)) {
        throw AppFailure(
          AppErrorKind.noInternetWhileLearning,
          cause: e,
          stackTrace: st,
        );
      }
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
      if (isNetworkOrOfflineError(e)) {
        throw AppFailure(
          AppErrorKind.noInternetWhileLearning,
          cause: e,
          stackTrace: st,
        );
      }
      throw AppFailure(AppErrorKind.signInFailed, cause: e, stackTrace: st);
    }
  }

  static const Duration _signOutTimeout = Duration(milliseconds: 2500);

  Future<void> signOut({bool disconnect = false}) async {
    Future<void> signOutGoogle() async {
      try {
        await _ensureGoogleInitialized().timeout(_signOutTimeout);
        if (disconnect) {
          try {
            await GoogleSignIn.instance.disconnect().timeout(_signOutTimeout);
          } catch (_) {
            await GoogleSignIn.instance.signOut().timeout(_signOutTimeout);
          }
        } else {
          await GoogleSignIn.instance.signOut().timeout(_signOutTimeout);
        }
      } catch (_) {}
    }

    Future<void> signOutFirebase() async {
      if (!isFirebaseConfigured) return;
      try {
        await FirebaseAuth.instance.signOut().timeout(_signOutTimeout);
      } catch (_) {}
    }

    await Future.wait<void>([
      signOutGoogle(),
      signOutFirebase(),
    ]);
  }
}

final googleAuthServiceProvider = Provider<GoogleAuthService>((ref) {
  final env = ref.watch(appEnvironmentProvider);
  return GoogleAuthService(
    cloudStore: ref.watch(cloudSyncStoreProvider),
    networkChecker: ref.watch(networkCheckerProvider),
    clientId: env.googleClientId,
    serverClientId: env.googleServerClientId,
  );
});
