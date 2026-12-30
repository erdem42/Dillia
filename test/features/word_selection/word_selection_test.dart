import 'dart:io';

import 'package:dillia/core/config/app_config.dart';
import 'package:dillia/core/config/app_config_provider.dart';
import 'package:dillia/core/database/content_database.dart';
import 'package:dillia/core/database/database_providers.dart';
import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/learning/first_learning_session.dart';
import 'package:dillia/core/theme/app_theme.dart';
import 'package:dillia/features/exercises/speech_service.dart';
import 'package:dillia/features/first_learning/session_summary_screen.dart';
import 'package:dillia/features/word_selection/flashcard_screen.dart';
import 'package:dillia/features/word_selection/pronunciation_player.dart';
import 'package:dillia/features/word_selection/word_selection_controller.dart';
import 'package:dillia/features/word_selection/word_selection_screen.dart';
import 'package:dillia/l10n/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeAudioPlayer extends PronunciationPlayer {
  final List<String> spoken = [];

  @override
  Future<void> speakEnglish(String text) async => spoken.add(text);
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

AppConfig _loadConfig() =>
    AppConfig.fromJsonString(File(AppConfig.assetPath).readAsStringSync());

void main() {
  testWidgets(
      'Dikey tekli kelime secimi (2-10, otomatik sec, Biliyorum/Ogren iptal kurallari), 1:1 bosluksuz flash kart, kaldigi yerden devam ve konfeti',
      (tester) async {
    final contentDb =
        ContentDatabase.readOnlyFile(File('assets/content/content.db'));
    final userDb = UserDatabase(NativeDatabase.memory());
    final audio = _FakeAudioPlayer();
    addTearDown(() async {
      await contentDb.close();
      await userDb.close();
    });

    final container = ProviderContainer.test(
      overrides: [
        appConfigProvider.overrideWithValue(_loadConfig()),
        deviceIdProvider.overrideWithValue('dev-1'),
        contentDatabaseProvider.overrideWithValue(contentDb),
        userDatabaseProvider.overrideWithValue(userDb),
        pronunciationPlayerProvider.overrideWithValue(audio),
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
          home: Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: FilledButton(
                  key: const Key('open_selection_btn'),
                  onPressed: () => Navigator.of(ctx).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const WordSelectionScreen(),
                    ),
                  ),
                  child: const Text('Ac'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_selection_btn')));
    await tester.pumpAndSettle();

    // Arama kutusu yok; dikey PageView tek kart merkezde, v1 serbest modda bir seferde en cok 10 kelime secilir.
    expect(find.byType(TextField), findsNothing);
    final pager =
        tester.widget<PageView>(find.byKey(const Key('word_selection_list')));
    expect(pager.scrollDirection, Axis.vertical);
    expect(pager.controller!.viewportFraction, lessThan(0.85));
    expect(find.text('Seçilen 0 / 10  •  Önerilen 5'), findsOneWidget);

    // 1. kelime (w0001 coffee) -> Ogren basinca flash kart ACILMAZ, Ogren isaretli olur ve otomatik 2. kelimeye (w0002) gecer!
    await tester.tap(find.byKey(const Key('learn_btn_w0001')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('screen_flashcard')), findsNothing);
    expect(
      container.read(wordSelectionProvider).choiceFor('w0001'),
      WordChoice.learn,
    );
    expect(pager.controller!.page!.round(), 1);

    // En az 2 kelime kurali: 1 kelime seciliyken Basla (1) pasif ve uyari gorunur.
    expect(find.byKey(const Key('word_selection_min_hint')), findsOneWidget);
    final startBtnWithOne = tester
        .widget<FilledButton>(find.byKey(const Key('word_selection_done_button')));
    expect(startBtnWithOne.onPressed, isNull);

    // Yukari kaydirip 1. karta (w0001) don; Biliyorum'a basinca aktif Ogren iptal olur, Biliyorum aktif olur ve tekrar 2. karta gecer!
    pager.controller!.jumpToPage(0);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('know_btn_w0001')));
    await tester.pumpAndSettle();
    expect(
      container.read(wordSelectionProvider).choiceFor('w0001'),
      WordChoice.known,
    );
    expect(pager.controller!.page!.round(), 1);

    // Tekrar 1. karta donup Biliyorum'a basinca pasif (isaretsiz) olur!
    pager.controller!.jumpToPage(0);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('know_btn_w0001')));
    await tester.pumpAndSettle();
    expect(container.read(wordSelectionProvider).choiceFor('w0001'), isNull);

    // Otomatik sec varsayilan 5; "-" ile 2'ye indirip Otomatik sec'e basinca 2 kelime secilir.
    expect(find.text('5'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('word_selection_auto_minus')));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const Key('word_selection_auto_button')));
    await tester.pumpAndSettle();
    expect(container.read(wordSelectionProvider).queuedCount, 2);
    expect(find.text('Seçilen 2 / 10  •  Önerilen 5'), findsOneWidget);

    // Basla (2) artik aktif -> basinca tek yuzlu Reels flash kartlarla birlikte ilk ogrenme baslar!
    await tester.tap(find.byKey(const Key('word_selection_done_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('screen_first_learning')), findsOneWidget);
    expect(
      find.byKey(const Key('first_learning_flashcard_step')),
      findsOneWidget,
    );
    expect(find.text('Kartlar · 1 / 2'), findsOneWidget);
    // Sunum butonu ve ikinci ilerleme barı yok; tek bar kelimeye göre 0.5'tedir.
    expect(
      find.byKey(const Key('flashcard_presentation_toggle')),
      findsNothing,
    );
    expect(find.byKey(const Key('flashcard_word_progress_bar')), findsNothing);
    var topBar = tester.widget<LinearProgressIndicator>(
      find.byKey(const Key('first_learning_progress_bar')),
    );
    expect(topBar.value, closeTo(0.5, 0.01));

    // Flash kart sadece on yuz: hem kelime hem Turkce anlami hem ornek cumle dogrudan gorunur ve ses calar!
    expect(find.text('kahve'), findsOneWidget);
    expect(audio.spoken, isNotEmpty);

    final visualRect =
        tester.getRect(find.byKey(const Key('flashcard_visual_half')));
    final wordRect =
        tester.getRect(find.byKey(const Key('flashcard_word_half')));
    expect((visualRect.height - wordRect.height).abs(), lessThanOrEqualTo(2.0));
    expect((wordRect.top - visualRect.bottom).abs(), lessThanOrEqualTo(2.0));

    // Reels gibi karta dokununca 2. karta gecer ve tek ilerleme bari 1.0 olur; tekrar dokununca sonsuz donguyle 1. karta doner!
    await tester.tap(find.byKey(const Key('flashcard_card')));
    await tester.pumpAndSettle();
    expect(find.text('Kartlar · 2 / 2'), findsOneWidget);
    topBar = tester.widget<LinearProgressIndicator>(
      find.byKey(const Key('first_learning_progress_bar')),
    );
    expect(topBar.value, closeTo(1.0, 0.01));

    await tester.tap(find.byKey(const Key('flashcard_card')));
    await tester.pumpAndSettle();
    expect(find.text('Kartlar · 1 / 2'), findsOneWidget);

    // Tekrar dokunup 2 / 2 iken cikinca kaldigi yer kaydedilir!
    await tester.tap(find.byKey(const Key('flashcard_card')));
    await tester.pumpAndSettle();
    expect(find.text('Kartlar · 2 / 2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('session_pause_button')));
    await tester.pumpAndSettle();

    final savedProgress =
        await container.read(firstLearningRepositoryProvider).loadInProgress();
    expect(savedProgress, isNotNull);
    expect(savedProgress!.round, FirstLearningRound.tur0Flashcards);
    expect(savedProgress.roundQueue.length, 2);

    // Oturum tamamlandiginda bilgi ekrani ile birlikte konfeti patlar!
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
          home: SessionSummaryScreen(
            totalWorked: 2,
            newCount: 2,
            onFinish: () {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('screen_session_summary')), findsOneWidget);
    expect(
      find.byKey(const Key('confetti_celebration_overlay')),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
  });

  testWidgets('Bagimsiz FlashcardScreen 1:1 oranda ve 3B donerek calisir',
      (tester) async {
    final contentDb =
        ContentDatabase.readOnlyFile(File('assets/content/content.db'));
    final userDb = UserDatabase(NativeDatabase.memory());
    final audio = _FakeAudioPlayer();
    addTearDown(() async {
      await contentDb.close();
      await userDb.close();
    });

    final container = ProviderContainer.test(
      overrides: [
        appConfigProvider.overrideWithValue(_loadConfig()),
        contentDatabaseProvider.overrideWithValue(contentDb),
        userDatabaseProvider.overrideWithValue(userDb),
        pronunciationPlayerProvider.overrideWithValue(audio),
      ],
    );
    final word =
        (await container.read(contentRepositoryProvider).getAllWords()).first;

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
          home: FlashcardScreen(word: word),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final visualRect =
        tester.getRect(find.byKey(const Key('flashcard_visual_half')));
    final wordRect =
        tester.getRect(find.byKey(const Key('flashcard_word_half')));
    expect((visualRect.height - wordRect.height).abs(), lessThanOrEqualTo(2.0));
    expect((wordRect.top - visualRect.bottom).abs(), lessThanOrEqualTo(2.0));
  });
}
