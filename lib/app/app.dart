import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/error/app_error_boundary.dart';
import '../core/navigation/navigation_providers.dart';
import '../core/theme/app_theme.dart';
import '../features/shell/app_shell.dart';
import '../l10n/app_localizations.dart';

class DilliaApp extends ConsumerWidget {
  const DilliaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.dark,
      // Şimdilik sadece Türkçe (bölüm 16, v1 hazırlığı).
      locale: const Locale('tr'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      navigatorKey: ref.watch(appNavigatorKeyProvider),
      builder: (context, child) =>
          AppErrorBoundary(child: child ?? const SizedBox.shrink()),
      home: const AppShell(),
    );
  }
}
