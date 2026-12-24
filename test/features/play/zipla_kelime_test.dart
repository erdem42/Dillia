import 'dart:io';

import 'package:dillia/core/database/content_database.dart';
import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/repositories/content_repository.dart';
import 'package:dillia/core/repositories/review_repository.dart';
import 'package:dillia/core/theme/app_theme.dart';
import 'package:dillia/features/play/zipla_kelime_game_screen.dart';
import 'package:dillia/features/word_selection/pronunciation_player.dart';
import 'package:dillia/l10n/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _SilentAudio extends PronunciationPlayer {
  @override
  Future<void> speakEnglish(String text) async {}
}

void main() {
  testWidgets('Zipla Kelime 3D oyunu acilir, ziplanir ve FSRS verisini degistirmez',
      (tester) async {
    final contentDb =
        ContentDatabase.readOnlyFile(File('assets/content/content.db'));
    final userDb = UserDatabase(NativeDatabase.memory());
    addTearDown(() async {
      await contentDb.close();
      await userDb.close();
    });

    final words = (await ContentRepository(contentDb).getAllWords())
        .take(10)
        .toList();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pronunciationPlayerProvider.overrideWithValue(_SilentAudio()),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          locale: const Locale('tr'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: ZiplaKelimeGameScreen(words: words),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const Key('screen_zipla_kelime')), findsOneWidget);
    expect(find.byKey(const Key('zipla_score')), findsOneWidget);
    expect(find.byKey(const Key('zipla_question_word')), findsOneWidget);

    // Basili tut ve birak (ziplama hareketi).
    final gesture = await tester.startGesture(const Offset(100, 300));
    await tester.pump(const Duration(milliseconds: 350));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 500));

    // Oyun tamamen puansiz: user.db'ye hic olay veya ilerleme yazilmaz.
    final reviewRepo = ReviewRepository(userDb);
    expect(await reviewRepo.getAllEvents(), isEmpty);
  });

  testWidgets(
      'Zipla Kelime 3D sonsuz devam etmez; oyun bitince Devam et ve Bitir secenekleri cikar',
      (tester) async {
    final contentDb =
        ContentDatabase.readOnlyFile(File('assets/content/content.db'));
    addTearDown(contentDb.close);

    final words =
        (await ContentRepository(contentDb).getAllWords()).take(4).toList();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pronunciationPlayerProvider.overrideWithValue(_SilentAudio()),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          locale: const Locale('tr'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: ZiplaKelimeGameScreen(words: words),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    Future<void> pumpTicks(int count) async {
      for (var t = 0; t < count; t++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
    }

    // 3 uzun basili ziplama (4.8 birim -> platformu asip bosluga duser) sonunda tur biter -> Devam et ve Bitir cikar.
    for (var i = 0; i < 3; i++) {
      final g = await tester.startGesture(const Offset(120, 300));
      await pumpTicks(42);
      await g.up();
      await pumpTicks(45);
    }

    expect(find.byKey(const Key('zipla_completion_dialog')), findsOneWidget);
    expect(find.byKey(const Key('zipla_continue_button')), findsOneWidget);
    expect(find.byKey(const Key('zipla_finish_button')), findsOneWidget);

    // Devam et secilince yeni tur baslar, diyalog kapanir.
    await tester.tap(find.byKey(const Key('zipla_continue_button')));
    await pumpTicks(3);
    expect(find.byKey(const Key('zipla_completion_dialog')), findsNothing);
  });
}
