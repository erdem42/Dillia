import 'dart:io';

import 'package:dillia/app/app.dart';
import 'package:dillia/core/config/app_config.dart';
import 'package:dillia/core/config/app_config_provider.dart';
import 'package:dillia/core/database/content_database.dart';
import 'package:dillia/core/database/database_providers.dart';
import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/navigation/navigation_providers.dart';
import 'package:dillia/core/theme/app_colors.dart';
import 'package:dillia/features/exercises/speech_service.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

AppConfig _loadTestConfig() =>
    AppConfig.fromJsonString(File(AppConfig.assetPath).readAsStringSync());

void main() {
  testWidgets(
      'alt cubukta 4 sekme (Ana sayfa, Kelime ekle, Listeler, Oyunlar) kaymadan aninda gecis ve profil dugmesi calisir',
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
        appConfigProvider.overrideWithValue(_loadTestConfig()),
        contentDatabaseProvider.overrideWithValue(contentDb),
        userDatabaseProvider.overrideWithValue(userDb),
        speechServiceProvider.overrideWithValue(_NoSpeech()),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const DilliaApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(container.read(selectedTabProvider), AppTab.home);
    expect(find.text('Dillia'), findsOneWidget);
    expect(find.text('0 / 100 öğrenildi'), findsAtLeastNWidgets(1));
    expect(find.byKey(const Key('profile_button')), findsOneWidget);
    expect(find.byKey(const Key('home_play_card')), findsNothing);
    // Ana sayfadan reklam/hak rozeti kaldirildi.
    expect(find.byKey(const Key('home_quota_badge')), findsNothing);

    // Alt navigasyonda isimler gosterilmez.
    for (final label in const [
      'Ana sayfa',
      'Kelime ekle',
      'Listeler',
      'Oyunlar',
    ]) {
      expect(
        find.descendant(
          of: find.byKey(const Key('bottom_nav')),
          matching: find.text(label),
        ),
        findsNothing,
      );
    }

    // Tema renkleri, Inter yazi tipi ve tiklama yansimasizligi dogrulanir.
    final theme = Theme.of(tester.element(find.byKey(const Key('bottom_nav'))));
    expect(theme.scaffoldBackgroundColor, AppColors.background);
    expect(theme.cardTheme.color, AppColors.card);
    expect(theme.colorScheme.primary, AppColors.accent);
    expect(theme.colorScheme.secondary, AppColors.accentLight);
    expect(theme.colorScheme.onSurfaceVariant, AppColors.textSecondary);
    expect(theme.splashFactory, NoSplash.splashFactory);
    expect(theme.splashColor, Colors.transparent);
    expect(theme.highlightColor, Colors.transparent);
    expect(theme.textTheme.bodyMedium?.fontFamily, 'Inter');
    expect(theme.textTheme.bodyMedium?.fontFamilyFallback, isNull);

    IndexedStack shellStack() => tester.widget<IndexedStack>(
          find.byKey(const Key('shell_indexed_stack')),
        );
    expect(find.byType(PageView), findsNothing);

    // Kelime ekle sekmesine kaymadan aninda gec (tek pump yeterli).
    await tester.tap(find.byKey(const Key('nav_tab_add_word')));
    await tester.pump();
    expect(container.read(selectedTabProvider), AppTab.addWord);
    expect(shellStack().index, AppTab.addWord.index);

    // Listeler sekmesine kaymadan aninda gec.
    await tester.tap(find.byKey(const Key('nav_tab_lists')));
    await tester.pump();
    expect(container.read(selectedTabProvider), AppTab.lists);
    expect(shellStack().index, AppTab.lists.index);

    // Parmakla sola surukleyince sekme kayarak degismez.
    await tester.drag(
      find.byKey(const Key('shell_indexed_stack')),
      const Offset(-500, 0),
    );
    await tester.pumpAndSettle();
    expect(container.read(selectedTabProvider), AppTab.lists);

    // Oyunlar sekmesine alt cubuktan aninda gec.
    await tester.tap(find.byKey(const Key('nav_tab_play')));
    await tester.pump();
    expect(container.read(selectedTabProvider), AppTab.play);
    expect(shellStack().index, AppTab.play.index);

    // Kelime ekle sekmesinde metin kutusuna odaklanip Ana sayfaya donulunce
    // ve ardindan baska bir sayfa (Profil) acilip kapatilinca klavye odagi asla geri gelmez.
    await tester.tap(find.byKey(const Key('nav_tab_add_word')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_word_en_input')));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.hasAnyClients, isTrue);

    await tester.tap(find.byKey(const Key('nav_tab_home')));
    await tester.pumpAndSettle();
    expect(container.read(selectedTabProvider), AppTab.home);
    expect(tester.testTextInput.hasAnyClients, isFalse);

    // Ana sayfadayken Profil ekranini acip kapatinca da klavye acilmaz.
    await tester.tap(find.byKey(const Key('profile_button')));
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(tester.testTextInput.hasAnyClients, isFalse);
  });
}
