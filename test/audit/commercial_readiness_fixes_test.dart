import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dillia/core/config/app_config.dart';
import 'package:dillia/core/config/app_config_provider.dart';
import 'package:dillia/core/config/app_environment.dart';
import 'package:dillia/core/content_update/content_manifest.dart';
import 'package:dillia/core/content_update/content_updater.dart';
import 'package:dillia/core/content_update/zip_extractor.dart';
import 'package:dillia/core/database/content_database.dart';
import 'package:dillia/core/database/content_database_loader.dart';
import 'package:dillia/core/database/database_providers.dart';
import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/entitlements/entitlement_status_source.dart';
import 'package:dillia/core/entitlements/entitlements.dart';
import 'package:dillia/core/entitlements/entitlements_provider.dart';
import 'package:dillia/core/error/app_failure.dart';
import 'package:dillia/core/error/error_reporter.dart';
import 'package:dillia/core/error/global_error_handler.dart';
import 'package:dillia/core/learning/distractor_picker.dart';
import 'package:dillia/core/learning/first_learning_session.dart';
import 'package:dillia/core/learning/review_session.dart';
import 'package:dillia/core/learning/word_state.dart';
import 'package:dillia/core/notifications/reminder_notification_service.dart';
import 'package:dillia/core/platform/system_settings_launcher.dart';
import 'package:dillia/core/quota/daily_quota_calculator.dart';
import 'package:dillia/core/quota/local_day.dart';
import 'package:dillia/core/repositories/first_learning_repository.dart';
import 'package:dillia/core/repositories/review_repository.dart';
import 'package:dillia/core/repositories/review_session_repository.dart';
import 'package:dillia/core/repositories/settings_repository.dart';
import 'package:dillia/core/repositories/user_words_repository.dart';
import 'package:dillia/core/sync/sync_coordinator.dart';
import 'package:dillia/core/sync/sync_service.dart';
import 'package:dillia/core/theme/app_theme.dart';
import 'package:dillia/features/add_word/add_word_screen.dart';
import 'package:dillia/features/exercises/matching_screen.dart';
import 'package:dillia/features/exercises/sentence_build_screen.dart';
import 'package:dillia/features/exercises/speech_service.dart';
import 'package:dillia/features/home/home_screen.dart';
import 'package:dillia/features/monetization/paywall_screen.dart';
import 'package:dillia/features/profile/profile_screen.dart';
import 'package:dillia/features/review/review_session_screen.dart';
import 'package:dillia/features/word_selection/pronunciation_player.dart';
import 'package:dillia/features/word_selection/word_selection_screen.dart';
import 'package:dillia/l10n/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

AppConfig _loadConfig() =>
    AppConfig.fromJsonString(File(AppConfig.assetPath).readAsStringSync());

class _CountingErrorReporter implements ErrorReporter {
  int fatalCount = 0;
  int nonFatalCount = 0;

  @override
  void record(Object error, StackTrace? stackTrace, {bool fatal = false}) {
    if (fatal) {
      fatalCount++;
    } else {
      nonFatalCount++;
    }
  }
}

class _SilentPlayer extends PronunciationPlayer {
  @override
  Future<void> speakEnglish(String text) async {}
}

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

class _ResetAwareCloudStore extends CloudSyncStore {
  final Set<String> accounts = {};
  final Map<String, Map<String, Map<String, Object?>>> eventsByUid = {};
  final Map<String, Map<String, Map<String, Object?>>> wordsByUid = {};
  final Map<String, Map<String, Map<String, Object?>>> listsByUid = {};
  final Map<String, int> resetAtByUid = {};
  bool offline = false;
  int syncPutCalls = 0;

  @override
  Future<bool> hasAccount(String uid) async => accounts.contains(uid);

  @override
  Future<void> createAccountRecord(
    String uid, {
    required String destekDili,
  }) async {
    accounts.add(uid);
  }

  @override
  Future<int> putEvent(String uid, Map<String, Object?> eventData) async {
    if (offline) throw const SocketException('offline');
    syncPutCalls++;
    final id = eventData['olay_id'] as String;
    final existing = eventsByUid[uid]?[id];
    if (existing != null) {
      return existing['sunucu_zamani'] as int;
    }
    final serverMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    eventsByUid.putIfAbsent(uid, () => {})[id] = {
      ...eventData,
      'sunucu_zamani': serverMs,
    };
    return serverMs;
  }

  @override
  Future<List<Map<String, Object?>>> fetchEvents(String uid) async {
    if (offline) throw const SocketException('offline');
    return (eventsByUid[uid]?.values ?? const []).toList();
  }

  @override
  Future<void> putUserWord(String uid, Map<String, Object?> wordData) async {
    if (offline) throw const SocketException('offline');
    final id = wordData['id'] as String;
    wordsByUid.putIfAbsent(uid, () => {})[id] = Map.of(wordData);
  }

  @override
  Future<List<Map<String, Object?>>> fetchUserWords(String uid) async {
    if (offline) throw const SocketException('offline');
    return (wordsByUid[uid]?.values ?? const []).toList();
  }

  @override
  Future<void> putUserList(String uid, Map<String, Object?> listData) async {
    if (offline) throw const SocketException('offline');
    final id = listData['id'] as String;
    listsByUid.putIfAbsent(uid, () => {})[id] = Map.of(listData);
  }

  @override
  Future<List<Map<String, Object?>>> fetchUserLists(String uid) async {
    if (offline) throw const SocketException('offline');
    return (listsByUid[uid]?.values ?? const []).toList();
  }

  @override
  Future<void> resetCloudProgress(
    String uid, {
    required int resetAtMs,
  }) async {
    if (offline) throw const SocketException('offline');
    resetAtByUid[uid] = resetAtMs;
    eventsByUid[uid]?.clear();
  }

  @override
  Future<int?> fetchProgressResetTimestamp(String uid) async {
    if (offline) throw const SocketException('offline');
    return resetAtByUid[uid];
  }

  @override
  Future<void> deleteUserTree(String uid) async {
    if (offline) throw const SocketException('offline');
    accounts.remove(uid);
    eventsByUid.remove(uid);
    wordsByUid.remove(uid);
    listsByUid.remove(uid);
    resetAtByUid.remove(uid);
  }
}

class _InMemoryRemote implements ContentRemoteClient {
  String manifestJson = '';
  Map<String, Uint8List> files = {};

  @override
  Future<String> fetchManifestJson() async => manifestJson;

  @override
  Future<Uint8List> downloadArtifact(String fileName) async {
    final data = files[fileName];
    if (data == null) throw HttpException('404 $fileName');
    return data;
  }
}

class _FakeAssetBundle extends CachingAssetBundle {
  _FakeAssetBundle(this.bytes);

  Uint8List bytes;

  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(bytes);
}

void main() {
  final config = _loadConfig();

  group('K1 - Prod ortamında sahte (mock) abonelik ve test reklamı engeli', () {
    const prodEnv = AppEnvironment(
      environment: BuildEnvironment.prod,
      r2BaseUrl: 'https://content.dillia.app',
      revenueCatAndroidApiKey: '',
      revenueCatIosApiKey: '',
      admobRewardedAndroidId: AppEnvironment.googleTestRewardedAndroid,
      admobRewardedIosId: AppEnvironment.googleTestRewardedIos,
      privacyPolicyUrl: 'https://dillia.web.app/gizlilik',
      termsOfUseUrl: 'https://dillia.web.app/kullanim-kosullari',
      kvkkUrl: 'https://dillia.web.app/kvkk',
      accountDeletionWebUrl: 'https://dillia.web.app/hesap-sil',
      supportEmail: 'yuksekstudio@gmail.com',
      storePackageId: 'com.dillia.app',
      appStoreAppId: '',
    );

    test(
        'Prod ortamında RevenueCatEntitlementStatusSource seçilir, mock kilitlidir ve Google test reklam birimi reddedilir',
        () async {
      expect(prodEnv.isProduction, isTrue);
      expect(prodEnv.allowDebugMocks, isFalse);
      expect(prodEnv.activeRewardedAdUnitId, isNull);

      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(userDb.close);

      final container = ProviderContainer.test(
        overrides: [
          appEnvironmentProvider.overrideWithValue(prodEnv),
          appConfigProvider.overrideWithValue(
            config.copyWith(monetizationEnabled: true),
          ),
          dbProvider.overrideWithValue(userDb),
        ],
      );

      final source = container.read(entitlementStatusSourceProvider);
      expect(source, isA<RevenueCatEntitlementStatusSource>());
      await expectLater(
        () => source.setSubscriptionActive(true),
        throwsA(isA<UnsupportedError>()),
      );
    });

    testWidgets(
        'Prod ortamında Paywall ve Profil ekranlarında mock düğmeleri gizlenir; yasal belgeler çevrimdışı açılır',
        (tester) async {
      final contentDb =
          ContentDatabase.readOnlyFile(File('assets/content/content.db'));
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await contentDb.close();
        await userDb.close();
      });

      final container = ProviderContainer.test(
        overrides: [
          appEnvironmentProvider.overrideWithValue(prodEnv),
          appConfigProvider.overrideWithValue(
            config.copyWith(monetizationEnabled: true),
          ),
          deviceIdProvider.overrideWithValue('dev-prod-check'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          dbProvider.overrideWithValue(userDb),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
          speechServiceProvider.overrideWithValue(_NoSpeech()),
        ],
      );

      // 1. Paywall: mock düğmesi yok, gerçek satın alma + yasal metinler var.
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark(),
            locale: const Locale('tr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: const PaywallScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('paywall_mock_unlock_button')), findsNothing);
      expect(find.byKey(const Key('paywall_subscribe_button')), findsOneWidget);
      expect(find.byKey(const Key('paywall_privacy_link')), findsOneWidget);
      expect(find.byKey(const Key('paywall_terms_link')), findsOneWidget);

      // 2. Profil: mock switch yok, Gizlilik / Kullanım Koşulları / KVKK açılır.
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark(),
            locale: const Locale('tr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: const ProfileScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('profile_mock_premium_switch')), findsNothing);

      final profileScroll = find.descendant(
        of: find.byType(ProfileScreen),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('profile_kvkk_tile')),
        250,
        scrollable: profileScroll,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('profile_privacy_policy_tile')), findsOneWidget);
      expect(find.byKey(const Key('profile_terms_tile')), findsOneWidget);
      expect(find.byKey(const Key('profile_kvkk_tile')), findsOneWidget);

      await tester.tap(find.byKey(const Key('profile_kvkk_tile')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('screen_legal_kvkkNotice')), findsOneWidget);
    });
  });

  group('K2 & K3 - Otomatik SyncCoordinator ve İlerlemeyi Sil bulut tutarlılığı',
      () {
    test(
        'İlerlemeyi sil buluttaki olayları temizlerken kullanıcının kendi kelimelerini, listelerini ve hesabını korur (çevrimdışı kuyruk dahil)',
        () async {
      final cloud = _ResetAwareCloudStore()..accounts.add('uid_reset');
      final sync = SyncService(cloud: cloud, config: config);
      final db = UserDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final now = DateTime(2026, 12, 20, 11);
      final wordsRepo = UserWordsRepository(db, config);
      final list = await wordsRepo.createList('İş İngilizcesi');
      await wordsRepo.addWord(
        listeId: list.id,
        en: 'invoice',
        tr: 'fatura',
        nowUtc: now.toUtc(),
      );
      await FirstLearningRepository(db, config).completeGroup(
        groupWordIds: const ['w0001', 'w0002'],
        kaynak: WordSource.sistem,
        cihazId: 'dev-1',
        nowLocal: now,
      );

      expect(await sync.syncAccount(uid: 'uid_reset', db: db), isTrue);
      expect(cloud.eventsByUid['uid_reset'], hasLength(2));
      expect(cloud.wordsByUid['uid_reset'], hasLength(1));

      // Çevrimdışıyken "İlerlemeyi sil" yap!
      cloud.offline = true;
      await sync.resetProgress(
        db: db,
        uid: 'uid_reset',
        resetAtMs: now.toUtc().millisecondsSinceEpoch + 5000,
      );
      expect(await ReviewRepository(db).getAllEvents(), isEmpty);

      // İnternet geri geldiğinde eşitleme önce bekleyen bulut sıfırlamasını uygular:
      // eski olaylar geri GELMEZ ama hesap ve kendi kelimesi bulutta korunur!
      cloud.offline = false;
      expect(await sync.syncAccount(uid: 'uid_reset', db: db), isTrue);
      expect(await ReviewRepository(db).getAllEvents(), isEmpty);
      expect(await cloud.hasAccount('uid_reset'), isTrue);
      expect(cloud.eventsByUid['uid_reset'], isEmpty);
      expect(cloud.wordsByUid['uid_reset'], hasLength(1));
      expect(await wordsRepo.getAllActiveWords(), hasLength(1));
    });

    test('SyncCoordinator veri yazıldığında otomatik arka plan eşitlemesi yapar',
        () async {
      final cloud = _ResetAwareCloudStore()..accounts.add('uid_auto');
      final sync = SyncService(cloud: cloud, config: config);
      final db = UserDatabase(NativeDatabase.memory());
      final coordinator = SyncCoordinator(
        syncService: sync,
        debounceDuration: const Duration(milliseconds: 40),
      );
      addTearDown(() async {
        coordinator.dispose();
        await db.close();
      });

      coordinator.bind(uid: 'uid_auto', db: db);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      await FirstLearningRepository(db, config).completeGroup(
        groupWordIds: const ['w0001'],
        kaynak: WordSource.sistem,
        cihazId: 'dev-auto',
        nowLocal: DateTime(2026, 12, 21, 9),
      );

      // Debounce süresi sonunda elle çağrılmadan buluta yüklenmiş olmalı.
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(cloud.eventsByUid['uid_auto'], hasLength(1));
      expect(await ReviewRepository(db).getPendingSyncQueue(), isEmpty);
    });
  });

  group('K6, Y3, Y5, Y11 - ZIP paket açma, medya çözümleme ve SHA-256 yükleyici',
      () {
    test(
        'ZipExtractor gerçek ZIP paketini açar, CRC-32 doğrular ve yol geçişini (..) engeller',
        () {
      final tempDir = Directory.systemTemp.createTempSync('dillia_zip_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final audioPayload = Uint8List.fromList(List<int>.generate(120, (i) => i));
      final imagePayload = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);
      final zipBytes = ZipExtractor.buildDeterministicZip({
        'ses/coffee.mp3': audioPayload,
        'gorsel/coffee.png': imagePayload,
      });

      expect(ZipExtractor.isZipBytes(zipBytes), isTrue);
      ZipExtractor.extractToDirectory(zipBytes, tempDir);

      final extractedAudio = File(p.join(tempDir.path, 'ses', 'coffee.mp3'));
      final extractedImage = File(p.join(tempDir.path, 'gorsel', 'coffee.png'));
      expect(extractedAudio.existsSync(), isTrue);
      expect(extractedAudio.readAsBytesSync(), audioPayload);
      expect(extractedImage.existsSync(), isTrue);
      expect(extractedImage.readAsBytesSync(), imagePayload);

      // Güvenli olmayan yol geçişi reddedilmeli
      expect(
        () => ZipExtractor.buildDeterministicZip({
          '../escape.txt': Uint8List.fromList([1, 2, 3]),
        }),
        throwsA(isA<ZipFormatException>()),
      );
    });

    test(
        'ContentUpdater ZIP medya dosyalarını çözer ve ContentManifest 5+ haneli kelime kimliklerini sayısal eşler',
        () async {
      final manifest = ContentManifest(
        version: 1,
        contentDb: ManifestArtifact(
          name: 'content_v1.db',
          size: 100,
          sha256: 'a' * 64,
        ),
        packages: [
          MediaPackageEntry(
            id: 'pkg_001',
            fromWordId: 'w0001',
            toWordId: 'w0100',
            name: 'pkg_001.zip',
            size: 10,
            sha256: 'b' * 64,
          ),
          MediaPackageEntry(
            id: 'pkg_100',
            fromWordId: 'w09901',
            toWordId: 'w10000',
            name: 'pkg_100.zip',
            size: 10,
            sha256: 'c' * 64,
          ),
        ],
      );

      // Sözlük sırasında "w10000" < "w0100" olmaz ama "w01000" < "w0100" yanılırdı;
      // sayısal karşılaştırma w10000'i doğru pakete (pkg_100) eşler!
      expect(manifest.packageForWordId('w0050')?.id, 'pkg_001');
      expect(manifest.packageForWordId('w10000')?.id, 'pkg_100');
      expect(manifest.packageForWordId('w01000'), isNull);

      final tempDir = Directory.systemTemp.createTempSync('dillia_zip_upd_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final dbBytes = File('assets/content/content.db').readAsBytesSync();
      final realMp3 = Uint8List.fromList(List<int>.filled(200, 0x42));
      final zipBytes = ZipExtractor.buildDeterministicZip({
        'ses/coffee.mp3': realMp3,
      });

      final remote = _InMemoryRemote()
        ..files = {
          'content_v1.db': dbBytes,
          'pkg_001.zip': zipBytes,
        }
        ..manifestJson = jsonEncode({
          'version': 1,
          'contentDb': {
            'name': 'content_v1.db',
            'size': dbBytes.length,
            'sha256': sha256.convert(dbBytes).toString(),
          },
          'packages': [
            {
              'id': 'pkg_001',
              'fromWordId': 'w0001',
              'toWordId': 'w0100',
              'name': 'pkg_001.zip',
              'size': zipBytes.length,
              'sha256': sha256.convert(zipBytes).toString(),
            },
          ],
        });

      final updater = ContentUpdater(contentRootDir: tempDir, remote: remote);
      expect(await updater.checkAndUpdate(), ContentUpdateStatus.updated);

      final resolvedAudio = updater.resolveAudioFile('coffee.mp3');
      expect(resolvedAudio, isNotNull);
      expect(resolvedAudio!.readAsBytesSync(), realMp3);
      expect(
        TtsPronunciationPlayer.isPlaceholderStubAudio(resolvedAudio),
        isFalse,
      );
      expect(
        TtsPronunciationPlayer.isPlaceholderStubAudio(
          File('content_src/ses/coffee.mp3'),
        ),
        isTrue,
      );
    });

    test(
        'ContentDatabaseLoader aynı boyutta farklı SHA-256 içerikli content.db güncellendiğinde eski dosyayı yeniler',
        () async {
      final tempDir = Directory.systemTemp.createTempSync('dillia_loader_sha_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final v1Bytes = File('assets/content/content.db').readAsBytesSync();
      final bundle = _FakeAssetBundle(Uint8List.fromList(v1Bytes));

      final target1 = await ContentDatabaseLoader.ensureBundledFile(
        baseDirectory: tempDir,
        bundle: bundle,
      );
      final sha1 = sha256.convert(target1.readAsBytesSync()).toString();

      // Aynı bayt uzunluğunda ama son baytı değişmiş sahte/farklı dosya yaz
      // -> SHA-256 uyuşmadığı için ensureBundledFile temiz kopyayla ezmeli!
      final tampered = Uint8List.fromList(v1Bytes);
      tampered[tampered.length - 1] ^= 0xFF;
      target1.writeAsBytesSync(tampered, flush: true);
      expect(target1.lengthSync(), v1Bytes.length);

      final target2 = await ContentDatabaseLoader.ensureBundledFile(
        baseDirectory: tempDir,
        bundle: bundle,
      );
      final sha2 = sha256.convert(target2.readAsBytesSync()).toString();
      expect(sha2, sha1);
    });
  });

  group('Y1, Y4, Y6 - Hata ayrımı, sunucu saati onarımı ve bildirim servisi', () {
    test(
        'GlobalErrorHandler geçici ağ/platform hatalarında tam ekran çökme açmaz, gerçek yazılım hatasında açar',
        () async {
      final reporter = _CountingErrorReporter();
      var fullScreenOpened = 0;
      final handler = GlobalErrorHandler(
        reporter: reporter,
        onUnexpectedError: () => fullScreenOpened++,
      );

      handler.handlePlatformError(
        const SocketException('network unreachable'),
        StackTrace.current,
      );
      handler.handlePlatformError(
        TimeoutException('firestore timed out'),
        StackTrace.current,
      );
      handler.handlePlatformError(
        PlatformException(code: 'tts_busy'),
        StackTrace.current,
      );
      handler.handlePlatformError(
        const AppFailure(AppErrorKind.syncFailed),
        StackTrace.current,
      );
      await Future<void>.delayed(Duration.zero);

      expect(fullScreenOpened, 0);
      expect(reporter.fatalCount, 0);
      expect(reporter.nonFatalCount, 4);

      // Gerçek beklenmeyen yazılım hatası tam ekran hata sayfasını açar.
      handler.handlePlatformError(
        StateError('unexpected null state'),
        StackTrace.current,
      );
      await Future<void>.delayed(Duration.zero);
      expect(fullScreenOpened, 1);
      expect(reporter.fatalCount, 1);
    });

    test(
        'Saat ileri alınıp geri düzeltildikten sonra sunucu zamanı takılı kalmış en_buyuk_yerel_gun değerini onarır',
        () {
      final calc = DailyQuotaCalculator(config);
      const realDay = LocalDay(2026, 12, 25);
      const stuckFutureMaxSeen = LocalDay(2027, 6, 1);

      // Telefon saati gerçek güne düzeltilmiş (device == server == 2026-12-25),
      // fakat önceki çevrimdışı ileri alma yüzünden maxSeenDay 2027-06-01 kalmış.
      final healed = calc.calculate(
        deviceLocalDay: realDay,
        maxSeenDay: stuckFutureMaxSeen,
        serverLocalDay: realDay,
        events: const [],
        entitlements: Entitlements.free,
      );

      expect(healed.effectiveDay, realDay);
      expect(healed.updatedMaxSeenDay, realDay);
      expect(healed.remaining, 5);
    });

    test(
        'PlatformReminderNotificationService MethodChannel üzerinden izin ister, günlük alarm kurar ve iptal eder',
        () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemSettingsLauncher.channel, (call) async {
        calls.add(call);
        return true;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemSettingsLauncher.channel, null);
      });

      final db = UserDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final settings = SettingsRepository(db, config);
      const notifService = PlatformReminderNotificationService();

      await settings.setReminderHour('19:30');
      await settings.setReminderEnabled(true);
      await notifService.syncWithSettings(
        settings,
        requestPermissionIfNeeded: true,
      );

      expect(calls.map((c) => c.method), [
        'requestNotificationPermission',
        'scheduleDailyReminder',
      ]);
      final scheduleArgs = calls.last.arguments as Map<Object?, Object?>;
      expect(scheduleArgs['hour'], 19);
      expect(scheduleArgs['minute'], 30);

      calls.clear();
      await settings.setReminderEnabled(false);
      await notifService.syncWithSettings(settings);
      expect(calls.map((c) => c.method), ['cancelDailyReminder']);

      // İzin reddedildiğinde sahte açık kalmamalı, ayarı kapatıp permissionDenied dönmeli!
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemSettingsLauncher.channel, (call) async {
        calls.add(call);
        if (call.method == 'requestNotificationPermission') return false;
        return true;
      });
      calls.clear();
      await settings.setReminderEnabled(true);
      final deniedOutcome = await notifService.syncWithSettings(
        settings,
        requestPermissionIfNeeded: true,
      );
      expect(deniedOutcome, ReminderSyncOutcome.permissionDenied);
      expect(await settings.isReminderEnabled(), isFalse);
    });
  });

  group('v1 Tamamen Serbest Mod & Öğrenme Motoru Derin Denetim Düzeltmeleri', () {
    testWidgets(
        'v1 varsayılan modunda (monetizationAktif=false) tüm ekranlarda Premium/reklam/hak kapsülü gizlenir ve her özellik sınırsız açılır',
        (tester) async {
      expect(config.monetizationEnabled, isFalse);

      final contentDb =
          ContentDatabase.readOnlyFile(File('assets/content/content.db'));
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await contentDb.close();
        await userDb.close();
      });

      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          deviceIdProvider.overrideWithValue('dev-v1-free'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          dbProvider.overrideWithValue(userDb),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
          speechServiceProvider.overrideWithValue(_NoSpeech()),
        ],
      );

      final ent = container.read(entitlementsProvider);
      expect(ent.hasUnlimitedDailyNewWords, isTrue);
      expect(ent.adsRemoved, isTrue);
      expect(ent.photoExtraction, isTrue);
      expect(ent.seriesPacks, isTrue);

      // 1. Ana sayfa: günlük hak kapsülü ve PRO dizi paketleri görünmez;
      // Sistem kelimeleri ile Kendi kelimelerim kartları arasında ferah boşluk vardır.
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark(),
            locale: const Locale('tr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: const Scaffold(body: HomeScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('home_common_daily_counter_text')),
        findsNothing,
      );
      expect(find.byKey(const Key('home_series_packs_card')), findsNothing);
      expect(find.text('PRO'), findsNothing);

      // 2. Kelime Ekle: kilitli fotoğraftan çıkarma düğmesi gizlidir.
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark(),
            locale: const Locale('tr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: const Scaffold(body: AddWordScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('add_word_photo_extraction_button')),
        findsNothing,
      );

      // 3. Profil: abonelik kartı, satın alımları geri yükle ve destek paywall butonu gizlidir.
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark(),
            locale: const Locale('tr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: const ProfileScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('profile_subscription_info_tile')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('profile_mock_premium_switch')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('profile_restore_purchases_tile')),
        findsNothing,
      );
    });

    test(
        'pickDistractors hem İngilizce hem Türkçe anlamı aynı olan çift şıkları eler; FirstLearningProgress sadece sesli kendi kelimelerine Söyle sorar',
        () {
      const target = ContentWord(
        id: 'u1',
        en: 'trip',
        tr: 'yolculuk',
        pos: 'isim',
        kategori: 'seyahat',
        seviye: 'A1',
        sesKelime: '',
      );
      const pool = [
        target,
        ContentWord(
          id: 'u2',
          en: 'journey',
          tr: 'yolculuk', // Türkçe anlamı hedefle aynı -> şıklara girmemeli!
          pos: 'isim',
          kategori: 'seyahat',
          seviye: 'A1',
          sesKelime: '',
        ),
        ContentWord(
          id: 'u3',
          en: 'apple',
          tr: 'elma',
          pos: 'isim',
          kategori: 'yiyecek',
          seviye: 'A1',
          sesKelime: '',
        ),
        ContentWord(
          id: 'u4',
          en: 'chair',
          tr: 'sandalye',
          pos: 'isim',
          kategori: 'ev',
          seviye: 'A1',
          sesKelime: '',
        ),
        ContentWord(
          id: 'u5',
          en: 'water',
          tr: 'su',
          pos: 'isim',
          kategori: 'yiyecek',
          seviye: 'A1',
          sesKelime: '',
        ),
      ];

      final distractors =
          pickDistractors(target: target, allWords: pool, count: 3);
      expect(distractors, hasLength(3));
      expect(distractors.any((w) => w.tr.toLowerCase() == 'yolculuk'), isFalse);

      // Sadece u2 sesli kendi kelimesiyse tur4Speak yalnızca u2'yi sorup finalExamples'a geçmeli!
      var state = const FirstLearningProgress(
        kaynak: WordSource.kendi,
        groupWordIds: ['u1', 'u2', 'u3'],
        round: FirstLearningRound.tur3Matching,
        roundQueue: [],
        retriedInRound: {},
        speechAvailable: true,
        exampleWordIds: ['u1'],
        speakWordIds: ['u2'],
      );
      state = state.advance(wasCorrect: true);
      expect(state.round, FirstLearningRound.tur4Speak);
      expect(state.roundQueue, ['u2']);
    });

    testWidgets(
        '7 gün dinlenmeye alınan sistem kelimesi (ilkOgrenmeBitti=false, dinlenmeBitis > şimdi) Kelime Seçme ekranında görünmez',
        (tester) async {
      final contentDb =
          ContentDatabase.readOnlyFile(File('assets/content/content.db'));
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await contentDb.close();
        await userDb.close();
      });

      final allWords = await contentDb.select(contentDb.words).get();
      final firstWord = allWords.first;
      final now = DateTime.now();

      // firstWord'ü ilk öğrenip ardından 8 kez yanlış cevapla -> 7 gün dinlenmeye alınır!
      await FirstLearningRepository(userDb, config).completeGroup(
        groupWordIds: [firstWord.id],
        kaynak: WordSource.sistem,
        cihazId: 'dev-rest',
        nowLocal: now.subtract(const Duration(hours: 2)),
      );
      WordState? lastState;
      for (var i = 0; i < 8; i++) {
        lastState = await ReviewSessionRepository(userDb, config)
            .submitScoredAnswer(
          kelimeId: firstWord.id,
          kaynak: WordSource.sistem,
          cihazId: 'dev-rest',
          egzersiz: 'secmeliEnToTr',
          sonuc: AnswerResult.yanlis,
          nowLocal: now.subtract(Duration(minutes: 20 - i)),
        );
      }
      expect(lastState!.ilkOgrenmeBitti, isFalse);
      expect(
        lastState.dinlenmeBitisMs! > now.toUtc().millisecondsSinceEpoch,
        isTrue,
      );

      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          deviceIdProvider.overrideWithValue('dev-rest'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          dbProvider.overrideWithValue(userDb),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
          speechServiceProvider.overrideWithValue(_NoSpeech()),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark(),
            locale: const Locale('tr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: const WordSelectionScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Dinlenmedeki ilk kelime (w0001) kart listesinde yer almamalı, sıradaki kelime görünmeli!
      expect(find.byKey(Key('word_tile_${firstWord.id}')), findsNothing);
      expect(find.byKey(Key('word_tile_${allWords[1].id}')), findsOneWidget);
    });

    testWidgets(
        'Tekrar oturumunun ortasındaki kelimede Cümle Kur bonusu tamamlanınca ara Eşleştirme çıkmaz, doğrudan sonraki kelimeye geçer',
        (tester) async {
      final contentDb =
          ContentDatabase.readOnlyFile(File('assets/content/content.db'));
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await contentDb.close();
        await userDb.close();
      });

      final allWords = await contentDb.select(contentDb.words).get();
      final sessionIds = allWords.take(5).map((w) => w.id).toList();
      final now = DateTime(2026, 8, 10, 10);

      await FirstLearningRepository(userDb, config).completeGroup(
        groupWordIds: sessionIds,
        kaynak: WordSource.sistem,
        cihazId: 'dev-mid',
        nowLocal: now,
      );
      // 2. kelimeyi (sessionIds[1], 5 kelimelik oturumun ortası: completed 2 == 5 ~/ 2)
      // dogruSayaci = 3 yap ki doğru cevaplanınca dogruSayaci 4 ("Oturmuş") olup Cümle Kur bonusu tetiklesin!
      for (var i = 0; i < 3; i++) {
        await ReviewSessionRepository(userDb, config).submitScoredAnswer(
          kelimeId: sessionIds[1],
          kaynak: WordSource.sistem,
          cihazId: 'dev-mid',
          egzersiz: 'secmeliEnToTr',
          sonuc: AnswerResult.dogru,
          nowLocal: now.add(Duration(days: i + 1)),
        );
      }

      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          deviceIdProvider.overrideWithValue('dev-mid'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          dbProvider.overrideWithValue(userDb),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
          speechServiceProvider.overrideWithValue(_NoSpeech()),
        ],
      );

      // Oturumu 2. kelime (sessionIds[1]) üzerinde başlat (1 kelime tamamlanmış).
      final startState = ReviewSessionState(
        kaynak: WordSource.sistem,
        queueWordIds: sessionIds.sublist(1),
        completedWordIds: [sessionIds.first],
        endRetryWordIds: const [],
        matchingShown: false,
        inEndRetryPhase: false,
        totalOriginalCount: sessionIds.length,
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark(),
            locale: const Locale('tr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: ReviewSessionScreen(
              initialState: startState,
              allWords: allWords,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 2. kelime dogruSayaci=3 olduğundan Yazma egzersizi gelir -> doğru yaz ve gönder.
      final targetWord = allWords[1];
      await tester.enterText(
        find.byKey(const Key('typing_input')),
        targetWord.en,
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      // Önce Oturmuş (dogruSayaci == 4) Cümle Kur bonusu açılmalı.
      expect(find.byType(SentenceBuildExercise), findsOneWidget);

      // Cümle Kur'da bir kelime seçip Kontrol et ile tamamla -> Eşleştirme ÇIKMAZ, doğrudan sonraki kelime sorulur!
      await tester.tap(find.byKey(const Key('sentence_bank_0')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('sentence_check_button')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(find.byType(MatchingExercise), findsNothing);
    });
  });
}
