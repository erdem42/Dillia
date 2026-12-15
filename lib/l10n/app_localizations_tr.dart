// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get appTitle => 'Dillia';

  @override
  String get tabHome => 'Ana sayfa';

  @override
  String get tabAddWord => 'Kelime ekle';

  @override
  String get tabLists => 'Listeler';

  @override
  String get profileButtonTooltip => 'Profil ve ayarlar';

  @override
  String get profileTitle => 'Profil ve ayarlar';

  @override
  String get addWordTitle => 'Kelime ekle';

  @override
  String get listsTitle => 'Listeler';

  @override
  String get systemWordsTitle => 'Sistem kelimeleri';

  @override
  String systemWordsCount(int count) {
    return '$count kelime';
  }

  @override
  String get newWordsSectionTitle => 'Yeni kelimeler';

  @override
  String get systemWordsRowTitle => 'Sistem';

  @override
  String quotaBadge(int remaining, int total) {
    return 'Hak $remaining / $total';
  }

  @override
  String get quotaUnlimited => 'Sınırsız';

  @override
  String get actionStart => 'Başla';

  @override
  String get wordSelectionUndo => 'Geri';

  @override
  String get wordSelectionDone => 'Bitti';

  @override
  String wordSelectionSelectedCount(int count) {
    return 'Seçilen $count';
  }

  @override
  String wordSelectionRemainingQuota(int count) {
    return 'Kalan hak $count';
  }

  @override
  String get wordSelectionQuotaFullTitle =>
      'Bugünlük hakkın doldu. Yeni kelimeler yarın açılır.';

  @override
  String get wordSelectionQuotaFullSubtitle =>
      'Biliyorum ile kelimeleri yine de atlayabilirsin.';

  @override
  String get wordSelectionKnow => 'Biliyorum';

  @override
  String get wordSelectionLearn => 'Öğren';

  @override
  String get flashcardTapToFlip => 'Türkçesi için dokun';

  @override
  String get flashcardListen => 'Dinle';

  @override
  String get flashcardDone => 'Tamam';

  @override
  String get errorUnexpectedTitle => 'Bir şey ters gitti';

  @override
  String get errorUnexpectedBody =>
      'Merak etme, kaydettiğin ilerleme duruyor. Ana sayfaya dönebilirsin.';

  @override
  String get errorBackToHome => 'Ana sayfaya dön';

  @override
  String get errorNoInternetFirstLaunchTitle => 'İnternet gerekli';

  @override
  String get errorNoInternetFirstLaunchBody =>
      'İlk açılışta kelime paketi indirilir. Sonrasında internetsiz çalışır.';

  @override
  String get errorUserDbRebuilding => 'Verilerin yeniden kuruluyor.';

  @override
  String get errorUserDbUnavailable => 'Verilerine ulaşılamadı.';

  @override
  String get errorSaveFailed => 'Kaydedilemedi. Tekrar dene.';

  @override
  String get errorSignInFailed => 'Giriş yapılamadı. Tekrar dene.';

  @override
  String get errorMicPermission => 'Telaffuz için mikrofon izni gerekir.';

  @override
  String get errorStorageFull => 'Yeterli yer yok.';

  @override
  String get errorPurchaseFailed => 'Satın alma tamamlanamadı.';

  @override
  String get actionRetry => 'Tekrar dene';

  @override
  String get actionGoToSettings => 'Ayarlara git';
}
