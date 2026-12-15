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
  String get exerciseWhichEnglish => 'İngilizcesi hangisi?';

  @override
  String get exerciseWhichTurkish => 'Türkçesi hangisi?';

  @override
  String get exerciseMatchingTitle => 'Eşleştirme';

  @override
  String exerciseMatchingRemaining(int count) {
    return 'Kalan çift: $count';
  }

  @override
  String get exerciseMatchingHint => 'Soldan bir kelime, sağdan anlamını seç';

  @override
  String get exerciseFillBlankTitle => 'Cümlede boşluk';

  @override
  String get exerciseTypingTitle => 'Yazma';

  @override
  String get exerciseTypingHint => 'İngilizce kelimeyi yaz';

  @override
  String get exerciseTypingEmptyWarning => 'Bir kelime yaz';

  @override
  String get exerciseDontKnow => 'Bilmiyorum';

  @override
  String get exerciseCheck => 'Kontrol et';

  @override
  String get exerciseScrambleTitle => 'Harf sırala';

  @override
  String get exerciseScrambleHint => 'Harfleri sırala';

  @override
  String get exerciseSentenceBuildTitle => 'Cümle kur';

  @override
  String get exerciseSentenceBuildHint => 'Kelimelere dokunarak cümleyi kur';

  @override
  String get exerciseSpeakTitle => 'Söyle';

  @override
  String get exerciseSentenceSpeakTitle => 'Cümle telaffuz';

  @override
  String get exerciseSpeakListening => 'Dinliyorum';

  @override
  String get exerciseSpeakTapToStart => 'Konuşmak için mikrofona dokun';

  @override
  String get exerciseSpeakOptionalNote => 'İsteğe bağlı, puan vermez';

  @override
  String get exerciseSpeakSkip => 'Atla';

  @override
  String get exerciseSpeakUnderstood => 'Anlaşıldı';

  @override
  String get exerciseSpeakNotMatched => 'Tekrar deneyebilirsin';

  @override
  String get exerciseSpeakHeard => 'Duyduğum';

  @override
  String get exerciseSpeakNoScore => 'Puan vermez';

  @override
  String get exerciseSpeakRetry => 'Tekrar söyle';

  @override
  String get exerciseSpeakContinue => 'Devam';

  @override
  String get exerciseMicDeniedTitle => 'Mikrofon izni kapalı';

  @override
  String sessionRoundProgress(int round, int current, int total) {
    return 'Tur $round · $current / $total';
  }

  @override
  String get sessionExamplesTitle => 'Örnek cümleler';

  @override
  String get sessionPauseLater => 'Sonra devam';

  @override
  String get sessionResumeButton => 'Devam et';

  @override
  String get sessionSummaryTitle => 'Oturum tamam';

  @override
  String sessionSummarySubtitle(int count) {
    return '$count kelime çalıştın';
  }

  @override
  String get sessionStageNew => 'Yeni';

  @override
  String get sessionStageReinforcing => 'Pekişiyor';

  @override
  String get sessionStageMastered => 'Oturmuş';

  @override
  String get sessionSummaryFinish => 'Bitir';

  @override
  String get exercisePlaygroundTitle => 'Egzersiz deneme';

  @override
  String get exercisePlaygroundOpen => 'Egzersizleri dene';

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
