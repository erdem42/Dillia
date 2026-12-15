import 'package:flutter/foundation.dart';

/// Hata kaydı. v1'de Crashlytics'e bağlanacak (bölüm 19); P1'de sadece
/// debug sürümde konsola yazar. Yayın sürümünde hiçbir şey basılmaz.
///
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
