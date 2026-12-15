import '../../l10n/app_localizations.dart';

/// Spec bölüm 19'daki hata tablosunun satırları.
/// Yeni hata türü eklenecekse önce tabloya bakılır.
enum AppErrorKind {
  /// İnternet yok (öğrenirken): her şey çalışır, mesaj yok.
  noInternetWhileLearning,

  /// İnternet yok (ilk açılış): İnternet gerekli ekranı.
  noInternetFirstLaunch,

  /// İndirme yarıda kaldı: aktif sürüm değişmez, mesaj yok.
  downloadInterrupted,

  /// Ses bulunamadı: Dinle pasif, yazılı karşılık, mesaj yok.
  audioMissing,

  /// Görsel bulunamadı: görselsiz kelime gibi, mesaj yok.
  imageMissing,

  /// user.db açılamadı, hesap bağlı: buluttan kurulur.
  userDbRebuilding,

  /// user.db açılamadı, hesap bağlı değil.
  userDbUnavailable,

  /// Cevap kaydı başarısız: soru aynı kalır.
  saveFailed,

  /// Firestore eşitleme başarısız: kuyrukta kalır, mesaj yok.
  syncFailed,

  /// Giriş veya bağlama hatası.
  signInFailed,

  /// Mikrofon izni reddedildi.
  micPermissionDenied,

  /// Konuşma tanıma yok: Söyle hiç çıkmaz, mesaj yok.
  speechUnavailable,

  /// Depolama yetersiz.
  storageFull,

  /// Reklam yüklenmedi: düğme gizli, mesaj yok.
  adNotLoaded,

  /// Satın alma hatası.
  purchaseFailed,

  /// Satın alma kullanıcı tarafından iptal edildi: mesaj yok.
  purchaseCancelled,

  /// Premium durumu alınamıyor: son bilinen durum, mesaj yok.
  premiumStatusUnavailable,

  /// Beklenmeyen hata: "Bir şey ters gitti" ekranı.
  unexpected,
}

/// Hatanın kullanıcıya nasıl gösterileceği.
enum ErrorPresentation {
  /// Kullanıcıya hiçbir şey gösterilmez.
  none,

  /// Kısa tek cümlelik mesaj.
  message,

  /// Tam ekran (İnternet gerekli, Bir şey ters gitti).
  screen,
}

/// Yeniden deneme biçimi (tablonun son sütunu).
enum RetryPolicy {
  none,
  automatic,
  automaticOnNextLaunch,
  redownloadOnce,
  oneAutomaticThenUser,
  backoff,
  user,
  everySession,
  onConnection,
  nextScreenOpen,
}

/// Uygulamanın tek hata sınıfı. Katmanlar teknik istisnayı yakalayıp
/// bu sınıfa çevirir; ekran sadece [AppFailure] görür.
class AppFailure implements Exception {
  const AppFailure(this.kind, {this.cause, this.stackTrace});

  final AppErrorKind kind;

  /// Teknik neden. Sadece hata kaydına gider, ekrana basılmaz.
  final Object? cause;
  final StackTrace? stackTrace;

  ErrorPresentation get presentation => kind.presentation;
  RetryPolicy get retryPolicy => kind.retryPolicy;

  /// Kullanıcıya gösterilecek Türkçe tek cümle. Mesaj yoksa null.
  String? userMessage(AppLocalizations l10n) => kind.userMessage(l10n);

  @override
  String toString() => 'AppFailure(${kind.name})';
}

extension AppErrorKindX on AppErrorKind {
  ErrorPresentation get presentation => switch (this) {
        AppErrorKind.noInternetFirstLaunch ||
        AppErrorKind.unexpected =>
          ErrorPresentation.screen,
        AppErrorKind.userDbRebuilding ||
        AppErrorKind.userDbUnavailable ||
        AppErrorKind.saveFailed ||
        AppErrorKind.signInFailed ||
        AppErrorKind.micPermissionDenied ||
        AppErrorKind.storageFull ||
        AppErrorKind.purchaseFailed =>
          ErrorPresentation.message,
        AppErrorKind.noInternetWhileLearning ||
        AppErrorKind.downloadInterrupted ||
        AppErrorKind.audioMissing ||
        AppErrorKind.imageMissing ||
        AppErrorKind.syncFailed ||
        AppErrorKind.speechUnavailable ||
        AppErrorKind.adNotLoaded ||
        AppErrorKind.purchaseCancelled ||
        AppErrorKind.premiumStatusUnavailable =>
          ErrorPresentation.none,
      };

  RetryPolicy get retryPolicy => switch (this) {
        AppErrorKind.noInternetWhileLearning => RetryPolicy.onConnection,
        AppErrorKind.noInternetFirstLaunch => RetryPolicy.user,
        AppErrorKind.downloadInterrupted => RetryPolicy.automaticOnNextLaunch,
        AppErrorKind.audioMissing ||
        AppErrorKind.imageMissing =>
          RetryPolicy.redownloadOnce,
        AppErrorKind.userDbRebuilding ||
        AppErrorKind.userDbUnavailable =>
          RetryPolicy.none,
        AppErrorKind.saveFailed => RetryPolicy.oneAutomaticThenUser,
        AppErrorKind.syncFailed => RetryPolicy.backoff,
        AppErrorKind.signInFailed ||
        AppErrorKind.micPermissionDenied ||
        AppErrorKind.storageFull ||
        AppErrorKind.purchaseFailed =>
          RetryPolicy.user,
        AppErrorKind.speechUnavailable => RetryPolicy.everySession,
        AppErrorKind.adNotLoaded => RetryPolicy.nextScreenOpen,
        AppErrorKind.purchaseCancelled => RetryPolicy.none,
        AppErrorKind.premiumStatusUnavailable => RetryPolicy.onConnection,
        AppErrorKind.unexpected => RetryPolicy.none,
      };

  String? userMessage(AppLocalizations l10n) => switch (this) {
        AppErrorKind.noInternetFirstLaunch =>
          l10n.errorNoInternetFirstLaunchTitle,
        AppErrorKind.userDbRebuilding => l10n.errorUserDbRebuilding,
        AppErrorKind.userDbUnavailable => l10n.errorUserDbUnavailable,
        AppErrorKind.saveFailed => l10n.errorSaveFailed,
        AppErrorKind.signInFailed => l10n.errorSignInFailed,
        AppErrorKind.micPermissionDenied => l10n.errorMicPermission,
        AppErrorKind.storageFull => l10n.errorStorageFull,
        AppErrorKind.purchaseFailed => l10n.errorPurchaseFailed,
        AppErrorKind.unexpected => l10n.errorUnexpectedTitle,
        _ => null,
      };
}
