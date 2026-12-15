import 'package:dillia/core/error/app_failure.dart';
import 'package:dillia/core/error/error_reporter.dart';
import 'package:dillia/core/error/global_error_handler.dart';
import 'package:dillia/l10n/app_localizations_tr.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeReporter implements ErrorReporter {
  final List<(Object, bool)> recorded = [];

  @override
  void record(Object error, StackTrace? stackTrace, {bool fatal = false}) {
    recorded.add((error, fatal));
  }
}

void main() {
  final l10n = AppLocalizationsTr();

  group('AppFailure (bolum 19 tablosu)', () {
    test('sessiz hatalar kullaniciya mesaj gostermez', () {
      const sessizler = [
        AppErrorKind.noInternetWhileLearning,
        AppErrorKind.downloadInterrupted,
        AppErrorKind.audioMissing,
        AppErrorKind.imageMissing,
        AppErrorKind.syncFailed,
        AppErrorKind.speechUnavailable,
        AppErrorKind.adNotLoaded,
        AppErrorKind.purchaseCancelled,
        AppErrorKind.premiumStatusUnavailable,
      ];

      for (final kind in sessizler) {
        final failure = AppFailure(kind);
        expect(failure.presentation, ErrorPresentation.none, reason: kind.name);
        expect(failure.userMessage(l10n), isNull, reason: kind.name);
      }
    });

    test('tam ekran hatalari ErrorPresentation.screen doner', () {
      expect(
        const AppFailure(AppErrorKind.unexpected).presentation,
        ErrorPresentation.screen,
      );
      expect(
        const AppFailure(AppErrorKind.noInternetFirstLaunch).presentation,
        ErrorPresentation.screen,
      );
    });

    test('mesajli hatalar dil dosyasindan Turkce mesaj doner', () {
      expect(
        const AppFailure(AppErrorKind.saveFailed).userMessage(l10n),
        'Kaydedilemedi. Tekrar dene.',
      );
      expect(
        const AppFailure(AppErrorKind.storageFull).userMessage(l10n),
        'Yeterli yer yok.',
      );
      expect(
        const AppFailure(AppErrorKind.unexpected).userMessage(l10n),
        'Bir şey ters gitti',
      );
    });
  });

  group('GlobalErrorHandler', () {
    test('normal Flutter hatasini kaydeder ve hata ekranini tetikler', () async {
      final reporter = _FakeReporter();
      var screenTriggered = false;
      final handler = GlobalErrorHandler(
        reporter: reporter,
        onUnexpectedError: () => screenTriggered = true,
      );

      handler.handleFlutterError(
        FlutterErrorDetails(
          exception: StateError('test'),
          library: 'widgets library',
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(reporter.recorded, hasLength(1));
      expect(screenTriggered, isTrue);
    });

    test('gorsel ve sessiz hatalari kaydeder ama hata ekrani acmaz', () async {
      final reporter = _FakeReporter();
      var screenTriggered = false;
      final handler = GlobalErrorHandler(
        reporter: reporter,
        onUnexpectedError: () => screenTriggered = true,
      );

      handler.handleFlutterError(
        FlutterErrorDetails(
          exception: Exception('missing image'),
          library: 'image resource service',
        ),
      );
      handler.handleFlutterError(
        FlutterErrorDetails(
          exception: Exception('silent'),
          silent: true,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(reporter.recorded, hasLength(2));
      expect(screenTriggered, isFalse);
    });

    test('platform hatasini fatal kaydeder, ekrani acar ve true doner',
        () async {
      final reporter = _FakeReporter();
      var screenTriggered = false;
      final handler = GlobalErrorHandler(
        reporter: reporter,
        onUnexpectedError: () => screenTriggered = true,
      );

      final handled = handler.handlePlatformError(
        StateError('async crash'),
        StackTrace.current,
      );
      await Future<void>.delayed(Duration.zero);

      expect(handled, isTrue);
      expect(reporter.recorded, hasLength(1));
      expect(reporter.recorded.first.$2, isTrue);
      expect(screenTriggered, isTrue);
    });
  });
}
