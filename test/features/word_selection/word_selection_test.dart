import 'dart:io';

import 'package:dillia/core/config/app_config.dart';
import 'package:dillia/core/config/app_config_provider.dart';
import 'package:dillia/core/database/content_database.dart';
import 'package:dillia/core/database/database_providers.dart';
import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/theme/app_theme.dart';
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

AppConfig _loadConfig() =>
    AppConfig.fromJsonString(File(AppConfig.assetPath).readAsStringSync());

void main() {
  testWidgets(
      '3 kelimeye Ogren (flash kart acilir), 2sine Biliyorum basilir; kuyruk 3, hak duser, Geri geri alir ve hak bitince Ogren pasif olur',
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

    // Arama kutusu yok (spec bolum 3).
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Seçilen 0  •  Kalan hak 5'), findsOneWidget);

    // 1. kelime (w0001 coffee) -> Ogren -> Flash kart acilir.
    await tester.tap(find.byKey(const Key('learn_btn_w0001')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('screen_flashcard')), findsOneWidget);
    expect(find.text('coffee'), findsOneWidget);
    expect(find.text('Türkçesi için dokun'), findsAtLeastNWidgets(1));

    // Dinle dugmesi telaffuzu calar.
    await tester.tap(find.byKey(const Key('flashcard_listen_button')));
    expect(audio.spoken, ['coffee']);

    // Karta dokununca kelime alani 3B kart cevirme (flashcard_3d_flip) ile arkasina doner: Turkce + ornek cumle.
    expect(find.byKey(const Key('flashcard_3d_flip')), findsAtLeastNWidgets(1));
    await tester.tap(find.byKey(const Key('flashcard_card')));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pumpAndSettle();
    expect(find.text('kahve'), findsOneWidget);
    expect(find.text('I drink coffee every morning.'), findsOneWidget);

    // Tekrar dokununca on yuzune geri doner.
    await tester.tap(find.byKey(const Key('flashcard_card')));
    await tester.pumpAndSettle();
    expect(find.text('coffee'), findsOneWidget);

    // Tamam listeye doner.
    await tester.tap(find.byKey(const Key('flashcard_done_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('screen_word_selection')), findsOneWidget);

    // 2. ve 3. kelimeye de Ogren bas.
    for (final id in const ['w0002', 'w0003']) {
      await tester.tap(find.byKey(Key('learn_btn_$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('flashcard_done_button')));
      await tester.pumpAndSettle();
    }

    // 4. ve 5. kelimeye Biliyorum bas (flash kart acilmaz).
    await tester.tap(find.byKey(const Key('know_btn_w0004')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('screen_flashcard')), findsNothing);

    await tester.tap(find.byKey(const Key('know_btn_w0005')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('screen_flashcard')), findsNothing);

    // Kuyruk 3, kalan hak 2.
    final selection = container.read(wordSelectionProvider);
    expect(selection.queuedCount, 3);
    expect(selection.knownCount, 2);
    expect(find.text('Seçilen 3  •  Kalan hak 2'), findsOneWidget);

    // Geri son secimi (w0005 Biliyorum) geri alir.
    await tester.tap(find.byKey(const Key('word_selection_undo_button')));
    await tester.pumpAndSettle();
    expect(container.read(wordSelectionProvider).choiceFor('w0005'), isNull);

    // Kalan 2 hakki da doldur -> toplam 5 kelime kuyrukta, hak 0.
    for (final id in const ['w0005', 'w0006']) {
      await tester.scrollUntilVisible(
        find.byKey(Key('learn_btn_$id')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(Key('learn_btn_$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('flashcard_done_button')));
      await tester.pumpAndSettle();
    }

    expect(find.text('Seçilen 5  •  Kalan hak 0'), findsOneWidget);
    expect(find.byKey(const Key('word_selection_quota_banner')), findsOneWidget);

    // Hak bitince secilmemis kelimede Ogren pasif olur (flash kart acilmaz).
    await tester.scrollUntilVisible(
      find.byKey(const Key('learn_btn_w0007')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('learn_btn_w0007')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('screen_flashcard')), findsNothing);
    expect(container.read(wordSelectionProvider).queuedCount, 5);
  });
}
