import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import '../error/app_failure.dart';
import '../error/error_reporter.dart';
import 'google_auth_service.dart';

/// Firebase Crashlytics hata kaydı (spec bölüm 19, 21).
/// Kural: kelime içeriği, e-posta ve kullanıcı kimliği hata kayıtlarına
/// kesinlikle girmez; sadece kişisel veri içermeyen hata türü/kodu ve yığın
/// izi kaydedilir.
class CrashlyticsErrorReporter implements ErrorReporter {
  CrashlyticsErrorReporter({FirebaseCrashlytics? crashlytics})
      : _instance = crashlytics;

  final FirebaseCrashlytics? _instance;

  static String safeErrorSummary(Object error) {
    if (error is AppFailure) {
      final cause = error.cause;
      if (cause != null) {
        return 'AppFailure(${error.kind.name}, cause: ${safeErrorSummary(cause)})';
      }
      return 'AppFailure(${error.kind.name})';
    }
    if (error is FirebaseException) {
      return '${error.runtimeType}(${error.plugin}/${error.code})';
    }
    return error.runtimeType.toString();
  }

  static bool shouldSkipNonFatalReport(Object error) {
    if (error is GoogleSignInCancelledException) return true;
    if (GoogleAuthService.isNetworkOrOfflineError(error)) return true;
    if (error is AppFailure &&
        (error.kind == AppErrorKind.noInternetWhileLearning ||
            error.kind == AppErrorKind.syncFailed ||
            error.kind == AppErrorKind.purchaseCancelled)) {
      return true;
    }
    return false;
  }

  @override
  void record(Object error, StackTrace? stackTrace, {bool fatal = false}) {
    final summary = safeErrorSummary(error);
    if (kDebugMode) {
      debugPrint('[Dillia hata${fatal ? ' (fatal)' : ''}] $summary');
    }
    if (!fatal && shouldSkipNonFatalReport(error)) {
      return;
    }
    try {
      final effectiveStack =
          stackTrace ?? (error is AppFailure ? error.stackTrace : null);
      (_instance ?? FirebaseCrashlytics.instance).recordError(
        summary,
        effectiveStack,
        fatal: fatal,
      );
    } catch (_) {
      // Firebase henüz başlatılmadıysa sessizce yok say.
    }
  }
}
