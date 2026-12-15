import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'core/config/app_config.dart';
import 'core/config/app_config_provider.dart';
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

  final config = await AppConfig.load(rootBundle);

  container = ProviderContainer(
    overrides: [appConfigProvider.overrideWithValue(config)],
  );

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const DilliaApp(),
    ),
  );
}
