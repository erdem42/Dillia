import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics_service.dart';
import '../config/app_config_provider.dart';
import '../content_update/content_updater.dart';
import '../database/database_providers.dart';
import '../database/user_database.dart';
import '../error/app_failure.dart';
import '../error/error_reporter.dart';
import '../network/network_checker.dart';
import '../repositories/settings_repository.dart';
import '../sync/sync_coordinator.dart';
import '../sync/sync_service.dart';
import 'google_auth_service.dart';

/// Hesap açma, mevcut hesaba giriş, yerel ilerlemeyi hesaba birleştirme,
/// güvenli çıkış ve hesap silme orkestratörü (spec bölüm 18, 22, P15).
class AccountSessionController {
  AccountSessionController(this._ref);

  final Ref _ref;

  /// Bellek içi test modunda (`userDatabaseManagerProvider == null`) çevrimdışı
  /// çıkış yapıldığında korunmuş hesap veritabanları (misafir ve başka hesaplar
  /// bu veriyi göremez; aynı hesap tekrar giriş yaptığında buluta yüklenir).
  final Map<String, UserDatabase> _preservedInMemoryAccountDbs = {};

  ErrorReporter get _reporter => _ref.read(errorReporterProvider);
  AnalyticsService get _analytics => _ref.read(analyticsServiceProvider);

  /// "Öğren" akışındaki Google ile hesap oluşturma:
  /// - `true`: yeni hesap açıldı, yerel ilerleme buluta ve `user_{uid}.db`'ye
  ///   aktarıldı, RevenueCat eşlendi.
  /// - `false`: bu Google hesabıyla zaten kayıt var (`Bu hesapla kayıt var`).
  Future<bool> signUpAndMerge() async {
    final auth = _ref.read(googleAuthServiceProvider);
    final created = await auth.signUpWithGoogle();
    if (!created) return false;

    final uid = auth.currentUserProfile?.uid ?? auth.currentUser?.uid;
    if (uid == null) throw const AppFailure(AppErrorKind.signInFailed);

    await _activateAccountAndMergeLocal(uid);
    unawaited(_analytics.logSignUp());
    return true;
  }

  /// "Zaten hesabım var" akışı:
  /// - `true`: hesap bulundu, bulut verisi ve varsa yerel veri birleştirildi,
  ///   Firestore onayı alındıktan sonra `user_{uid}.db`'ye geçildi.
  /// - `false`: kayıt bulunamadı (yeni oluşan boş Firebase hesabı temizlendi).
  Future<bool> signInExistingAndLoad() async {
    final auth = _ref.read(googleAuthServiceProvider);
    final found = await auth.signInExistingWithGoogle();
    if (!found) return false;

    final uid = auth.currentUserProfile?.uid ?? auth.currentUser?.uid;
    if (uid == null) throw const AppFailure(AppErrorKind.signInFailed);

    await _activateAccountAndMergeLocal(uid);
    unawaited(_analytics.logLogin());
    return true;
  }

  Future<void> _activateAccountAndMergeLocal(String uid) async {
    final manager = _ref.read(userDatabaseManagerProvider);
    final sync = _ref.read(syncServiceProvider);
    final currentDb = _ref.read(userDatabaseProvider);
    final config = _ref.read(appConfigProvider);

    if (manager != null) {
      final accountOpen = await manager.openForUid(uid);
      try {
        final ok = await sync.mergeLocalIntoAccount(
          uid: uid,
          localDb: currentDb,
          accountDb: accountOpen.database,
        );
        if (!ok) {
          // Korunmuş user_{uid}.db varsa silmeden sadece bağlantıyı kapat!
          await accountOpen.database.closeForRemoval();
          await _ref.read(googleAuthServiceProvider).signOut();
          throw const AppFailure(AppErrorKind.signInFailed);
        }
        // Veritabanı geçişi sırasında _OnboardingGate'in karşılama ekranına
        // sıfırlanmaması için onboarding bayrağını geçişten ÖNCE işaretle.
        await SettingsRepository(accountOpen.database, config)
            .setOnboardingCompleted(true);
      } catch (e, st) {
        await accountOpen.database.closeForRemoval();
        await _ref.read(googleAuthServiceProvider).signOut();
        if (e is AppFailure) rethrow;
        if (GoogleAuthService.isNetworkOrOfflineError(e)) {
          throw AppFailure(
            AppErrorKind.noInternetWhileLearning,
            cause: e,
            stackTrace: st,
          );
        }
        throw AppFailure(AppErrorKind.signInFailed, cause: e, stackTrace: st);
      }

      // Geçiş başarılı: aktif kullanıcı veritabanını hesap dosyasına çevir.
      _ref
          .read(activeUserDbOverrideProvider.notifier)
          .switchDatabase(accountOpen.database);
      _ref.read(activeAccountUidProvider.notifier).setUid(uid);

      // Eski hesapsız user_local.db kilitlenmeden kapatılıp temizlenir.
      try {
        final localFile = manager.fileForUid(null);
        await currentDb.closeForRemoval(localFile);
      } catch (e, st) {
        _reporter.record(e, st);
      }
    } else {
      // Bellek içi test modu: korunmuş bir hesap DB'si varsa onu açıp birleştir.
      final preservedDb = _preservedInMemoryAccountDbs[uid];
      final targetDb = preservedDb ?? UserDatabase(NativeDatabase.memory());
      try {
        final ok = await sync.mergeLocalIntoAccount(
          uid: uid,
          localDb: currentDb,
          accountDb: targetDb,
        );
        if (!ok) {
          if (preservedDb == null) {
            await targetDb.closeForRemoval();
          }
          await _ref.read(googleAuthServiceProvider).signOut();
          throw const AppFailure(AppErrorKind.signInFailed);
        }
        await SettingsRepository(targetDb, config).setOnboardingCompleted(true);
      } catch (e, st) {
        if (preservedDb == null) {
          await targetDb.closeForRemoval();
        }
        await _ref.read(googleAuthServiceProvider).signOut();
        if (e is AppFailure) rethrow;
        if (GoogleAuthService.isNetworkOrOfflineError(e)) {
          throw AppFailure(
            AppErrorKind.noInternetWhileLearning,
            cause: e,
            stackTrace: st,
          );
        }
        throw AppFailure(AppErrorKind.signInFailed, cause: e, stackTrace: st);
      }

      _preservedInMemoryAccountDbs.remove(uid);
      _ref.read(activeUserDbOverrideProvider.notifier).switchDatabase(targetDb);
      _ref.read(activeAccountUidProvider.notifier).setUid(uid);
      if (!identical(currentDb, targetDb) &&
          !_preservedInMemoryAccountDbs.values.contains(currentDb)) {
        try {
          await currentDb.closeForRemoval();
        } catch (_) {}
      }
    }

    // RevenueCat'i Firebase uid ile eşle (spec bölüm 22, P15).
    unawaited(
      _ref.read(premiumServiceProvider).bindFirebaseUser(uid).catchError(
        (Object e, StackTrace st) {
          _reporter.record(e, st);
        },
      ),
    );

    // Buluttan gelen öğrenilmiş sistem kelimelerinin eksik medya paketlerini arka planda indir.
    final updater = _ref.read(contentUpdaterProvider);
    if (updater != null) {
      final activeDb = _ref.read(userDatabaseProvider);
      final checker = _ref.read(networkCheckerProvider);
      unawaited(
        updater
            .downloadMissingLearnedWordPackages(
              userDb: activeDb,
              networkChecker: checker,
            )
            .catchError((Object e, StackTrace st) {
          _reporter.record(e, st);
          return 0;
        }),
      );
    }
  }

  /// Çıkış yap: önce bekleyen yerel değişiklikler varsa buluta göndermeyi dener.
  /// - Tüm veriler gönderildiyse hesabın yerel veritabanı (`user_{uid}.db`) silinir
  ///   ve [SignOutOutcome.signedOut] döner.
  /// - Gönderilmemiş herhangi bir veri (kelime, liste, ayar, tekrar olayı veya
  ///   ilerleme sıfırlaması) varsa `user_{uid}.db` SİLİNMEZ; temiz misafir
  ///   veritabanına (`user_local.db`) geçilir (misafir veya başka hesap bu veriyi
  ///   görmez), aynı hesap tekrar giriş yaptığında buluta yüklenir ve
  ///   [SignOutOutcome.unsyncedKeptLocal] döner.
  Future<SignOutOutcome> signOut() async {
    final uid = _ref.read(activeAccountUidProvider);
    if (uid == null) return SignOutOutcome.signedOut;

    final manager = _ref.read(userDatabaseManagerProvider);
    final sync = _ref.read(syncServiceProvider);
    final coordinator = _ref.read(syncCoordinatorProvider);
    final checker = _ref.read(networkCheckerProvider);
    final currentDb = _ref.read(userDatabaseProvider);
    final config = _ref.read(appConfigProvider);

    final outcome = await coordinator.runPaused(() async {
      final prepOutcome = await sync.prepareSignOut(
        uid: uid,
        db: currentDb,
        networkChecker: checker,
      );

      // Çıkış sırasında görsel tema/ses sıçraması olmaması için kişisel olmayan
      // cihaz görünüm tercihlerini ve varsa henüz gönderilmemiş geri bildirim
      // kuyruğunu yeni yerel veritabanına taşı.
      final prevSettings = SettingsRepository(currentDb, config);
      final preservedPreset = await prevSettings.getThemePreset();
      final preservedSound = await prevSettings.isSoundEnabled();
      final pendingFeedbacks = await prevSettings.getPendingFeedbackQueue();

      if (manager != null) {
        final dbFile = manager.fileForUid(uid);
        final signOutFuture = _ref.read(googleAuthServiceProvider).signOut();
        final openLocalFuture = manager.openForUid(null);
        await signOutFuture;
        final freshLocal = await openLocalFuture;

        final freshSettings = SettingsRepository(freshLocal.database, config);
        await freshSettings.setThemePreset(preservedPreset);
        await freshSettings.setSoundEnabled(preservedSound);
        for (final fb in pendingFeedbacks) {
          await freshSettings.enqueuePendingFeedback(fb);
        }

        // Önce sağlayıcıları temiz misafir DB'ye ve hesapsız duruma geçir.
        _ref.read(activeAccountUidProvider.notifier).setUid(null);
        _ref
            .read(activeUserDbOverrideProvider.notifier)
            .switchDatabase(freshLocal.database);

        if (prepOutcome == SignOutOutcome.unsyncedKeptLocal) {
          // Gönderilmemiş veri var: bağlantıyı kapat ama user_{uid}.db dosyasını SİLME!
          await currentDb.closeForRemoval();
        } else {
          await currentDb.closeForRemoval(dbFile);
        }
      } else {
        await _ref.read(googleAuthServiceProvider).signOut();
        final freshMemoryDb = UserDatabase(NativeDatabase.memory());
        final freshSettings = SettingsRepository(freshMemoryDb, config);
        await freshSettings.setThemePreset(preservedPreset);
        await freshSettings.setSoundEnabled(preservedSound);
        for (final fb in pendingFeedbacks) {
          await freshSettings.enqueuePendingFeedback(fb);
        }

        if (prepOutcome == SignOutOutcome.unsyncedKeptLocal) {
          _preservedInMemoryAccountDbs[uid] = currentDb;
        }
        _ref.read(activeAccountUidProvider.notifier).setUid(null);
        _ref
            .read(activeUserDbOverrideProvider.notifier)
            .switchDatabase(freshMemoryDb);
      }

      return prepOutcome;
    });

    // Kuyrukta bekleyen geri bildirim taşındıysa yeni misafir oturumunda zamanlayıcıyı kur.
    final activeSettings = _ref.read(settingsRepositoryProvider);
    if ((await activeSettings.getPendingFeedbackQueue()).isNotEmpty) {
      coordinator.scheduleFeedbackRetry();
    }

    unawaited(
      _ref.read(premiumServiceProvider).unbindUser().catchError(
        (Object e, StackTrace st) {
          _reporter.record(e, st);
        },
      ),
    );
    unawaited(_analytics.logSignOut());
    return outcome;
  }

  /// Hesabı kalıcı olarak sil:
  /// - İnternet yoksa silme hiç başlamaz (`verifyServerReachable`).
  /// - Yeniden giriş gerekiyorsa `a` adımından ÖNCE istenir (`ensureFreshAuthForDeletion`).
  /// - `a.` `users/{uid}` belgesinde `sifirlama_aktif = true`
  /// - `b.` `olaylar`, `kelimeler`, `listeler`, `ayarlar` belgelerini sil
  /// - `c.` `users/{uid}` kök belgesini sil
  /// - `d.` Firebase Auth hesabını sil
  /// Yarıda kesilirse yerel veri silinmez ve tekrar denenebilir.
  Future<void> deleteAccount() async {
    final uid = _ref.read(activeAccountUidProvider);
    if (uid == null) return;

    final manager = _ref.read(userDatabaseManagerProvider);
    final sync = _ref.read(syncServiceProvider);
    final auth = _ref.read(googleAuthServiceProvider);
    final coordinator = _ref.read(syncCoordinatorProvider);
    final currentDb = _ref.read(userDatabaseProvider);

    try {
      await coordinator.runPaused(() async {
        if (manager != null) {
          final dbFile = manager.fileForUid(uid);
          await sync.deleteAccount(
            uid: uid,
            db: currentDb,
            dbFile: dbFile,
            prepareAuthDeletion: auth.ensureFreshAuthForDeletion,
            deleteFirebaseUser: auth.deleteCurrentFirebaseUser,
            removeLocalDatabase: false,
          );
          final freshLocal = await manager.openForUid(null);
          _ref.read(activeAccountUidProvider.notifier).setUid(null);
          _ref
              .read(activeUserDbOverrideProvider.notifier)
              .switchDatabase(freshLocal.database);
          await currentDb.closeForRemoval(dbFile);
        } else {
          await sync.cloud.verifyServerReachable(uid);
          await auth.ensureFreshAuthForDeletion();
          await sync.cloud.deleteUserTree(uid);
          await auth.deleteCurrentFirebaseUser();
          _preservedInMemoryAccountDbs.remove(uid);
          _ref.read(activeAccountUidProvider.notifier).setUid(null);
        }
      });
    } on GoogleSignInCancelledException {
      rethrow;
    } on AppFailure {
      rethrow;
    } catch (e, st) {
      _reporter.record(e, st);
      if (GoogleAuthService.isNetworkOrOfflineError(e)) {
        throw AppFailure(
          AppErrorKind.noInternetWhileLearning,
          cause: e,
          stackTrace: st,
        );
      }
      throw AppFailure(AppErrorKind.signInFailed, cause: e, stackTrace: st);
    }

    await auth.signOut(disconnect: true);
    unawaited(
      _ref.read(premiumServiceProvider).unbindUser().catchError(
        (Object e, StackTrace st) {
          _reporter.record(e, st);
        },
      ),
    );
    unawaited(_analytics.logAccountDeleted());
  }

  /// Öğrenilen kelime ilerlemesini ve tekrar geçmişini sıfırlar ("İlerlemeyi sil").
  /// Kendi eklenen kelime listeleri, uygulama ayarları ve kullanıcı hesabı korunur.
  Future<void> resetProgress() async {
    final uid = _ref.read(activeAccountUidProvider);
    final currentDb = _ref.read(userDatabaseProvider);
    await _ref.read(syncServiceProvider).resetProgress(
          db: currentDb,
          uid: uid,
        );
    unawaited(_analytics.logProgressReset());
  }
}

final accountSessionControllerProvider = Provider<AccountSessionController>(
  AccountSessionController.new,
);
