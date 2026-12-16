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
      'alt cubukta 4 sekme (Ana sayfa, Kelime ekle, Listeler, Oyunlar) arasi gecis ve profil dugmesi calisir',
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

    // Baslangicta Ana sayfa secili, baslik, profil dugmesi ve "0 / 100 öğrenildi" gorunur (sayfa 30).
    expect(container.read(selectedTabProvider), AppTab.home);
    expect(find.text('Dillia'), findsOneWidget);
    expect(find.text('0 / 100 öğrenildi'), findsAtLeastNWidgets(1));
    expect(find.byKey(const Key('profile_button')), findsOneWidget);

    // Tema renkleri cizimdeki gibi.
    final theme = Theme.of(tester.element(find.byKey(const Key('bottom_nav'))));
    expect(theme.scaffoldBackgroundColor, AppColors.background);
    expect(theme.cardTheme.color, AppColors.card);
    expect(theme.colorScheme.primary, AppColors.accent);
    expect(theme.colorScheme.secondary, AppColors.accentLight);
    expect(theme.colorScheme.onSurfaceVariant, AppColors.textSecondary);

    // Kelime ekle sekmesine gec.
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('bottom_nav')),
        matching: find.text('Kelime ekle'),
      ),
    );
    await tester.pumpAndSettle();
    expect(container.read(selectedTabProvider), AppTab.addWord);
    expect(
      tester.widget<IndexedStack>(find.byType(IndexedStack)).index,
      AppTab.addWord.index,
    );

    // Listeler sekmesine gec.
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('bottom_nav')),
        matching: find.text('Listeler'),
      ),
    );
    await tester.pumpAndSettle();
    expect(container.read(selectedTabProvider), AppTab.lists);
    expect(
      tester.widget<IndexedStack>(find.byType(IndexedStack)).index,
      AppTab.lists.index,
    );

    // Oyunlar sekmesine gec.
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('bottom_nav')),
        matching: find.text('Oyunlar'),
      ),
    );
    await tester.pumpAndSettle();
    expect(container.read(selectedTabProvider), AppTab.play);
    expect(
      tester.widget<IndexedStack>(find.byType(IndexedStack)).index,
      AppTab.play.index,
    );

    // Ana sayfaya don ve sag ustteki profil dugmesine bas.
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('bottom_nav')),
        matching: find.text('Ana sayfa'),
      ),
    );
    await tester.pumpAndSettle();
    expect(container.read(selectedTabProvider), AppTab.home);

    await tester.tap(find.byKey(const Key('profile_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('screen_profile')), findsOneWidget);
    expect(find.text('Profil ve ayarlar'), findsOneWidget);
  });
}
