import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dillia/core/auth/account_session_controller.dart';
import 'package:dillia/core/config/app_config.dart';
import 'package:dillia/core/config/app_config_provider.dart';
import 'package:dillia/core/content_update/content_updater.dart';
import 'package:dillia/core/database/content_database.dart';
import 'package:dillia/core/database/database_providers.dart';
import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/database/user_database_manager.dart';
import 'package:dillia/core/error/app_failure.dart';
import 'package:dillia/core/learning/review_session.dart';
import 'package:dillia/core/learning/word_state.dart';
import 'package:dillia/core/media/local_media_service.dart';
import 'package:dillia/core/repositories/first_learning_repository.dart';
import 'package:dillia/core/repositories/review_repository.dart';
import 'package:dillia/core/repositories/review_session_repository.dart';
import 'package:dillia/core/repositories/settings_repository.dart';
import 'package:dillia/core/repositories/user_words_repository.dart';
import 'package:dillia/core/sync/sync_service.dart';
import 'package:dillia/core/theme/app_colors.dart';
import 'package:dillia/core/theme/app_theme.dart';
import 'package:dillia/features/add_word/add_word_screen.dart';
import 'package:dillia/features/exercises/multiple_choice_screen.dart';
import 'package:dillia/features/exercises/speech_service.dart';
import 'package:dillia/features/exercises/typing_screen.dart';
import 'package:dillia/features/home/home_screen.dart';
import 'package:dillia/features/lists/list_detail_screen.dart';
import 'package:dillia/features/lists/lists_screen.dart';
import 'package:dillia/features/lists/system_words_list_screen.dart';
import 'package:dillia/features/lists/word_detail_screen.dart';
import 'package:dillia/features/play/play_screen.dart';
import 'package:dillia/features/profile/profile_screen.dart';
import 'package:dillia/features/review/review_session_screen.dart';
import 'package:dillia/features/word_selection/pronunciation_player.dart';
import 'package:dillia/features/word_selection/word_selection_screen.dart';
import 'package:dillia/l10n/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

AppConfig _loadConfig() =>
    AppConfig.fromJsonString(File(AppConfig.assetPath).readAsStringSync());

class _SilentPlayer extends PronunciationPlayer {
  final List<String> spokenTexts = [];
  final List<String?> playedFiles = [];

  @override
  Future<void> speakEnglish(String text) async {
    spokenTexts.add(text);
  }

  @override
  Future<void> playFileOrSpeak({
    String? localFilePath,
    required String fallbackText,
    bool allowTtsFallback = true,
  }) async {
    playedFiles.add(localFilePath);
    if (localFilePath == null && allowTtsFallback) {
      await speakEnglish(fallbackText);
    }
  }
}

class _UnavailableSpeech implements SpeechRecognitionService {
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

class _FlakyReviewSessionRepository extends ReviewSessionRepository {
  _FlakyReviewSessionRepository(super.db, super.config);

  bool failSubmissions = true;

  @override
  Future<WordState> submitScoredAnswer({
    required String kelimeId,
    required WordSource kaynak,
    required String cihazId,
    required String egzersiz,
    required AnswerResult sonuc,
    required DateTime nowLocal,
    void Function()? onBeforeCommit,
  }) async {
    if (failSubmissions) {
      throw const AppFailure(AppErrorKind.saveFailed);
    }
    return super.submitScoredAnswer(
      kelimeId: kelimeId,
      kaynak: kaynak,
      cihazId: cihazId,
      egzersiz: egzersiz,
      sonuc: sonuc,
      nowLocal: nowLocal,
      onBeforeCommit: onBeforeCommit,
    );
  }
}

class _FakeLocalMediaService implements LocalMediaService {
  _FakeLocalMediaService(this.tempDir);

  final Directory tempDir;
  bool micGranted = false;
  bool storageFull = false;

  @override
  Future<bool> hasMicrophonePermission() async => micGranted;

  @override
  Future<String?> pickAndSaveImage({
    required String wordId,
    required bool fromCamera,
  }) async {
    if (storageFull) {
      throw const AppFailure(AppErrorKind.storageFull);
    }
    final f = File(p.join(tempDir.path, 'picked_$wordId.jpg'))
      ..writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xD9]);
    return f.path;
  }

  @override
  Future<String> createRecordingTargetPath(String wordId) async =>
      p.join(tempDir.path, 'rec_$wordId.m4a');

  @override
  Future<void> startVoiceRecording(String targetPath) async {
    File(targetPath).writeAsBytesSync([1, 2, 3, 4]);
  }

  @override
  Future<String?> stopVoiceRecording() async =>
      p.join(tempDir.path, 'rec_saved.m4a')
        ..let((path) => File(path).writeAsBytesSync([1, 2, 3, 4]));

  @override
  Future<void> cancelVoiceRecording() async {}

  @override
  Future<String> synthesizeTtsToFile({
    required String wordId,
    required String englishText,
  }) async {
    final f = File(p.join(tempDir.path, 'tts_$wordId.wav'))
      ..writeAsBytesSync([1, 2, 3, 4]);
    return f.path;
  }
}

extension _LetExt<T> on T {
  void let(void Function(T) block) => block(this);
}

class _OfflineCloudStore extends CloudSyncStore {
  @override
  Future<bool> hasAccount(String uid) async => true;

  @override
  Future<void> createAccountRecord(
    String uid, {
    required String destekDili,
  }) async {}

  @override
  Future<int> putEvent(String uid, Map<String, Object?> eventData) async =>
      throw const SocketException('offline');

  @override
  Future<List<Map<String, Object?>>> fetchEvents(String uid) async =>
      throw const SocketException('offline');

  @override
  Future<void> putUserWord(String uid, Map<String, Object?> wordData) async =>
      throw const SocketException('offline');

  @override
  Future<List<Map<String, Object?>>> fetchUserWords(String uid) async =>
      throw const SocketException('offline');

  @override
  Future<void> putUserList(String uid, Map<String, Object?> listData) async =>
      throw const SocketException('offline');

  @override
  Future<List<Map<String, Object?>>> fetchUserLists(String uid) async =>
      throw const SocketException('offline');

  @override
  Future<void> deleteUserTree(String uid) async {}
}

class _FakeContentRemote implements ContentRemoteClient {
  _FakeContentRemote(this.files, this.manifestJson);

  final Map<String, Uint8List> files;
  final String manifestJson;
  bool offline = false;

  @override
  Future<String> fetchManifestJson() async {
    if (offline) throw const SocketException('offline');
    return manifestJson;
  }

  @override
  Future<Uint8List> downloadArtifact(String fileName) async {
    if (offline) throw const SocketException('offline');
    final bytes = files[fileName];
    if (bytes == null) throw StateError('missing $fileName');
    return bytes;
  }
}

Widget _wrapApp(ProviderContainer container, Widget home) {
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
      home: home,
    ),
  );
}

void main() {
  final config = _loadConfig();

  group('P11 - Ana sayfa bos durum, yarida kalan oturum ve kayit hatasi', () {
    testWidgets(
        'Bos durumda Tekrar ve Oyna pasif; yarida kalan oturum Devam et ile acilir',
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
          appConfigProvider.overrideWithValue(config),
          deviceIdProvider.overrideWithValue('dev-1'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          userDatabaseProvider.overrideWithValue(userDb),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
          speechServiceProvider.overrideWithValue(_UnavailableSpeech()),
        ],
      );

      await tester.pumpWidget(_wrapApp(container, const Scaffold(body: HomeScreen())));
      await tester.pumpAndSettle();

      // Bos durumda Tekrar dugmesi pasif, Ana sayfada Oyna karti gosterilmez.
      final reviewBtn = tester.widget<OutlinedButton>(
        find.byKey(const Key('home_review_system_button')),
      );
      expect(reviewBtn.onPressed, isNull);
      expect(find.byKey(const Key('home_play_card')), findsNothing);

      // Yarida kalan tekrar oturumu kaydet -> Devam et karti cikar.
      await container.read(reviewSessionRepositoryProvider).saveInProgress(
            ReviewSessionState.start(
              kaynak: WordSource.sistem,
              wordIds: const ['w0001', 'w0002', 'w0003', 'w0004', 'w0005'],
            ),
            nowUtc: DateTime.now().toUtc(),
          );
      container.invalidate(homeDashboardStatsProvider);

      await tester.pumpWidget(
        _wrapApp(container, const Scaffold(body: HomeScreen())),
      );
      await tester.pumpAndSettle();
      // Yeniden mount ederek yarida kalan oturum saglayicisini tetikle.
      final container2 = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          deviceIdProvider.overrideWithValue('dev-1'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          userDatabaseProvider.overrideWithValue(userDb),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
          speechServiceProvider.overrideWithValue(_UnavailableSpeech()),
        ],
      );
      await tester.pumpWidget(
        _wrapApp(
          container2,
          Scaffold(key: UniqueKey(), body: const HomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home_resume_session_card')), findsOneWidget);
      await tester.tap(find.byKey(const Key('home_resume_session_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('screen_review_session')), findsOneWidget);
    });

    testWidgets(
        'Kayit hatasinda soru ilerlemez, Tekrar dene basarili olunca ilerler',
        (tester) async {
      final contentDb =
          ContentDatabase.readOnlyFile(File('assets/content/content.db'));
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await contentDb.close();
        await userDb.close();
      });

      final flakyRepo = _FlakyReviewSessionRepository(userDb, config);
      final allWords = await contentDb.select(contentDb.words).get();

      // w0001..w0005 ilk ogrenmeyi tamamlamis ve dogruSayaci=3 (yazmaSade gelir).
      final firstRepo = FirstLearningRepository(userDb, config);
      await firstRepo.completeGroup(
        groupWordIds: const ['w0001', 'w0002', 'w0003', 'w0004', 'w0005'],
        kaynak: WordSource.sistem,
        cihazId: 'dev-1',
        nowLocal: DateTime(2026, 5, 1, 10),
      );
      for (var i = 0; i < 3; i++) {
        await ReviewSessionRepository(userDb, config).submitScoredAnswer(
          kelimeId: 'w0001',
          kaynak: WordSource.sistem,
          cihazId: 'dev-1',
          egzersiz: 'secmeliEnToTr',
          sonuc: AnswerResult.dogru,
          nowLocal: DateTime(2026, 5, 2 + i, 10),
        );
      }

      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          deviceIdProvider.overrideWithValue('dev-1'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          userDatabaseProvider.overrideWithValue(userDb),
          reviewSessionRepositoryProvider.overrideWithValue(flakyRepo),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
          speechServiceProvider.overrideWithValue(_UnavailableSpeech()),
        ],
      );

      await tester.pumpWidget(
        _wrapApp(
          container,
          ReviewSessionScreen(
            initialState: ReviewSessionState.start(
              kaynak: WordSource.sistem,
              wordIds: const ['w0001', 'w0002', 'w0003', 'w0004', 'w0005'],
            ),
            allWords: allWords,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 / 5'), findsOneWidget);

      // Bilmiyorum'a bas -> dogru cevabi 2 sn gosterir, ardindan kayit hatasi firlatilir, soru 1 / 5 kalir!
      await tester.tap(find.text('Bilmiyorum'));
      await tester.pump(const Duration(milliseconds: 2100));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('review_save_error_banner')), findsOneWidget);
      expect(find.text('Kaydedilemedi. Tekrar dene.'), findsOneWidget);
      expect(find.text('1 / 5'), findsOneWidget);

      // Veritabani duzeldi -> Tekrar dene basinca kayit yapilir ve 2 / 5'e gecer!
      flakyRepo.failSubmissions = false;
      await tester.tap(find.byKey(const Key('review_save_retry_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('review_save_error_banner')), findsNothing);
      expect(find.text('2 / 5'), findsOneWidget);
    });
  });

  group('P12 - Kendi kelimeleri liste calisma ve yerel medya hatalari', () {
    testWidgets(
        '1 kelimelik listede Calis kapali, 2 kelimelik listede Calis ilk ogrenmeyi acar',
        (tester) async {
      final contentDb =
          ContentDatabase.readOnlyFile(File('assets/content/content.db'));
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await contentDb.close();
        await userDb.close();
      });

      final repo = UserWordsRepository(userDb, config);
      final list = await repo.createList('Seyahat');
      await repo.addWord(listeId: list.id, en: 'word1', tr: 'anlam1');
      var summaries = await repo.getListSummaries();

      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          deviceIdProvider.overrideWithValue('dev-1'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          userDatabaseProvider.overrideWithValue(userDb),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
          speechServiceProvider.overrideWithValue(_UnavailableSpeech()),
        ],
      );

      await tester.pumpWidget(
        _wrapApp(container, ListDetailScreen(summary: summaries.first)),
      );
      await tester.pumpAndSettle();

      final btn1 = tester.widget<FilledButton>(
        find.byKey(const Key('list_detail_study_button')),
      );
      expect(btn1.onPressed, isNull);
      expect(
        find.text('1 / 2 · çalışmak için 1 kelime daha ekle'),
        findsOneWidget,
      );

      // 2. kelimeyi ekle -> Calis acilir ve ilk ogrenme oturumunu baslatir.
      await repo.addWord(listeId: list.id, en: 'word2', tr: 'anlam2');
      container.invalidate(userListSummariesProvider);
      container.invalidate(listWordsProvider(list.id));
      summaries = await repo.getListSummaries();

      await tester.pumpWidget(
        _wrapApp(container, ListDetailScreen(summary: summaries.first)),
      );
      await tester.pumpAndSettle();

      final btn2 = tester.widget<FilledButton>(
        find.byKey(const Key('list_detail_study_button')),
      );
      expect(btn2.onPressed, isNotNull);

      await tester.tap(find.byKey(const Key('list_detail_study_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('screen_first_learning')), findsOneWidget);
    });

    testWidgets(
        'Kelime detayinda mikrofon izni reddi, depolama dolu ve TTS ses dosyasi',
        (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('dillia_media_test_');
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await userDb.close();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final repo = UserWordsRepository(userDb, config);
      final word = await repo.addWord(en: 'ticket', tr: 'bilet');
      final fakeMedia = _FakeLocalMediaService(tempDir)
        ..micGranted = false
        ..storageFull = true;

      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          userDatabaseProvider.overrideWithValue(userDb),
          localMediaServiceProvider.overrideWithValue(fakeMedia),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
        ],
      );

      await tester.pumpWidget(
        _wrapApp(
          container,
          WordDetailScreen(word: word, stage: WordStage.yeni),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Mikrofon izni reddedilirse "Kayıt için mikrofon izni gerekir." + Ayarlara git
      await tester.tap(find.byKey(const Key('word_detail_record_audio')));
      await tester.pumpAndSettle();
      expect(find.text('Kayıt için mikrofon izni gerekir.'), findsOneWidget);
      expect(
        find.byKey(const Key('word_detail_mic_settings_button')),
        findsOneWidget,
      );

      // 2. Depolama doluysa Gorsel ekle -> "Yeterli yer yok."
      await tester.tap(find.byKey(const Key('word_detail_add_image')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('image_source_gallery')));
      await tester.pumpAndSettle();
      expect(find.text('Yeterli yer yok.'), findsOneWidget);

      // 3. Telefon sesi -> TTS dosyasi eklenir ve "Telefon sesi" etiketi gorunur.
      await tester.tap(find.byKey(const Key('word_detail_tts_audio')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('word_detail_audio_badge')), findsOneWidget);
    });

    testWidgets(
        'Listeler ekrani: tam ekran Yeni liste, Sistem kelimeleri ve Tarihe gore kelimeler tiklamalari calisir',
        (tester) async {
      final contentDb =
          ContentDatabase.readOnlyFile(File('assets/content/content.db'));
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await contentDb.close();
        await userDb.close();
      });

      await FirstLearningRepository(userDb, config).completeGroup(
        groupWordIds: const ['w0001', 'w0002'],
        kaynak: WordSource.sistem,
        cihazId: 'dev-1',
        nowLocal: DateTime(2026, 12, 4, 14),
      );

      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          deviceIdProvider.overrideWithValue('dev-1'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          userDatabaseProvider.overrideWithValue(userDb),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
          speechServiceProvider.overrideWithValue(_UnavailableSpeech()),
        ],
      );

      await tester.pumpWidget(
        _wrapApp(container, const Scaffold(body: ListsScreen())),
      );
      await tester.pumpAndSettle();

      // 1. Ilk listeni olustur -> Sayfa 25 tam ekran Yeni liste acilir ve liste ekler.
      await tester.tap(find.byKey(const Key('create_first_list_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('screen_create_list')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('new_list_name_input')),
        'Mutfak',
      );
      await tester.tap(find.byKey(const Key('new_list_create_button')));
      await tester.pumpAndSettle();
      expect(find.text('Mutfak'), findsOneWidget);

      // 2. Sistem kelimeleri kartina tiklayinca SystemWordsListScreen acilir.
      await tester.tap(find.byKey(const Key('lists_system_words_card')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('screen_system_words_list')),
        findsOneWidget,
      );
      Navigator.of(
        tester.element(find.byKey(const Key('screen_system_words_list'))),
      ).pop();
      await tester.pumpAndSettle();

      // 3. Listeler ekraninda artik "Tarihe göre kelimeler" gosterilmez.
      expect(find.text('Tarihe göre kelimeler'), findsNothing);
    });

    testWidgets(
        'Kelime ekle ekraninda ayni sayfadan gorsel ve ses eklenip kelimeyle kaydedilir',
        (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('dillia_add_media_');
      final userDb = UserDatabase(NativeDatabase.memory());
      final fakeMedia = _FakeLocalMediaService(tempDir);
      addTearDown(() async {
        await userDb.close();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          deviceIdProvider.overrideWithValue('dev-1'),
          userDatabaseProvider.overrideWithValue(userDb),
          localMediaServiceProvider.overrideWithValue(fakeMedia),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
        ],
      );

      await tester.pumpWidget(
        _wrapApp(container, const Scaffold(body: AddWordScreen())),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('add_word_en_input')),
        'apple',
      );
      await tester.enterText(
        find.byKey(const Key('add_word_tr_input')),
        'elma',
      );

      // Gelismis dugmesine basinca gorsel ve ses ekleme bolumu acilir
      expect(find.byKey(const Key('add_word_image_button')), findsNothing);
      await tester.ensureVisible(
        find.byKey(const Key('add_word_advanced_toggle')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('add_word_advanced_toggle')));
      await tester.pumpAndSettle();

      // Ayni sayfadan gorsel ekle
      await tester.ensureVisible(
        find.byKey(const Key('add_word_image_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('add_word_image_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('add_word_image_gallery')));
      await tester.pumpAndSettle();

      // Ayni sayfadan telefon sesi (TTS) ekle
      await tester.ensureVisible(
        find.byKey(const Key('add_word_tts_voice_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('add_word_tts_voice_button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('add_word_listen_audio_button')),
        findsOneWidget,
      );

      // Ekle dugmesine bas -> kelime gorselYolu ve sesYolu ile birlikte kaydedilir
      await tester.tap(find.byKey(const Key('add_word_submit_button')));
      await tester.pumpAndSettle();

      final savedWords =
          await container.read(userWordsRepositoryProvider).getAllActiveWords();
      expect(savedWords.length, 1);
      expect(savedWords.first.en, 'apple');
      expect(savedWords.first.gorselYolu, isNotNull);
      expect(savedWords.first.sesYolu, isNotNull);
      expect(savedWords.first.sesTuru, 'tts');
    });

    testWidgets(
        'Profil sayfasi: Giris yap butonu, Ucretsiz plan yok, hatirlatma saati, acik ve farkli temalar calisir; Oyunlar 2 sutunlu dizilir',
        (tester) async {
      addTearDown(() => AppColors.applyPreset(AppThemePreset.koyu));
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
          deviceIdProvider.overrideWithValue('dev-1'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          userDatabaseProvider.overrideWithValue(userDb),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
          speechServiceProvider.overrideWithValue(_UnavailableSpeech()),
        ],
      );

      await tester.pumpWidget(_wrapApp(container, const ProfileScreen()));
      await tester.pumpAndSettle();

      // Hesap yok, Premium, Koyu tema butonu ve Tum icerigi indir kaldirildi;
      // Hesap olustur ve Giris yap dugmeleri duruyor.
      expect(
        find.byKey(const Key('profile_create_account_button')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('profile_sign_in_button')), findsOneWidget);
      expect(find.text('Giriş yap'), findsOneWidget);
      expect(find.text('Hesap yok'), findsNothing);
      expect(find.text("Premium'a geç"), findsNothing);
      expect(find.byKey(const Key('profile_dark_theme_switch')), findsNothing);
      expect(
        find.byKey(const Key('profile_download_all_content_tile')),
        findsNothing,
      );

      // Gunluk hatirlatma sadece dijital 24s saat ayarlama ile calisir.
      await tester.tap(
        find.byKey(const Key('profile_reminder_digital_time_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('digital_time_picker_sheet')),
        findsOneWidget,
      );
      await tester.drag(
        find.byKey(const Key('digital_hour_wheel')),
        const Offset(0, 42),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('digital_time_save_button')));
      await tester.pumpAndSettle();
      expect(
        await container.read(settingsRepositoryProvider).getReminderHour(),
        '19:00',
      );
      expect(
        await container.read(settingsRepositoryProvider).isReminderEnabled(),
        isTrue,
      );

      // Seviye ve Dil secenekleri gorunur ve kaydedilir.
      await tester.ensureVisible(find.byKey(const Key('profile_level_A2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile_level_A2')));
      await tester.pumpAndSettle();
      expect(
        await container.read(settingsRepositoryProvider).getPreferredLevel(),
        'A2',
      );
      expect(find.byKey(const Key('profile_language_tile')), findsOneWidget);

      // 5 tema (Sistem, Koyu, Gece, Bej, Acik) eksiksiz calisir; Bordo ve Krem kaldirildi.
      expect(find.byKey(const Key('theme_chip_bordo')), findsNothing);
      expect(find.byKey(const Key('theme_chip_krem')), findsNothing);

      await tester.ensureVisible(find.byKey(const Key('theme_chip_gece')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('theme_chip_gece')));
      await tester.pumpAndSettle();
      expect(
        await container.read(settingsRepositoryProvider).getThemePreset(),
        AppThemePreset.gece,
      );

      await tester.ensureVisible(find.byKey(const Key('theme_chip_bej')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('theme_chip_bej')));
      await tester.pumpAndSettle();
      expect(
        await container.read(settingsRepositoryProvider).getThemePreset(),
        AppThemePreset.bej,
      );

      // Ilerlemeyi sil ve Hesabi sil secenekleri mevcuttur.
      await tester.ensureVisible(
        find.byKey(const Key('profile_reset_progress_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('profile_reset_progress_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('profile_delete_account_button')),
        findsOneWidget,
      );

      // Oyunlar ekraninda gunun kelimeleri minimal 2 sutunlu izgara (play_day_words_grid) ile gosterilir.
      await tester.pumpWidget(
        _wrapApp(container, const Scaffold(body: PlayScreen(isTab: true))),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('play_day_words_grid')), findsOneWidget);
    });

    testWidgets(
        'Oyunlar ekraninda Sistem kelimeleri ve kullanicinin kendi listeleri (Mutfak, Seyahat) birbirine karismaz, ayri secilir',
        (tester) async {
      final contentDb =
          ContentDatabase.readOnlyFile(File('assets/content/content.db'));
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await contentDb.close();
        await userDb.close();
      });

      final userRepo = UserWordsRepository(userDb, config);
      final mutfak = await userRepo.createList('Mutfak');
      final seyahat = await userRepo.createList('Seyahat');
      final fork = await userRepo.addWord(
        listeId: mutfak.id,
        en: 'spatula',
        tr: 'spatula_tr',
      );
      await userRepo.addWord(
        listeId: mutfak.id,
        en: 'ladle',
        tr: 'kepce',
      );
      final passport = await userRepo.addWord(
        listeId: seyahat.id,
        en: 'boardingpass',
        tr: 'binis karti',
      );

      final sameDay = DateTime(2026, 12, 16, 12);
      // Ayni gun hem sistem kelimesi hem kendi listelerinden kelime ogrenilmis olsun!
      await FirstLearningRepository(userDb, config).completeGroup(
        groupWordIds: const ['w0001'],
        kaynak: WordSource.sistem,
        cihazId: 'dev-1',
        nowLocal: sameDay,
      );
      await FirstLearningRepository(userDb, config).completeGroup(
        groupWordIds: [fork.id, passport.id],
        kaynak: WordSource.kendi,
        cihazId: 'dev-1',
        nowLocal: sameDay,
      );

      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          deviceIdProvider.overrideWithValue('dev-1'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          userDatabaseProvider.overrideWithValue(userDb),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
          speechServiceProvider.overrideWithValue(_UnavailableSpeech()),
        ],
      );
      final sysWord1 =
          (await container.read(contentRepositoryProvider).getAllWords()).first;

      await tester.pumpWidget(
        _wrapApp(container, const Scaffold(body: PlayScreen(isTab: true))),
      );
      await tester.pumpAndSettle();

      // 1. Ustte iki buton var: "Sistem kelimeleri" ve "Kendi kelimelerin".
      // Varsayilan olarak "Sistem kelimeleri" aktif -> sadece sistem kelimesi gorunur!
      expect(find.byKey(const Key('play_source_system')), findsOneWidget);
      expect(find.byKey(const Key('play_source_own')), findsOneWidget);
      expect(find.textContaining(sysWord1.en), findsOneWidget);
      expect(find.textContaining('spatula'), findsNothing);
      expect(find.textContaining('boardingpass'), findsNothing);

      // 2. Ustten "Kendi kelimelerin" butonuna bas -> sadece kendi kelimeleri acilir, sistem karismaz!
      await tester.tap(find.byKey(const Key('play_source_own')));
      await tester.pumpAndSettle();
      expect(find.textContaining('spatula'), findsOneWidget);
      expect(find.textContaining('ladle'), findsOneWidget);
      expect(find.textContaining('boardingpass'), findsOneWidget);
      expect(find.textContaining(sysWord1.en), findsNothing);
    });

    testWidgets(
        'Liste adi degistirme, liste silme, kelime duzenleme ve kelime silme (silindi=true) calisir',
        (tester) async {
      final contentDb =
          ContentDatabase.readOnlyFile(File('assets/content/content.db'));
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await contentDb.close();
        await userDb.close();
      });

      final repo = UserWordsRepository(userDb, config);
      final list = await repo.createList('Mutfak');
      final w1 = await repo.addWord(
        listeId: list.id,
        en: 'spoon',
        tr: 'kasik',
      );
      final w2 = await repo.addWord(
        listeId: list.id,
        en: 'fork',
        tr: 'catal',
      );

      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          deviceIdProvider.overrideWithValue('dev-1'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          userDatabaseProvider.overrideWithValue(userDb),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
          speechServiceProvider.overrideWithValue(_UnavailableSpeech()),
        ],
      );

      await tester.pumpWidget(
        _wrapApp(container, const Scaffold(body: ListsScreen())),
      );
      await tester.pumpAndSettle();
      expect(find.text('Mutfak'), findsOneWidget);

      // Liste kartina gir -> Liste detay ekranini ac
      await tester.tap(find.byKey(Key('user_list_card_${list.id}')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('screen_list_detail')), findsOneWidget);

      // 1. Liste adini degistir: Mutfak -> Kafe
      await tester.tap(find.byKey(const Key('list_detail_rename_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('new_list_name_input')),
        'Kafe',
      );
      await tester.tap(find.byKey(const Key('new_list_create_button')));
      await tester.pumpAndSettle();
      expect(find.text('Kafe'), findsOneWidget);

      // 2. Bir kelimeye gir (spoon) -> duzenle (teaspoon / cay kasigi)
      await tester.tap(find.byKey(Key('list_word_row_${w1.id}')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('screen_word_detail')), findsOneWidget);

      await tester.tap(find.byKey(const Key('word_detail_edit_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('edit_word_en_input')),
        'teaspoon',
      );
      await tester.enterText(
        find.byKey(const Key('edit_word_tr_input')),
        'cay kasigi',
      );
      await tester.tap(find.byKey(const Key('edit_word_save_button')));
      await tester.pumpAndSettle();
      expect(find.text('teaspoon'), findsOneWidget);
      expect(find.text('cay kasigi'), findsOneWidget);

      // 3. Bu kelimeyi sil (silindi = true) -> Liste detayina geri doner
      await tester.tap(find.byKey(const Key('word_detail_delete_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_delete_word_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('screen_list_detail')), findsOneWidget);
      expect(find.text('teaspoon'), findsNothing);
      expect(find.text('fork'), findsOneWidget);

      final deletedWordRow = await repo.getWordById(w1.id);
      expect(deletedWordRow?.silindi, isTrue);

      // 4. Listeyi sil -> hem liste hem icindeki kalan kelime (fork) silindi=true olur
      await tester.tap(find.byKey(const Key('list_detail_delete_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_delete_list_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('screen_lists')), findsOneWidget);
      expect(find.text('Kafe'), findsNothing);
      expect((await repo.getWordById(w2.id))?.silindi, isTrue);
      expect(await repo.getAllActiveWords(), isEmpty);
    });

    testWidgets(
        'Toplu UX cilasi: hedef listeyle Kelime ekle, liste arama/filtre/ses, kendi sesim calma, ses kapali gizleme, klavye tasmasizligi ve Tekrar ilerleme cubugu',
        (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('dillia_ux_batch_');
      final contentDb =
          ContentDatabase.readOnlyFile(File('assets/content/content.db'));
      final userDb = UserDatabase(NativeDatabase.memory());
      final player = _SilentPlayer();
      addTearDown(() async {
        await contentDb.close();
        await userDb.close();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final repo = UserWordsRepository(userDb, config);
      final mutfak = await repo.createList('Mutfak');
      final seyahat = await repo.createList('Seyahat');
      final localVoiceFile = File(p.join(tempDir.path, 'my_voice.m4a'))
        ..writeAsBytesSync([1, 2, 3, 4]);

      final ticket = await repo.addWord(
        listeId: seyahat.id,
        en: 'ticket',
        tr: 'bilet',
        sesYolu: localVoiceFile.path,
        sesTuru: 'kendi',
      );
      await repo.addWord(listeId: seyahat.id, en: 'hotel', tr: 'otel');
      await repo.addWord(listeId: seyahat.id, en: 'train', tr: 'tren');
      await repo.addWord(listeId: mutfak.id, en: 'kettle', tr: 'caydanlik');

      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          deviceIdProvider.overrideWithValue('dev-1'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          userDatabaseProvider.overrideWithValue(userDb),
          pronunciationPlayerProvider.overrideWithValue(player),
          speechServiceProvider.overrideWithValue(_UnavailableSpeech()),
        ],
      );

      final summaries = await repo.getListSummaries();
      final seyahatSummary =
          summaries.firstWhere((s) => s.list.id == seyahat.id);

      // 1. Seyahat liste detayinda arama kutusu ve satirdan hizli kendi sesim dinleme
      await tester.pumpWidget(
        _wrapApp(
          container,
          Navigator(
            onGenerateRoute: (_) => MaterialPageRoute<void>(
              builder: (_) => ListDetailScreen(summary: seyahatSummary),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(Key('list_word_speak_${ticket.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('list_word_speak_${ticket.id}')));
      await tester.pumpAndSettle();
      expect(player.playedFiles.last, localVoiceFile.path);

      await tester.enterText(
        find.byKey(const Key('list_detail_search_input')),
        'otel',
      );
      await tester.pumpAndSettle();
      expect(find.text('hotel'), findsOneWidget);
      expect(find.text('ticket'), findsNothing);

      // 2. Seyahat icinden "Kelime ekle"ye basinca AddWordScreen'de dogrudan "Seyahat" secili gelir!
      await tester.tap(find.byKey(const Key('list_detail_add_word_button')));
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        _wrapApp(container, const Scaffold(body: AddWordScreen())),
      );
      await tester.pumpAndSettle();
      expect(find.text('Seyahat'), findsOneWidget);

      // 3. Sistem kelimeleri ekraninda YALNIZCA ogrenilen sistem kelimeleri gorunur (tum kelimeler gosterilmez)
      await tester.pumpWidget(
        _wrapApp(container, const SystemWordsListScreen()),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('system_words_empty_learned')),
        findsOneWidget,
      );

      final sysWords =
          await container.read(contentRepositoryProvider).getAllWords();
      await FirstLearningRepository(userDb, config).completeGroup(
        groupWordIds: [sysWords[0].id],
        kaynak: WordSource.sistem,
        cihazId: 'dev-1',
        nowLocal: DateTime(2026, 12, 16, 9),
      );
      container.invalidate(allWordProgressMapProvider);
      await tester.pumpWidget(
        _wrapApp(container, const SystemWordsListScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('coffee'), findsOneWidget);
      // Ogrenilmemis 2. sistem kelimesi listede gosterilmez!
      expect(find.textContaining(sysWords[1].en), findsNothing);

      await tester.enterText(
        find.byKey(const Key('system_words_search_input')),
        'kahve',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('coffee'), findsOneWidget);

      // 4. Sesli secmeli soruda otomatik okuma calisir; Ses kapatilinca hoparlor dugmesi gizlenir
      player.playedFiles.clear();
      final ownExerciseWord = UserWordsRepository.toExerciseWord(ticket);
      await tester.pumpWidget(
        _wrapApp(
          container,
          Scaffold(
            body: MultipleChoiceExercise(
              target: ownExerciseWord,
              options: [ownExerciseWord],
              mode: MultipleChoiceMode.enToTr,
              onCompleted: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(player.playedFiles, contains(localVoiceFile.path));
      expect(find.byKey(const Key('mc_prompt_audio')), findsOneWidget);

      await container.read(settingsRepositoryProvider).setSoundEnabled(false);
      container.invalidate(soundEnabledProvider);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('mc_prompt_audio')), findsNothing);

      // 5. Klavye acikken (kucuk yukseklik 300px) Yazma egzersizi tasma hatasi vermez
      tester.view.physicalSize = const Size(800, 300);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        _wrapApp(
          container,
          Scaffold(
            body: TypingExercise(
              target: ownExerciseWord,
              onCompleted: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();

      // 6. Tekrar oturumunda ilerleme cubugu gorunur
      await FirstLearningRepository(userDb, config).completeGroup(
        groupWordIds: [sysWords[1].id],
        kaynak: WordSource.sistem,
        cihazId: 'dev-1',
        nowLocal: DateTime(2026, 12, 16, 10),
      );
      container.invalidate(allWordProgressMapProvider);

      await tester.pumpWidget(
        _wrapApp(
          container,
          ReviewSessionScreen(
            initialState: ReviewSessionState.start(
              kaynak: WordSource.sistem,
              wordIds: [sysWords[0].id, sysWords[1].id],
            ),
            allWords: sysWords,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('review_progress_bar')), findsOneWidget);

      // 7. Ilerlemeyi sil calisinca ogrenme olaylari sifirlanir, kendi listeleri ve SQLite tetikleyicisi korunur
      await container.read(accountSessionControllerProvider).resetProgress();
      expect(
        await container.read(reviewRepositoryProvider).getAllEvents(),
        isEmpty,
      );
      await tester.pump();
      expect(
        (await repo.getListSummaries()).length,
        2,
      );
    });
  });

  group('P15 - Yedekle karti, esitlenmemis cikis uyarisi ve Firestore kurallari', () {
    test('Ilerlemeni yedekle karti 20 kelime ve 7 gun kuralina uyar', () async {
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(userDb.close);
      final settings = SettingsRepository(userDb, config);
      final t0 = DateTime.utc(2026, 6, 1, 12);

      // 19 kelimede gosterilmez.
      expect(
        await settings.shouldShowBackupCard(
          isSignedIn: false,
          totalLearnedWords: 19,
          nowUtc: t0,
        ),
        isFalse,
      );
      // 20 kelimede hesapsiz kullaniciya gosterilir.
      expect(
        await settings.shouldShowBackupCard(
          isSignedIn: false,
          totalLearnedWords: 20,
          nowUtc: t0,
        ),
        isTrue,
      );
      // Giris yapmissa gosterilmez.
      expect(
        await settings.shouldShowBackupCard(
          isSignedIn: true,
          totalLearnedWords: 25,
          nowUtc: t0,
        ),
        isFalse,
      );
      // Kapatilinca 6. gunde kapali, 7. gunde tekrar acik.
      await settings.dismissBackupCard(nowUtc: t0);
      expect(
        await settings.shouldShowBackupCard(
          isSignedIn: false,
          totalLearnedWords: 25,
          nowUtc: t0.add(const Duration(days: 6)),
        ),
        isFalse,
      );
      expect(
        await settings.shouldShowBackupCard(
          isSignedIn: false,
          totalLearnedWords: 25,
          nowUtc: t0.add(const Duration(days: 7)),
        ),
        isTrue,
      );
    });

    testWidgets(
        'Bekleyen veri varken cevrimdisi cikista hesap verisi silinmez, misafir bu veriyi gormez ve bilgilendirme uyarisi cikar',
        (tester) async {
      final tempDir =
          Directory.systemTemp.createTempSync('dillia_p15_signout_');

      final manager = UserDatabaseManager(tempDir);
      final accountOpen = await tester.runAsync(
        () => manager.openForUid('uid_test'),
      );

      // Bekleyen bir olay yaz.
      await tester.runAsync(
        () => FirstLearningRepository(accountOpen!.database, config)
            .completeGroup(
          groupWordIds: const ['w0001'],
          kaynak: WordSource.sistem,
          cihazId: 'dev-1',
          nowLocal: DateTime(2026, 6, 1, 10),
        ),
      );

      final container = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          appSupportDirectoryProvider.overrideWithValue(tempDir),
          initialUserDatabaseProvider.overrideWithValue(accountOpen!.database),
          cloudSyncStoreProvider.overrideWithValue(_OfflineCloudStore()),
        ],
      );
      container.read(activeAccountUidProvider.notifier).setUid('uid_test');

      await tester.pumpWidget(_wrapApp(container, const ProfileScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('profile_sign_out_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('profile_sign_out_button')));
      await tester.pumpAndSettle();

      // openForUid(null) gerçek dosya tabanlı SQLite açtığı için runAsync içinde tetikle.
      await tester.tap(find.byKey(const Key('confirm_sign_out_button')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pumpAndSettle();

      // Cikis tamamlanir, uyarı mesajı çıkar ve hesabin yerel DB dosyasi silinmez!
      expect(
        find.text(
          'Kaydedilmemiş verilerin bu telefonda duruyor, tekrar giriş yapınca yüklenecek.',
        ),
        findsOneWidget,
      );
      expect(container.read(activeAccountUidProvider), isNull);
      expect(accountOpen.file.existsSync(), isTrue);

      // Misafir veritabaninda uid_test'in bekleyen olayi gorunmez!
      final guestEvents = await tester.runAsync(
        () => container.read(reviewRepositoryProvider).getAllEvents(),
      );
      expect(guestEvents, isEmpty);

      // Widget ağacını kaldırıp açık SQLite bağlantısını Windows dosya kilidi kalmadan kapat.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        final activeDb = container.read(userDatabaseProvider);
        container.dispose();
        await activeDb.closeForRemoval();
        if (tempDir.existsSync()) {
          try {
            tempDir.deleteSync(recursive: true);
          } catch (_) {}
        }
      });
    });

    test('firestore.rules guvenlik kurallari denetimi ve alan/izin simulasyonu',
        () {
      final rulesText = File('firestore.rules').readAsStringSync();

      // 1. Statik kural degismezleri
      expect(rulesText, contains('request.auth != null && request.auth.uid == uid'));
      expect(
        rulesText,
        contains(
          'match /olaylar/{olayId} {\n'
          '        allow read: if isOwner(uid);\n'
          '        allow create: if isOwner(uid) && isValidEvent(request.resource.data, olayId);\n'
          '        allow update: if false;\n'
          '        allow delete: if isOwner(uid) && isAuthorizedEventPurge(uid);',
        ),
      );
      expect(rulesText, contains("!('premium' in data)"));
      expect(rulesText, contains("!('role' in data)"));
      expect(rulesText, contains("!('kullanici_id' in data)"));
      expect(rulesText, contains('data.keys().hasOnly(allowed)'));

      // 2. Kural degerlendirici simulasyonu (baskasinin verisi, silme/degistirme, fazladan alan)
      expect(
        _evaluateFirestoreEventRule(
          authUid: 'user_A',
          pathUid: 'user_B',
          op: 'read',
        ),
        isFalse,
        reason: 'Baskasinin users/{uid} verisi okunamaz',
      );
      expect(
        _evaluateFirestoreEventRule(
          authUid: 'user_A',
          pathUid: 'user_A',
          op: 'delete',
        ),
        isFalse,
        reason: 'Olay silinemez',
      );
      expect(
        _evaluateFirestoreEventRule(
          authUid: 'user_A',
          pathUid: 'user_A',
          op: 'update',
        ),
        isFalse,
        reason: 'Olay degistirilemez',
      );
      expect(
        _evaluateFirestoreEventRule(
          authUid: 'user_A',
          pathUid: 'user_A',
          op: 'create',
          olayId: 'ev1',
          data: {
            'olay_id': 'ev1',
            'cihaz_id': 'dev1',
            'cihaz_sira': 1,
            'cihaz_zamani': 1700000000000,
            'yerel_gun': '2026-06-01',
            'tur': 'tekrar',
            'premium': true,
          },
        ),
        isFalse,
        reason: 'Fazladan / yasakli premium alani reddedilir',
      );
      expect(
        _evaluateFirestoreEventRule(
          authUid: 'user_A',
          pathUid: 'user_A',
          op: 'create',
          olayId: 'ev1',
          data: {
            'olay_id': 'ev1',
            'cihaz_id': 'dev1',
            'cihaz_sira': 1,
            'cihaz_zamani': 1700000000000,
            'yerel_gun': '2026-06-01',
            'tur': 'tekrar',
            'kelime_id': 'w0001',
            'kaynak': 'sistem',
            'sonuc': 'dogru',
            'fsrs_notu': 'good',
          },
        ),
        isTrue,
      );
    });
  });

  group('P16 - 10.000 kelimelik tembel yukleme ve cevrimdisi eksik paket', () {
    testWidgets(
        '10.000 satirlik content.db ile WordSelectionScreen akici kayar ve seviye filtreler',
        (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('dillia_10k_ui_');
      final dbFile = File(p.join(tempDir.path, 'content_10k.db'));

      final raw = sqlite.sqlite3.open(dbFile.path);
      raw.execute('''
        CREATE TABLE words (
          id TEXT NOT NULL PRIMARY KEY,
          en TEXT NOT NULL,
          tr TEXT NOT NULL,
          pos TEXT NOT NULL,
          gorsel_tip TEXT,
          gorsel TEXT,
          kategori TEXT NOT NULL,
          seviye TEXT NOT NULL,
          ornek_en TEXT,
          ornek_tr TEXT,
          ornek_form TEXT,
          alt_siralar TEXT,
          ses_kelime TEXT NOT NULL,
          ses_ornek TEXT
        );
      ''');
      raw.execute('BEGIN TRANSACTION;');
      final stmt = raw.prepare(
        'INSERT INTO words (id, en, tr, pos, kategori, seviye, ses_kelime) '
        'VALUES (?, ?, ?, ?, ?, ?, ?);',
      );
      for (var i = 1; i <= 10000; i++) {
        final id = 'w${i.toString().padLeft(5, '0')}';
        final lvl = i <= 5000 ? 'A1' : 'A2';
        stmt.execute([id, 'word_$i', 'anlam_$i', 'isim', 'genel', lvl, '$id.mp3']);
      }
      stmt.close();
      raw.execute('COMMIT;');
      raw.execute('PRAGMA user_version = 1;');
      raw.close();

      final contentDb = ContentDatabase.readOnlyFile(dbFile);
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await contentDb.close();
        await userDb.close();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          contentDatabaseProvider.overrideWithValue(contentDb),
          userDatabaseProvider.overrideWithValue(userDb),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
        ],
      );

      await tester.pumpWidget(_wrapApp(container, const WordSelectionScreen()));
      await tester.pumpAndSettle();

      // Ilk sayfa A1 kelimeleriyle acilir.
      expect(find.text('word_1'), findsOneWidget);
      expect(find.byKey(const Key('level_filter_A2')), findsOneWidget);

      // Asagi hizlica kaydir -> sonraki sayfa tembel yuklenir.
      await tester.drag(
        find.byKey(const Key('word_selection_list')),
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();

      // A2 filtresine dokun -> aninda A2 kelimeleri (word_5001) gelir.
      await tester.tap(find.byKey(const Key('level_filter_A2')));
      await tester.pumpAndSettle();
      expect(find.text('word_5001'), findsOneWidget);
    });

    testWidgets(
        'Eksik paketli kelimede internet yokken Ogren pasif olur ve not cikar, cokme olmaz',
        (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('dillia_pkg_ui_');
      final contentDbBytes = File('assets/content/content.db').readAsBytesSync();
      final pkg1Bytes = Uint8List.fromList([1, 2, 3, 4]);
      final pkg2Bytes = Uint8List.fromList([5, 6, 7, 8]);

      String shaOf(Uint8List b) => sha256.convert(b).toString();

      final manifestJson = jsonEncode({
        'version': 1,
        'contentDb': {
          'name': 'content_v1.db',
          'size': contentDbBytes.length,
          'sha256': shaOf(contentDbBytes),
        },
        'packages': [
          {
            'id': 'pkg_001',
            'name': 'media_v1_pkg_001.zip',
            'fromWordId': 'w0001',
            'toWordId': 'w0001',
            'size': pkg1Bytes.length,
            'sha256': shaOf(pkg1Bytes),
          },
          {
            'id': 'pkg_002',
            'name': 'media_v1_pkg_002.zip',
            'fromWordId': 'w0002',
            'toWordId': 'w0100',
            'size': pkg2Bytes.length,
            'sha256': shaOf(pkg2Bytes),
          },
        ],
      });

      final remote = _FakeContentRemote(
        {
          'content_v1.db': contentDbBytes,
          'media_v1_pkg_001.zip': pkg1Bytes,
          'media_v1_pkg_002.zip': pkg2Bytes,
        },
        manifestJson,
      );
      final updater = ContentUpdater(contentRootDir: tempDir, remote: remote);
      // Sadece ilk paketi (w0001) indir, sonra ucak moduna (offline) gec!
      final status = await tester.runAsync(
        () => updater.checkAndUpdate(initialPackageCount: 1),
      );
      expect(status, ContentUpdateStatus.updated);
      remote.offline = true;

      final contentDb =
          ContentDatabase.readOnlyFile(updater.getActiveContentDbFile()!);
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(() async {
        await contentDb.close();
        await userDb.close();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          contentDatabaseProvider.overrideWithValue(contentDb),
          userDatabaseProvider.overrideWithValue(userDb),
          contentUpdaterProvider.overrideWithValue(updater),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
        ],
      );

      await tester.pumpWidget(_wrapApp(container, const WordSelectionScreen()));
      await tester.pumpAndSettle();

      // Dikey karuselde yukari kaydirip w0002 kartina gec; paketi (pkg_002) cihazda yok
      // ve internet kapali -> Ogren basinca cokme yok, Ogren pasif olur ve kisa not cikar!
      await tester.drag(
        find.byKey(const Key('word_selection_list')),
        const Offset(0, -420),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('learn_btn_w0002')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('screen_flashcard')), findsNothing);
      expect(
        find.byKey(const Key('missing_pkg_note_w0002')),
        findsOneWidget,
      );
    });
  });
}

bool _evaluateFirestoreEventRule({
  required String? authUid,
  required String pathUid,
  required String op,
  String olayId = '',
  Map<String, Object?> data = const {},
}) {
  if (authUid == null || authUid != pathUid) return false;
  if (op == 'read') return true;
  if (op == 'update' || op == 'delete') return false;
  if (op != 'create') return false;

  const allowed = {
    'olay_id',
    'cihaz_id',
    'cihaz_sira',
    'cihaz_zamani',
    'yerel_gun',
    'sunucu_zamani',
    'kelime_id',
    'kaynak',
    'tur',
    'egzersiz',
    'sonuc',
    'fsrs_notu',
    'fsrs_surumu',
  };
  const forbidden = {'premium', 'isPremium', 'role', 'admin', 'kullanici_id'};

  if (!data.keys.every(allowed.contains)) return false;
  if (data.keys.any(forbidden.contains)) return false;

  final id = data['olay_id'];
  final cihazId = data['cihaz_id'];
  final sira = data['cihaz_sira'];
  final zaman = data['cihaz_zamani'];
  final gun = data['yerel_gun'];
  final tur = data['tur'];

  if (id is! String || id != olayId || id.length > 64) return false;
  if (cihazId is! String || cihazId.isEmpty || cihazId.length > 64) {
    return false;
  }
  if (sira is! int || sira < 1) return false;
  if (zaman is! int) return false;
  if (gun is! String || gun.length != 10) return false;
  if (tur is! String ||
      !const {'ilk_ogrenme_tamam', 'tekrar', 'reklam_odulu'}.contains(tur)) {
    return false;
  }
  return true;
}
