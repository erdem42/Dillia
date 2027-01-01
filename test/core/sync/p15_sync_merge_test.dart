import 'dart:io';

import 'package:dillia/core/config/app_config.dart';
import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/database/user_database_manager.dart';
import 'package:dillia/core/entitlements/entitlements.dart';
import 'package:dillia/core/quota/quota_repository.dart';
import 'package:dillia/core/repositories/first_learning_repository.dart';
import 'package:dillia/core/repositories/review_repository.dart';
import 'package:dillia/core/repositories/user_words_repository.dart';
import 'package:dillia/core/sync/sync_service.dart';
import 'package:dillia/core/theme/app_theme.dart';
import 'package:dillia/features/onboarding/onboarding_flow_screen.dart';
import 'package:dillia/l10n/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _InMemoryCloudStore extends CloudSyncStore {
  final Set<String> accounts = {};
  final Map<String, Map<String, Map<String, Object?>>> eventsByUid = {};
  final Map<String, Map<String, Map<String, Object?>>> wordsByUid = {};
  final Map<String, Map<String, Map<String, Object?>>> listsByUid = {};

  bool offline = false;
  int? failAfterUploads;
  int _uploadCounter = 0;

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
    if (offline) throw StateError('offline');
    _uploadCounter++;
    if (failAfterUploads != null && _uploadCounter > failAfterUploads!) {
      throw StateError('simulated crash mid-sync');
    }
    // Guvenlik dogrulamasi: premium veya kullanici_id alani buluta gitmez.
    expect(eventData.containsKey('premium'), isFalse);
    expect(eventData.containsKey('kullanici_id'), isFalse);

    final id = eventData['olay_id'] as String;
    final map = eventsByUid.putIfAbsent(uid, () => {});
    final serverMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    map[id] = {...eventData, 'sunucu_zamani': serverMs};
    return serverMs;
  }

  @override
  Future<List<Map<String, Object?>>> fetchEvents(String uid) async {
    if (offline) throw StateError('offline');
    return (eventsByUid[uid]?.values ?? const []).toList();
  }

  @override
  Future<void> putUserWord(String uid, Map<String, Object?> wordData) async {
    if (offline) throw StateError('offline');
    // Yerel medya yollari yedege girmez!
    expect(wordData.containsKey('gorsel_yolu'), isFalse);
    expect(wordData.containsKey('ses_yolu'), isFalse);
    final id = wordData['id'] as String;
    wordsByUid.putIfAbsent(uid, () => {})[id] = Map.of(wordData);
  }

  @override
  Future<List<Map<String, Object?>>> fetchUserWords(String uid) async {
    if (offline) throw StateError('offline');
    return (wordsByUid[uid]?.values ?? const []).toList();
  }

  @override
  Future<void> putUserList(String uid, Map<String, Object?> listData) async {
    if (offline) throw StateError('offline');
    final id = listData['id'] as String;
    listsByUid.putIfAbsent(uid, () => {})[id] = Map.of(listData);
  }

  @override
  Future<List<Map<String, Object?>>> fetchUserLists(String uid) async {
    if (offline) throw StateError('offline');
    return (listsByUid[uid]?.values ?? const []).toList();
  }

  @override
  Future<void> deleteUserTree(String uid) async {
    accounts.remove(uid);
    eventsByUid.remove(uid);
    wordsByUid.remove(uid);
    listsByUid.remove(uid);
  }
}

AppConfig _loadConfig() =>
    AppConfig.fromJsonString(File(AppConfig.assetPath).readAsStringSync());

void main() {
  late AppConfig config;
  late _InMemoryCloudStore cloud;
  late SyncService syncService;

  setUp(() {
    config = _loadConfig();
    cloud = _InMemoryCloudStore();
    syncService = SyncService(cloud: cloud, config: config);
  });

  test('birlestirme iki kez calisinca ve yarida kesilince cift olay olmaz',
      () async {
    final localDb = UserDatabase(NativeDatabase.memory());
    final accountDb = UserDatabase(NativeDatabase.memory());
    addTearDown(() async {
      await localDb.close();
      await accountDb.close();
    });

    final now = DateTime(2026, 12, 16, 10);
    await FirstLearningRepository(localDb, config).completeGroup(
      groupWordIds: const ['w0001', 'w0002', 'w0003'],
      kaynak: WordSource.sistem,
      cihazId: 'dev-local',
      nowLocal: now,
    );

    // 1. Birlestirme ortasinda hata (1 olay sonrasi kesilir) -> yerel veri durur.
    cloud.failAfterUploads = 1;
    await expectLater(
      () => syncService.mergeLocalIntoAccount(
        uid: 'uid_1',
        localDb: localDb,
        accountDb: accountDb,
      ),
      throwsStateError,
    );
    expect(await ReviewRepository(localDb).getAllEvents(), hasLength(3));

    // 2. Tekrar calistir -> tamamlanir, cift olay yok.
    cloud.failAfterUploads = null;
    await syncService.mergeLocalIntoAccount(
      uid: 'uid_1',
      localDb: localDb,
      accountDb: accountDb,
    );
    expect(await ReviewRepository(accountDb).getAllEvents(), hasLength(3));

    // 3. Ikinci kez calistir -> sonuc ayni, cift olay yok.
    await syncService.mergeLocalIntoAccount(
      uid: 'uid_1',
      localDb: localDb,
      accountDb: accountDb,
    );
    expect(await ReviewRepository(accountDb).getAllEvents(), hasLength(3));
    expect(cloud.eventsByUid['uid_1']!.length, 3);
  });

  test(
      'gonderilmemis veriyle cikis yerel dosyayi silmez; esitlenince cikis yerel dosyayi siler',
      () async {
    final tempDir = Directory.systemTemp.createTempSync('dillia_signout_');
    addTearDown(() => tempDir.deleteSync(recursive: true));

    final manager = UserDatabaseManager(tempDir);
    final opened = await manager.openForUid('uid_a');
    await FirstLearningRepository(opened.database, config).completeGroup(
      groupWordIds: const ['w0001'],
      kaynak: WordSource.sistem,
      cihazId: 'dev-a',
      nowLocal: DateTime(2026, 12, 16, 10),
    );

    // Cevrimdisiyken cikis -> unsyncedKeptLocal, hesap dosyasi silinmez!
    cloud.offline = true;
    final kept = await syncService.signOut(
      uid: 'uid_a',
      db: opened.database,
      dbFile: opened.file,
    );
    expect(kept, SignOutOutcome.unsyncedKeptLocal);
    expect(opened.file.existsSync(), isTrue);

    // Cevrimici olunca ayni hesap tekrar acilir, buluta yuklenir ve temiz cikista yerel dosya silinir.
    cloud.offline = false;
    final reopened = await manager.openForUid('uid_a');
    final guestDb = UserDatabase(NativeDatabase.memory());
    addTearDown(guestDb.close);
    await syncService.mergeLocalIntoAccount(
      uid: 'uid_a',
      localDb: guestDb,
      accountDb: reopened.database,
    );
    expect(cloud.eventsByUid['uid_a'], hasLength(1));

    final cleaned = await syncService.signOut(
      uid: 'uid_a',
      db: reopened.database,
      dbFile: reopened.file,
    );
    expect(cleaned, SignOutOutcome.signedOut);
    expect(reopened.file.existsSync(), isFalse);
  });

  test(
      'iki cihaz birlesince durum ve hak ortak hesaplanir; silinen kendi kelimesi geri gelmez',
      () async {
    final devA = UserDatabase(NativeDatabase.memory());
    final devB = UserDatabase(NativeDatabase.memory());
    addTearDown(() async {
      await devA.close();
      await devB.close();
    });

    final now = DateTime(2026, 12, 16, 10);

    // Cihaz A: 2 kelime ogren + 1 kendi kelimesi ekle ve sil.
    await FirstLearningRepository(devA, config).completeGroup(
      groupWordIds: const ['w0001', 'w0002'],
      kaynak: WordSource.sistem,
      cihazId: 'dev-A',
      nowLocal: now,
    );
    final wordsRepoA = UserWordsRepository(devA, config);
    final ownWord = await wordsRepoA.addWord(
      en: 'kettle',
      tr: 'çaydanlık',
      nowUtc: now.toUtc(),
    );

    await syncService.syncAccount(uid: 'uid_shared', db: devA);
    await syncService.syncAccount(uid: 'uid_shared', db: devB);

    // Cihaz B'de kendi kelimesi gorunuyor.
    expect(await UserWordsRepository(devB, config).getAllActiveWords(), hasLength(1));

    // Cihaz A kelimeyi siler (tombstone), Cihaz B 2 yeni kelime daha ogrenir.
    await wordsRepoA.softDeleteWord(
      ownWord.id,
      nowUtc: now.toUtc().add(const Duration(minutes: 5)),
    );
    await FirstLearningRepository(devB, config).completeGroup(
      groupWordIds: const ['w0003', 'w0004'],
      kaynak: WordSource.sistem,
      cihazId: 'dev-B',
      nowLocal: now.add(const Duration(minutes: 6)),
    );

    // Iki cihaz yeniden esitlenir.
    await syncService.syncAccount(uid: 'uid_shared', db: devA);
    await syncService.syncAccount(uid: 'uid_shared', db: devB);
    await syncService.syncAccount(uid: 'uid_shared', db: devA);

    // Silinen kendi kelimesi Cihaz B'de geri gelmiyor!
    expect(await UserWordsRepository(devB, config).getAllActiveWords(), isEmpty);

    // Hak ortak: 2 + 2 = 4 kullanildi -> kalan 1.
    final quotaA = await QuotaRepository(devA, config).loadTodayStatus(
      nowLocal: now,
      entitlements: Entitlements.free,
    );
    final quotaB = await QuotaRepository(devB, config).loadTodayStatus(
      nowLocal: now,
      entitlements: Entitlements.free,
    );
    expect(quotaA.remaining, 1);
    expect(quotaB.remaining, 1);
  });

  test('hesap silince bulut ve yerel veri silinir', () async {
    final tempDir = Directory.systemTemp.createTempSync('dillia_delete_');
    addTearDown(() => tempDir.deleteSync(recursive: true));

    final opened = await UserDatabaseManager(tempDir).openForUid('uid_del');
    await FirstLearningRepository(opened.database, config).completeGroup(
      groupWordIds: const ['w0001'],
      kaynak: WordSource.sistem,
      cihazId: 'dev-1',
      nowLocal: DateTime(2026, 12, 16, 10),
    );
    await syncService.syncAccount(uid: 'uid_del', db: opened.database);
    expect(cloud.eventsByUid['uid_del'], isNotEmpty);

    await syncService.deleteAccount(
      uid: 'uid_del',
      db: opened.database,
      dbFile: opened.file,
    );

    expect(cloud.eventsByUid['uid_del'], isNull);
    expect(opened.file.existsSync(), isFalse);
  });

  testWidgets('Onboarding akisi: kayitli hesap ve kayit bulunamadi ekranlari',
      (tester) async {
    var completed = false;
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
            onComplete: () => completed = true,
            onGoogleSignUp: () async => false, // zaten kayit var
            onGoogleSignIn: () async => false, // kayit bulunamadi
          ),
        ),
      ),
    );

    // Ogren -> Dil -> Seviye -> Gunluk hedef -> Tercihler -> Hatirlatma -> Nasil calisir -> Hesap olustur -> "Bu hesapla kayit var"
    await tester.tap(find.byKey(const Key('onboarding_learn_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_lang_continue')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_level_continue')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_goal_continue')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_prefs_continue')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_remind_skip')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_how_next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_google_signup')));
    await tester.pumpAndSettle();
    expect(find.text('Bu hesapla kayıt var'), findsOneWidget);

    // Giris yap -> kayit yoksa "Bu hesapla kayit bulunamadi"
    await tester.tap(find.byKey(const Key('account_exists_signin')));
    await tester.pumpAndSettle();
    expect(find.text('Bu hesapla kayıt bulunamadı'), findsOneWidget);
    expect(completed, isFalse);
  });
}
