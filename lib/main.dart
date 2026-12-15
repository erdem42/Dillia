import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app/app.dart';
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

  // Yakalanmamış her hata buraya gelir: kaydedilir, uygulama çökmez,
  // "Bir şey ters gitti" ekranı açılır (bölüm 19).
  GlobalErrorHandler(
    reporter: const DebugErrorReporter(),
    onUnexpectedError: () =>
        container?.read(unexpectedErrorProvider.notifier).report(),
  ).install();

  // Bozulan parçanın yerine kırmızı hata kutusu değil, sade zemin çizilir.
  // Tam ekran hata sayfasını AppErrorBoundary gösterir.
  ErrorWidget.builder =
      (_) => const ColoredBox(color: AppColors.background);

  // Firebase yapılandırma dosyası (google-services.json) varsa başlat;
  // yoksa uygulama offline-first olarak çalışmaya devam eder.
  try {
    await Firebase.initializeApp();
  } catch (_) {}

  final config = await AppConfig.load(rootBundle);
  final supportDir = await getApplicationSupportDirectory();
  final deviceId = await DeviceIdStore(supportDir).getOrCreate();
  final contentDb = await ContentDatabaseLoader.openBundled(
    baseDirectory: supportDir,
    bundle: rootBundle,
  );
  // P2'de Firebase girişi yok; hesapsız kullanıcı user_local.db ile açılır.
  final userDbResult = await UserDatabaseManager(supportDir).openForUid(null);

  container = ProviderContainer(
    overrides: [
      appConfigProvider.overrideWithValue(config),
      deviceIdProvider.overrideWithValue(deviceId),
      contentDatabaseProvider.overrideWithValue(contentDb),
      userDatabaseProvider.overrideWithValue(userDbResult.database),
    ],
  );

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const DilliaApp(),
    ),
  );
}
