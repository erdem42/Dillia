import 'package:dillia/core/error/app_error_boundary.dart';
import 'package:dillia/core/error/error_reporter.dart';
import 'package:dillia/core/error/global_error_handler.dart';
import 'package:dillia/core/error/unexpected_error_controller.dart';
import 'package:dillia/core/navigation/navigation_providers.dart';
import 'package:dillia/core/theme/app_theme.dart';
import 'package:dillia/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _SilentReporter implements ErrorReporter {
  int count = 0;

  @override
  void record(Object error, StackTrace? stackTrace, {bool fatal = false}) {
    count++;
  }
}

void main() {
  testWidgets(
      'bilerek atilan hata cokme yerine hata ekranini gosterir ve ana sayfaya doner',
      (tester) async {
    final originalOnError = FlutterError.onError;
    addTearDown(() => FlutterError.onError = originalOnError);

    final reporter = _SilentReporter();
    final container = ProviderContainer.test();
    final handler = GlobalErrorHandler(
      reporter: reporter,
      onUnexpectedError: () =>
          container.read(unexpectedErrorProvider.notifier).report(),
    );
    FlutterError.onError = handler.handleFlutterError;

    // Farkli bir sekmede oldugumuzu varsayalim; donuste Ana sayfaya gecmeli.
    container.read(selectedTabProvider.notifier).select(AppTab.lists);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark(),
          locale: const Locale('tr'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          navigatorKey: container.read(appNavigatorKeyProvider),
          builder: (context, child) =>
              AppErrorBoundary(child: child ?? const SizedBox.shrink()),
          home: Scaffold(
            body: Center(
              child: FilledButton(
                key: const Key('throw_button'),
                onPressed: () =>
                    throw StateError('Bilerek atilan teknik hata'),
                child: const Text('Hata at'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('unexpected_error_screen')), findsNothing);

    // Bilerek yakalanmamis hata firlat.
    await tester.tap(find.byKey(const Key('throw_button')));
    await tester.pumpAndSettle();

    // Hata kaydedildi, uygulama cokmedi ve kullanici dostu hata ekrani acildi.
    expect(reporter.count, 1);
    expect(find.byKey(const Key('unexpected_error_screen')), findsOneWidget);
    expect(find.text('Bir şey ters gitti'), findsOneWidget);
    expect(
      find.text(
        'Merak etme, kaydettiğin ilerleme duruyor. Ana sayfaya dönebilirsin.',
      ),
      findsOneWidget,
    );
    // Teknik hata metni ekranda gosterilmez.
    expect(find.textContaining('Bilerek atilan teknik hata'), findsNothing);
    expect(find.textContaining('StateError'), findsNothing);

    // "Ana sayfaya don" dugmesi hata ekranini kapatir ve ana sekmeye gecer.
    await tester.tap(find.text('Ana sayfaya dön'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('unexpected_error_screen')), findsNothing);
    expect(container.read(selectedTabProvider), AppTab.home);
  });
}
