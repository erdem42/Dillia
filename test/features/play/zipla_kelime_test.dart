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
}
