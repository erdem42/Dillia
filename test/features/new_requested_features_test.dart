import 'dart:io';

import 'package:dillia/core/config/app_config.dart';
import 'package:dillia/core/config/app_config_provider.dart';
import 'package:dillia/core/database/content_database.dart';
import 'package:dillia/core/database/database_providers.dart';
import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/error/app_error_boundary.dart';
import 'package:dillia/core/error/unexpected_error_controller.dart';
import 'package:dillia/core/learning/first_learning_session.dart';
import 'package:dillia/core/learning/review_session.dart';
import 'package:dillia/core/learning/word_state.dart';
import 'package:dillia/core/repositories/review_repository.dart';
import 'package:dillia/core/repositories/user_words_repository.dart';
import 'package:dillia/core/sync/sync_service.dart';
import 'package:dillia/core/theme/app_colors.dart';
import 'package:dillia/core/theme/app_theme.dart';
import 'package:dillia/core/widgets/dillia_logo.dart';
import 'package:dillia/features/add_word/add_word_screen.dart';
import 'package:dillia/features/exercises/letter_scramble_screen.dart';
import 'package:dillia/features/exercises/multiple_choice_screen.dart';
import 'package:dillia/features/exercises/speech_service.dart';
import 'package:dillia/features/first_learning/first_learning_session_screen.dart';
import 'package:dillia/features/home/home_screen.dart';
import 'package:dillia/features/lists/difficult_words_screen.dart';
import 'package:dillia/features/lists/list_detail_screen.dart';
import 'package:dillia/features/lists/system_words_list_screen.dart';
import 'package:dillia/features/lists/word_detail_screen.dart';
import 'package:dillia/features/onboarding/onboarding_flow_screen.dart';
import 'package:dillia/features/play/play_screen.dart';
import 'package:dillia/features/profile/profile_screen.dart';
import 'package:dillia/features/splash/splash_screen.dart';
import 'package:dillia/features/review/review_folders_screen.dart';
import 'package:dillia/features/review/review_session_screen.dart';
import 'package:dillia/features/word_selection/flashcard_screen.dart';
import 'package:dillia/features/word_selection/pronunciation_player.dart';
import 'package:dillia/l10n/app_localizations.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

AppConfig _loadConfig() =>
    AppConfig.fromJsonString(File(AppConfig.assetPath).readAsStringSync());

class _SilentPlayer extends PronunciationPlayer {
  @override
  Future<void> speakEnglish(String text) async {}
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

class _FakeFeedbackCloudStore extends CloudSyncStore {
  final List<Map<String, Object?>> feedbacks = [];

  @override
  Future<bool> submitFeedback(Map<String, Object?> feedbackData) async {
    feedbacks.add(Map<String, Object?>.from(feedbackData));
    return true;
  }

  @override
  Future<bool> hasAccount(String uid) async => false;

  @override
  Future<void> createAccountRecord(
    String uid, {
    required String destekDili,
  }) async {}

  @override
  Future<int> putEvent(String uid, Map<String, Object?> eventData) async => 0;

  @override
  Future<List<Map<String, Object?>>> fetchEvents(String uid) async => const [];

  @override
  Future<void> putUserWord(String uid, Map<String, Object?> wordData) async {}

  @override
  Future<List<Map<String, Object?>>> fetchUserWords(String uid) async =>
      const [];

  @override
  Future<void> putUserList(String uid, Map<String, Object?> listData) async {}

  @override
  Future<List<Map<String, Object?>>> fetchUserLists(String uid) async =>
      const [];

  @override
  Future<void> deleteUserTree(String uid) async {}
}

Widget _wrapApp(ProviderContainer container, Widget home) {
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      key: UniqueKey(),
      theme: AppTheme.dark(),
      locale: const Locale('tr'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      builder: (context, child) =>
          AppErrorBoundary(child: child ?? const SizedBox.shrink()),
      home: home,
    ),
  );
}

void main() {
  final config = _loadConfig();

  test('Bordo ve Krem temaları kaldırıldı; eski kayıtlar güvenle dönüşür', () {
    expect(
      AppThemePreset.values.map((e) => e.id),
      isNot(contains('bordo')),
    );
    expect(
      AppThemePreset.values.map((e) => e.id),
      isNot(contains('krem')),
    );
    expect(AppThemePreset.fromId('bordo'), AppThemePreset.koyu);
    expect(AppThemePreset.fromId('krem'), AppThemePreset.bej);
  });

  testWidgets(
      'Kelime ekleme: veritabanından öneri, not ekleme, gelişmiş eklendi bildirimi ve mükerrer kelime uyarısı',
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
        deviceIdProvider.overrideWithValue('dev-test-1'),
        contentDatabaseProvider.overrideWithValue(contentDb),
        userDatabaseProvider.overrideWithValue(userDb),
        pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
        speechServiceProvider.overrideWithValue(_UnavailableSpeech()),
      ],
    );

    await tester.pumpWidget(
      _wrapApp(container, const Scaffold(body: AddWordScreen())),
    );
    await tester.pumpAndSettle();

    // 1. İngilizce alanına "coff" yazınca veritabanından "coffee" önerisi çıkar.
    await tester.enterText(
      find.byKey(const Key('add_word_en_input')),
      'coff',
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('add_word_suggestions_box')), findsOneWidget);
    expect(find.byKey(const Key('add_word_suggestion_w0001')), findsOneWidget);

    // Öneriye dokununca İngilizce, Türkçe ve örnek cümle otomatik dolar.
    await tester.tap(find.byKey(const Key('add_word_suggestion_w0001')));
    await tester.pumpAndSettle();

    // 2. Not ekle ve kaydet.
    await tester.enterText(
      find.byKey(const Key('add_word_note_input')),
      'Sabah rutininde çok kullanılır',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('add_word_submit_button')));
    await tester.pumpAndSettle();

    // Zengin bildirim kartı ("coffee" eklendi + Listeyi gör) görünür.
    expect(find.byKey(const Key('add_word_feedback')), findsOneWidget);
    expect(
      find.byKey(const Key('add_word_feedback_view_list')),
      findsOneWidget,
    );

    final words =
        await container.read(userWordsRepositoryProvider).getAllActiveWords();
    expect(words, hasLength(1));
    expect(words.first.en, 'coffee');
    expect(words.first.tr, 'kahve');
    expect(words.first.notMetni, 'Sabah rutininde çok kullanılır');

    // Kelime detay ekranında not görünür.
    await tester.pumpWidget(
      _wrapApp(
        container,
        WordDetailScreen(word: words.first, stage: WordStage.yeni),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('word_detail_note_card')), findsOneWidget);
    expect(find.text('Sabah rutininde çok kullanılır'), findsOneWidget);

    // 3. Aynı kelimeyi büyük/küçük harf farkıyla ("Coffee") tekrar eklemeye çalışınca eklemez, uyarı verir.
    await tester.pumpWidget(
      _wrapApp(container, const Scaffold(body: AddWordScreen())),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('add_word_en_input')),
      'Coffee',
    );
    await tester.enterText(
      find.byKey(const Key('add_word_tr_input')),
      'kahve',
    );
    await tester.tap(find.byKey(const Key('add_word_submit_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('add_word_feedback')), findsOneWidget);
    expect(
      find.byKey(const Key('add_word_feedback_view_list')),
      findsNothing,
    );
    final afterDupAttempt =
        await container.read(userWordsRepositoryProvider).getAllActiveWords();
    expect(afterDupAttempt, hasLength(1));
  });

  testWidgets(
      'İstenilen kelimeyi silme ve zorlanılan kelimeleri işaretleyip tekrar çalışma',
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
        deviceIdProvider.overrideWithValue('dev-test-2'),
        contentDatabaseProvider.overrideWithValue(contentDb),
        userDatabaseProvider.overrideWithValue(userDb),
        pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
        speechServiceProvider.overrideWithValue(_UnavailableSpeech()),
      ],
    );

    // 2 sistem kelimesi öğrenildi olarak ekle (w0001, w0002).
    await container.read(firstLearningRepositoryProvider).completeGroup(
          groupWordIds: const ['w0001', 'w0002'],
          kaynak: WordSource.sistem,
          cihazId: 'dev-test-2',
          nowLocal: DateTime(2026, 12, 27, 10),
        );

    // 1 kendi kelimesi ekle.
    final list =
        await container.read(userWordsRepositoryProvider).createList('Test');
    final ownWord = await container.read(userWordsRepositoryProvider).addWord(
          listeId: list.id,
          en: 'anchor',
          tr: 'çapa',
        );

    // Sistem kelimeleri ekranında w0001'i zorlanılanlara ekle, w0002'yi sil.
    await tester.pumpWidget(_wrapApp(container, const SystemWordsListScreen()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('system_word_row_w0001')), findsOneWidget);
    expect(find.byKey(const Key('system_word_row_w0002')), findsOneWidget);

    await tester.tap(find.byKey(const Key('system_word_difficult_w0001')));
    await tester.pumpAndSettle();
    expect(
      container.read(effectiveDifficultWordIdsProvider),
      contains('w0001'),
    );

    await tester.tap(find.byKey(const Key('system_word_delete_w0002')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm_delete_system_word_w0002')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('system_word_row_w0002')), findsNothing);

    // Zorlanılan kelimeler ekranını aç -> w0001 görünür ve "Zorlanılanları çalış" oturumu başlatır.
    await tester.pumpWidget(_wrapApp(container, const DifficultWordsScreen()));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('difficult_word_row_w0001')), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('difficult_words_start_study_button')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('screen_review_session')), findsOneWidget);

    // Kendi listesinde satır üstünden doğrudan kelime silme.
    final summaries =
        await container.read(userWordsRepositoryProvider).getListSummaries();
    await tester.pumpWidget(
      _wrapApp(container, ListDetailScreen(summary: summaries.first)),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(Key('list_word_row_${ownWord.id}')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(Key('list_word_delete_${ownWord.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm_delete_word_button')));
    await tester.pumpAndSettle();
    expect(
      await container.read(userWordsRepositoryProvider).getAllActiveWords(),
      isEmpty,
    );
  });

  testWidgets(
      'Biriken tekrarları klasörleme, egzersiz sırasında ayarlar ve iyileştirme önerisi düzeltmesi',
      (tester) async {
    addTearDown(() => AppColors.applyPreset(AppThemePreset.koyu));
    final contentDb =
        ContentDatabase.readOnlyFile(File('assets/content/content.db'));
    final userDb = UserDatabase(NativeDatabase.memory());
    final fakeCloud = _FakeFeedbackCloudStore();
    addTearDown(() async {
      await contentDb.close();
      await userDb.close();
    });

    final container = ProviderContainer.test(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        deviceIdProvider.overrideWithValue('dev-test-3'),
        contentDatabaseProvider.overrideWithValue(contentDb),
        userDatabaseProvider.overrideWithValue(userDb),
        cloudSyncStoreProvider.overrideWithValue(fakeCloud),
        pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
        speechServiceProvider.overrideWithValue(_UnavailableSpeech()),
      ],
    );

    // 12 birikmiş tekrar oluştur (tercih edilen 5'lik paketlerle 3 klasöre ayrılır).
    await container
        .read(settingsRepositoryProvider)
        .setPreferredReviewWordsCount(5);
    final pastMs = DateTime.now()
        .toUtc()
        .subtract(const Duration(days: 2))
        .millisecondsSinceEpoch;
    for (var i = 1; i <= 12; i++) {
      final wid = 'w${i.toString().padLeft(4, '0')}';
      await userDb.into(userDb.wordProgress).insert(
            WordProgressCompanion.insert(
              kelimeId: wid,
              kaynak: WordSource.sistem.value,
              ilkOgrenmeBitti: const Value(true),
              siradakiTekrar: Value(pastMs + i),
              guncellemeZamani: pastMs,
            ),
          );
    }

    // 1. Biriken tekrarlar klasör ekranı: Paketler (batch_1, batch_2, batch_3), Konular ve Özel klasör.
    await tester.pumpWidget(
      _wrapApp(
        container,
        const ReviewFoldersScreen(initialSource: WordSource.sistem),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('review_folder_card_batch_1')), findsOneWidget);
    expect(find.byKey(const Key('review_folder_card_batch_2')), findsOneWidget);
    expect(find.byKey(const Key('review_folder_card_batch_3')), findsOneWidget);

    await tester.tap(find.byKey(const Key('review_folders_tab_topics')));
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith(
                  'review_folder_card_topic_',
                ),
      ),
      findsWidgets,
    );

    // Özel klasör oluştur.
    await tester.tap(find.byKey(const Key('review_folders_tab_custom')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('review_folder_create_custom_button')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('custom_review_folder_name_input')),
      'Sabah Tekrarım',
    );
    await tester.tap(find.byKey(const Key('custom_review_folder_save_button')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sabah Tekrarım'), findsOneWidget);

    // 2. Egzersiz sırasında ayarları açabilme (oturum bozulmadan ses kapatıp açma).
    final allSystemWords =
        await container.read(contentRepositoryProvider).getAllWords();
    await tester.pumpWidget(
      _wrapApp(
        container,
        ReviewSessionScreen(
          initialState: ReviewSessionState.start(
            kaynak: WordSource.sistem,
            wordIds: const ['w0001', 'w0002', 'w0003', 'w0004', 'w0005'],
          ),
          allWords: allSystemWords,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('exercise_settings_button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('exercise_settings_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('exercise_settings_sheet')), findsOneWidget);

    await tester.tap(find.byKey(const Key('exercise_settings_sound_switch')));
    await tester.pumpAndSettle();
    expect(
      await container.read(settingsRepositoryProvider).isSoundEnabled(),
      isFalse,
    );
    await tester.tap(find.byKey(const Key('exercise_settings_close_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('screen_review_session')), findsOneWidget);

    // 3. Geri bildirim (İyileştirme önerisi) çökmeden kaydedilir ve bulut deposuna iletilir.
    await tester.pumpWidget(_wrapApp(container, const ProfileScreen()));
    await tester.pumpAndSettle();

    final profileScroll = find.descendant(
      of: find.byType(ProfileScreen),
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('profile_suggestion_tile')),
      250,
      scrollable: profileScroll,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('profile_suggestion_tile')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile_suggestion_sheet')), findsOneWidget);

    await tester.tap(find.byKey(const Key('feedback_category_hata')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('profile_suggestion_input')),
      'Harika bir uygulama, koyu mod çok rahat!',
    );
    await tester.tap(find.byKey(const Key('profile_suggestion_send_button')));
    await tester.pumpAndSettle();

    // Kapanış animasyonu sırasında disposed controller hatası OLMAMALI!
    expect(container.read(unexpectedErrorProvider), isFalse);
    expect(fakeCloud.feedbacks, hasLength(1));
    expect(fakeCloud.feedbacks.first['kategori'], 'hata');
    expect(
      fakeCloud.feedbacks.first['mesaj'],
      'Harika bir uygulama, koyu mod çok rahat!',
    );
    expect(
      await container
          .read(settingsRepositoryProvider)
          .getString('son_iyilestirme_onerisi'),
      'Harika bir uygulama, koyu mod çok rahat!',
    );
  });

  testWidgets(
      'Öğrenilen sistem kelimelerine not ekleme ve egzersiz şıklarının ekran boyutuna göre orantılanması',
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
        deviceIdProvider.overrideWithValue('dev-test-4'),
        contentDatabaseProvider.overrideWithValue(contentDb),
        userDatabaseProvider.overrideWithValue(userDb),
        pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
        speechServiceProvider.overrideWithValue(_UnavailableSpeech()),
      ],
    );

    // 1. Öğrenilen sistem kelimesi (w0001) oluştur ve Sistem Kelimeleri ekranından not ekle.
    await container.read(firstLearningRepositoryProvider).completeGroup(
          groupWordIds: const ['w0001', 'w0002'],
          kaynak: WordSource.sistem,
          cihazId: 'dev-test-4',
          nowLocal: DateTime(2026, 12, 29, 10),
        );

    await tester.pumpWidget(_wrapApp(container, const SystemWordsListScreen()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('system_word_note_w0001')), findsOneWidget);
    await tester.tap(find.byKey(const Key('system_word_note_w0001')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('word_note_sheet')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('word_note_sheet_input')),
      'Türk kahvesi: Turkish coffee',
    );
    await tester.tap(find.byKey(const Key('word_note_sheet_save_button')));
    await tester.pumpAndSettle();

    expect(
      container.read(effectiveWordNotesMapProvider)['w0001'],
      'Türk kahvesi: Turkish coffee',
    );
    expect(find.text('Türk kahvesi: Turkish coffee'), findsOneWidget);

    // Flaş kart açıldığında öğrenilen sistem kelimesinin notu kart üzerinde görünür.
    final allWords =
        await container.read(contentRepositoryProvider).getAllWords();
    await tester.pumpWidget(
      _wrapApp(container, FlashcardScreen(word: allWords.first)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('flashcard_front_note')), findsOneWidget);
    expect(find.text('Türk kahvesi: Turkish coffee'), findsOneWidget);

    // 2. İlk egzersiz (2 şık) ve diğer egzersizler (4 şık) aynı orantılı yüksekliğe sahiptir,
    // ekran büyüklüğüne göre orantılıdır ve ekranın en altına yapışmaz (ortalanır).
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      _wrapApp(
        container,
        Scaffold(
          body: MultipleChoiceExercise(
            target: allWords[0],
            options: [allWords[0], allWords[1]],
            mode: MultipleChoiceMode.trToEn,
            onCompleted: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final twoOptionRect =
        tester.getRect(find.byKey(Key('mc_option_${allWords[1].id}')));

    await tester.pumpWidget(
      _wrapApp(
        container,
        Scaffold(
          body: MultipleChoiceExercise(
            target: allWords[0],
            options: [allWords[0], allWords[1], allWords[2], allWords[3]],
            mode: MultipleChoiceMode.trToEn,
            onCompleted: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final fourOptionRect =
        tester.getRect(find.byKey(Key('mc_option_${allWords[1].id}')));

    // 2 şıklı ilk egzersizdeki buton yüksekliği, 4 şıklı diğer egzersizlerle aynıdır (aşırı devleşmez).
    expect(
      (twoOptionRect.height - fourOptionRect.height).abs(),
      lessThanOrEqualTo(1.0),
    );
    expect(twoOptionRect.height, inInclusiveRange(68.0, 84.0));
    // 2 şıklı egzersizde son buton ekranın en altına (932) yapışmaz, ortalanır!
    expect(twoOptionRect.bottom, lessThan(932 - 140));

    // 3. İlk öğrenme egzersizinde (Tur 1 / Tur 2) ayar/yer imi/veritabanı akışı güncellense bile
    // ekrandaki şıklar kendi kendine ASLA değişmez!
    await tester.pumpWidget(
      _wrapApp(
        container,
        FirstLearningSessionScreen(
          initialProgress: FirstLearningProgress.start(
            groupWordIds: const ['w0001', 'w0002', 'w0003'],
            speechAvailable: false,
            exampleWordIds: const ['w0001'],
            includeFlashcards: false,
          ),
          allWords: allWords,
        ),
      ),
    );
    await tester.pumpAndSettle();

    List<String> currentOptionKeys() {
      final matches = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('mc_option_w'),
      );
      return tester
          .widgetList(matches)
          .map((w) => (w.key! as ValueKey<String>).value)
          .toList();
    }

    final initialOptions = currentOptionKeys();
    expect(initialOptions, hasLength(2));

    // Soru açıkken ayarları değiştir, zorlanılanlara ekle ve not kaydet (birden çok rebuild tetikle).
    for (var i = 0; i < 5; i++) {
      await container
          .read(settingsRepositoryProvider)
          .setSoundEnabled(i.isEven);
      await tester.pumpAndSettle();
      expect(currentOptionKeys(), equals(initialOptions));
    }
    await tester.tap(find.byKey(const Key('first_learning_difficult_button')));
    await tester.pumpAndSettle();
    expect(currentOptionKeys(), equals(initialOptions));
  });

  testWidgets(
      'Batch 3: Kelime eklerken zaten ekli veya vazgecilen onerinin Turkcesi yeni kelimeye tasinmaz',
      (tester) async {
    final config = _loadConfig();
    final contentDb =
        ContentDatabase.readOnlyFile(File('assets/content/content.db'));
    final userDb = UserDatabase(NativeDatabase.memory());
    addTearDown(() async {
      await userDb.close();
      await contentDb.close();
    });

    final container = ProviderContainer.test(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        contentDatabaseProvider.overrideWithValue(contentDb),
        userDatabaseProvider.overrideWithValue(userDb),
        pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
      ],
    );

    // Once "water" -> "su" ekle.
    await container.read(userWordsRepositoryProvider).addWord(
          en: 'water',
          tr: 'su',
        );

    await tester.pumpWidget(
      _wrapApp(container, const Scaffold(body: AddWordScreen())),
    );
    await tester.pumpAndSettle();

    // 1. Zaten ekli olan "water" onerisine tiklaninca Turkce alani "su" ile dolmaz, uyari gosterir.
    await tester.enterText(
      find.byKey(const Key('add_word_en_input')),
      'water',
    );
    await tester.pumpAndSettle();
    final waterSuggestion = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('add_word_suggestion_'),
    );
    if (waterSuggestion.evaluate().isNotEmpty) {
      await tester.tap(waterSuggestion.first);
      await tester.pumpAndSettle();
    }
    final trFieldAfterDup = tester.widget<TextField>(
      find.byKey(const Key('add_word_tr_input')),
    );
    expect(trFieldAfterDup.controller!.text, isEmpty);

    // 2. Baska bir oneri secip ("book"), sonra vazgecip "watt" yazinca eski Turkce temizlenir!
    await tester.enterText(
      find.byKey(const Key('add_word_en_input')),
      'book',
    );
    await tester.pumpAndSettle();
    final bookSuggestion = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('add_word_suggestion_'),
    );
    expect(bookSuggestion, findsWidgets);
    await tester.tap(bookSuggestion.first);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('add_word_tr_input')))
          .controller!
          .text,
      isNotEmpty,
    );

    // Simdi kullanici vazgecip "watt" yaziyor -> eski Turkce ve ornek cumle sifirlanmali!
    await tester.enterText(
      find.byKey(const Key('add_word_en_input')),
      'watt',
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('add_word_tr_input')))
          .controller!
          .text,
      isEmpty,
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('add_word_example_input')))
          .controller!
          .text,
      isEmpty,
    );
  });

  testWidgets(
      'Batch 3: Oyunlar alt bilgi ve baslik kaldirildi, takvim secici, Google logosu ve egzersiz sadeligi calisir',
      (tester) async {
    final config = _loadConfig();
    final contentDb =
        ContentDatabase.readOnlyFile(File('assets/content/content.db'));
    final userDb = UserDatabase(NativeDatabase.memory());
    addTearDown(() async {
      await userDb.close();
      await contentDb.close();
    });

    final container = ProviderContainer.test(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        contentDatabaseProvider.overrideWithValue(contentDb),
        userDatabaseProvider.overrideWithValue(userDb),
        pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
        speechServiceProvider.overrideWithValue(_UnavailableSpeech()),
      ],
    );

    // 1. Oyunlar ekrani: alt bilgi notu ve ikincil "Oyunlar" alt basligi yok; Bugün / Dün / Son 7 gün / Tümü filtreleri calisir.
    await tester.pumpWidget(_wrapApp(container, const PlayScreen(isTab: false)));
    await tester.pumpAndSettle();
    expect(find.text('Oyunlar'), findsNothing);
    expect(find.textContaining('puan veya tekrar zamanı'), findsNothing);
    expect(find.byKey(const Key('play_filter_today')), findsOneWidget);
    expect(find.byKey(const Key('play_filter_yesterday')), findsOneWidget);
    expect(find.byKey(const Key('play_filter_last7')), findsOneWidget);
    expect(find.byKey(const Key('play_filter_all')), findsOneWidget);
    expect(find.text('Son 7 gün'), findsOneWidget);
    await tester.tap(find.byKey(const Key('play_filter_last7')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('play_filter_all')));
    await tester.pumpAndSettle();

    // 2. Anasayfa: klasor kisayollari yok; Bugün / Dün / Son 7 gün / Tümü filtreleri calisir.
    await tester.pumpWidget(
      _wrapApp(container, const Scaffold(body: HomeScreen())),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('home_review_system_folders_button')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('home_review_own_folders_button')),
      findsNothing,
    );
    expect(find.byKey(const Key('home_learned_filter_today')), findsOneWidget);
    expect(
      find.byKey(const Key('home_learned_filter_yesterday')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('home_learned_filter_last7')), findsOneWidget);
    expect(find.byKey(const Key('home_learned_filter_all')), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('home_learned_filter_last7')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home_learned_filter_last7')));
    await tester.pumpAndSettle();

    // 3. Splash ekrani: "Dillia" yazisi aydinlanirken tek bir piksel bile kaymaz!
    await tester.pumpWidget(
      _wrapApp(
        container,
        SplashScreen(
          duration: const Duration(seconds: 3),
          onFinished: () {},
        ),
      ),
    );
    final initialTextRect = tester.getRect(find.text('Dillia'));
    for (final stepMs in const [60, 160, 320, 600]) {
      await tester.pump(Duration(milliseconds: stepMs));
      final currentRect = tester.getRect(find.text('Dillia'));
      expect(currentRect, equals(initialTextRect));
    }
    await tester.pump(const Duration(seconds: 3));

    // 3. Google ile giris butonunda resmi GoogleLogoMark vektor logosu bulunur.
    await tester.pumpWidget(
      _wrapApp(
        container,
        OnboardingFlowScreen(
          initialMode: OnboardingEntryMode.signIn,
          onComplete: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(GoogleLogoMark), findsOneWidget);

    // 4. Egzersizlerde aciklama metni ("İngilizcesi hangisi?") bulunmaz.
    final words = await container.read(contentRepositoryProvider).getAllWords();
    await tester.pumpWidget(
      _wrapApp(
        container,
        Scaffold(
          body: MultipleChoiceExercise(
            target: words[0],
            options: [words[0], words[1]],
            mode: MultipleChoiceMode.trToEn,
            onCompleted: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('İngilizcesi hangisi?'), findsNothing);
  });

  testWidgets(
      'Batch 4: Karisik harf otomatik kontrol eder, cikis onayinda veri silinir notu yoktur, flas kart son kelimede Ogrenmeyi bitir der',
      (tester) async {
    final config = _loadConfig();
    expect(config.setCalismaMinKelime, 2);

    final contentDb =
        ContentDatabase.readOnlyFile(File('assets/content/content.db'));
    final userDb = UserDatabase(NativeDatabase.memory());
    addTearDown(() async {
      await userDb.close();
      await contentDb.close();
    });

    final container = ProviderContainer.test(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        contentDatabaseProvider.overrideWithValue(contentDb),
        userDatabaseProvider.overrideWithValue(userDb),
        pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
        speechServiceProvider.overrideWithValue(_UnavailableSpeech()),
      ],
    );

    // 1. Karisik harf egzersizinde Kontrol et butonu yoktur; harfler tamamlaninca otomatik kontrol eder.
    bool? scrambleResult;
    const catWord = ContentWord(
      id: 'w_cat',
      en: 'cat',
      tr: 'kedi',
      pos: 'isim',
      kategori: 'test',
      seviye: 'A1',
      sesKelime: '',
    );
    await tester.pumpWidget(
      _wrapApp(
        container,
        Scaffold(
          body: LetterScrambleExercise(
            target: catWord,
            showAudio: false,
            onCompleted: (ok) => scrambleResult = ok,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('scramble_check_button')), findsNothing);

    // Harfleri dogru sirayla ('c', 'a', 't') secince son harfte otomatik kontrol edip tamamlar!
    for (final ch in ['c', 'a', 't']) {
      final tileFinder = find.descendant(
        of: find.byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('scramble_bank_'),
        ),
        matching: find.text(ch),
      );
      await tester.tap(tileFinder.first);
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 700));
    expect(scrambleResult, isTrue);

    // 2. Cikis yapmak istiyor musun onayinda "telefondaki verilerin silinir" bilgi notu yer almaz.
    container.read(activeAccountUidProvider.notifier).setUid('uid_note_check');
    await tester.pumpWidget(_wrapApp(container, const ProfileScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile_sign_out_button')));
    await tester.pumpAndSettle();
    expect(find.text('Çıkış yapmak istiyor musun?'), findsOneWidget);
    expect(find.textContaining('telefondaki verilerin silinir'), findsNothing);
    Navigator.of(
      tester.element(find.byKey(const Key('confirm_sign_out_button'))),
    ).pop(false);
    await tester.pumpAndSettle();

    // 3. Flash kartlarda ilk kelimede Devam et, son kelime gorununce Ogrenmeyi bitir yazar.
    final words =
        (await container.read(contentRepositoryProvider).getAllWords())
            .take(3)
            .toList();
    var deckFinished = false;
    await tester.pumpWidget(
      _wrapApp(
        container,
        Scaffold(
          body: ReelsFlashcardDeck(
            words: words,
            finishButtonLabel: 'Öğrenmeyi bitir',
            onFinish: () => deckFinished = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 / 3'), findsOneWidget);
    expect(find.text('Öğrenmeyi bitir'), findsNothing);
    expect(find.text('Devam'), findsOneWidget);

    await tester.tap(find.byKey(const Key('flashcard_next_button')));
    await tester.pumpAndSettle();
    expect(find.text('2 / 3'), findsOneWidget);
    expect(find.text('Öğrenmeyi bitir'), findsNothing);

    await tester.tap(find.byKey(const Key('flashcard_next_button')));
    await tester.pumpAndSettle();
    expect(find.text('3 / 3'), findsOneWidget);
    expect(find.text('Öğrenmeyi bitir'), findsOneWidget);

    await tester.tap(find.byKey(const Key('flashcard_done_button')));
    await tester.pumpAndSettle();
    expect(deckFinished, isTrue);
  });

  testWidgets(
      'Ayni Ingilizce kelimenin farkli Turkce anlami mukerrer sayilmaz ve sorunsuz eklenir; ayni anlam engellenir',
      (tester) async {
    final config = _loadConfig();
    final contentDb =
        ContentDatabase.readOnlyFile(File('assets/content/content.db'));
    final userDb = UserDatabase(NativeDatabase.memory());
    addTearDown(() async {
      await userDb.close();
      await contentDb.close();
    });

    final container = ProviderContainer.test(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        contentDatabaseProvider.overrideWithValue(contentDb),
        userDatabaseProvider.overrideWithValue(userDb),
        pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
      ],
    );

    // 1. Veritabaninda olan "water" kelimesini "su" anlamiyla ekle.
    await container.read(userWordsRepositoryProvider).addWord(
          en: 'water',
          tr: 'su',
        );

    await tester.pumpWidget(
      _wrapApp(container, const Scaffold(body: AddWordScreen())),
    );
    await tester.pumpAndSettle();

    // 2. Ayni "water" kelimesinin FARKLI bir anlamini ("sulamak") ekle -> hata vermeden eklenmeli!
    await tester.enterText(
      find.byKey(const Key('add_word_en_input')),
      'water',
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('add_word_tr_input')),
      'sulamak',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_word_submit_button')));
    await tester.pumpAndSettle();

    // Basari bildirimi ("Listeyi gör" aksiyonlu) cikmali ve toplam 2 kayit olmali.
    expect(
      find.byKey(const Key('add_word_feedback_view_list')),
      findsOneWidget,
    );
    var allActive =
        await container.read(userWordsRepositoryProvider).getAllActiveWords();
    expect(allActive, hasLength(2));
    expect(allActive.map((w) => w.tr), containsAll(['su', 'sulamak']));

    // 3. Ayni kelime + ayni anlami ("WATER" / "SULAMAK") tekrar eklemeye calisinca mukerrer uyarisi vermeli.
    await tester.enterText(
      find.byKey(const Key('add_word_en_input')),
      'WATER',
    );
    await tester.enterText(
      find.byKey(const Key('add_word_tr_input')),
      'SULAMAK',
    );
    await tester.tap(find.byKey(const Key('add_word_submit_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('add_word_feedback')), findsOneWidget);
    expect(
      find.byKey(const Key('add_word_feedback_view_list')),
      findsNothing,
    );
    allActive =
        await container.read(userWordsRepositoryProvider).getAllActiveWords();
    expect(allActive, hasLength(2));
  });

  testWidgets(
      'Liste tekrarinda ve zorlanilan kelime pratiginde sirasi gelmeyen kelimeler FSRS tekrarina katilmaz',
      (tester) async {
    final config = _loadConfig();
    final contentDb =
        ContentDatabase.readOnlyFile(File('assets/content/content.db'));
    final userDb = UserDatabase(NativeDatabase.memory());
    addTearDown(() async {
      await userDb.close();
      await contentDb.close();
    });

    final container = ProviderContainer.test(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        deviceIdProvider.overrideWithValue('dev-due-guard'),
        contentDatabaseProvider.overrideWithValue(contentDb),
        userDatabaseProvider.overrideWithValue(userDb),
        pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
        speechServiceProvider.overrideWithValue(_UnavailableSpeech()),
      ],
    );

    final userWordsRepo = container.read(userWordsRepositoryProvider);
    final firstRepo = container.read(firstLearningRepositoryProvider);
    final list = await userWordsRepo.createList('Is Ingilizcesi');
    final w1 = await userWordsRepo.addWord(
      listeId: list.id,
      en: 'agenda',
      tr: 'gundem',
    );
    final w2 = await userWordsRepo.addWord(
      listeId: list.id,
      en: 'budget',
      tr: 'butce',
    );
    final w3 = await userWordsRepo.addWord(
      listeId: list.id,
      en: 'invoice',
      tr: 'fatura',
    );

    // Uc kelime de az once ogrenildi -> hicbirinin vadesi gelmedi.
    final now = DateTime.now();
    await firstRepo.completeGroup(
      groupWordIds: [w1.id, w2.id, w3.id],
      kaynak: WordSource.kendi,
      cihazId: 'dev-due-guard',
      nowLocal: now,
    );

    var summaries = await userWordsRepo.getListSummaries();
    await tester.pumpWidget(
      _wrapApp(container, ListDetailScreen(summary: summaries.first)),
    );
    await tester.pumpAndSettle();

    // Hicbir kelimenin tekrar zamani gelmedigi icin Calis/Tekrar butonu pasif olmali.
    var studyBtn = tester.widget<FilledButton>(
      find.byKey(const Key('list_detail_study_button')),
    );
    expect(studyBtn.onPressed, isNull);
    expect(find.text('Şimdilik tekrar yok'), findsOneWidget);

    // Yalnizca w2'nin vadesini gecmise cek -> yalnizca 1 kelime ("Tekrar · 1") acilmali!
    final pastMs =
        now.toUtc().subtract(const Duration(hours: 4)).millisecondsSinceEpoch;
    await (userDb.update(userDb.wordProgress)
          ..where((t) => t.kelimeId.equals(w2.id)))
        .write(WordProgressCompanion(siradakiTekrar: Value(pastMs)));
    container.invalidate(allWordProgressMapProvider);
    await tester.pumpAndSettle();

    studyBtn = tester.widget<FilledButton>(
      find.byKey(const Key('list_detail_study_button')),
    );
    expect(studyBtn.onPressed, isNotNull);
    expect(find.text('Tekrar · 1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('list_detail_study_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('screen_review_session')), findsOneWidget);
    expect(find.text('1 / 1'), findsOneWidget);

    // Kuyrukta content.db'den kaldirilmis bir kelime ID'si varsa bos ekranda takilmadan otomatik atlar.
    final sysWords =
        await container.read(contentRepositoryProvider).getAllWords();
    await tester.pumpWidget(
      _wrapApp(
        container,
        ReviewSessionScreen(
          initialState: ReviewSessionState(
            kaynak: WordSource.kendi,
            queueWordIds: ['missing_removed_word_id', w2.id],
            completedWordIds: [w1.id, w3.id],
            endRetryWordIds: const [],
            matchingShown: false,
            inEndRetryPhase: false,
            totalOriginalCount: 4,
          ),
          allWords: [
            UserWordsRepository.toExerciseWord(w1),
            UserWordsRepository.toExerciseWord(w2),
            UserWordsRepository.toExerciseWord(w3),
            ...sysWords.take(6),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    // missing_removed_word_id otomatik elendi -> toplam 3, aktif adim 3 / 3 olarak w2 gorunur!
    expect(find.text('3 / 3'), findsOneWidget);
  });
}
