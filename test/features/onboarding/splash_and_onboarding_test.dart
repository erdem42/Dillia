import 'dart:io';

import 'package:dillia/app/app.dart';
import 'package:dillia/core/config/app_config.dart';
import 'package:dillia/core/config/app_config_provider.dart';
import 'package:dillia/core/database/content_database.dart';
import 'package:dillia/core/database/database_providers.dart';
import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/notifications/reminder_notification_service.dart';
import 'package:dillia/core/repositories/settings_repository.dart';
import 'package:dillia/core/theme/app_colors.dart';
import 'package:dillia/core/widgets/dillia_logo.dart';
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

class _FakeReminderService extends PlatformReminderNotificationService {
  bool synced = false;

  @override
  Future<ReminderSyncOutcome> syncWithSettings(
    SettingsRepository settings, {
    bool requestPermissionIfNeeded = false,
    String title = 'Dillia',
    String body = 'Bugünkü kelimelerin ve tekrarların seni bekliyor.',
  }) async {
    synced = true;
    return ReminderSyncOutcome.scheduled;
  }
}

AppConfig _loadTestConfig() =>
    AppConfig.fromJsonString(File(AppConfig.assetPath).readAsStringSync());

void main() {
  testWidgets(
      'Splash ekrani logo + Dillia ismini gosterir, ardindan Onboarding tum tercihleri Ayarlar\'a kaydedip Ana Sayfa\'ya gecer',
      (tester) async {
    addTearDown(() => AppColors.applyPreset(AppThemePreset.koyu));

    final contentDb =
        ContentDatabase.readOnlyFile(File('assets/content/content.db'));
    final userDb = UserDatabase(NativeDatabase.memory());
    final fakeReminder = _FakeReminderService();
    addTearDown(() async {
      await contentDb.close();
      await userDb.close();
    });

    final container = ProviderContainer.test(
      overrides: [
        appConfigProvider.overrideWithValue(_loadTestConfig()),
        deviceIdProvider.overrideWithValue('test-device-1'),
        contentDatabaseProvider.overrideWithValue(contentDb),
        userDatabaseProvider.overrideWithValue(userDb),
        speechServiceProvider.overrideWithValue(_NoSpeech()),
        reminderNotificationServiceProvider.overrideWithValue(fakeReminder),
        requireOnboardingGateProvider.overrideWithValue(true),
        showSplashOnLaunchProvider.overrideWithValue(true),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const DilliaApp(),
      ),
    );

    // 1. Splash ekranı: koyu lacivert (#010216) zemin + Dillia logo ve ismi
    expect(find.byKey(const Key('screen_splash')), findsOneWidget);
    expect(find.byKey(const Key('splash_brand_logo')), findsOneWidget);
    expect(find.byType(DilliaLogoMark), findsOneWidget);
    expect(find.text('Dillia'), findsOneWidget);
    final splashScaffold =
        tester.widget<Scaffold>(find.byKey(const Key('screen_splash')));
    expect(
      splashScaffold.backgroundColor,
      DilliaBrandColors.splashBackground,
    );

    // Splash suresi dolunca Onboarding karsilama ekrani acilir
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('onboarding_welcome')), findsOneWidget);
    expect(find.byKey(const Key('onboarding_brand_logo')), findsOneWidget);

    // Karsilama -> Ogren
    await tester.tap(find.byKey(const Key('onboarding_learn_button')));
    await tester.pumpAndSettle();

    // Adim 1: Dil (Turkce)
    expect(find.byKey(const Key('onboarding_language')), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding_lang_continue')));
    await tester.pumpAndSettle();

    // Adim 2: Dil seviyesi -> B1 sec
    expect(find.byKey(const Key('onboarding_level')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('onboarding_level_B1')));
    await tester.tap(find.byKey(const Key('onboarding_level_B1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_level_continue')));
    await tester.pumpAndSettle();

    // Adim 3: Gunluk kelime sayisi -> 20 sec
    expect(find.byKey(const Key('onboarding_dailyGoal')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('onboarding_goal_20')));
    await tester.tap(find.byKey(const Key('onboarding_goal_20')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding_goal_continue')));
    await tester.pumpAndSettle();

    // Adim 4: Calisma tercihleri -> Yeni kelime sayisi 7, Tekrar 25, Ses kapali, Tema Gece
    expect(find.byKey(const Key('onboarding_preferences')), findsOneWidget);
    // 20 hedefinden otomatik 10 gelmisti -> 3 kez azalt -> 7
    await tester.tap(find.byKey(const Key('onboarding_new_words_minus')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('onboarding_new_words_minus')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('onboarding_new_words_minus')));
    await tester.pump();
    // Tekrar 20 -> 1 kez artir -> 25
    await tester.tap(find.byKey(const Key('onboarding_review_words_plus')));
    await tester.pump();
    // Ses kapat
    await tester.tap(find.byKey(const Key('onboarding_sound_switch')));
    await tester.pumpAndSettle();
    // Gece temasini sec
    await tester.ensureVisible(find.byKey(const Key('onboarding_theme_gece')));
    await tester.tap(find.byKey(const Key('onboarding_theme_gece')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('onboarding_prefs_continue')));
    await tester.pumpAndSettle();

    // Adim 5: Gunluk hatirlatma -> Hatirlat (aktif)
    expect(find.byKey(const Key('onboarding_reminder')), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding_remind_continue')));
    await tester.pumpAndSettle();

    // Nasil calisir -> Ileri
    expect(find.byKey(const Key('onboarding_howItWorks')), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding_how_next')));
    await tester.pumpAndSettle();

    // Hesap olustur -> Simdi degil, hemen basla
    expect(find.byKey(const Key('onboarding_createAccount')), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding_finish_button')));
    await tester.pumpAndSettle();

    // Ana sayfa acildi mi?
    expect(find.byKey(const Key('screen_home')), findsOneWidget);

    // Tum secimler SettingsRepository uzerinden kalici kaydedildi mi?
    final settings = container.read(settingsRepositoryProvider);
    expect(await settings.isOnboardingCompleted(), isTrue);
    expect(await settings.getAppLanguage(), 'tr');
    expect(await settings.getPreferredLevel(), 'B1');
    expect(await settings.getDailyWordGoal(), 20);
    expect(await settings.getPreferredNewWordsCount(), 7);
    expect(await settings.getPreferredReviewWordsCount(), 25);
    expect(await settings.isSoundEnabled(), isFalse);
    expect(await settings.getThemePreset(), AppThemePreset.gece);
    expect(await settings.isReminderEnabled(), isTrue);
    expect(await settings.getReminderHour(), '20:00');
    expect(fakeReminder.synced, isTrue);

    // Profil ve Ayarlar ekranina gidince kaydedilen degerler aynen gorunur
    await tester.tap(find.byKey(const Key('profile_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('screen_profile')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('profile_daily_word_goal_row')),
        matching: find.text('20'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('profile_preferred_new_words_row')),
        matching: find.text('7'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('profile_preferred_review_words_row')),
        matching: find.text('25'),
      ),
      findsOneWidget,
    );
  });
}
