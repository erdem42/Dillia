import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import '../error/error_reporter.dart';

/// Firebase Crashlytics hata kaydı (spec bölüm 19, 21).
/// Kural: kelime içeriği, e-posta ve kullanıcı kimliği hata kayıtlarına
/// kesinlikle girmez; sadece hata türü ve yığın izi kaydedilir.
class CrashlyticsErrorReporter implements ErrorReporter {
  CrashlyticsErrorReporter({FirebaseCrashlytics? crashlytics})
      : _instance = crashlytics;

  final FirebaseCrashlytics? _instance;

  @override
  void record(Object error, StackTrace? stackTrace, {bool fatal = false}) {
    if (kDebugMode) {
      debugPrint('[Dillia hata${fatal ? ' (fatal)' : ''}] ${error.runtimeType}');
    }
    try {
      // Kişisel veri sızıntısını önlemek için ham mesaj yerine hata türünü yazar.
      (_instance ?? FirebaseCrashlytics.instance).recordError(
        error.runtimeType.toString(),
        stackTrace,
        fatal: fatal,
      );
    } catch (_) {
      // Firebase henüz başlatılmadıysa sessizce yok say.
    }
  }
}
