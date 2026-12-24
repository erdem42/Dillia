import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app/app.dart';
import 'core/auth/crashlytics_reporter.dart';
import 'core/config/app_config.dart';
import 'core/config/app_config_provider.dart';
import 'core/database/content_database_loader.dart';
import 'core/database/database_providers.dart';
import 'core/database/device_id_store.dart';
import 'core/database/user_database_manager.dart';
import 'core/error/error_reporter.dart';
import 'core/error/global_error_handler.dart';
import 'core/error/unexpected_error_controller.dart';
import 'core/theme/app_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  ProviderContainer? container;

  // Firebase yapılandırma dosyası (google-services.json) varsa başlat;
  // yoksa uygulama offline-first olarak çalışmaya devam eder.
  var firebaseReady = false;
  try {
    await Firebase.initializeApp();
    firebaseReady = Firebase.apps.isNotEmpty;
  } catch (_) {}

  // Yakalanmamış her hata buraya gelir: kaydedilir, uygulama çökmez,
  // "Bir şey ters gitti" ekranı açılır (bölüm 19).
  GlobalErrorHandler(
    reporter: firebaseReady
        ? CrashlyticsErrorReporter()
        : const DebugErrorReporter(),
    onUnexpectedError: () =>
        container?.read(unexpectedErrorProvider.notifier).report(),
  ).install();

  // Bozulan parçanın yerine kırmızı hata kutusu değil, sade zemin çizilir.
  // Tam ekran hata sayfasını AppErrorBoundary gösterir.
  ErrorWidget.builder =
      (_) => ColoredBox(color: AppColors.background);

  final config = await AppConfig.load(rootBundle);
  final supportDir = await getApplicationSupportDirectory();
  final deviceId = await DeviceIdStore(supportDir).getOrCreate();
  final contentDbFile = await ContentDatabaseLoader.ensureBundledFile(
    baseDirectory: supportDir,
    bundle: rootBundle,
  );

  final currentUid =
      firebaseReady ? FirebaseAuth.instance.currentUser?.uid : null;
  final userDbFile =
      UserDatabaseManager(supportDir).prepareHealthyFileForUid(currentUid);

  container = ProviderContainer(
    overrides: [
      appConfigProvider.overrideWithValue(config),
      appSupportDirectoryProvider.overrideWithValue(supportDir),
      deviceIdProvider.overrideWithValue(deviceId),
      contentDatabaseFileProvider.overrideWithValue(contentDbFile),
      initialUserDatabaseFileProvider.overrideWithValue(userDbFile),
      requireOnboardingGateProvider.overrideWithValue(true),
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

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const DilliaApp(),
    ),
  );
}
