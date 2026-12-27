import 'dart:async';
import 'dart:io';

import 'package:dillia/app/app.dart';
import 'package:dillia/core/analytics/analytics_service.dart';
import 'package:dillia/core/auth/account_session_controller.dart';
import 'package:dillia/core/auth/crashlytics_reporter.dart';
import 'package:dillia/core/auth/google_auth_service.dart';
import 'package:dillia/core/config/app_config.dart';
import 'package:dillia/core/config/app_config_provider.dart';
import 'package:dillia/core/database/content_database.dart';
import 'package:dillia/core/database/database_providers.dart';
import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/database/user_database_manager.dart';
import 'package:dillia/core/error/app_failure.dart';
import 'package:dillia/core/notifications/reminder_notification_service.dart';
import 'package:dillia/core/repositories/first_learning_repository.dart';
import 'package:dillia/core/repositories/review_repository.dart';
import 'package:dillia/core/repositories/settings_repository.dart';
import 'package:dillia/core/repositories/user_words_repository.dart';
import 'package:dillia/core/sync/sync_service.dart';
import 'package:dillia/core/theme/app_theme.dart';
import 'package:dillia/features/exercises/speech_service.dart';
import 'package:dillia/features/onboarding/onboarding_flow_screen.dart';
import 'package:dillia/l10n/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';

AppConfig _loadConfig() =>
    AppConfig.fromJsonString(File(AppConfig.assetPath).readAsStringSync());

class _NoSpeech implements SpeechRecognitionService {
  @override
  Future<SpeechStatus> checkAvailability() async => SpeechStatus.unavailable;

  @override
  Future<void> startListening({
    required void Function(String recognizedWords, bool finalResult) onResult,
    void Function()? onDone,
    void Function()? onError,
  }) async {}

  @override
  Future<void> stopListening() async {}
}

class _NoopReminderService extends PlatformReminderNotificationService {
  @override
  Future<ReminderSyncOutcome> syncWithSettings(
    SettingsRepository settings, {
    bool requestPermissionIfNeeded = false,
    String title = 'Dillia',
    String body = '',
  }) async =>
      ReminderSyncOutcome.scheduled;
}

/// Çevrimdışıyken yazmaları `unavailable` döndürmek yerine sunucu onayı
/// bekleyerek zaman aşımına düşüren ve hesap silme sırasını (`a -> b -> c`)
/// birebir kaydeden bulut deposu.
class _RealisticFirestoreFakeStore extends CloudSyncStore {
  _RealisticFirestoreFakeStore({
    this.writeTimeout = const Duration(milliseconds: 40),
  });

  final Duration writeTimeout;
  bool offline = false;
  String? failDuringDeleteCollection;

  final List<String> trace = [];
  final Map<String, Map<String, Object?>> userRoots = {};
  final Map<String, Map<String, Map<String, Object?>>> eventsByUid = {};
  final Map<String, Map<String, Map<String, Object?>>> wordsByUid = {};
  final Map<String, Map<String, Map<String, Object?>>> listsByUid = {};
  final Map<String, Map<String, Map<String, Object?>>> settingsByUid = {};

  int putEventAttempts = 0;

  Future<T> _simulateWrite<T>(FutureOr<T> Function() body) async {
    if (offline) {
      // Gerçek Firestore yazması gibi sunucu onayını bekler ve zaman aşımına düşer.
      return Completer<T>().future.timeout(writeTimeout);
    }
    return await body();
  }

  @override
  Future<void> verifyServerReachable(String uid) async {
    if (offline) {
      throw TimeoutException('Firestore server unreachable', writeTimeout);
    }
    trace.add('verify_online');
  }

  @override
  Future<bool> hasAccount(String uid) async {
    if (offline) {
      throw TimeoutException('hasAccount timeout', writeTimeout);
    }
    return userRoots.containsKey(uid);
  }

  @override
  Future<void> createAccountRecord(
    String uid, {
    required String destekDili,
  }) =>
      _simulateWrite(() {
        userRoots[uid] = {
          'olusturma_zamani': DateTime.now().toUtc().millisecondsSinceEpoch,
          'destek_dili': destekDili,
        };
      });

  @override
  Future<int> putEvent(String uid, Map<String, Object?> eventData) async {
    putEventAttempts++;
    return _simulateWrite(() {
      final id = eventData['olay_id'] as String;
      eventsByUid.putIfAbsent(uid, () => {})[id] = Map.of(eventData);
      return 0;
    });
  }

  @override
  Future<List<Map<String, Object?>>> fetchEvents(String uid) async {
    if (offline) throw TimeoutException('fetchEvents timeout', writeTimeout);
    return (eventsByUid[uid]?.values ?? const []).toList();
  }

  @override
  Future<void> putUserWord(String uid, Map<String, Object?> wordData) =>
      _simulateWrite(() {
        final id = wordData['id'] as String;
        wordsByUid.putIfAbsent(uid, () => {})[id] = Map.of(wordData);
      });

  @override
  Future<List<Map<String, Object?>>> fetchUserWords(String uid) async {
    if (offline) throw TimeoutException('fetchUserWords timeout', writeTimeout);
    return (wordsByUid[uid]?.values ?? const []).toList();
  }

  @override
  Future<void> putUserList(String uid, Map<String, Object?> listData) =>
      _simulateWrite(() {
        final id = listData['id'] as String;
        listsByUid.putIfAbsent(uid, () => {})[id] = Map.of(listData);
      });

  @override
  Future<List<Map<String, Object?>>> fetchUserLists(String uid) async {
    if (offline) throw TimeoutException('fetchUserLists timeout', writeTimeout);
    return (listsByUid[uid]?.values ?? const []).toList();
  }

  @override
  Future<void> putSetting(String uid, Map<String, Object?> settingData) =>
      _simulateWrite(() {
        final key = settingData['anahtar'] as String;
        settingsByUid.putIfAbsent(uid, () => {})[key] = Map.of(settingData);
      });

  @override
  Future<List<Map<String, Object?>>> fetchSettings(String uid) async {
    if (offline) throw TimeoutException('fetchSettings timeout', writeTimeout);
    return (settingsByUid[uid]?.values ?? const []).toList();
  }

  @override
  Future<void> deleteUserTree(String uid) async {
    // a. users/{uid} belgesinde sifirlama_aktif = true yap
    await _simulateWrite(() {
      trace.add('a:sifirlama_aktif=true');
      final root = userRoots.putIfAbsent(uid, () => {});
      root['sifirlama_aktif'] = true;
    });

    // b. olaylar, kelimeler, listeler, ayarlar belgelerini sil
    final collections = <String, Map<String, Map<String, Object?>>?>{
      'olaylar': eventsByUid[uid],
      'kelimeler': wordsByUid[uid],
      'listeler': listsByUid[uid],
      'ayarlar': settingsByUid[uid],
    };

    for (final entry in collections.entries) {
      if (failDuringDeleteCollection == entry.key) {
        throw TimeoutException(
          'Interrupted while deleting ${entry.key}',
          writeTimeout,
        );
      }
      await _simulateWrite(() {
        // firestore.rules kuralı: olaylar silinirken sifirlama_aktif == true olmalı!
        if (entry.key == 'olaylar') {
          expect(userRoots[uid]?['sifirlama_aktif'], isTrue);
        }
        trace.add('b:delete_${entry.key}');
        entry.value?.clear();
      });
    }
    eventsByUid.remove(uid);
    wordsByUid.remove(uid);
    listsByUid.remove(uid);
    settingsByUid.remove(uid);

    // c. users/{uid} kök belgesini sil
    await _simulateWrite(() {
      trace.add('c:delete_user_root');
      userRoots.remove(uid);
    });
  }
}

class _FakeGoogleAuthService extends GoogleAuthService {
  _FakeGoogleAuthService({required CloudSyncStore cloudStore})
      : super(cloudStore: cloudStore);

  String? fakeUid;
  int signOutCount = 0;

  @override
  Future<bool> signInExistingWithGoogle() async {
    fakeUid = 'uid_existing_1';
    return true;
  }

  @override
  Future<void> signOut({bool disconnect = false}) async {
    signOutCount++;
    fakeUid = null;
  }
}

class _DirectSignInSessionController extends AccountSessionController {
  _DirectSignInSessionController(super.ref, this._uidToActivate);

  final String _uidToActivate;

  @override
  Future<bool> signInExistingAndLoad() async {
    final manager = _refForTest.read(userDatabaseManagerProvider)!;
    final sync = _refForTest.read(syncServiceProvider);
    final currentDb = _refForTest.read(userDatabaseProvider);
    final config = _refForTest.read(appConfigProvider);

    final accountOpen = await manager.openForUid(_uidToActivate);
    await sync.mergeLocalIntoAccount(
      uid: _uidToActivate,
      localDb: currentDb,
      accountDb: accountOpen.database,
    );
    await SettingsRepository(accountOpen.database, config)
        .setOnboardingCompleted(true);
    _refForTest
        .read(activeUserDbOverrideProvider.notifier)
        .switchDatabase(accountOpen.database);
    _refForTest.read(activeAccountUidProvider.notifier).setUid(_uidToActivate);
    await currentDb.close();
    return true;
  }

  late Ref _refForTest;
}

void main() {
  final config = _loadConfig();

  group('1. Çevrimdışı Firestore yazma zaman aşımı ve sync_queue koruması', () {
    test(
        'Yazma sunucu onayı bekleyip zaman aşımına düştüğünde olaylar sync_queue\'da bekliyor kalır ve internet gelince eşitlenir',
        () async {
      final cloud = _RealisticFirestoreFakeStore(
        writeTimeout: const Duration(milliseconds: 35),
      );
      await cloud.createAccountRecord('uid_offline', destekDili: 'tr');
      final sync = SyncService(cloud: cloud, config: config);
      final db = UserDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await FirstLearningRepository(db, config).completeGroup(
        groupWordIds: const ['w0001', 'w0002', 'w0003'],
        kaynak: WordSource.sistem,
        cihazId: 'dev-1',
        nowLocal: DateTime(2026, 12, 26, 12),
      );

      // Çevrimdışıyken eşitlemeyi çalıştır: tek zaman aşımında kesilmeli,
      // tüm olaylar sync_queue içinde 'bekliyor' durumunda korunmalı.
      cloud.offline = true;
      final okOffline = await sync.syncAccount(uid: 'uid_offline', db: db);
      expect(okOffline, isFalse);

      final pendingOffline = await ReviewRepository(db).getPendingSyncQueue();
      expect(pendingOffline, hasLength(3));
      expect(
        pendingOffline.every((row) => row.durum == 'bekliyor'),
        isTrue,
      );

      // İnternet geldiğinde tüm bekleyen olaylar users/{uid}/olaylar altına yüklenir.
      cloud.offline = false;
      final okOnline = await sync.syncAccount(uid: 'uid_offline', db: db);
      expect(okOnline, isTrue);
      expect(await ReviewRepository(db).getPendingSyncQueue(), isEmpty);
      expect(cloud.eventsByUid['uid_offline'], hasLength(3));
    });
  });

  group('2. google_sign_in (7.2.0) canceled / ağ hatası / giriş hatası ayrımı',
      () {
    testWidgets(
        'Google giriş iptal edildiğinde (canceled) hata penceresi veya İnternet Yok ekranı açılmaz; gerçek ağ hatasında İnternet Yok açılır',
        (tester) async {
      Object? errorToThrow = const GoogleSignInCancelledException(
        code: GoogleSignInExceptionCode.canceled,
        description: 'User canceled or SHA config mismatch',
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark(),
            locale: const Locale('tr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: OnboardingFlowScreen(
              initialMode: OnboardingEntryMode.signIn,
              onComplete: () {},
              onGoogleSignIn: () async => throw errorToThrow!,
            ),
          ),
        ),
      );

      // 1. İptal durumunda: hata penceresi / snackbar / offline ekranı YOK, signIn ekranında kalır.
      await tester.tap(find.byKey(const Key('onboarding_google_signin')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('onboarding_signIn')), findsOneWidget);
      expect(find.byKey(const Key('onboarding_offlineAccount')), findsNothing);
      expect(find.byType(SnackBar), findsNothing);

      // 2. Ağ dışı giriş hatasında: İnternet Yok ekranı açılmaz, kısa hata mesajı gösterilir.
      errorToThrow = const AppFailure(AppErrorKind.signInFailed);
      await tester.tap(find.byKey(const Key('onboarding_google_signin')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('onboarding_signIn')), findsOneWidget);
      expect(find.byKey(const Key('onboarding_offlineAccount')), findsNothing);
      expect(find.byType(SnackBar), findsOneWidget);

      // 3. Gerçek çevrimdışı hatasında: İnternet Yok ekranı açılır.
      errorToThrow = const SocketException('No internet');
      await tester.tap(find.byKey(const Key('onboarding_google_signin')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('onboarding_offlineAccount')), findsOneWidget);
    });
  });

  group('3. Güvenli hesap silme sırası (reauth -> a -> b -> c -> d) ve tekrar deneme',
      () {
    test('İnternet yoksa hesap silme başlamaz (yeniden giriş ve a adımı çalışmaz)',
        () async {
      final tempDir = Directory.systemTemp.createTempSync('dillia_del_off_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final cloud = _RealisticFirestoreFakeStore();
      await cloud.createAccountRecord('uid_1', destekDili: 'tr');
      final sync = SyncService(cloud: cloud, config: config);
      final opened = await UserDatabaseManager(tempDir).openForUid('uid_1');
      addTearDown(() async {
        try {
          await opened.database.close();
        } catch (_) {}
      });

      var reauthCalled = false;
      var authDeleted = false;
      cloud.offline = true;

      await expectLater(
        () => sync.deleteAccount(
          uid: 'uid_1',
          db: opened.database,
          dbFile: opened.file,
          prepareAuthDeletion: () async => reauthCalled = true,
          deleteFirebaseUser: () async => authDeleted = true,
        ),
        throwsA(isA<TimeoutException>()),
      );

      expect(reauthCalled, isFalse);
      expect(authDeleted, isFalse);
      expect(cloud.trace, isEmpty);
      expect(cloud.userRoots.containsKey('uid_1'), isTrue);
      expect(opened.file.existsSync(), isTrue);
    });

    test(
        'Hesap silme sırası tam olarak verify_online -> reauth -> a -> b -> c -> d şeklinde çalışır ve yarıda kesilirse tekrar denenebilir',
        () async {
      final tempDir = Directory.systemTemp.createTempSync('dillia_del_retry_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final cloud = _RealisticFirestoreFakeStore();
      await cloud.createAccountRecord('uid_del', destekDili: 'tr');
      final sync = SyncService(cloud: cloud, config: config);
      final opened = await UserDatabaseManager(tempDir).openForUid('uid_del');

      await FirstLearningRepository(opened.database, config).completeGroup(
        groupWordIds: const ['w0001'],
        kaynak: WordSource.sistem,
        cihazId: 'dev-del',
        nowLocal: DateTime(2026, 12, 26, 14),
      );
      await UserWordsRepository(opened.database, config).addWord(
        en: 'anchor',
        tr: 'çapa',
      );
      await sync.syncAccount(uid: 'uid_del', db: opened.database);

      // 1. Deneme: 'kelimeler' silinirken ağ kesilsin (yarıda kesilme).
      cloud.trace.clear();
      cloud.failDuringDeleteCollection = 'kelimeler';
      var authDeleteCount = 0;

      await expectLater(
        () => sync.deleteAccount(
          uid: 'uid_del',
          db: opened.database,
          dbFile: opened.file,
          prepareAuthDeletion: () async => cloud.trace.add('reauth'),
          deleteFirebaseUser: () async {
            authDeleteCount++;
            cloud.trace.add('d:delete_auth_user');
          },
        ),
        throwsA(isA<TimeoutException>()),
      );

      // Kök belge ve Auth kullanıcısı henüz silinmedi, yerel dosya duruyor!
      expect(
        cloud.trace,
        [
          'verify_online',
          'reauth',
          'a:sifirlama_aktif=true',
          'b:delete_olaylar',
        ],
      );
      expect(authDeleteCount, 0);
      expect(cloud.userRoots.containsKey('uid_del'), isTrue);
      expect(opened.file.existsSync(), isTrue);

      // 2. Deneme: bağlantı düzeldiğinde tekrar çağrılır ve tam sırayla tamamlanır.
      cloud.trace.clear();
      cloud.failDuringDeleteCollection = null;

      await sync.deleteAccount(
        uid: 'uid_del',
        db: opened.database,
        dbFile: opened.file,
        prepareAuthDeletion: () async => cloud.trace.add('reauth'),
        deleteFirebaseUser: () async {
          authDeleteCount++;
          cloud.trace.add('d:delete_auth_user');
        },
      );

      expect(
        cloud.trace,
        [
          'verify_online',
          'reauth',
          'a:sifirlama_aktif=true',
          'b:delete_olaylar',
          'b:delete_kelimeler',
          'b:delete_listeler',
          'b:delete_ayarlar',
          'c:delete_user_root',
          'd:delete_auth_user',
        ],
      );
      expect(authDeleteCount, 1);
      expect(cloud.userRoots.containsKey('uid_del'), isFalse);
      expect(opened.file.existsSync(), isFalse);
    });
  });

  group('4. Onboarding giriş sonrası veritabanı geçişi ve Crashlytics/Analytics güvenliği',
      () {
    testWidgets(
        'Mevcut hesaba giriş yapıldığında user_{uid}.db geçişi karşılama ekranına sıfırlanmadan doğrudan Ana Sayfayı açar',
        (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('dillia_onb_race_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final contentDb =
          ContentDatabase.readOnlyFile(File('assets/content/content.db'));
      final manager = UserDatabaseManager(tempDir);
      final localFile = manager.prepareHealthyFileForUid(null);
      final cloud = _RealisticFirestoreFakeStore();
      await cloud.createAccountRecord('uid_existing_1', destekDili: 'tr');

      addTearDown(() async {
        await contentDb.close();
      });

      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          appSupportDirectoryProvider.overrideWithValue(tempDir),
          deviceIdProvider.overrideWithValue('dev-race-test'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          initialUserDatabaseFileProvider.overrideWithValue(localFile),
          cloudSyncStoreProvider.overrideWithValue(cloud),
          googleAuthServiceProvider.overrideWith(
            (ref) => _FakeGoogleAuthService(
              cloudStore: ref.watch(cloudSyncStoreProvider),
            ),
          ),
          accountSessionControllerProvider.overrideWith((ref) {
            final ctrl =
                _DirectSignInSessionController(ref, 'uid_existing_1');
            ctrl._refForTest = ref;
            return ctrl;
          }),
          speechServiceProvider.overrideWithValue(_NoSpeech()),
          reminderNotificationServiceProvider
              .overrideWithValue(_NoopReminderService()),
          requireOnboardingGateProvider.overrideWithValue(true),
          showSplashOnLaunchProvider.overrideWithValue(false),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const DilliaApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('onboarding_welcome')), findsOneWidget);
      await tester.tap(find.byKey(const Key('onboarding_existing_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('onboarding_signIn')), findsOneWidget);
      await tester.tap(find.byKey(const Key('onboarding_google_signin')));
      await tester.pumpAndSettle();

      // Karşılama ekranına düşmeden doğrudan Ana Sayfa açılmış olmalı!
      expect(find.byKey(const Key('screen_home')), findsOneWidget);
      expect(container.read(activeAccountUidProvider), 'uid_existing_1');
    });

    testWidgets(
        'Ana Sayfa uzerinden Profil ekranina gidip Oturumu Kapat dendiginde duraklatilmis (TickerMode=false) akislar kilitlenmeden ekran aninda kapanir',
        (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('dillia_signout_ui_');
      addTearDown(() {
        try {
          tempDir.deleteSync(recursive: true);
        } catch (_) {}
      });

      final contentDb =
          ContentDatabase.readOnlyFile(File('assets/content/content.db'));
      final manager = UserDatabaseManager(tempDir);
      final accountFile = manager.prepareHealthyFileForUid('uid_signout_ui');
      final cloud = _RealisticFirestoreFakeStore();
      await cloud.createAccountRecord('uid_signout_ui', destekDili: 'tr');
      final fakeAuth = _FakeGoogleAuthService(cloudStore: cloud)
        ..fakeUid = 'uid_signout_ui';

      addTearDown(() async {
        await contentDb.close();
      });

      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          appSupportDirectoryProvider.overrideWithValue(tempDir),
          deviceIdProvider.overrideWithValue('dev-signout-ui'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          initialUserDatabaseFileProvider.overrideWithValue(accountFile),
          cloudSyncStoreProvider.overrideWithValue(cloud),
          googleAuthServiceProvider.overrideWithValue(fakeAuth),
          speechServiceProvider.overrideWithValue(_NoSpeech()),
          reminderNotificationServiceProvider
              .overrideWithValue(_NoopReminderService()),
          requireOnboardingGateProvider.overrideWithValue(true),
          showSplashOnLaunchProvider.overrideWithValue(false),
        ],
      );
      container
          .read(activeAccountUidProvider.notifier)
          .setUid('uid_signout_ui');

      // Eşitleme sırasında internet olmasa bile (bekleyen olay yokken) çıkış anında tamamlanmalı!
      cloud.offline = true;

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const DilliaApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Ana sayfa açık ve tüm Drift StreamProvider akışları aktif.
      expect(find.byKey(const Key('screen_home')), findsOneWidget);
      expect(accountFile.existsSync(), isTrue);

      // 2. Profil ekranını aç (HomeScreen artık arka planda TickerMode=false ile paused!).
      await tester.tap(find.byKey(const Key('profile_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('screen_profile')), findsOneWidget);

      // 3. "Oturumu kapat" -> Onay sayfasında "Oturumu kapat" düğmesine bas.
      await tester.tap(find.byKey(const Key('profile_sign_out_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_sign_out_button')));
      await tester.pumpAndSettle();

      // 4. Ekran takılı kalmadan kapanmalı, karşılama ekranına dönmeli ve hesap DB dosyası silinmeli.
      expect(find.byKey(const Key('screen_profile')), findsNothing);
      expect(find.byKey(const Key('onboarding_welcome')), findsOneWidget);
      expect(container.read(activeAccountUidProvider), isNull);
      expect(fakeAuth.signOutCount, 1);
      expect(accountFile.existsSync(), isFalse);
    });

    test(
        'CrashlyticsErrorReporter kişisel veri sızdırmaz, iptal ve geçici çevrimdışı hatalarını filtreler; NoopAnalyticsService çevrimdışı güvenlidir',
        () async {
      expect(
        CrashlyticsErrorReporter.shouldSkipNonFatalReport(
          const GoogleSignInCancelledException(
            code: GoogleSignInExceptionCode.canceled,
          ),
        ),
        isTrue,
      );
      expect(
        CrashlyticsErrorReporter.shouldSkipNonFatalReport(
          const SocketException('offline'),
        ),
        isTrue,
      );
      expect(
        CrashlyticsErrorReporter.shouldSkipNonFatalReport(
          TimeoutException('write timeout'),
        ),
        isTrue,
      );

      final summary = CrashlyticsErrorReporter.safeErrorSummary(
        AppFailure(
          AppErrorKind.signInFailed,
          cause: FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
            message: 'secret@user.com gizli kelime icerigi',
          ),
        ),
      );
      expect(summary, contains('AppFailure(signInFailed'));
      expect(summary, contains('cloud_firestore/permission-denied'));
      expect(summary, isNot(contains('secret@user.com')));
      expect(summary, isNot(contains('gizli kelime')));

      const analytics = NoopAnalyticsService();
      await analytics.logSignUp();
      await analytics.logLogin();
      await analytics.logFirstLearningCompleted(source: 'sistem', wordCount: 5);
      await analytics.logReviewCompleted(source: 'kendi', wordCount: 8);
      await analytics.logCustomWordAdded(hasImage: true, hasAudio: false);
      await analytics.logCustomListCreated();
      await analytics.logSignOut();
    });
  });
}
