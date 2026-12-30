import 'dart:io';

import 'package:dillia/app/app.dart';
import 'package:dillia/core/config/app_config.dart';
import 'package:dillia/core/config/app_config_provider.dart';
import 'package:dillia/core/database/content_database.dart';
import 'package:dillia/core/database/database_providers.dart';
import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/entitlements/entitlements.dart';
import 'package:dillia/core/entitlements/entitlements_provider.dart';
import 'package:dillia/core/repositories/content_repository.dart';
import 'package:dillia/core/repositories/review_repository.dart';
import 'package:dillia/core/theme/app_colors.dart';
import 'package:dillia/features/add_word/add_word_screen.dart';
import 'package:dillia/features/exercises/speech_service.dart';
import 'package:dillia/features/first_learning/first_learning_session_screen.dart';
import 'package:dillia/features/home/home_screen.dart';
import 'package:dillia/features/profile/profile_screen.dart';
import 'package:dillia/features/word_selection/flashcard_screen.dart';
import 'package:dillia/features/word_selection/pronunciation_player.dart';
import 'package:dillia/l10n/app_localizations.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _SilentPlayer extends PronunciationPlayer {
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
  group('Entitlements sistemi, ortak günlük sayaç ve Paywall yönlendirmesi', () {
    test(
        'Entitlements ücretsiz ve premium değerleri kurallara tam uyar ve ortak sayaç çalışır',
        () async {
      expect(Entitlements.free.dailyNewWords, 5);
      expect(Entitlements.free.photoExtraction, isFalse);
      expect(Entitlements.free.seriesPacks, isFalse);
      expect(Entitlements.free.adsRemoved, isFalse);

      expect(Entitlements.premium.dailyNewWords, isNull);
      expect(Entitlements.premium.hasUnlimitedDailyNewWords, isTrue);
      expect(Entitlements.premium.photoExtraction, isTrue);
      expect(Entitlements.premium.seriesPacks, isTrue);
      expect(Entitlements.premium.adsRemoved, isTrue);

      final config = _loadConfig().copyWith(monetizationEnabled: true);
      final userDb = UserDatabase(NativeDatabase.memory());
      addTearDown(userDb.close);

      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          dbProvider.overrideWithValue(userDb),
          deviceIdProvider.overrideWithValue('dev-ent-1'),
        ],
      );

      final now = DateTime(2026, 12, 23, 12);
      final firstRepo = container.read(firstLearningRepositoryProvider);
      final quotaRepo = container.read(quotaRepositoryProvider);

      // 3 sistem kelimesi + 2 kendi kelimesi öğrenildiğinde ortak sayaç 5 olur ve hak dolar!
      await firstRepo.completeGroup(
        groupWordIds: const ['w0001', 'w0002', 'w0003'],
        kaynak: WordSource.sistem,
        cihazId: 'dev-ent-1',
        nowLocal: now,
      );
      await firstRepo.completeGroup(
        groupWordIds: const ['own_1', 'own_2'],
        kaynak: WordSource.kendi,
        cihazId: 'dev-ent-1',
        nowLocal: now,
      );

      final freeQuota = await quotaRepo.loadTodayStatus(
        nowLocal: now,
        entitlements: container.read(entitlementsProvider),
      );
      expect(freeQuota.usedToday, 5);
      expect(freeQuota.remaining, 0);
      expect(freeQuota.isDailyNewWordLocked, isTrue);

      // Mock anahtarla Premium açılınca günlük yeni kelime sınırsız olur.
      final sub = container.listen(subscriptionActiveStreamProvider, (_, _) {});
      addTearDown(sub.close);
      await container
          .read(entitlementStatusSourceProvider)
          .setSubscriptionActive(true);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      final unlockedQuota = await quotaRepo.loadTodayStatus(
        nowLocal: now,
        entitlements: container.read(entitlementsProvider),
      );
      expect(unlockedQuota.hasUnlimitedNewWords, isTrue);
      expect(unlockedQuota.isDailyNewWordLocked, isFalse);
    });

    testWidgets(
        'Kilitli özellikler (photoExtraction, seriesPacks, günlük 5 limit) Paywall ekranına yönlendirir ve Mock açılınca arayüz anında güncellenir',
        (tester) async {
      final config = _loadConfig().copyWith(monetizationEnabled: true);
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
          deviceIdProvider.overrideWithValue('dev-paywall'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          dbProvider.overrideWithValue(userDb),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
          speechServiceProvider.overrideWithValue(_NoSpeech()),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('tr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: const Scaffold(body: AddWordScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Ücretsizken photoExtraction kilitlidir -> tıklayınca PaywallScreen açılır.
      await tester.ensureVisible(
        find.byKey(const Key('add_word_photo_extraction_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('add_word_photo_extraction_button')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('screen_paywall')), findsOneWidget);

      // Paywall üzerindeki mock düğmesine basınca abonelik açılır ve ekran otomatik güncellenir.
      await tester.tap(find.byKey(const Key('paywall_mock_unlock_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('screen_paywall')), findsNothing);
      expect(container.read(entitlementsProvider).photoExtraction, isTrue);
    });
  });

  group('Profil, Açık Kaynak Lisansları, Sistem/Bej tema, Anasayfa ve Flaş Kart',
      () {
    testWidgets(
        'Profil ekranında yeni seçenekler, Sistem/Bej dolgulu daire temalar, Açık Kaynak Lisansları (LicenseRegistry) ve Logo/Sürüm görünür',
        (tester) async {
      addTearDown(() => AppColors.applyPreset(AppThemePreset.koyu));
      LicenseRegistry.addLicense(() async* {
        yield const LicenseEntryWithLineBreaks(
          ['dillia_test_pkg'],
          'MIT License - Copyright (c) 2026 Dillia Test Package',
        );
      });

      final config = _loadConfig();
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
          deviceIdProvider.overrideWithValue('dev-prof-99'),
          contentDatabaseProvider.overrideWithValue(contentDb),
          dbProvider.overrideWithValue(userDb),
          pronunciationPlayerProvider.overrideWithValue(_SilentPlayer()),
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

      // Anasayfa yeni düzeni kontrolü: Sistem kartı + 2 büyük buton, Kendi kelimelerim kartı + 2 büyük buton, Öğrenilen kelimeler
      expect(find.byKey(const Key('home_system_words_card')), findsOneWidget);
      expect(
        find.byKey(const Key('home_start_selection_button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('home_review_system_button')),
        findsOneWidget,
      );

      final homeVerticalScroll = find.descendant(
        of: find.byType(HomeScreen),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('home_learned_words_section')),
        200,
        scrollable: homeVerticalScroll,
      );
      expect(find.byKey(const Key('home_own_words_card')), findsOneWidget);
      expect(
        find.byKey(const Key('home_learned_filter_today')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('home_learned_filter_yesterday')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('home_learned_filter_all')),
        findsOneWidget,
      );

      // En üste dönüp Profil sayfasını aç
      await tester.drag(homeVerticalScroll, const Offset(0, 700));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile_button')));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);

      // Kullanıcı adı, e-posta ve ID görünür; v1 varsayılan modunda (monetizationAktif=false) abonelik ve mock anahtarı gizlidir
      expect(find.byKey(const Key('profile_user_name_text')), findsOneWidget);
      expect(find.byKey(const Key('profile_user_email_text')), findsOneWidget);
      expect(find.textContaining('dev-prof-99'), findsOneWidget);
      expect(
        find.byKey(const Key('profile_subscription_info_tile')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('profile_mock_premium_switch')),
        findsNothing,
      );

      // Sistem ve Bej dolgulu daire temalar seçilebilir
      Finder profileVerticalScroll() => find.descendant(
            of: find.byType(ProfileScreen),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          );
      await tester.scrollUntilVisible(
        find.byKey(const Key('theme_chip_bej')),
        200,
        scrollable: profileVerticalScroll(),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('theme_chip_bej')));
      await tester.pumpAndSettle();
      expect(
        await container.read(settingsRepositoryProvider).getThemePreset(),
        AppThemePreset.bej,
      );

      await tester.tap(find.byKey(const Key('theme_chip_sistem')));
      await tester.pumpAndSettle();
      expect(
        await container.read(settingsRepositoryProvider).getThemePreset(),
        AppThemePreset.sistem,
      );

      // En altta Logo, Sürüm no ve Açık Kaynak Lisansları
      await tester.scrollUntilVisible(
        find.byKey(const Key('profile_footer_version')),
        250,
        scrollable: profileVerticalScroll(),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile_footer_logo')), findsOneWidget);
      expect(find.byKey(const Key('profile_footer_version')), findsOneWidget);
      expect(
        find.byKey(const Key('profile_support_dillia_tile')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('profile_suggestion_tile')), findsOneWidget);
      expect(
        find.byKey(const Key('profile_invite_friend_tile')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('profile_rate_play_store_tile')),
        findsOneWidget,
      );

      // Açık Kaynak Lisansları tıklanınca showLicensePage() ile LicensePage açılır ve paket lisansı listelenir
      await tester.tap(
        find.byKey(const Key('profile_open_source_licenses_tile')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LicensePage), findsOneWidget);
      expect(find.text('dillia_test_pkg'), findsOneWidget);
    });

    testWidgets(
        'Flaş kartta Sunum modu yoktur; kelimeye göre tek ilerleme çubuğu çalışır ve örnek cümleler sağa-sola kayar',
        (tester) async {
      final config = _loadConfig();
      final contentDb =
          ContentDatabase.readOnlyFile(File('assets/content/content.db'));
      final userDb = UserDatabase(NativeDatabase.memory());
      final player = _SilentPlayer();
      addTearDown(() async {
        await contentDb.close();
        await userDb.close();
      });

      final words =
          (await ContentRepository(contentDb).getAllWords()).take(2).toList();
      final container = ProviderContainer.test(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          contentDatabaseProvider.overrideWithValue(contentDb),
          dbProvider.overrideWithValue(userDb),
          pronunciationPlayerProvider.overrideWithValue(player),
        ],
      );

      var finished = false;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('tr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: Scaffold(
              body: ReelsFlashcardDeck(
                words: words,
                finishButtonLabel: 'Bitir',
                onFinish: () => finished = true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);
      expect(
        find.byKey(const Key('flashcard_presentation_toggle')),
        findsNothing,
      );

      var bar = tester.widget<LinearProgressIndicator>(
        find.byKey(const Key('flashcard_word_progress_bar')),
      );
      expect(bar.value, closeTo(0.5, 0.01));

      final flashPager = tester.widget<PageView>(
        find.byKey(const Key('flashcard_page_view')),
      );
      expect(flashPager.scrollDirection, Axis.horizontal);

      // İlk kelimede (1 / 2) bitirme yazısı görünmez, Devam yazar.
      expect(find.text('Bitir'), findsNothing);
      expect(find.byKey(const Key('flashcard_next_button')), findsOneWidget);

      // Karta dokununca 2. (son) kelimeye geçer, ilerleme çubuğu 1.0 olur ve bitirme yazısı görünür!
      await tester.tap(find.byKey(const Key('flashcard_card')));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      expect(find.text('Bitir'), findsOneWidget);
      bar = tester.widget<LinearProgressIndicator>(
        find.byKey(const Key('flashcard_word_progress_bar')),
      );
      expect(bar.value, closeTo(1.0, 0.01));

      // Bir tur daha dokununca sonsuz döngüyle 1 / 2'ye döner; son kelimeye geçip bitirilir!
      await tester.tap(find.byKey(const Key('flashcard_card')));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);

      await tester.tap(find.byKey(const Key('flashcard_next_button')));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      await tester.tap(find.byKey(const Key('flashcard_done_button')));
      await tester.pumpAndSettle();
      expect(finished, isTrue);

      // Son egzersiz örnek cümleler parmakla sola-sağa kaydırarak geçer
      var examplesDone = false;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('tr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: Scaffold(
              body: SwipeableExampleReviewCarousel(
                words: words,
                onFinished: () => examplesDone = true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(words[0].en), findsOneWidget);

      // Parmakla sola kaydır -> 2. örnek cümleye geçer
      await tester.drag(
        find.byKey(const Key('examples_horizontal_page_view')),
        const Offset(-550, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text(words[1].en), findsOneWidget);

      // Son örnekte Bitir'e basınca oturum tamamlanır
      await tester.tap(find.byKey(const Key('example_review_next_button')));
      await tester.pumpAndSettle();
      expect(examplesDone, isTrue);
    });
  });
}
