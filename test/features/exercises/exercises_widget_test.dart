import 'dart:io';
import 'dart:math';

import 'package:dillia/core/config/app_config.dart';
import 'package:dillia/core/config/app_config_provider.dart';
import 'package:dillia/core/database/content_database.dart';
import 'package:dillia/core/repositories/review_repository.dart';
import 'package:dillia/core/theme/app_theme.dart';
import 'package:dillia/features/exercises/fill_in_blank_screen.dart';
import 'package:dillia/features/exercises/matching_screen.dart';
import 'package:dillia/features/exercises/multiple_choice_screen.dart';
import 'package:dillia/features/exercises/speak_screen.dart';
import 'package:dillia/features/exercises/speech_service.dart';
import 'package:dillia/features/exercises/typing_screen.dart';
import 'package:dillia/features/exercises/word_visual_widget.dart';
import 'package:dillia/features/word_selection/pronunciation_player.dart';
import 'package:dillia/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _SilentAudio extends PronunciationPlayer {
  @override
  Future<void> speakEnglish(String text) async {}
}

class _FakeSpeechService implements SpeechRecognitionService {
  _FakeSpeechService(this.status);
  final SpeechStatus status;

  @override
  Future<SpeechStatus> checkAvailability() async => status;

  @override
  Future<void> startListening({
    required void Function(String recognizedWords, bool finalResult) onResult,
    void Function()? onDone,
    void Function()? onError,
  }) async {}

  @override
  Future<void> stopListening() async {}
}

const _coffee = ContentWord(
  id: 'w0001',
  en: 'coffee',
  tr: 'kahve',
  pos: 'isim',
  gorselTip: 'emoji',
  gorsel: '☕',
  kategori: 'içecek',
  seviye: 'A1',
  ornekEn: 'I drink coffee every morning.',
  ornekTr: 'Her sabah kahve içerim.',
  ornekForm: null,
  altSiralar: 'Every morning I drink coffee.',
  sesKelime: 'coffee.mp3',
  sesOrnek: 'coffee_ex.mp3',
);

const _tea = ContentWord(
  id: 'w0002',
  en: 'tea',
  tr: 'çay',
  pos: 'isim',
  gorselTip: 'emoji',
  gorsel: '🍵',
  kategori: 'içecek',
  seviye: 'A1',
  ornekEn: 'She likes hot tea.',
  ornekTr: 'Sıcak çayı sever.',
  ornekForm: null,
  altSiralar: null,
  sesKelime: 'tea.mp3',
  sesOrnek: 'tea_ex.mp3',
);

AppConfig _loadConfig() =>
    AppConfig.fromJsonString(File(AppConfig.assetPath).readAsStringSync());

Widget _wrap(Widget child, {SpeechStatus speechStatus = SpeechStatus.ready}) {
  return ProviderScope(
    overrides: [
      appConfigProvider.overrideWithValue(_loadConfig()),
      pronunciationPlayerProvider.overrideWithValue(_SilentAudio()),
      speechServiceProvider.overrideWithValue(_FakeSpeechService(speechStatus)),
    ],
    child: MaterialApp(
      theme: AppTheme.dark(),
      locale: const Locale('tr'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: Scaffold(body: SafeArea(child: child)),
    ),
  );
}

void main() {
  testWidgets('Secmeli egzersiz Dogru/Yanlis yazisi olmadan sonuc dondurur',
      (tester) async {
    bool? result;
    await tester.pumpWidget(
      _wrap(
        MultipleChoiceExercise(
          target: _coffee,
          options: const [_tea, _coffee],
          mode: MultipleChoiceMode.trToEn,
          showOptionAudio: true,
          onCompleted: (r) => result = r,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Görsel aşağı doğru büyütülmüş ve seçenekler genişletilmiş olmalı.
    final visualSize = tester.getSize(find.byType(WordVisualCard));
    expect(visualSize.height, greaterThanOrEqualTo(170));
    final optionSize = tester.getSize(find.byKey(const Key('mc_option_w0002')));
    expect(optionSize.height, greaterThanOrEqualTo(66));

    await tester.tap(find.byKey(const Key('mc_option_w0002')));
    await tester.pump();
    // "Yanlış" yazisi ve dogru sikta tik (Icons.check) yok!
    expect(find.text('Yanlış'), findsNothing);
    expect(find.text('Doğru'), findsNothing);
    expect(find.byIcon(Icons.check), findsNothing);

    // Yanlis cevapta 650 ms'de hala dogru cevabi gostererek bekler, 2 sn sonunda tamamlanir.
    await tester.pump(const Duration(milliseconds: 650));
    expect(result, isNull);
    await tester.pump(const Duration(milliseconds: 1400));
    expect(result, isFalse);
  });

  testWidgets('Eslestirme dogru ciftlerle tamamlanir', (tester) async {
    var done = false;
    await tester.pumpWidget(
      _wrap(
        MatchingExercise(
          words: const [_coffee, _tea],
          random: Random(1),
          onCompleted: () => done = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Kalan çift: 2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('match_left_w0001')));
    await tester.tap(find.byKey(const Key('match_right_w0001')));
    await tester.pump();
    expect(find.text('Kalan çift: 1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('match_left_w0002')));
    await tester.tap(find.byKey(const Key('match_right_w0002')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(done, isTrue);
  });

  testWidgets('Cumlede bosluk dogru sikla true dondurur', (tester) async {
    bool? result;
    await tester.pumpWidget(
      _wrap(
        FillInBlankExercise(
          target: _coffee,
          options: const [_tea, _coffee],
          onCompleted: (r) => result = r,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('fill_option_w0001')));
    await tester.pump(const Duration(milliseconds: 650));
    expect(result, isTrue);
  });

  testWidgets('Yazma bos uyarisi verir ve normalizasyonla eslesir',
      (tester) async {
    AnswerResult? result;
    await tester.pumpWidget(
      _wrap(
        TypingExercise(
          target: _coffee,
          onCompleted: (r) => result = r,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Bos gonderim -> "Bir kelime yaz"
    await tester.tap(find.byKey(const Key('typing_check_button')));
    await tester.pump();
    expect(find.text('Bir kelime yaz'), findsOneWidget);

    // "Coffee " -> dogru
    await tester.enterText(find.byKey(const Key('typing_input')), 'Coffee ');
    await tester.tap(find.byKey(const Key('typing_check_button')));
    await tester.pump(const Duration(milliseconds: 650));
    expect(result, AnswerResult.dogru);
  });

  testWidgets('Soyle mikrofon izni reddedilince cokmeden mesaj ve Ayarlara git gosterir',
      (tester) async {
    var skipped = false;
    await tester.pumpWidget(
      _wrap(
        SpeakExercise(
          promptText: 'coffee',
          onCompleted: () => skipped = true,
        ),
        speechStatus: SpeechStatus.permissionDenied,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('speak_permission_denied')), findsOneWidget);
    expect(find.text('Telaffuz için mikrofon izni gerekir.'), findsOneWidget);
    expect(find.byKey(const Key('speak_open_settings_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('speak_skip_button')));
    expect(skipped, isTrue);
  });
}
