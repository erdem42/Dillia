import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Hata kaydı (spec bölüm 19).
/// Kural: kayda kelime içeriği, e-posta veya kullanıcı kimliği girmez.
abstract interface class ErrorReporter {
  void record(Object error, StackTrace? stackTrace, {bool fatal = false});
}

class DebugErrorReporter implements ErrorReporter {
  const DebugErrorReporter();

  @override
  void record(Object error, StackTrace? stackTrace, {bool fatal = false}) {
    // kDebugMode sabit olduğu için yayın sürümünde bu blok derlenmez.
    if (kDebugMode) {
      debugPrint('[Dillia hata${fatal ? ' (fatal)' : ''}] $error');
      if (stackTrace != null) debugPrint(stackTrace.toString());
    }
  }
}

/// Uygulama genelinde kullanılan hata raporlayıcı sağlayıcısı.
/// `main.dart` içinde Firebase hazırsa `CrashlyticsErrorReporter` ile override edilir.
final errorReporterProvider = Provider<ErrorReporter>(
  (ref) => const DebugErrorReporter(),
);
