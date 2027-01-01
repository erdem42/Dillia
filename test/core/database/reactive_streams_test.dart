import 'dart:io';

import 'package:dillia/app/app.dart';
import 'package:dillia/core/config/app_config.dart';
import 'package:dillia/core/config/app_config_provider.dart';
import 'package:dillia/core/database/content_database.dart';
import 'package:dillia/core/database/database_providers.dart';
import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/navigation/navigation_providers.dart';
import 'package:dillia/features/exercises/speech_service.dart';
import 'package:dillia/features/lists/list_detail_screen.dart';
import 'package:dillia/features/word_selection/pronunciation_player.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

AppConfig _loadTestConfig() =>
    AppConfig.fromJsonString(File(AppConfig.assetPath).readAsStringSync());

void main() {
  group('Drift Stream reaktiflik testleri (ekle / düzenle / sil)', () {
    test(
        'Kelime ekle, düzenle ve sil işlemlerinde ilgili streamler anında yeni veriyi yayınlar',
        () async {
      final config = _loadTestConfig();
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(userDb.close);

      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          dbProvider.overrideWithValue(userDb),
        ],
      );

      final repo = container.read(userWordsRepositoryProvider);
      final list = await repo.createList('Reaktif Liste');

      final emittedWords = <List<UserWordRow>>[];
      final emittedSummaries = <List<dynamic>>[];
      final emittedHomePending = <int>[];

      final wordsSub = repo.watchWordsInList(list.id).listen(emittedWords.add);
      final summariesSub = container.listen(
        userListSummariesProvider,
        (_, next) {
          if (next.hasValue) emittedSummaries.add(next.requireValue);
        },
        fireImmediately: true,
      );
      final statsSub = container.listen(
        homeDashboardStatsProvider,
        (_, next) {
          if (next.hasValue) {
            emittedHomePending.add(next.requireValue.pendingOwnNewCount);
          }
        },
        fireImmediately: true,
      );

      addTearDown(() async {
        await wordsSub.cancel();
        summariesSub.close();
        statsSub.close();
      });

      // Başlangıç emisyonlarını bekle.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(emittedWords.last, isEmpty);
      expect(emittedHomePending.last, 0);

      // 1. EKLE: Kelime eklenince stream yeni listeyi ve sayacı yayınlar.
      final added = await repo.addWord(
        listeId: list.id,
        en: 'apple',
        tr: 'elma',
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(emittedWords.last.map((w) => w.en), ['apple']);
      expect(
        container.read(userListSummariesProvider).requireValue.first.totalWords,
        1,
      );
      expect(
        container
            .read(homeDashboardStatsProvider)
            .requireValue
            .pendingOwnNewCount,
        1,
      );

      // 2. DÜZENLE: Kelime düzenlenince stream güncel satırı yayınlar.
      await repo.updateWord(
        wordId: added.id,
        en: 'green apple',
        tr: 'yeşil elma',
        ornekEn: 'I ate a green apple.',
        listeId: list.id,
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(emittedWords.last.single.en, 'green apple');
      expect(emittedWords.last.single.tr, 'yeşil elma');
      expect(emittedWords.last.single.ornekEn, 'I ate a green apple.');

      // 3. SİL: Kelime silinince (softDeleteWord) stream boş listeyi ve 0 sayacını yayınlar.
      await repo.softDeleteWord(added.id);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(emittedWords.last, isEmpty);
      expect(
        container.read(userListSummariesProvider).requireValue.first.totalWords,
        0,
      );
      expect(
        container
            .read(homeDashboardStatsProvider)
            .requireValue
            .pendingOwnNewCount,
        0,
      );
    });

    testWidgets(
        'Uygulamayı kapatmadan kelime ekle, düzenle ve sil işlemlerinde Ana sayfa, Kelime ekle ve Listeler anında güncellenir',
        (tester) async {
      final config = _loadTestConfig();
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
          deviceIdProvider.overrideWithValue('dev-reactive'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          dbProvider.overrideWithValue(userDb),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
          speechServiceProvider.overrideWithValue(_UnavailableSpeech()),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const DilliaApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Başlangıçta Ana sayfada kendi kelimeleri boş ("Henüz kelime yok").
      expect(find.text('Henüz kelime yok'), findsAtLeastNWidgets(1));

      // Repository üzerinden doğrudan liste ve kelime ekle (hiçbir invalidate olmadan).
      final repo = container.read(userWordsRepositoryProvider);
      final list = await repo.createList('Günlük');
      final word = await repo.addWord(
        listeId: list.id,
        en: 'bridge',
        tr: 'köprü',
      );
      await tester.pumpAndSettle();

      // 1. Ana sayfa sayacı anında "1 kelime bekliyor" olarak güncellenir.
      expect(find.text('1 kelime bekliyor'), findsOneWidget);

      // 2. Kelime ekle sekmesindeki hedef liste seçici anında "Günlük" listesini gösterir.
      container.read(selectedTabProvider.notifier).select(AppTab.addWord);
      await tester.pumpAndSettle();
      expect(find.text('Günlük'), findsOneWidget);

      // 3. Listeler sekmesinde liste kartı ve kelime sayısı anında görünür.
      container.read(selectedTabProvider.notifier).select(AppTab.lists);
      await tester.pumpAndSettle();
      expect(find.byKey(Key('user_list_card_${list.id}')), findsOneWidget);
      expect(
        find.text(
          '1 / ${config.setCalismaMinKelime} · çalışmak için ${config.setCalismaMinKelime - 1} kelime daha ekle',
        ),
        findsOneWidget,
      );

      // Liste detayını aç -> kelime satırı görünür.
      await tester.tap(find.byKey(Key('user_list_card_${list.id}')));
      await tester.pumpAndSettle();
      expect(find.byType(ListDetailScreen), findsOneWidget);
      expect(find.text('bridge'), findsOneWidget);
      expect(find.text('köprü'), findsOneWidget);

      // Kelimeyi düzenle -> Liste detayı kapatılmadan anında yeni metni gösterir.
      await repo.updateWord(
        wordId: word.id,
        en: 'harbor',
        tr: 'liman',
        listeId: list.id,
      );
      await tester.pumpAndSettle();
      expect(find.text('harbor'), findsOneWidget);
      expect(find.text('liman'), findsOneWidget);
      expect(find.text('bridge'), findsNothing);

      // Kelimeyi sil -> Liste detayı ve Ana sayfa sayacı anında güncellenir.
      await repo.softDeleteWord(word.id);
      await tester.pumpAndSettle();
      expect(find.text('harbor'), findsNothing);

      Navigator.of(tester.element(find.byType(ListDetailScreen))).pop();
      await tester.pumpAndSettle();

      container.read(selectedTabProvider.notifier).select(AppTab.home);
      await tester.pumpAndSettle();
      expect(find.text('1 kelime bekliyor'), findsNothing);
      expect(find.text('Henüz kelime yok'), findsAtLeastNWidgets(1));
    });
  });
}
