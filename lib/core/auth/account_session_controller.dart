import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/database_providers.dart';
import '../error/app_failure.dart';
import '../sync/sync_service.dart';
import 'google_auth_service.dart';

/// Hesap açma, mevcut hesaba giriş, yerel ilerlemeyi hesaba birleştirme,
/// güvenli çıkış ve hesap silme orkestratörü (spec bölüm 18, 22, P15).
class AccountSessionController {
  AccountSessionController(this._ref);

  final Ref _ref;

  /// "Öğren" akışındaki Google ile hesap oluşturma:
  /// - `true`: yeni hesap açıldı, yerel ilerleme buluta ve `user_{uid}.db`'ye
  ///   aktarıldı, RevenueCat eşlendi.
  /// - `false`: bu Google hesabıyla zaten kayıt var (`Bu hesapla kayıt var`).
  Future<bool> signUpAndMerge() async {
    final auth = _ref.read(googleAuthServiceProvider);
    final created = await auth.signUpWithGoogle();
    if (!created) return false;

    final uid = auth.currentUser?.uid;
    if (uid == null) throw const AppFailure(AppErrorKind.signInFailed);

    await _activateAccountAndMergeLocal(uid);
    return true;
  }

  /// "Zaten hesabım var" akışı:
  /// - `true`: hesap bulundu, bulut verisi ve varsa yerel veri birleştirildi,
  ///   Firestore onayı alındıktan sonra `user_{uid}.db`'ye geçildi.
  /// - `false`: kayıt bulunamadı (boş Firebase hesabı silindi).
  Future<bool> signInExistingAndLoad() async {
    final auth = _ref.read(googleAuthServiceProvider);
    final found = await auth.signInExistingWithGoogle();
    if (!found) return false;

    final uid = auth.currentUser?.uid;
    if (uid == null) throw const AppFailure(AppErrorKind.signInFailed);

    await _activateAccountAndMergeLocal(uid);
    return true;
  }

  Future<void> _activateAccountAndMergeLocal(String uid) async {
    final manager = _ref.read(userDatabaseManagerProvider);
    final sync = _ref.read(syncServiceProvider);
    final currentDb = _ref.read(userDatabaseProvider);

    if (manager != null) {
      final accountOpen = await manager.openForUid(uid);
      try {
        final ok = await sync.mergeLocalIntoAccount(
          uid: uid,
          localDb: currentDb,
          accountDb: accountOpen.database,
        );
        if (!ok) {
          await accountOpen.database.close();
          throw const AppFailure(AppErrorKind.signInFailed);
        }
      } catch (e, st) {
        await accountOpen.database.close();
        if (e is AppFailure) rethrow;
        throw AppFailure(AppErrorKind.signInFailed, cause: e, stackTrace: st);
      }

      // Geçiş başarılı: aktif kullanıcı veritabanını hesap dosyasına çevir.
      _ref
          .read(activeUserDbOverrideProvider.notifier)
          .switchDatabase(accountOpen.database);
      _ref.read(activeAccountUidProvider.notifier).setUid(uid);

      // Eski hesapsız user_local.db kapatılıp temizlenir (veri hesaba taşındı).
      try {
        await currentDb.close();
        final localFile = manager.fileForUid(null);
        if (localFile.existsSync()) localFile.deleteSync();
      } catch (_) {}
    } else {
      // Bellek içi test modu: mevcut DB üzerinde eşitle.
      await sync.syncAccount(uid: uid, db: currentDb);
      _ref.read(activeAccountUidProvider.notifier).setUid(uid);
    }

    // RevenueCat'i Firebase uid ile eşle (spec bölüm 22, P15).
    try {
      await _ref.read(premiumServiceProvider).bindFirebaseUser(uid);
    } catch (_) {}

    _invalidateAllUserProviders();
  }

  /// Çıkış yap: önce kuyruk eşitlenir. Eşitlenmemiş olay kalırsa ve
  /// `force == false` ise hiçbir şey silinmez (`SignOutOutcome.blockedUnsynced`).
  Future<SignOutOutcome> signOut({bool force = false}) async {
    final uid = _ref.read(activeAccountUidProvider);
    if (uid == null) return SignOutOutcome.signedOut;

    final manager = _ref.read(userDatabaseManagerProvider);
    final sync = _ref.read(syncServiceProvider);
    final currentDb = _ref.read(userDatabaseProvider);

    if (manager != null) {
      final dbFile = manager.fileForUid(uid);
      final outcome = await sync.signOut(
        uid: uid,
        db: currentDb,
        dbFile: dbFile,
        force: force,
      );
      if (outcome == SignOutOutcome.blockedUnsynced) {
        return SignOutOutcome.blockedUnsynced;
      }

      final freshLocal = await manager.openForUid(null);
      _ref
          .read(activeUserDbOverrideProvider.notifier)
          .switchDatabase(freshLocal.database);
    } else {
      await sync.syncAccount(uid: uid, db: currentDb);
      final pending =
          await _ref.read(reviewRepositoryProvider).getPendingSyncQueue();
      if (pending.isNotEmpty && !force) {
        return SignOutOutcome.blockedUnsynced;
      }
    }

    await _ref.read(googleAuthServiceProvider).signOut();
    try {
      await _ref.read(revenueCatGatewayProvider).logOut();
    } catch (_) {}
    _ref.read(activeAccountUidProvider.notifier).setUid(null);
    _invalidateAllUserProviders();
    return SignOutOutcome.signedOut;
  }

  /// Hesabı kalıcı olarak sil (Firestore + Firebase Auth + yerel `user_{uid}.db`).
  Future<void> deleteAccount() async {
    final uid = _ref.read(activeAccountUidProvider);
    if (uid == null) return;

    final manager = _ref.read(userDatabaseManagerProvider);
    final sync = _ref.read(syncServiceProvider);
    final auth = _ref.read(googleAuthServiceProvider);
    final currentDb = _ref.read(userDatabaseProvider);

    if (manager != null) {
      final dbFile = manager.fileForUid(uid);
      await sync.deleteAccount(
        uid: uid,
        db: currentDb,
        dbFile: dbFile,
        deleteFirebaseUser: () async {
          await auth.currentUser?.delete();
        },
      );
      final freshLocal = await manager.openForUid(null);
      _ref
          .read(activeUserDbOverrideProvider.notifier)
          .switchDatabase(freshLocal.database);
    } else {
      await sync.cloud.deleteUserTree(uid);
    }

    await auth.signOut();
    try {
      await _ref.read(revenueCatGatewayProvider).logOut();
    } catch (_) {}
    _ref.read(activeAccountUidProvider.notifier).setUid(null);
    _invalidateAllUserProviders();
  }

  /// Öğrenilen kelime ilerlemesini ve tekrar geçmişini sıfırlar ("İlerlemeyi sil").
  /// Kendi eklenen kelime listeleri ve uygulama ayarları korunur.
  Future<void> resetProgress() async {
    final uid = _ref.read(activeAccountUidProvider);
    final currentDb = _ref.read(userDatabaseProvider);
    await currentDb.resetLearningProgress();
    if (uid != null) {
      try {
        await _ref.read(syncServiceProvider).cloud.deleteUserTree(uid);
      } catch (_) {}
    }
    _invalidateAllUserProviders();
  }

  void _invalidateAllUserProviders() {
    _ref
      ..invalidate(dailyQuotaProvider)
      ..invalidate(homeDashboardStatsProvider)
      ..invalidate(userListSummariesProvider)
      ..invalidate(allWordProgressMapProvider)
      ..invalidate(soundEnabledProvider)
      ..invalidate(reminderEnabledProvider)
      ..invalidate(reminderHourProvider)
      ..invalidate(preferredLevelProvider)
      ..invalidate(appLanguageProvider)
      ..invalidate(onboardingCompletedProvider);
  }
}

final accountSessionControllerProvider = Provider<AccountSessionController>(
  AccountSessionController.new,
);
