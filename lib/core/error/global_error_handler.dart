import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app_failure.dart';
import 'error_reporter.dart';

/// Yakalanmamış hataları toplayan merkezi işleyici.
///
/// - Çerçeve hataları (build, layout, dokunma) [FlutterError.onError] ile,
/// - Diğer yakalanmamış hatalar (async) [PlatformDispatcher.onError] ile gelir.
///
/// Y1 düzeltmesi: Geçici ağ, zaman aşımı, eklenti/platform ve kullanıcıya tam
/// ekran gerektirmeyen [AppFailure] hataları kaydedilir ancak `fatal: false`
/// olarak işaretlenir ve öğrenme akışını kesen tam ekran hata sayfasını AÇMAZ.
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
    final showFullScreen = shouldShowErrorScreen(details);
    reporter.record(details.exception, details.stack, fatal: showFullScreen);
    if (showFullScreen) {
      scheduleMicrotask(onUnexpectedError);
    }
  }

  bool handlePlatformError(Object error, StackTrace stackTrace) {
    final showFullScreen = shouldShowPlatformErrorScreen(error);
    reporter.record(error, stackTrace, fatal: showFullScreen);
    if (showFullScreen) {
      scheduleMicrotask(onUnexpectedError);
    }
    // true: hata işlendi, uygulama kapanmaz.
    return true;
  }

  /// Görsel yüklenemedi veya çizim taşması gibi hatalar ekranı kapatmaz
  /// (bölüm 19: görselsiz kelime gibi davranılır).
  static bool shouldShowErrorScreen(FlutterErrorDetails details) {
    if (details.silent) return false;
    const sadeceKayit = {'image resource service', 'rendering library'};
    if (sadeceKayit.contains(details.library)) return false;
    return shouldShowPlatformErrorScreen(details.exception);
  }

  /// Geçici ağ kopmaları, zaman aşımları, platform kanalı uyarıları ve tam ekran
  /// sunumu olmayan [AppFailure] nesneleri tam ekran çökme sayfası açmaz.
  static bool shouldShowPlatformErrorScreen(Object error) {
    if (error is AppFailure) {
      return error.kind == AppErrorKind.unexpected;
    }
    if (error is SocketException ||
        error is TimeoutException ||
        error is HttpException ||
        error is HandshakeException ||
        error is TlsException ||
        error is WebSocketException) {
      return false;
    }
    if (error is PlatformException || error is MissingPluginException) {
      return false;
    }
    if (error is FirebaseException) {
      return false;
    }
    return true;
  }
}
