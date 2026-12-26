import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app/app.dart';
import 'core/auth/crashlytics_reporter.dart';
import 'core/config/app_config.dart';
import 'core/config/app_config_provider.dart';
import 'core/config/app_environment.dart';
import 'core/content_update/content_updater.dart';
import 'core/database/content_database_loader.dart';
import 'core/database/database_providers.dart';
import 'core/database/device_id_store.dart';
import 'core/database/user_database_manager.dart';
import 'core/error/error_reporter.dart';
import 'core/error/global_error_handler.dart';
import 'core/error/unexpected_error_controller.dart';
import 'core/notifications/reminder_notification_service.dart';
import 'core/sync/sync_coordinator.dart';
import 'core/theme/app_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  ProviderContainer? container;
  final env = AppEnvironment.fromDartDefines();

  // Firebase yapılandırması (google-services.json / GoogleService-Info.plist
  // veya --dart-define seçenekleri) varsa başlat; yoksa offline-first devam et.
  var firebaseReady = false;
  try {
    final explicitOptions = env.explicitFirebaseOptions;
    if (explicitOptions != null) {
      await Firebase.initializeApp(options: explicitOptions);
    } else {
      await Firebase.initializeApp();
    }
    firebaseReady = Firebase.apps.isNotEmpty;
    if (firebaseReady) {
      // Spec bölüm 19: Crashlytics kayıtlarına kullanıcı kimliği kesinlikle girmez.
      await FirebaseCrashlytics.instance
          .setCrashlyticsCollectionEnabled(!kDebugMode);
      await FirebaseCrashlytics.instance.setUserIdentifier('');
    }
  } catch (_) {}

  final ErrorReporter errorReporter = firebaseReady
      ? CrashlyticsErrorReporter()
      : const DebugErrorReporter();

  // Yakalanmamış hatalar buraya gelir: geçici ağ hataları sadece kaydedilir,
  // gerçek beklenmeyen hatalarda "Bir şey ters gitti" ekranı açılır (bölüm 19).
  GlobalErrorHandler(
    reporter: errorReporter,
    onUnexpectedError: () =>
        container?.read(unexpectedErrorProvider.notifier).report(),
  ).install();

  // Bozulan parçanın yerine kırmızı hata kutusu değil, sade zemin çizilir.
  ErrorWidget.builder = (_) => ColoredBox(color: AppColors.background);

  final config = await AppConfig.load(rootBundle);
  final supportDir = await getApplicationSupportDirectory();
  final deviceId = await DeviceIdStore(supportDir).getOrCreate();

  final startupUpdater = ContentUpdater(
    contentRootDir: Directory(p.join(supportDir.path, 'content_versions')),
    remote: HttpContentRemoteClient(baseUrl: env.r2BaseUrl),
  );
  final contentDbFile = await ContentDatabaseLoader.resolveStartupFile(
    baseDirectory: supportDir,
    bundle: rootBundle,
    updater: startupUpdater,
  );

  final currentUid =
      firebaseReady ? FirebaseAuth.instance.currentUser?.uid : null;
  final userDbFile =
      UserDatabaseManager(supportDir).prepareHealthyFileForUid(currentUid);

  container = ProviderContainer(
    overrides: [
      appEnvironmentProvider.overrideWithValue(env),
      errorReporterProvider.overrideWithValue(errorReporter),
      appConfigProvider.overrideWithValue(config),
      appSupportDirectoryProvider.overrideWithValue(supportDir),
      deviceIdProvider.overrideWithValue(deviceId),
      contentDatabaseFileProvider.overrideWithValue(contentDbFile),
      initialUserDatabaseFileProvider.overrideWithValue(userDbFile),
      requireOnboardingGateProvider.overrideWithValue(true),
      showSplashOnLaunchProvider.overrideWithValue(true),
    ],
  );
  if (currentUid != null) {
    container.read(activeAccountUidProvider.notifier).setUid(currentUid);
  }

  // Şema ve başlangıç bağlantısını tek dbProvider örneği üzerinden ısıt.
  await container
      .read(dbProvider)
      .customSelect('SELECT 1', readsFrom: const {})
      .get();

  // Otomatik arka plan eşitleme koordinatörünü bağla.
  container.read(syncCoordinatorProvider);

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const DilliaApp(),
    ),
  );

  // İlk kareyi geciktirmeden bildirim, R2 içerik ve (aktifse) gelir servislerini başlat.
  unawaited(_runPostStartupTasks(container, env, config, currentUid));
}

Future<void> _runPostStartupTasks(
  ProviderContainer container,
  AppEnvironment env,
  AppConfig config,
  String? currentUid,
) async {
  final reporter = container.read(errorReporterProvider);

  // 1 & 2. Gelir altyapısı (ilk sürümde monetizationEnabled=false olduğu için çalışmaz;
  // sonraki sürümlerde bayrak açıldığında otomatik devreye girer).
  if (config.monetizationEnabled) {
    if (env.hasRevenueCatKey) {
      try {
        await container.read(premiumServiceProvider).configureSdkIfAvailable(
              apiKey: env.activeRevenueCatApiKey,
              appUserId: currentUid,
            );
      } catch (e, st) {
        reporter.record(e, st);
      }
    }

    try {
      await container.read(rewardedAdServiceProvider).initializeSdk();
    } catch (e, st) {
      reporter.record(e, st);
    }
  }

  // 3. Günlük hatırlatma bildirim zamanlamasını ayarlarla eşitle
  try {
    await container.read(reminderNotificationServiceProvider).syncWithSettings(
          container.read(settingsRepositoryProvider),
        );
  } catch (e, st) {
    reporter.record(e, st);
  }

  // 4. R2 adresi tanımlıysa arka planda yeni içerik sürümünü kontrol et
  if (env.r2BaseUrl.isNotEmpty) {
    try {
      final updater = container.read(contentUpdaterProvider);
      if (updater != null) {
        final status = await updater.checkAndUpdate(initialPackageCount: 1);
        if (status == ContentUpdateStatus.updated) {
          final updatedDbFile = updater.getActiveContentDbFile();
          if (updatedDbFile != null) {
            container
                .read(activeContentDbFileOverrideProvider.notifier)
                .switchFile(updatedDbFile);
          }
        }
      }
    } catch (e, st) {
      reporter.record(e, st);
    }
  }
}
