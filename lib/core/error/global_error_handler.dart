import 'dart:async';

import 'package:flutter/foundation.dart';

import 'error_reporter.dart';

/// Yakalanmamış hataları toplayan merkezi işleyici.
///
/// - Çerçeve hataları (build, layout, dokunma) [FlutterError.onError] ile,
/// - Diğer yakalanmamış hatalar (async) [PlatformDispatcher.onError] ile gelir.
///
/// Hata kaydedilir ve uygun olanlarda "Bir şey ters gitti" ekranı açılır.
class GlobalErrorHandler {
  GlobalErrorHandler({
    required this.reporter,
    required this.onUnexpectedError,
  });

  final ErrorReporter reporter;

  /// Hata ekranını açar. Build sırasında sağlayıcı değiştirilemediği için
  /// mikro görevde çağrılır.
  final VoidCallback onUnexpectedError;

  void install() {
    FlutterError.onError = handleFlutterError;
    PlatformDispatcher.instance.onError = handlePlatformError;
  }

  void handleFlutterError(FlutterErrorDetails details) {
    reporter.record(details.exception, details.stack);
    if (shouldShowErrorScreen(details)) {
      scheduleMicrotask(onUnexpectedError);
    }
  }

  bool handlePlatformError(Object error, StackTrace stackTrace) {
    reporter.record(error, stackTrace, fatal: true);
    scheduleMicrotask(onUnexpectedError);
    // true: hata işlendi, uygulama kapanmaz.
    return true;
  }

  /// Görsel yüklenemedi gibi hatalar ekranı kapatmaz (bölüm 19: görselsiz
  /// kelime gibi davranılır). Sessiz hatalar ve çizim taşmaları sadece
  /// kaydedilir.
  static bool shouldShowErrorScreen(FlutterErrorDetails details) {
    if (details.silent) return false;
    const sadeceKayit = {'image resource service', 'rendering library'};
    return !sadeceKayit.contains(details.library);
  }
}
