import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:dillia/core/auth/account_session_controller.dart';
import 'package:dillia/core/auth/app_check_service.dart';
import 'package:dillia/core/auth/google_auth_service.dart';
import 'package:dillia/firebase_options.dart';
import 'package:dillia/core/config/app_config.dart';
import 'package:dillia/core/config/app_config_provider.dart';
import 'package:dillia/core/config/app_environment.dart';
import 'package:dillia/core/content_update/content_updater.dart';
import 'package:dillia/core/content_update/zip_extractor.dart';
import 'package:dillia/core/database/content_database.dart';
import 'package:dillia/core/database/database_providers.dart';
import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/database/user_database_manager.dart';
import 'package:dillia/core/error/app_failure.dart';
import 'package:dillia/core/learning/answer_normalizer.dart';
import 'package:dillia/core/learning/exercise_selector.dart';
import 'package:dillia/core/learning/first_learning_session.dart';
import 'package:dillia/core/network/network_checker.dart';
import 'package:dillia/core/platform/system_settings_launcher.dart';
import 'package:dillia/core/repositories/first_learning_repository.dart';
import 'package:dillia/core/repositories/review_repository.dart';
import 'package:dillia/core/repositories/settings_repository.dart';
import 'package:dillia/core/repositories/user_words_repository.dart';
import 'package:dillia/core/sync/sync_coordinator.dart';
import 'package:dillia/core/sync/sync_service.dart';
import 'package:dillia/core/theme/app_theme.dart';
import 'package:dillia/features/exercises/fill_in_blank_screen.dart';
import 'package:dillia/features/exercises/letter_scramble_screen.dart';
import 'package:dillia/features/exercises/matching_screen.dart';
import 'package:dillia/features/exercises/multiple_choice_screen.dart';
import 'package:dillia/features/exercises/sentence_build_screen.dart';
import 'package:dillia/features/exercises/speak_screen.dart';
import 'package:dillia/features/exercises/speech_service.dart';
import 'package:dillia/features/exercises/typing_screen.dart';
import 'package:dillia/features/first_learning/first_learning_session_screen.dart';
import 'package:dillia/features/home/home_screen.dart';
import 'package:dillia/features/legal/legal_documents_screen.dart';
import 'package:dillia/features/onboarding/onboarding_flow_screen.dart';
import 'package:dillia/features/play/zipla_kelime_game_screen.dart';
import 'package:dillia/features/profile/profile_screen.dart';
import 'package:dillia/features/shell/app_shell.dart';
import 'package:dillia/features/word_selection/pronunciation_player.dart';
import 'package:dillia/l10n/app_localizations.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

AppConfig _loadConfig() =>
    AppConfig.fromJsonString(File(AppConfig.assetPath).readAsStringSync());

class _FakeNetworkChecker implements NetworkChecker {
  _FakeNetworkChecker(this.online);
  bool online;
  int checkCount = 0;

  @override
  Future<bool> hasInternetAccess() async {
    checkCount++;
    return online;
  }
}

class _ConfigurableCloudStore extends CloudSyncStore {
  final Set<String> accounts = {};
  final Map<String, Map<String, Map<String, Object?>>> eventsByUid = {};
  final Map<String, Map<String, Map<String, Object?>>> wordsByUid = {};
  final Map<String, Map<String, Map<String, Object?>>> listsByUid = {};
  final Map<String, Map<String, Map<String, Object?>>> settingsByUid = {};
  final Map<String, int> resetAtByUid = {};
  final List<Map<String, Object?>> feedbacks = [];

  bool offline = false;
  bool failLists = false;
  bool failWords = false;
  bool failSettings = false;
  bool failReset = false;
  bool failFeedback = false;

  @override
  Future<bool> hasAccount(String uid) async {
    if (offline) throw const SocketException('offline');
    return accounts.contains(uid);
  }

  @override
  Future<void> createAccountRecord(
    String uid, {
    required String destekDili,
  }) async {
    if (offline) throw const SocketException('offline');
    accounts.add(uid);
  }

  @override
  Future<int> putEvent(String uid, Map<String, Object?> eventData) async {
    if (offline) throw const SocketException('offline');
    final id = eventData['olay_id'] as String;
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
    if (offline || failWords) throw const SocketException('words push failed');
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
    if (offline || failLists) throw const SocketException('lists push failed');
    final id = listData['id'] as String;
    listsByUid.putIfAbsent(uid, () => {})[id] = Map.of(listData);
  }

  @override
  Future<List<Map<String, Object?>>> fetchUserLists(String uid) async {
    if (offline) throw const SocketException('offline');
    return (listsByUid[uid]?.values ?? const []).toList();
  }

  @override
  Future<void> putSetting(String uid, Map<String, Object?> settingData) async {
    if (offline || failSettings) {
      throw const SocketException('settings push failed');
    }
    final deger = settingData['deger'] as String;
    // firestore.rules sınırı (<= 500000) doğrulaması!
    expect(deger.length, lessThanOrEqualTo(500000));
    final key = settingData['anahtar'] as String;
    settingsByUid.putIfAbsent(uid, () => {})[key] = Map.of(settingData);
  }

  @override
  Future<List<Map<String, Object?>>> fetchSettings(String uid) async {
    if (offline) throw const SocketException('offline');
    return (settingsByUid[uid]?.values ?? const []).toList();
  }

  @override
  Future<void> resetCloudProgress(
    String uid, {
    required int resetAtMs,
  }) async {
    if (offline || failReset) throw const SocketException('reset push failed');
    resetAtByUid[uid] = resetAtMs;
    eventsByUid[uid]?.clear();
  }

  @override
  Future<int?> fetchProgressResetTimestamp(String uid) async {
    if (offline) throw const SocketException('offline');
    return resetAtByUid[uid];
  }

  @override
  Future<bool> submitFeedback(Map<String, Object?> feedbackData) async {
    if (offline || failFeedback) {
      throw const SocketException('feedback offline');
    }
    feedbacks.add(Map<String, Object?>.from(feedbackData));
    return true;
  }

  @override
  Future<void> deleteUserTree(String uid) async {
    if (offline) throw const SocketException('offline');
    accounts.remove(uid);
    eventsByUid.remove(uid);
    wordsByUid.remove(uid);
    listsByUid.remove(uid);
    settingsByUid.remove(uid);
  }
}

class _FakeGoogleAuthService extends GoogleAuthService {
  final CloudSyncStore _store;
  String? nextSignInUid;
  AuthUserProfile? _activeProfile;

  _FakeGoogleAuthService.withStore({
    required CloudSyncStore store,
    required NetworkChecker checker,
  })  : _store = store,
        super(cloudStore: store, networkChecker: checker);

  @override
  AuthUserProfile? get currentUserProfile => _activeProfile;

  @override
  Future<bool> signUpWithGoogle({String destekDili = 'tr'}) async {
    final uid = nextSignInUid;
    if (uid == null) throw const AppFailure(AppErrorKind.signInFailed);
    if (await _store.hasAccount(uid)) return false;
    await _store.createAccountRecord(uid, destekDili: destekDili);
    _activeProfile = AuthUserProfile(
      uid: uid,
      displayName: 'User $uid',
      email: '$uid@example.com',
    );
    return true;
  }

  @override
  Future<bool> signInExistingWithGoogle() async {
    final uid = nextSignInUid;
    if (uid == null) throw const AppFailure(AppErrorKind.signInFailed);
    if (!await _store.hasAccount(uid)) return false;
    _activeProfile = AuthUserProfile(
      uid: uid,
      displayName: 'User $uid',
      email: '$uid@example.com',
    );
    return true;
  }

  @override
  Future<void> signOut({bool disconnect = false}) async {
    _activeProfile = null;
  }
}

class _RecordingAppCheckGateway implements AppCheckGateway {
  AndroidAppCheckProvider? lastAndroid;
  AppleAppCheckProvider? lastApple;
  bool? autoRefresh;
  bool shouldThrow = false;

  @override
  Future<void> activate({
    required AndroidAppCheckProvider providerAndroid,
    required AppleAppCheckProvider providerApple,
  }) async {
    if (shouldThrow) throw StateError('app check unavailable');
    lastAndroid = providerAndroid;
    lastApple = providerApple;
  }

  @override
  Future<void> setTokenAutoRefreshEnabled(bool enabled) async {
    autoRefresh = enabled;
  }
}

class _ControllableSpeechService implements SpeechRecognitionService {
  _ControllableSpeechService({this.status = SpeechStatus.ready});

  SpeechStatus status;
  void Function(String recognizedWords, bool finalResult)? activeOnResult;
  void Function()? activeOnDone;
  void Function()? activeOnError;
  int stopCalls = 0;

  @override
  Future<SpeechStatus> checkAvailability() async => status;

  @override
  Future<void> startListening({
    required void Function(String recognizedWords, bool finalResult) onResult,
    void Function()? onDone,
    void Function()? onError,
  }) async {
    activeOnResult = onResult;
    activeOnDone = onDone;
    activeOnError = onError;
  }

  @override
  Future<void> stopListening() async {
    stopCalls++;
  }
}

class _RecordingPronunciationPlayer extends PronunciationPlayer {
  final List<String> speakEnglishCalls = [];
  final List<String> playWordIds = [];

  @override
  Future<void> speakEnglish(String text) async {
    speakEnglishCalls.add(text);
  }

  @override
  Future<void> playWord(ContentWord word) async {
    playWordIds.add(word.id);
  }
}

class _InMemoryContentRemote implements ContentRemoteClient {
  String manifestJson = '';
  final Map<String, Uint8List> files = {};
  final List<String> downloadedFiles = [];
  bool offline = false;

  @override
  Future<String> fetchManifestJson() async {
    if (offline) throw const SocketException('offline');
    return manifestJson;
  }

  @override
  Future<Uint8List> downloadArtifact(String fileName) async {
    if (offline) throw const SocketException('offline');
    downloadedFiles.add(fileName);
    final bytes = files[fileName];
    if (bytes == null) throw HttpException('404 $fileName');
    return bytes;
  }
}

class _FlakyFirstLearningRepository extends FirstLearningRepository {
  _FlakyFirstLearningRepository(super.db, super.config);

  bool failNextComplete = true;
  int attempts = 0;

  @override
  Future<List<String>> completeGroup({
    required List<String> groupWordIds,
    required WordSource kaynak,
    required String cihazId,
    required DateTime nowLocal,
    void Function()? onBeforeCommit,
  }) async {
    attempts++;
    if (failNextComplete) {
      throw const AppFailure(AppErrorKind.saveFailed);
    }
    return super.completeGroup(
      groupWordIds: groupWordIds,
      kaynak: kaynak,
      cihazId: cihazId,
      nowLocal: nowLocal,
      onBeforeCommit: onBeforeCommit,
    );
  }
}

Widget _buildTestApp(
  Widget child, {
  List<Object> overrides = const [],
}) {
  final container = ProviderContainer.test(
    overrides: overrides.cast(),
  );
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: AppTheme.dark(),
      locale: const Locale('tr'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: child,
    ),
  );
}

ContentWord _makeWord({
  required String id,
  required String en,
  required String tr,
  String? ornekEn,
  String? ornekTr,
  String sesKelime = 'sample.mp3',
}) =>
    ContentWord(
      id: id,
      en: en,
      tr: tr,
      pos: 'isim',
      gorselTip: 'emoji',
      gorsel: '📘',
      kategori: 'genel',
      seviye: 'A1',
      ornekEn: ornekEn,
      ornekTr: ornekTr,
      sesKelime: sesKelime,
    );

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final config = _loadConfig();

  group('Grup A — prepareSignOut, bilinen kelimeler/klasörler/500+ karakter ve yasal linkler', () {
    test(
        'A.1 & C.2: signOut liste, kelime, ayar veya ilerleme sıfırlaması yüklenemezse unsyncedKeptLocal döner, yerel DB silinmez ve tekrar girişte buluta yüklenir',
        () async {
      final tempDir = Directory.systemTemp.createTempSync('dillia_signout_all_');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final manager = UserDatabaseManager(tempDir);

      final cloud = _ConfigurableCloudStore()..accounts.add('uid_1');
      final sync = SyncService(cloud: cloud, config: config);

      // 1) Liste yüklenemezse -> unsyncedKeptLocal, dosya korunur; çevrimiçi tekrar açılınca buluta yüklenir
      final open1 = await manager.openForUid('uid_list');
      await UserWordsRepository(open1.database, config).createList('Gezi');
      cloud.failLists = true;
      expect(
        await sync.signOut(uid: 'uid_list', db: open1.database, dbFile: open1.file),
        SignOutOutcome.unsyncedKeptLocal,
      );
      expect(open1.file.existsSync(), isTrue);
      cloud.failLists = false;
      final reopen1 = await manager.openForUid('uid_list');
      final emptyGuest1 = UserDatabase(NativeDatabase.memory());
      addTearDown(emptyGuest1.closeForRemoval);
      await sync.mergeLocalIntoAccount(
        uid: 'uid_list',
        localDb: emptyGuest1,
        accountDb: reopen1.database,
      );
      expect(cloud.listsByUid['uid_list']?.values.map((m) => m['ad']), contains('Gezi'));
      expect(
        await sync.signOut(
          uid: 'uid_list',
          db: reopen1.database,
          dbFile: reopen1.file,
        ),
        SignOutOutcome.signedOut,
      );
      expect(reopen1.file.existsSync(), isFalse);

      // 2) Kelime yüklenemezse -> unsyncedKeptLocal, dosya korunur; tekrar girişte buluta yüklenir
      final open2 = await manager.openForUid('uid_word');
      await UserWordsRepository(open2.database, config).addWord(
        en: 'harbor',
        tr: 'liman',
      );
      cloud.failWords = true;
      expect(
        await sync.signOut(uid: 'uid_word', db: open2.database, dbFile: open2.file),
        SignOutOutcome.unsyncedKeptLocal,
      );
      expect(open2.file.existsSync(), isTrue);
      cloud.failWords = false;
      final reopen2 = await manager.openForUid('uid_word');
      final emptyGuest2 = UserDatabase(NativeDatabase.memory());
      addTearDown(emptyGuest2.closeForRemoval);
      await sync.mergeLocalIntoAccount(
        uid: 'uid_word',
        localDb: emptyGuest2,
        accountDb: reopen2.database,
      );
      expect(
        cloud.wordsByUid['uid_word']?.values.map((m) => m['en']),
        contains('harbor'),
      );
      expect(
        await sync.signOut(
          uid: 'uid_word',
          db: reopen2.database,
          dbFile: reopen2.file,
        ),
        SignOutOutcome.signedOut,
      );
      expect(reopen2.file.existsSync(), isFalse);

      // 3) Ayar yüklenemezse -> unsyncedKeptLocal, dosya korunur; tekrar girişte buluta yüklenir
      final open3 = await manager.openForUid('uid_setting');
      await SettingsRepository(open3.database, config).setDailyWordGoal(25);
      cloud.failSettings = true;
      expect(
        await sync.signOut(
          uid: 'uid_setting',
          db: open3.database,
          dbFile: open3.file,
        ),
        SignOutOutcome.unsyncedKeptLocal,
      );
      expect(open3.file.existsSync(), isTrue);
      cloud.failSettings = false;
      final reopen3 = await manager.openForUid('uid_setting');
      final emptyGuest3 = UserDatabase(NativeDatabase.memory());
      addTearDown(emptyGuest3.closeForRemoval);
      await sync.mergeLocalIntoAccount(
        uid: 'uid_setting',
        localDb: emptyGuest3,
        accountDb: reopen3.database,
      );
      expect(
        cloud.settingsByUid['uid_setting']
            ?[SettingsRepository.keyDailyWordGoal]?['deger'],
        '25',
      );
      expect(
        await sync.signOut(
          uid: 'uid_setting',
          db: reopen3.database,
          dbFile: reopen3.file,
        ),
        SignOutOutcome.signedOut,
      );
      expect(reopen3.file.existsSync(), isFalse);

      // 4) Bekleyen ilerleme sıfırlaması yüklenemezse -> unsyncedKeptLocal, dosya korunur; tekrar girişte buluta yüklenir
      final open4 = await manager.openForUid('uid_reset');
      cloud.failReset = true;
      await sync.resetProgress(db: open4.database, uid: 'uid_reset');
      expect(
        await sync.signOut(
          uid: 'uid_reset',
          db: open4.database,
          dbFile: open4.file,
        ),
        SignOutOutcome.unsyncedKeptLocal,
      );
      expect(open4.file.existsSync(), isTrue);
      cloud.failReset = false;
      final reopen4 = await manager.openForUid('uid_reset');
      final emptyGuest4 = UserDatabase(NativeDatabase.memory());
      addTearDown(emptyGuest4.closeForRemoval);
      await sync.mergeLocalIntoAccount(
        uid: 'uid_reset',
        localDb: emptyGuest4,
        accountDb: reopen4.database,
      );
      expect(cloud.resetAtByUid['uid_reset'], isNotNull);
      expect(
        await sync.signOut(
          uid: 'uid_reset',
          db: reopen4.database,
          dbFile: reopen4.file,
        ),
        SignOutOutcome.signedOut,
      );
      expect(reopen4.file.existsSync(), isFalse);
    });

    test(
        'A.2: Bilinen kelimeler ve tekrar klasörleri eşitlenir; 500 karakter üstü (ve 300.000+ karakter parçalı) veriler sessizce atlanmaz',
        () async {
      final rulesText = File('firestore.rules').readAsStringSync();
      expect(rulesText, isNot(contains('deger.size() <= 500;')));
      expect(rulesText, contains('deger.size() <= 500000;'));

      final cloud = _ConfigurableCloudStore()..accounts.add('uid_sync_big');
      final sync = SyncService(cloud: cloud, config: config);
      final dbA = UserDatabase(NativeDatabase.memory());
      final dbB = UserDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await dbA.close();
        await dbB.close();
      });

      final settingsA = SettingsRepository(dbA, config);
      final settingsB = SettingsRepository(dbB, config);

      // 500 karakteri çok aşan 250 bilinen sistem kelimesi (~2.250 karakter)
      final bigKnownIds = [
        for (var i = 1; i <= 250; i++) 'w${i.toString().padLeft(4, '0')}',
      ];
      await settingsA.setString(
        SettingsRepository.keyKnownSystemWords,
        jsonEncode(bigKnownIds),
      );

      // 500 karakteri aşan özel tekrar klasörleri
      for (var f = 1; f <= 6; f++) {
        await settingsA.saveCustomReviewFolder(
          CustomReviewFolder(
            id: 'folder_$f',
            name: 'Sınav Tekrar Klasörü $f',
            kaynak: 'sistem',
            wordIds: bigKnownIds.sublist(0, 30),
            createdAtMs: 1700000000000 + f,
          ),
        );
      }

      // 300.000 karakteri aşan dev not haritası (otomatik parçalı kodlama testi)
      final hugeNotes = <String, String>{
        for (var i = 1; i <= 1300; i++)
          'w${i.toString().padLeft(5, '0')}': 'A' * 240,
      };
      final hugeNotesJson = jsonEncode(hugeNotes);
      expect(hugeNotesJson.length, greaterThan(SyncService.maxSettingChunkChars));
      await settingsA.setString(
        SettingsRepository.keySystemWordNotes,
        hugeNotesJson,
      );

      expect(await sync.syncAccount(uid: 'uid_sync_big', db: dbA), isTrue);
      expect(await sync.syncAccount(uid: 'uid_sync_big', db: dbB), isTrue);

      final syncedKnown = await settingsB.getKnownSystemWordIds();
      expect(syncedKnown.length, 250);
      expect(syncedKnown.contains('w0250'), isTrue);

      final syncedFolders = await settingsB.getCustomReviewFolders();
      expect(syncedFolders.length, 6);
      expect(syncedFolders.any((f) => f.id == 'folder_6'), isTrue);

      final syncedNotes = await settingsB.getSystemWordNotes();
      expect(syncedNotes.length, 1300);
      expect(syncedNotes['w01300'], 'A' * 240);
    });

    testWidgets(
        'A.3: Yasal bağlantılar dillia.web.app gerçek sayfalarını ve yuksekstudio@gmail.com destek e-postasını kullanır',
        (tester) async {
      final env = AppEnvironment.fromDartDefines();
      expect(env.privacyPolicyUrl, 'https://dillia.web.app/gizlilik');
      expect(env.termsOfUseUrl, 'https://dillia.web.app/kullanim-kosullari');
      expect(env.kvkkUrl, 'https://dillia.web.app/kvkk');
      expect(env.accountDeletionWebUrl, 'https://dillia.web.app/hesap-sil');
      expect(env.supportEmail, 'yuksekstudio@gmail.com');

      // Hosting klasöründeki tüm gerçek sayfaların mevcut olduğunu doğrula.
      for (final page in [
        'hosting/index.html',
        'hosting/gizlilik.html',
        'hosting/kullanim-kosullari.html',
        'hosting/kvkk.html',
        'hosting/hesap-sil.html',
      ]) {
        final f = File(page);
        expect(f.existsSync(), isTrue, reason: '$page mevcut olmalı');
        expect(
          f.readAsStringSync(),
          contains('yuksekstudio@gmail.com'),
          reason: '$page gerçek destek e-postasını içermeli',
        );
      }

      final openedUrls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemSettingsLauncher.channel, (call) async {
        if (call.method == 'openUrl') {
          final args = call.arguments as Map<Object?, Object?>;
          openedUrls.add(args['url'] as String);
        }
        return true;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemSettingsLauncher.channel, null);
      });

      for (final (docType, expectedUrl) in [
        (LegalDocumentType.privacyPolicy, 'https://dillia.web.app/gizlilik'),
        (
          LegalDocumentType.termsOfUse,
          'https://dillia.web.app/kullanim-kosullari',
        ),
        (LegalDocumentType.kvkkNotice, 'https://dillia.web.app/kvkk'),
      ]) {
        await tester.pumpWidget(
          _buildTestApp(LegalDocumentScreen(type: docType)),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('legal_open_web_button')));
        await tester.pump();
        expect(openedUrls.last, expectedUrl);
      }
    });
  });

  group('Grup B — Firebase App Check sağlayıcı seçimi ve çevrimdışı güvenlik', () {
    test(
        'B.1: Yayın/prod modunda AndroidPlayIntegrityProvider, debug/dev modunda AndroidDebugProvider seçilir',
        () async {
      const devWithToken = AppEnvironment(
        environment: BuildEnvironment.dev,
        r2BaseUrl: '',
        revenueCatAndroidApiKey: '',
        revenueCatIosApiKey: '',
        admobRewardedAndroidId: '',
        admobRewardedIosId: '',
        privacyPolicyUrl: 'https://dillia.web.app/gizlilik',
        termsOfUseUrl: 'https://dillia.web.app/kullanim-kosullari',
        accountDeletionWebUrl: 'https://dillia.web.app/hesap-sil',
        supportEmail: 'yuksekstudio@gmail.com',
        storePackageId: 'com.dillia.app',
        appStoreAppId: '',
        appCheckDebugToken: 'test-debug-token-uuid',
      );

      const prodWithToken = AppEnvironment(
        environment: BuildEnvironment.prod,
        r2BaseUrl: '',
        revenueCatAndroidApiKey: '',
        revenueCatIosApiKey: '',
        admobRewardedAndroidId: '',
        admobRewardedIosId: '',
        privacyPolicyUrl: 'https://dillia.web.app/gizlilik',
        termsOfUseUrl: 'https://dillia.web.app/kullanim-kosullari',
        accountDeletionWebUrl: 'https://dillia.web.app/hesap-sil',
        supportEmail: 'yuksekstudio@gmail.com',
        storePackageId: 'com.dillia.app',
        appStoreAppId: '',
        appCheckDebugToken: 'test-debug-token-uuid',
      );

      final gateway = _RecordingAppCheckGateway();
      final service = AppCheckService(gateway: gateway);

      // 1) Dev + debug derlemesi -> AndroidDebugProvider(debugToken)
      expect(
        await service.initialize(
          environment: devWithToken,
          isReleaseBuild: false,
        ),
        isTrue,
      );
      expect(gateway.lastAndroid, isA<AndroidDebugProvider>());
      expect(
        (gateway.lastAndroid! as AndroidDebugProvider).debugToken,
        'test-debug-token-uuid',
      );
      expect(gateway.autoRefresh, isTrue);

      // 2) Prod ortamı -> debug token tanımlı olsa bile AndroidPlayIntegrityProvider!
      expect(
        await service.initialize(
          environment: prodWithToken,
          isReleaseBuild: false,
        ),
        isTrue,
      );
      expect(gateway.lastAndroid, isA<AndroidPlayIntegrityProvider>());

      // 3) Release derlemesi -> dev ortamı olsa bile AndroidPlayIntegrityProvider!
      expect(
        await service.initialize(
          environment: devWithToken,
          isReleaseBuild: true,
        ),
        isTrue,
      );
      expect(gateway.lastAndroid, isA<AndroidPlayIntegrityProvider>());

      // 4) Etkinleştirme hatasında çökmez, false döner.
      gateway.shouldThrow = true;
      expect(
        await service.initialize(
          environment: prodWithToken,
          isReleaseBuild: true,
        ),
        isFalse,
      );
    });
  });

  group('Grup C — İnternet yokken davranışlar (sürekli bant olmadan)', () {
    testWidgets(
        'C.1: Google giriş ve kayıt interneti önce kontrol eder; internet yoksa Google penceresi hiç açılmadan uyarır',
        (tester) async {
      final checker = _FakeNetworkChecker(false);
      var googleWindowOpened = 0;
      final authService = GoogleAuthService(
        cloudStore: _ConfigurableCloudStore(),
        networkChecker: checker,
        authenticateWithGoogleOverride: () async {
          googleWindowOpened++;
          throw UnimplementedError();
        },
      );

      // 1) Doğrudan servis testi: Google penceresi (authenticate) hiç çağrılmaz!
      await expectLater(
        authService.signUpWithGoogle,
        throwsA(
          isA<AppFailure>().having(
            (e) => e.kind,
            'kind',
            AppErrorKind.noInternetWhileLearning,
          ),
        ),
      );
      await expectLater(
        authService.signInExistingWithGoogle,
        throwsA(
          isA<AppFailure>().having(
            (e) => e.kind,
            'kind',
            AppErrorKind.noInternetWhileLearning,
          ),
        ),
      );
      expect(googleWindowOpened, 0);
      expect(checker.checkCount, 2);

      // 2) Onboarding ekranı entegrasyonu: internet yokken "İnternet yok" uyarısı açılır.
      await tester.pumpWidget(
        _buildTestApp(
          OnboardingFlowScreen(
            initialMode: OnboardingEntryMode.signIn,
            onComplete: () {},
          ),
          overrides: [
            googleAuthServiceProvider.overrideWithValue(authService),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('onboarding_google_signin')));
      await tester.pumpAndSettle();

      expect(googleWindowOpened, 0);
      expect(find.byKey(const Key('onboarding_offlineAccount')), findsOneWidget);
      expect(find.text('İnternet yok'), findsOneWidget);
    });

    testWidgets(
        'C.3: Geri bildirim çevrimdışıyken kuyrukta tutulur, "İnternet gelince gönderilecek." mesajı gösterir ve internet gelince gönderilir',
        (tester) async {
      final contentDb =
          ContentDatabase.readOnlyFile(File('assets/content/content.db'));
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await contentDb.close();
        await userDb.closeForRemoval();
      });

      final cloud = _ConfigurableCloudStore()..offline = true;
      final checker = _FakeNetworkChecker(false);

      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          deviceIdProvider.overrideWithValue('dev-fb-offline'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          dbProvider.overrideWithValue(userDb),
          cloudSyncStoreProvider.overrideWithValue(cloud),
          networkCheckerProvider.overrideWithValue(checker),
          pronunciationPlayerProvider
              .overrideWithValue(_RecordingPronunciationPlayer()),
          speechServiceProvider
              .overrideWithValue(_ControllableSpeechService()),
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
            home: const ProfileScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scroll = find.descendant(
        of: find.byType(ProfileScreen),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('profile_suggestion_tile')),
        220,
        scrollable: scroll,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('profile_suggestion_tile')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('profile_suggestion_input')),
        'Çevrimdışı yazılan geri bildirim',
      );
      await tester.tap(find.byKey(const Key('profile_suggestion_send_button')));
      await tester.pumpAndSettle();

      // Tam istenen mesaj: "İnternet gelince gönderilecek."
      expect(find.text('İnternet gelince gönderilecek.'), findsOneWidget);
      expect(cloud.feedbacks, isEmpty);

      final queued = await container
          .read(settingsRepositoryProvider)
          .getPendingFeedbackQueue();
      expect(queued, hasLength(1));
      expect(queued.first['mesaj'], 'Çevrimdışı yazılan geri bildirim');

      // İnternet geri gelince kuyruk otomatik boşaltılır ve buluta iletilir.
      cloud.offline = false;
      checker.online = true;
      await container.read(syncCoordinatorProvider).flushAuxiliaryQueues();

      expect(cloud.feedbacks, hasLength(1));
      expect(cloud.feedbacks.first['mesaj'], 'Çevrimdışı yazılan geri bildirim');
      expect(
        await container
            .read(settingsRepositoryProvider)
            .getPendingFeedbackQueue(),
        isEmpty,
      );
    });

    testWidgets(
        'C.4: Söyle ekranında tanıma hata verirse "İnternet bağlantını kontrol et" yazar ve Geç butonu çalışır',
        (tester) async {
      final speech = _ControllableSpeechService(status: SpeechStatus.ready);
      var completed = false;

      await tester.pumpWidget(
        _buildTestApp(
          Scaffold(
            body: SpeakExercise(
              promptText: 'coffee',
              onCompleted: () => completed = true,
            ),
          ),
          overrides: [
            appConfigProvider.overrideWithValue(config),
            speechServiceProvider.overrideWithValue(speech),
            pronunciationPlayerProvider
                .overrideWithValue(_RecordingPronunciationPlayer()),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('speak_mic_button')));
      await tester.pump();
      expect(find.text('Dinliyorum'), findsOneWidget);

      // Konuşma tanıma hata versin (örn. internet yok).
      speech.activeOnError?.call();
      await tester.pump();

      expect(find.byKey(const Key('speak_error_message')), findsOneWidget);
      expect(find.text('İnternet bağlantını kontrol et'), findsOneWidget);
      expect(find.text('Geç'), findsOneWidget);

      await tester.tap(find.byKey(const Key('speak_skip_button')));
      await tester.pump();
      expect(completed, isTrue);
    });

    test(
        'C.5: Öğrenilmiş sistem kelimelerinin eksik medya paketleri internet varken arka planda indirilir',
        () async {
      final tempDir = Directory.systemTemp.createTempSync('dillia_bg_pkg_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final dbBytes = File('assets/content/content.db').readAsBytesSync();
      final pkg1Zip = ZipExtractor.buildDeterministicZip({
        'ses/pkg1.mp3': Uint8List.fromList(List<int>.filled(80, 1)),
      });
      final pkg2Zip = ZipExtractor.buildDeterministicZip({
        'ses/pkg2.mp3': Uint8List.fromList(List<int>.filled(80, 2)),
      });
      final pkg3Zip = ZipExtractor.buildDeterministicZip({
        'ses/pkg3.mp3': Uint8List.fromList(List<int>.filled(80, 3)),
      });

      final remote = _InMemoryContentRemote()
        ..files['content_v1.db'] = dbBytes
        ..files['pkg_001.zip'] = pkg1Zip
        ..files['pkg_002.zip'] = pkg2Zip
        ..files['pkg_003.zip'] = pkg3Zip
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
              'toWordId': 'w0030',
              'name': 'pkg_001.zip',
              'size': pkg1Zip.length,
              'sha256': sha256.convert(pkg1Zip).toString(),
            },
            {
              'id': 'pkg_002',
              'fromWordId': 'w0031',
              'toWordId': 'w0060',
              'name': 'pkg_002.zip',
              'size': pkg2Zip.length,
              'sha256': sha256.convert(pkg2Zip).toString(),
            },
            {
              'id': 'pkg_003',
              'fromWordId': 'w0061',
              'toWordId': 'w0100',
              'name': 'pkg_003.zip',
              'size': pkg3Zip.length,
              'sha256': sha256.convert(pkg3Zip).toString(),
            },
          ],
        });

      final updater = ContentUpdater(contentRootDir: tempDir, remote: remote);
      // Başlangıçta yalnızca ilk paket (pkg_001) indirilir.
      expect(
        await updater.checkAndUpdate(initialPackageCount: 1),
        ContentUpdateStatus.updated,
      );
      expect(updater.isWordMediaReady('w0045'), isFalse);
      expect(updater.isWordMediaReady('w0080'), isFalse);

      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(userDb.closeForRemoval);
      // Kullanıcı başka cihazdan w0045 (pkg_002) öğrenmiş olsun (w0080 henüz öğrenilmemiş).
      await FirstLearningRepository(userDb, config).completeGroup(
        groupWordIds: const ['w0045'],
        kaynak: WordSource.sistem,
        cihazId: 'dev-bg',
        nowLocal: DateTime(2026, 12, 28, 10),
      );

      final checker = _FakeNetworkChecker(false);
      // İnternet yokken indirme başlamaz, çökme olmaz.
      expect(
        await updater.downloadMissingLearnedWordPackages(
          userDb: userDb,
          networkChecker: checker,
        ),
        0,
      );
      expect(updater.isWordMediaReady('w0045'), isFalse);

      // İnternet gelince yalnızca öğrenilmiş kelimenin eksik paketi (pkg_002) indirilir!
      checker.online = true;
      expect(
        await updater.downloadMissingLearnedWordPackages(
          userDb: userDb,
          networkChecker: checker,
        ),
        1,
      );
      expect(updater.isWordMediaReady('w0045'), isTrue);
      expect(updater.resolveAudioFile('pkg2.mp3'), isNotNull);
      // Öğrenilmemiş pkg_003 gereksiz yere indirilmez.
      expect(updater.isWordMediaReady('w0080'), isFalse);
    });

    testWidgets(
        'C.0: Uygulama kabuğunda çevrimdışıyken sürekli duran bir "internet yok" bandı bulunmaz',
        (tester) async {
      final contentDb =
          ContentDatabase.readOnlyFile(File('assets/content/content.db'));
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await contentDb.close();
        await userDb.closeForRemoval();
      });

      final cloud = _ConfigurableCloudStore()..offline = true;
      final checker = _FakeNetworkChecker(false);

      await tester.pumpWidget(
        _buildTestApp(
          const AppShell(),
          overrides: [
            appConfigProvider.overrideWithValue(config),
            deviceIdProvider.overrideWithValue('dev-nobanner'),
            contentDatabaseProvider.overrideWithValue(contentDb),
            dbProvider.overrideWithValue(userDb),
            cloudSyncStoreProvider.overrideWithValue(cloud),
            networkCheckerProvider.overrideWithValue(checker),
            pronunciationPlayerProvider
                .overrideWithValue(_RecordingPronunciationPlayer()),
            speechServiceProvider
                .overrideWithValue(_ControllableSpeechService(
              status: SpeechStatus.unavailable,
            )),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('İnternet yok'), findsNothing);
      expect(find.textContaining('Çevrimdışı'), findsNothing);
    });
  });

  group('Grup D — Egzersiz kuralları ve şıklı sorularda tik işareti kaldırma', () {
    final apple = _makeWord(
      id: 'w1',
      en: 'apple',
      tr: 'elma',
      ornekEn: 'I eat an apple today.',
      ornekTr: 'Bugün bir elma yerim.',
    );
    final book = _makeWord(
      id: 'w2',
      en: 'book',
      tr: 'kitap',
      ornekEn: 'Read a book.',
      ornekTr: 'Bir kitap oku.',
    );

    testWidgets(
        'D.1 & Ek Madde: Tüm egzersizlerde yanlış cevapta doğruyu göstererek 2 sn bekler, doğruda 600 ms bekler ve şıklı sorularda doğru cevapta tik işareti çıkmaz',
        (tester) async {
      // 1) MultipleChoice: doğru cevapta tik işareti YOK ve 600ms'de geçer
      bool? mcResult;
      await tester.pumpWidget(
        _buildTestApp(
          Scaffold(
            body: MultipleChoiceExercise(
              target: apple,
              options: [apple, book],
              mode: MultipleChoiceMode.trToEn,
              onCompleted: (ok) => mcResult = ok,
            ),
          ),
          overrides: [
            appConfigProvider.overrideWithValue(config),
            pronunciationPlayerProvider
                .overrideWithValue(_RecordingPronunciationPlayer()),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mc_option_w1')));
      await tester.pump();
      expect(find.byIcon(Icons.check), findsNothing);
      await tester.pump(const Duration(milliseconds: 650));
      expect(mcResult, isTrue);

      // 2) FillInBlank: yanlış cevapta 1.5 sn'de hala bekler (tik işareti yok), 2 sn'de tamamlanır
      bool? fibResult;
      await tester.pumpWidget(
        _buildTestApp(
          Scaffold(
            body: FillInBlankExercise(
              target: apple,
              options: [apple, book],
              onCompleted: (ok) => fibResult = ok,
            ),
          ),
          overrides: [
            appConfigProvider.overrideWithValue(config),
            pronunciationPlayerProvider
                .overrideWithValue(_RecordingPronunciationPlayer()),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('fill_option_w2')));
      await tester.pump();
      expect(find.byIcon(Icons.check), findsNothing);
      await tester.pump(const Duration(milliseconds: 1500));
      expect(fibResult, isNull);
      await tester.pump(const Duration(milliseconds: 600));
      expect(fibResult, isFalse);

      // 3) LetterScramble: yanlış cevapta doğruyu gösterir ve 2 sn bekler
      bool? scrambleResult;
      final twoCharWord = _makeWord(id: 'w_go', en: 'go', tr: 'gitmek');
      await tester.pumpWidget(
        _buildTestApp(
          Scaffold(
            body: LetterScrambleExercise(
              target: twoCharWord,
              random: Random(1), // _bank = ['o', 'g']
              onCompleted: (ok) => scrambleResult = ok,
            ),
          ),
          overrides: [
            appConfigProvider.overrideWithValue(config),
            pronunciationPlayerProvider
                .overrideWithValue(_RecordingPronunciationPlayer()),
          ],
        ),
      );
      await tester.pumpAndSettle();
      // 'o' sonra 'g' seç -> "og" (yanlış!)
      await tester.tap(find.byKey(const Key('scramble_bank_0')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('scramble_bank_1')));
      await tester.pump();
      expect(find.byKey(const Key('scramble_correct_answer')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1500));
      expect(scrambleResult, isNull);
      await tester.pump(const Duration(milliseconds: 600));
      expect(scrambleResult, isFalse);

      // 4) SentenceBuild: yanlış cevapta doğru cümleyi gösterir ve 2 sn bekler
      bool? sbResult;
      final shortSentenceWord = _makeWord(
        id: 'w_sb',
        en: 'tea',
        tr: 'çay',
        ornekEn: 'Hot tea',
        ornekTr: 'Sıcak çay',
      );
      await tester.pumpWidget(
        _buildTestApp(
          Scaffold(
            body: SentenceBuildExercise(
              target: shortSentenceWord,
              random: Random(1), // _bank = ['tea', 'Hot']
              onCompleted: (ok) => sbResult = ok,
            ),
          ),
          overrides: [appConfigProvider.overrideWithValue(config)],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sentence_bank_0')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('sentence_bank_1')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('sentence_check_button')));
      await tester.pump();
      expect(find.byKey(const Key('sentence_correct_answer')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1500));
      expect(sbResult, isNull);
      await tester.pump(const Duration(milliseconds: 600));
      expect(sbResult, isFalse);

      // 5) Typing: yanlış cevapta doğru kelimeyi gösterir ve 2 sn bekler
      AnswerResult? typingResult;
      await tester.pumpWidget(
        _buildTestApp(
          Scaffold(
            body: TypingExercise(
              target: apple,
              onCompleted: (res) => typingResult = res,
            ),
          ),
          overrides: [
            appConfigProvider.overrideWithValue(config),
            pronunciationPlayerProvider
                .overrideWithValue(_RecordingPronunciationPlayer()),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('typing_input')), 'wrong');
      await tester.tap(find.byKey(const Key('typing_check_button')));
      await tester.pump();
      expect(find.byKey(const Key('typing_correct_answer')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1500));
      expect(typingResult, isNull);
      await tester.pump(const Duration(milliseconds: 600));
      expect(typingResult, AnswerResult.yanlis);
    });

    test(
        'D.2: Boşluk doldurma — hedef kelime örnek cümlede aynen geçmiyorsa cumledeBosluk egzersizi çıkmaz',
        () {
      const selector = ExerciseSelector();

      final exactWord = _makeWord(
        id: 'w_exact',
        en: 'apple',
        tr: 'elma',
        ornekEn: 'Apple is tasty.',
      );
      final pluralInflected = _makeWord(
        id: 'w_plural',
        en: 'apple',
        tr: 'elma',
        ornekEn: 'I bought three apples yesterday.',
      );
      final contractionTrap = _makeWord(
        id: 'w_can',
        en: 'can',
        tr: 'yapabilmek',
        ornekEn: "I can't swim fast.",
      );
      final hyphenTrap = _makeWord(
        id: 'w_well',
        en: 'well',
        tr: 'iyi',
        ornekEn: 'She is a well-known author.',
      );

      expect(
        selector.isSupported(
          ExerciseType.cumledeBosluk,
          word: WordCapabilities.fromContentWord(exactWord),
          soundEnabled: true,
          speechAvailable: false,
        ),
        isTrue,
      );
      for (final ineligible in [
        pluralInflected,
        contractionTrap,
        hyphenTrap,
      ]) {
        final caps = WordCapabilities.fromContentWord(ineligible);
        expect(caps.exampleContainsExactTarget, isFalse);
        expect(
          selector.isSupported(
            ExerciseType.cumledeBosluk,
            word: caps,
            soundEnabled: true,
            speechAvailable: false,
          ),
          isFalse,
        );
        for (var seed = 0; seed < 30; seed++) {
          final picked = selector.selectReviewExercise(
            kaynak: WordSource.sistem,
            dogruSayaci: 0,
            word: caps,
            soundEnabled: true,
            random: Random(seed),
          );
          expect(picked, isNot(ExerciseType.cumledeBosluk));
        }
      }
    });

    test(
        'D.3: Söyle — parça eşleşmesi kabul edilmez, hedefin tamamı kelime kelime söylenmiş olmalıdır (fazladan kelime olabilir)',
        () {
      // Parça / alt-dize eşleşmeleri reddedilir
      expect(
        isSpokenTargetMatched(heard: 'coff', target: 'coffee'),
        isFalse,
      );
      expect(
        isSpokenTargetMatched(heard: 'pineapple', target: 'apple'),
        isFalse,
      );
      expect(
        isSpokenTargetMatched(
          heard: 'I drink',
          target: 'I drink coffee every morning.',
        ),
        isFalse,
      );

      // Tam eşleşme ve fazladan kelimeler kabul edilir
      expect(
        isSpokenTargetMatched(heard: 'coffee', target: 'coffee'),
        isTrue,
      );
      expect(
        isSpokenTargetMatched(
          heard: 'um I want coffee please',
          target: 'coffee',
        ),
        isTrue,
      );
      expect(
        isSpokenTargetMatched(
          heard: 'well I drink coffee every morning my friend',
          target: 'I drink coffee every morning.',
        ),
        isTrue,
      );
    });

    testWidgets(
        'D.4: Eşleştirme — Türkçesi aynı olan farklı kartlar birbirinin yerine kabul edilir',
        (tester) async {
      final big = _makeWord(id: 'w_big', en: 'big', tr: 'büyük');
      final large = _makeWord(id: 'w_large', en: 'large', tr: 'Büyük');
      var completed = false;

      await tester.pumpWidget(
        _buildTestApp(
          Scaffold(
            body: MatchingExercise(
              words: [big, large],
              random: Random(7),
              onCompleted: () => completed = true,
            ),
          ),
          overrides: [
            appConfigProvider.overrideWithValue(config),
            pronunciationPlayerProvider
                .overrideWithValue(_RecordingPronunciationPlayer()),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Soldaki "big" (w_big) ile sağdaki "large"a ait "Büyük" (w_large) çapraz eşleştirilir!
      await tester.tap(find.byKey(const Key('match_left_w_big')));
      await tester.tap(find.byKey(const Key('match_right_w_large')));
      await tester.pump();
      expect(find.text('Kalan çift: 1'), findsOneWidget);

      // Kalan soldaki "large" (w_large) ile sağdaki diğer "büyük" (w_big) eşleştirilir!
      await tester.tap(find.byKey(const Key('match_left_w_large')));
      await tester.tap(find.byKey(const Key('match_right_w_big')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(completed, isTrue);
    });
  });

  group('Grup E — Zıpla tekillik, yerel seviye/rekor, ters mod playWord ve Eşleştirme rastgele seçim', () {
    test(
        'E.1: Zıpla — diğer platformun kelimesi hedefle aynı Türkçe veya İngilizceye sahip olamaz',
        () {
      final w1 = _makeWord(id: 'w1', en: 'big', tr: 'büyük');
      final w2SameTr = _makeWord(id: 'w2', en: 'large', tr: 'Büyük');
      final w3SameEn = _makeWord(id: 'w3', en: 'BIG', tr: 'iri');
      final w4Distinct = _makeWord(id: 'w4', en: 'small', tr: 'küçük');

      for (var seed = 0; seed < 40; seed++) {
        final distractor = pickZiplaDistractor(
          target: w1,
          pool: [w1, w2SameTr, w3SameEn, w4Distinct],
          random: Random(seed),
        );
        expect(distractor.id, 'w4');
        expect(normalizeEnglishAnswer(distractor.en), isNot('big'));
        expect(normalizeTurkishText(distractor.tr), isNot('büyük'));
      }
    });

    testWidgets(
        'E.2 & E.3: Zıpla — seviye ve rekor yerelde kaydedilir/yüklenir; ters modda speakEnglish yerine playWord çağrılır',
        (tester) async {
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(userDb.closeForRemoval);

      final settings = SettingsRepository(userDb, config);
      // Yerelde Seviye 5 ve En iyi seviye 7 kayıtlı olsun (Seviye >= 3 ters modu açar).
      await settings.saveZiplaProgress(level: 5, bestLevel: 7, bestScore: 42);
      final savedBefore = await settings.getZiplaProgress();
      expect(savedBefore.level, 5);
      expect(savedBefore.bestLevel, 7);
      expect(savedBefore.bestScore, 42);

      final player = _RecordingPronunciationPlayer();
      final words = [
        _makeWord(id: 'w1', en: 'coffee', tr: 'kahve', sesKelime: 'coffee.mp3'),
        _makeWord(id: 'w2', en: 'water', tr: 'su', sesKelime: 'water.mp3'),
      ];

      // Farklı tohumlarla ters mod tetiklenene kadar kontrol et: speakEnglish HİÇ çağrılmamalı,
      // ters mod açıldığında playWord çağrılmalı!
      var reverseTriggered = false;
      for (var seed = 0; seed < 25 && !reverseTriggered; seed++) {
        await tester.pumpWidget(
          _buildTestApp(
            ZiplaKelimeGameScreen(
              key: ValueKey('zipla_seed_$seed'),
              words: words,
              random: Random(seed),
            ),
            overrides: [
              appConfigProvider.overrideWithValue(config),
              dbProvider.overrideWithValue(userDb),
              pronunciationPlayerProvider.overrideWithValue(player),
            ],
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 40));

        // Kayıtlı seviye (5) ve rekor (7) ekrana yüklenmiş olmalı!
        expect(find.textContaining('Seviye 5'), findsOneWidget);
        expect(find.text('En iyi seviye: 7'), findsOneWidget);

        if (player.playWordIds.isNotEmpty) {
          reverseTriggered = true;
        }
      }

      expect(reverseTriggered, isTrue);
      expect(player.speakEnglishCalls, isEmpty);
    });

    testWidgets(
        'E.4: Eşleştirme — 5 kelimeyi sadece ilk 5 sıradan değil listenin tamamından rastgele seçer',
        (tester) async {
      final twentyWords = [
        for (var i = 1; i <= 20; i++)
          _makeWord(id: 'w_$i', en: 'word$i', tr: 'kelime$i'),
      ];

      var pickedFromBeyondFirstFive = false;
      for (var seed = 1; seed <= 10; seed++) {
        await tester.pumpWidget(
          _buildTestApp(
            Scaffold(
              body: MatchingExercise(
                key: ValueKey('match_seed_$seed'),
                words: twentyWords,
                random: Random(seed),
                onCompleted: () {},
              ),
            ),
            overrides: [
              appConfigProvider.overrideWithValue(config),
              pronunciationPlayerProvider
                  .overrideWithValue(_RecordingPronunciationPlayer()),
            ],
          ),
        );
        await tester.pumpAndSettle();

        for (var i = 6; i <= 20; i++) {
          if (find.byKey(Key('match_left_w_$i')).evaluate().isNotEmpty) {
            pickedFromBeyondFirstFive = true;
            break;
          }
        }
        if (pickedFromBeyondFirstFive) break;
      }

      expect(pickedFromBeyondFirstFive, isTrue);
    });
  });

  group('Grup F — İlk öğrenme olmayan kelimeleri ayıklama ve completeGroup hata/Tekrar dene', () {
    testWidgets(
        'F.2: İlk öğrenme devam ederken artık olmayan kelimeler oturumdan çıkarılır; hiç kalmazsa oturum silinir',
        (tester) async {
      final contentDb =
          ContentDatabase.readOnlyFile(File('assets/content/content.db'));
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await contentDb.close();
        await userDb.closeForRemoval();
      });

      final repo = FirstLearningRepository(userDb, config);

      // 1) Kısmi silinme: ['u_missing', 'u_valid'] oturumunda 'u_missing' silinmişse
      // oturum çökmeden yalnızca 'u_valid' ile devam eder.
      final validWord = _makeWord(id: 'u_valid', en: 'bridge', tr: 'köprü');
      final partialProgress = FirstLearningProgress.start(
        groupWordIds: const ['u_missing', 'u_valid'],
        speechAvailable: false,
        exampleWordIds: const [],
        kaynak: WordSource.kendi,
      );
      await repo.saveInProgress(partialProgress, nowUtc: DateTime.now().toUtc());

      await tester.pumpWidget(
        _buildTestApp(
          FirstLearningSessionScreen(
            initialProgress: partialProgress,
            allWords: [
              validWord,
              _makeWord(id: 'd1', en: 'river', tr: 'nehir'),
              _makeWord(id: 'd2', en: 'stone', tr: 'taş'),
            ],
            kaynak: WordSource.kendi,
          ),
          overrides: [
            appConfigProvider.overrideWithValue(config),
            deviceIdProvider.overrideWithValue('dev-prune'),
            contentDatabaseProvider.overrideWithValue(contentDb),
            dbProvider.overrideWithValue(userDb),
            pronunciationPlayerProvider
                .overrideWithValue(_RecordingPronunciationPlayer()),
            speechServiceProvider.overrideWithValue(
              _ControllableSpeechService(status: SpeechStatus.unavailable),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      final savedAfterPrune = await repo.loadInProgress();
      expect(savedAfterPrune, isNotNull);
      expect(savedAfterPrune!.groupWordIds, ['u_valid']);
      expect(find.text('köprü'), findsOneWidget);

      // 2) Hiç kelime kalmazsa: tüm kelimeleri silinmiş kendi kelime oturumu Ana Sayfa'da otomatik silinir.
      final ghostProgress = FirstLearningProgress.start(
        groupWordIds: const ['deleted_1', 'deleted_2'],
        speechAvailable: false,
        exampleWordIds: const [],
        kaynak: WordSource.kendi,
      );
      await repo.saveInProgress(ghostProgress, nowUtc: DateTime.now().toUtc());
      expect(await repo.loadInProgress(), isNotNull);

      await tester.pumpWidget(
        _buildTestApp(
          const Scaffold(body: HomeScreen()),
          overrides: [
            appConfigProvider.overrideWithValue(config),
            deviceIdProvider.overrideWithValue('dev-prune-home'),
            contentDatabaseProvider.overrideWithValue(contentDb),
            dbProvider.overrideWithValue(userDb),
            pronunciationPlayerProvider
                .overrideWithValue(_RecordingPronunciationPlayer()),
            speechServiceProvider.overrideWithValue(
              _ControllableSpeechService(status: SpeechStatus.unavailable),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home_resume_session_card')), findsNothing);
      expect(await repo.loadInProgress(), isNull);
    });

    testWidgets(
        'F.3: completeGroup hata verirse hata mesajı ve "Tekrar dene" gösterilir; tekrar denenince tamamlanır',
        (tester) async {
      final contentDb =
          ContentDatabase.readOnlyFile(File('assets/content/content.db'));
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await contentDb.close();
        await userDb.closeForRemoval();
      });

      final flakyRepo = _FlakyFirstLearningRepository(userDb, config);
      final w1 = _makeWord(id: 'w0001', en: 'coffee', tr: 'kahve');
      final w2 = _makeWord(id: 'w0002', en: 'tea', tr: 'çay');
      final w3 = _makeWord(id: 'w0003', en: 'water', tr: 'su');

      // Tur 2'nin tek kelimesi kalmış oturum: doğru cevaplanınca doğrudan completeGroup çalışır.
      final lastStepProgress = FirstLearningProgress(
        groupWordIds: const ['w0001'],
        round: FirstLearningRound.tur2Choice3,
        roundQueue: const ['w0001'],
        retriedInRound: const {},
        speechAvailable: false,
        exampleWordIds: const [],
      );

      await tester.pumpWidget(
        _buildTestApp(
          FirstLearningSessionScreen(
            initialProgress: lastStepProgress,
            allWords: [w1, w2, w3],
          ),
          overrides: [
            appConfigProvider.overrideWithValue(config),
            deviceIdProvider.overrideWithValue('dev-flaky-first'),
            contentDatabaseProvider.overrideWithValue(contentDb),
            dbProvider.overrideWithValue(userDb),
            firstLearningRepositoryProvider.overrideWithValue(flakyRepo),
            pronunciationPlayerProvider
                .overrideWithValue(_RecordingPronunciationPlayer()),
            speechServiceProvider.overrideWithValue(
              _ControllableSpeechService(status: SpeechStatus.unavailable),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Son soruyu doğru cevapla -> completeGroup ilk denemede hata fırlatır!
      await tester.tap(find.byKey(const Key('mc_option_w0001')));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      expect(flakyRepo.attempts, 1);
      expect(
        find.byKey(const Key('first_learning_complete_error_message')),
        findsOneWidget,
      );
      expect(find.text('Kaydedilemedi. Tekrar dene.'), findsOneWidget);
      expect(
        find.byKey(const Key('first_learning_complete_retry_button')),
        findsOneWidget,
      );
      expect(find.text('Tekrar dene'), findsOneWidget);

      // Hatayı kaldır ve "Tekrar dene"ye dokun -> başarıyla kaydedilir ve özet ekranı açılır!
      flakyRepo.failNextComplete = false;
      await tester.tap(
        find.byKey(const Key('first_learning_complete_retry_button')),
      );
      await tester.pumpAndSettle();

      expect(flakyRepo.attempts, 2);
      expect(find.text('Oturum tamam'), findsOneWidget);
      expect(await ReviewRepository(userDb).getAllEvents(), hasLength(1));
    });
  });

  group('Grup G — com.dillia.app paket geçişi, hesap yalıtımlı çıkış/tekrar giriş ve geri bildirim (11. madde)', () {
    test(
        'G.1: Android paket adı, Kotlin dosyaları, kanal, Firebase seçenekleri ve google-services.json com.dillia.app ile uyumludur',
        () {
      final env = AppEnvironment.fromDartDefines();
      expect(env.storePackageId, 'com.dillia.app');
      expect(env.firebaseIosBundleId, 'com.dillia.app');
      expect(SystemSettingsLauncher.channel.name, 'com.dillia.app/system');
      expect(
        DefaultFirebaseOptions.android.appId,
        '1:146539801263:android:4c3e474b0b973c03d9425a',
      );

      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      expect(gradle, contains('namespace = "com.dillia.app"'));
      expect(gradle, contains('applicationId = "com.dillia.app"'));
      expect(gradle, isNot(contains('com.dillia.dillia')));

      expect(
        File('android/app/src/main/kotlin/com/dillia/dillia').existsSync(),
        isFalse,
      );
      final mainKt = File(
        'android/app/src/main/kotlin/com/dillia/app/MainActivity.kt',
      ).readAsStringSync();
      expect(mainKt, contains('package com.dillia.app'));
      expect(mainKt, contains('"com.dillia.app/system"'));

      final receiverKt = File(
        'android/app/src/main/kotlin/com/dillia/app/ReminderReceivers.kt',
      ).readAsStringSync();
      expect(receiverKt, contains('package com.dillia.app'));

      final proguard =
          File('android/app/proguard-rules.pro').readAsStringSync();
      expect(proguard, contains('-keep class com.dillia.app.** { *; }'));

      final googleServices = jsonDecode(
        File('android/app/google-services.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final clients = (googleServices['client'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final newAppClient = clients.firstWhere(
        (c) =>
            ((c['client_info'] as Map<String, dynamic>)['android_client_info']
                as Map<String, dynamic>)['package_name'] ==
            'com.dillia.app',
      );
      expect(
        (newAppClient['client_info'] as Map<String, dynamic>)['mobilesdk_app_id'],
        '1:146539801263:android:4c3e474b0b973c03d9425a',
      );
    });

    testWidgets(
        'G.2: Sadece kelime eklenmişken (öğrenme olmadan) çevrimdışı çıkışta yerel DB silinmez, tam uyarı metni çıkar, misafir ve başka hesap bu kelimeyi görmez, aynı hesap tekrar girince buluta yüklenir',
        (tester) async {
      final tempDir =
          Directory.systemTemp.createTempSync('dillia_word_only_signout_');
      final contentDb =
          ContentDatabase.readOnlyFile(File('assets/content/content.db'));
      final cloud = _ConfigurableCloudStore()
        ..accounts.addAll(['uid_alice', 'uid_bob']);
      final checker = _FakeNetworkChecker(true);
      final fakeAuth = _FakeGoogleAuthService.withStore(
        store: cloud,
        checker: checker,
      );

      final manager = UserDatabaseManager(tempDir);
      final initialLocal = await tester.runAsync(
        () => manager.openForUid(null),
      );

      final container = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          appSupportDirectoryProvider.overrideWithValue(tempDir),
          deviceIdProvider.overrideWithValue('dev-isolation'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          initialUserDatabaseProvider.overrideWithValue(initialLocal!.database),
          cloudSyncStoreProvider.overrideWithValue(cloud),
          networkCheckerProvider.overrideWithValue(checker),
          googleAuthServiceProvider.overrideWithValue(fakeAuth),
          pronunciationPlayerProvider
              .overrideWithValue(_RecordingPronunciationPlayer()),
          speechServiceProvider
              .overrideWithValue(_ControllableSpeechService()),
        ],
      );

      // 1) Alice giriş yapar ve internet kesildikten sonra HİÇ öğrenme yapmadan SADECE bir kelime ekler.
      await tester.runAsync(() async {
        fakeAuth.nextSignInUid = 'uid_alice';
        expect(
          await container
              .read(accountSessionControllerProvider)
              .signInExistingAndLoad(),
          isTrue,
        );
        expect(container.read(activeAccountUidProvider), 'uid_alice');

        cloud.offline = true;
        checker.online = false;
        await container.read(userWordsRepositoryProvider).addWord(
              en: 'lantern',
              tr: 'fener',
            );
        expect(
          await container.read(reviewRepositoryProvider).getAllEvents(),
          isEmpty,
        );
        expect(cloud.wordsByUid['uid_alice'], isNull);
      });

      // 2) Alice Profil ekranından çıkış yapar -> tam istenen uyarı metni görünür!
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

      await tester.tap(find.byKey(const Key('profile_sign_out_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_sign_out_button')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Kaydedilmemiş verilerin bu telefonda duruyor, tekrar giriş yapınca yüklenecek.',
        ),
        findsOneWidget,
      );

      // Widget ağacını kaldırıp çoklu hesap geçişlerini gerçek dosya G/Ç (runAsync) altında doğrula.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      await tester.runAsync(() async {
        // Alice'in yerel veritabanı dosyası SİLİNMEDİ!
        final aliceDbFile = manager.fileForUid('uid_alice');
        expect(aliceDbFile.existsSync(), isTrue);

        // 3) Misafir oturumu Alice'in kelimesini GÖREMEZ!
        expect(container.read(activeAccountUidProvider), isNull);
        expect(
          await container
              .read(userWordsRepositoryProvider)
              .getAllActiveWords(),
          isEmpty,
        );

        // 4) İnternet gelir ve BAŞKA bir hesap (Bob) giriş yapar -> Bob Alice'in kelimesini GÖREMEZ!
        cloud.offline = false;
        checker.online = true;
        fakeAuth.nextSignInUid = 'uid_bob';
        expect(
          await container
              .read(accountSessionControllerProvider)
              .signInExistingAndLoad(),
          isTrue,
        );
        expect(container.read(activeAccountUidProvider), 'uid_bob');
        expect(
          await container
              .read(userWordsRepositoryProvider)
              .getAllActiveWords(),
          isEmpty,
        );
        expect(cloud.wordsByUid['uid_bob'], isNull);
        expect(aliceDbFile.existsSync(), isTrue);

        // Bob çıkış yapar (gönderilmemiş verisi olmadığı için Bob'un yerel DB'si silinir).
        expect(
          await container.read(accountSessionControllerProvider).signOut(),
          SignOutOutcome.signedOut,
        );
        expect(manager.fileForUid('uid_bob').existsSync(), isFalse);

        // 5) Alice tekrar giriş yapar -> korunmuş "lantern" kelimesi otomatik olarak buluta yüklenir!
        fakeAuth.nextSignInUid = 'uid_alice';
        expect(
          await container
              .read(accountSessionControllerProvider)
              .signInExistingAndLoad(),
          isTrue,
        );
        expect(container.read(activeAccountUidProvider), 'uid_alice');

        final aliceActiveWords = await container
            .read(userWordsRepositoryProvider)
            .getAllActiveWords();
        expect(aliceActiveWords.map((w) => w.en), contains('lantern'));
        expect(
          cloud.wordsByUid['uid_alice']?.values.map((m) => m['en']),
          contains('lantern'),
        );

        // Temiz kapatma
        final activeDb = container.read(userDatabaseProvider);
        container.dispose();
        await activeDb.closeForRemoval();
        await contentDb.close();
        if (tempDir.existsSync()) {
          try {
            tempDir.deleteSync(recursive: true);
          } catch (_) {}
        }
      });
    });

    test(
        'G.3 (dillia_duzeltmeler.md 11. madde): Çevrimdışı geri bildirim ilk yeniden denemede hâlâ çevrimdışı olunsa bile zamanlayıcıyla denemeye devam eder, internet gelince otomatik gönderilir ve giriş/çıkışta kaybolmaz',
        () async {
      final tempDir =
          Directory.systemTemp.createTempSync('dillia_fb_item11_');
      final cloud = _ConfigurableCloudStore()
        ..accounts.add('uid_fb')
        ..offline = true;
      final checker = _FakeNetworkChecker(false);
      final fakeAuth = _FakeGoogleAuthService.withStore(
        store: cloud,
        checker: checker,
      );
      final sync = SyncService(cloud: cloud, config: config);
      final coordinator = SyncCoordinator(
        syncService: sync,
        networkChecker: checker,
        enableBackgroundTimers: true,
        feedbackRetryScheduleOverride: const [
          Duration(milliseconds: 35),
          Duration(milliseconds: 45),
        ],
      );

      final manager = UserDatabaseManager(tempDir);
      final initialLocal = await manager.openForUid(null);
      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          appSupportDirectoryProvider.overrideWithValue(tempDir),
          deviceIdProvider.overrideWithValue('dev-fb-11'),
          initialUserDatabaseProvider.overrideWithValue(initialLocal.database),
          cloudSyncStoreProvider.overrideWithValue(cloud),
          networkCheckerProvider.overrideWithValue(checker),
          googleAuthServiceProvider.overrideWithValue(fakeAuth),
          syncServiceProvider.overrideWithValue(sync),
          syncCoordinatorProvider.overrideWithValue(coordinator),
        ],
      );
      addTearDown(() async {
        coordinator.dispose();
        try {
          await container.read(userDatabaseProvider).closeForRemoval();
        } catch (_) {}
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      coordinator.bind(uid: null, db: container.read(userDatabaseProvider));

      // 1) Misafirken çevrimdışı geri bildirim kuyruğa alınır ve arka plan zamanlayıcısı başlar.
      await container.read(settingsRepositoryProvider).enqueuePendingFeedback({
        'id': 'fb_offline_1',
        'kategori': 'oneri',
        'mesaj': 'Uçak modunda yazılan öneri',
        'uid': null,
        'cihaz_id': 'dev-fb-11',
        'surum': '0.1.0+1',
        'olusturma_zamani': 1700000000000,
      });
      coordinator.scheduleFeedbackRetry();

      // İlk iki zamanlayıcı turunda internet hâlâ kapalı -> kuyruk korunur ve zamanlayıcı sönmez!
      await Future<void>.delayed(const Duration(milliseconds: 110));
      expect(cloud.feedbacks, isEmpty);
      expect(
        await container
            .read(settingsRepositoryProvider)
            .getPendingFeedbackQueue(),
        hasLength(1),
      );

      // 2) Kullanıcı uygulamayı hiç kapatmadan uçak modundan çıkar -> zamanlayıcı otomatik gönderir!
      cloud.offline = false;
      checker.online = true;
      await Future<void>.delayed(const Duration(milliseconds: 120));

      expect(cloud.feedbacks, hasLength(1));
      expect(cloud.feedbacks.first['id'], 'fb_offline_1');
      expect(
        await container
            .read(settingsRepositoryProvider)
            .getPendingFeedbackQueue(),
        isEmpty,
      );

      // 3) Giriş yapılmış hesapta çevrimdışı geri bildirim gönderilip hemen çıkış yapılsa bile kaybolmaz!
      fakeAuth.nextSignInUid = 'uid_fb';
      expect(
        await container
            .read(accountSessionControllerProvider)
            .signInExistingAndLoad(),
        isTrue,
      );
      coordinator.bind(
        uid: 'uid_fb',
        db: container.read(userDatabaseProvider),
      );

      cloud.offline = true;
      checker.online = false;
      await container.read(settingsRepositoryProvider).enqueuePendingFeedback({
        'id': 'fb_offline_2',
        'kategori': 'hata',
        'mesaj': 'Hesap açıkken uçak modunda yazılan hata bildirimi',
        'uid': 'uid_fb',
        'cihaz_id': 'dev-fb-11',
        'surum': '0.1.0+1',
        'olusturma_zamani': 1700000005000,
      });

      // İnternet yokken çıkış yap -> bekleyen geri bildirim yeni yerel DB'ye korunarak aktarılır!
      await container.read(accountSessionControllerProvider).signOut();
      coordinator.bind(uid: null, db: container.read(userDatabaseProvider));
      expect(
        await container
            .read(settingsRepositoryProvider)
            .getPendingFeedbackQueue(),
        hasLength(1),
      );

      // İnternet gelince otomatik olarak buluta gönderilir!
      cloud.offline = false;
      checker.online = true;
      await coordinator.flushAuxiliaryQueues();
      expect(cloud.feedbacks.map((f) => f['id']), contains('fb_offline_2'));
      expect(
        await container
            .read(settingsRepositoryProvider)
            .getPendingFeedbackQueue(),
        isEmpty,
      );
    });
  });
}
