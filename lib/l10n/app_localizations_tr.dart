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
  String get tabPlay => 'Oyunlar';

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
  String learnedProgressBadge(int learned, int total) {
    return '$learned / $total öğrenildi';
  }

  @override
  String get newWordsSectionTitle => 'Yeni kelimeler';

  @override
  String get systemWordsRowTitle => 'Sistem';

  @override
  String todayGroupCount(int count) {
    return 'Bugünün grubu: $count kelime';
  }

  @override
  String get ownWordsSectionTitle => 'Kendi kelimelerim';

  @override
  String ownWordsPendingCount(int count) {
    return '$count kelime bekliyor';
  }

  @override
  String get noWordsYet => 'Henüz kelime yok';

  @override
  String get actionAdd => 'Ekle';

  @override
  String get reviewSectionTitle => 'Tekrar';

  @override
  String dueWordsCount(int count) {
    return '$count kelime zamanı geldi';
  }

  @override
  String get noDueWordsNow => 'Şimdilik tekrar yok';

  @override
  String get learnFewWordsFirst => 'Önce birkaç kelime öğren';

  @override
  String get actionReview => 'Tekrar et';

  @override
  String get playSectionTitle => 'Oyna';

  @override
  String playTodayLearnedSubtitle(int count) {
    return 'Bugün öğrendiğin $count kelimeyle';
  }

  @override
  String get playLearnedWordsSubtitle => 'Öğrendiğin kelimelerle oyna';

  @override
  String get resumeFirstLearningTitle => 'Yarıda kalan öğrenme grubu';

  @override
  String get resumeReviewTitle => 'Yarıda kalan tekrar oturumu';

  @override
  String get backupCardTitle => 'İlerlemeni yedekle';

  @override
  String get backupCardBody =>
      'Hesap aç, telefonu değiştirsen de kelimelerin kaybolmasın.';

  @override
  String get backupCardButton => 'Hesap oluştur';

  @override
  String get backupCardShortButton => 'Hesap aç';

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
  String get levelFilterAll => 'Tümü';

  @override
  String get packageMissingOfflineNote =>
      'Bu kelimenin ses paketi henüz inmedi (internet gerekli).';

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
  String get exerciseMultipleChoiceTitle => 'Seçmeli';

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
  String get exerciseSpeakSkip => 'Geç';

  @override
  String get exerciseSpeakCheckInternet => 'İnternet bağlantını kontrol et';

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
  String get exerciseSpeakUnavailableBody =>
      'Telaffuz için internet ve telefonun İngilizce konuşma paketi gerekir.';

  @override
  String sessionRoundProgress(int round, int current, int total) {
    return 'Tur $round · $current / $total';
  }

  @override
  String sessionRoundNamed(int round, String title) {
    return 'Tur $round · $title';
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
  String sessionSummaryTomorrowDue(int count) {
    return 'Yarın $count kelime tekrar seni bekliyor';
  }

  @override
  String get sessionStageNew => 'Yeni';

  @override
  String get sessionStageReinforcing => 'Pekişiyor';

  @override
  String get sessionStageMastered => 'Oturmuş';

  @override
  String get sessionSummaryPlayButton => 'Oyna';

  @override
  String get sessionSummaryFinish => 'Bitir';

  @override
  String get targetListLabel => 'Eklenecek liste';

  @override
  String get selectListPlaceholder => 'Liste seç';

  @override
  String get noListsYetHint =>
      'Henüz listen yok. Aşağıdan yeni liste oluşturabilirsin.';

  @override
  String get newListPlusButton => '+ Yeni liste';

  @override
  String get newListDialogTitle => 'Yeni liste';

  @override
  String get listNameHint => 'Liste adı';

  @override
  String newListMinWordsNote(int min) {
    return 'Kelimeleri sonra eklersin. Çalış düğmesi listede en az $min kelime olunca açılır.';
  }

  @override
  String get actionCancel => 'Vazgeç';

  @override
  String get actionCreate => 'Oluştur';

  @override
  String get fieldEnglish => 'İngilizce';

  @override
  String get fieldTurkish => 'Türkçe';

  @override
  String get fieldExampleOptional => 'Örnek cümle (isteğe bağlı)';

  @override
  String get addWordMediaHint =>
      'Görsel ve ses sonra kelimenin kartından eklenir.\nEklersen daha çok egzersiz açılır.';

  @override
  String get wordAddedSuccess => 'Kelime eklendi.';

  @override
  String get validationEmptyWord => 'İngilizce ve Türkçe alanlarını doldur.';

  @override
  String validationWordTooLong(int max) {
    return 'Kelime en fazla $max karakter olabilir.';
  }

  @override
  String validationSentenceTooLong(int max) {
    return 'Örnek cümle en fazla $max karakter olabilir.';
  }

  @override
  String get validationEmptyListName => 'Liste adı boş olamaz.';

  @override
  String get noListsEmptyTitle => 'Henüz listen yok';

  @override
  String noListsEmptyBody(int min) {
    return 'Kendi kelimelerinle liste yap. $min kelimeden sonra çalışabilirsin.';
  }

  @override
  String get createFirstListButton => 'İlk listeni oluştur';

  @override
  String get wordsByDateTitle => 'Tarihe göre kelimeler';

  @override
  String get dayToday => 'Bugün';

  @override
  String get dayYesterday => 'Dün';

  @override
  String get actionStudy => 'Çalış';

  @override
  String listMissingWordsHint(int current, int min, int missing) {
    return '$current / $min · çalışmak için $missing kelime daha ekle';
  }

  @override
  String get listEmptyWordsText => 'Bu listede henüz kelime yok.';

  @override
  String get listAllLearnedNote =>
      'Bu listedeki tüm kelimelerin ilk öğrenmesi tamamlandı.';

  @override
  String get defaultUserListName => 'Kelimelerim';

  @override
  String get systemWordsSelectNewButton => 'Yeni kelime seç';

  @override
  String get playSampleWordsTitle => 'Başlangıç kelimeleri';

  @override
  String reviewRoundNamed(int round, String title) {
    return 'Tekrar $round · $title';
  }

  @override
  String get wordDetailTitle => 'Kelime';

  @override
  String get difficultBadge => 'Zor';

  @override
  String get visualSectionTitle => 'Görsel';

  @override
  String get addImageButton => 'Görsel ekle';

  @override
  String get changeImageButton => 'Görseli değiştir';

  @override
  String get imageSourceGallery => 'Galeriden seç';

  @override
  String get imageSourceCamera => 'Kamerayla çek';

  @override
  String get audioSectionTitle => 'Ses';

  @override
  String get myVoiceTitle => 'Kendi sesim';

  @override
  String get myVoiceSubtitle => 'Kısa kayıt';

  @override
  String get myVoiceBadge => 'Kendi kaydın';

  @override
  String get phoneVoiceTitle => 'Telefon sesi';

  @override
  String get phoneVoiceSubtitle => 'Cihaza göre';

  @override
  String get phoneVoiceBadge => 'Telefon sesi';

  @override
  String get wordDetailMediaHint =>
      'Görsel ve ses eklersen daha çok egzersiz açılır.';

  @override
  String get localMediaNoSyncNotice =>
      'Telefonda saklanan kendi ses ve görsellerin bulut yedeğine girmez.';

  @override
  String get recordDialogTitle => 'Kendi sesini kaydet';

  @override
  String get recordStartButton => 'Kaydı başlat';

  @override
  String get recordStopButton => 'Kaydı bitir';

  @override
  String get recordRerecordButton => 'Tekrar kaydet';

  @override
  String get recordSaveButton => 'Kaydet';

  @override
  String get errorRecordMicPermission => 'Kayıt için mikrofon izni gerekir.';

  @override
  String get playLearnedThatDay => 'O gün öğrendiğin kelimeler';

  @override
  String get playGamesHeader => 'Oyunlar';

  @override
  String get playDoneBadge => '✓ Bitti';

  @override
  String get playAgainButton => 'Tekrar oyna';

  @override
  String get playMatchingSubtitle => 'İngilizce ve Türkçeyi eşleştir';

  @override
  String get playSpeakTitle => 'Telaffuz kontrol';

  @override
  String get playSpeakSubtitle => 'Sesli söyle';

  @override
  String get playSpeakUnavailable => 'Konuşma tanıma hazır değil';

  @override
  String get playExamplesSubtitle => 'Sesle ve Türkçesiyle';

  @override
  String get playZiplaTitle => 'Zıpla Kelime 3D';

  @override
  String get playZiplaSubtitle => 'Doğru kelimeye zıpla';

  @override
  String get playFooterReady =>
      'Oyunlar isteğe bağlıdır. Puan vermez, tekrar zamanını değiştirmez.';

  @override
  String get playFooterNoSpeech =>
      'Telaffuz için internet ve telefonun İngilizce ses paketi gerekir. Hazır olunca açılır.';

  @override
  String ziplaScoreLabel(int score) {
    return 'Skor: $score';
  }

  @override
  String get ziplaGameOver => 'Yandın!';

  @override
  String ziplaFinalScore(int score) {
    return 'Toplam skor: $score';
  }

  @override
  String get ziplaTapHint => 'Doğru anlamın olduğu platforma dokun';

  @override
  String ziplaLevelHeader(int level, String hearts) {
    return 'Seviye $level  ·  $hearts';
  }

  @override
  String ziplaBestLevel(int best) {
    return 'En iyi seviye: $best';
  }

  @override
  String get ziplaHoldInstruction => 'Sol ya da sağ yarıya basılı tut, bırak.';

  @override
  String ziplaLevelComplete(int level) {
    return 'Seviye $level tamam!';
  }

  @override
  String get ziplaOutOfLives => 'Canın bitti';

  @override
  String ziplaStarsScore(String stars, int score) {
    return '$stars  ·  Skor $score';
  }

  @override
  String ziplaLevelProgress(int level, int got, int goal) {
    return 'Seviye $level  ·  $got/$goal';
  }

  @override
  String get ziplaNoMistakes => 'Hiç hata yapmadın!';

  @override
  String ziplaReviewMissed(String items) {
    return 'Tekrar et: $items';
  }

  @override
  String get ziplaNextLevelTap => 'Sıradaki seviye için dokun';

  @override
  String get ziplaRetryTap => 'Tekrar denemek için dokun';

  @override
  String quotaExhaustedTitle(int count) {
    return 'Bugünlük $count kelime tamam';
  }

  @override
  String get quotaExhaustedBody =>
      'Yeni kelimeler yarın yeniden açılır.\nTekrarların her zaman açık.';

  @override
  String watchAdBonusButton(int bonus) {
    return 'Reklam izle, $bonus kelime daha';
  }

  @override
  String get goPremiumUnlimitedButton => 'Premium ile sınırsız';

  @override
  String get continueTomorrowButton => 'Yarın devam ederim';

  @override
  String get premiumTitle => 'Premium';

  @override
  String get premiumHeading => 'Dillia Premium';

  @override
  String get premiumBenefitUnlimitedNew => 'Sınırsız yeni kelime';

  @override
  String get premiumBenefitUnlimitedOwn => 'Kendi kelimelerinde de sınır yok';

  @override
  String get premiumBenefitNoAds => 'Reklam izlemek yok';

  @override
  String get premiumPlanMonthly => 'Aylık';

  @override
  String get premiumPlanMonthlyPrice => '₺00 / ay';

  @override
  String get premiumPlanAnnual => 'Yıllık';

  @override
  String get premiumPlanAnnualPrice => '₺00 / yıl';

  @override
  String get premiumPlanBestBadge => 'En uygun';

  @override
  String get premiumSamplePricesNote => 'Fiyatlar örnektir';

  @override
  String get premiumContinueButton => 'Devam et';

  @override
  String get premiumRestoreButton => 'Satın alımı geri yükle';

  @override
  String get actionNotNow => 'Şimdi değil';

  @override
  String get onboardingTagline => 'Kelimeleri sen seç, kalıcı öğren';

  @override
  String onboardingDailyInfo(int count) {
    return 'Günde $count yeni kelime.\nİnternetsiz, telefonunda.';
  }

  @override
  String get onboardingAlreadyHaveAccount => 'Zaten hesabım var';

  @override
  String get onboardingLanguageTitle => 'Hangi dili biliyorsun?';

  @override
  String get onboardingLanguageBody =>
      'Arayüz ve çeviriler bu dilde olacak. İngilizce öğreneceksin.';

  @override
  String get onboardingLanguageTurkish => 'Türkçe';

  @override
  String get onboardingOtherLanguagesSoon => 'Diğer diller yakında.';

  @override
  String get onboardingCreateAccountTitle => 'Hesabını oluştur';

  @override
  String get onboardingCreateAccountBody =>
      'İlerlemen hesabına kaydedilir, telefonu değiştirsen de kaybolmaz. Hesap açmazsan ilerlemen sadece bu telefonda kalır.';

  @override
  String get onboardingContinueWithGoogle => 'Google ile devam et';

  @override
  String get onboardingAccountExistsTitle => 'Bu hesapla kayıt var';

  @override
  String get onboardingAccountExistsBody =>
      'Bu hesapla daha önce Dillia\'ya kayıt olmuşsun. Giriş yapıp ilerlemene devam edebilirsin.';

  @override
  String get onboardingSignInButton => 'Giriş yap';

  @override
  String get onboardingChooseAnotherAccount => 'Başka hesap seç';

  @override
  String get onboardingWelcomeBackTitle => 'Tekrar hoş geldin';

  @override
  String get onboardingWelcomeBackBody =>
      'Hesabınla giriş yap, ilerlemen geri gelsin.';

  @override
  String get onboardingSignInWithGoogle => 'Google ile giriş yap';

  @override
  String get onboardingNoAccountStartLearn => 'Hesabın yok mu? Öğren ile başla';

  @override
  String get onboardingAccountNotFoundTitle => 'Bu hesapla kayıt bulunamadı';

  @override
  String get onboardingAccountNotFoundBody =>
      'Bu hesapta Dillia ilerlemesi yok. Yeni başlamak için Öğren\'i seç.';

  @override
  String get onboardingTryAnotherAccount => 'Başka hesap dene';

  @override
  String get onboardingLoadingTitle => 'İlerlemen yükleniyor';

  @override
  String get onboardingLoadingBody =>
      'Kelimelerin ve tekrar zamanların geri geliyor. Biraz sürebilir.';

  @override
  String get actionSkip => 'Geç';

  @override
  String get actionNext => 'İleri';

  @override
  String get onboardingHowItWorksTitle => 'Nasıl çalışır?';

  @override
  String get onboardingHowStep1Title => '1. Kelimeni seç';

  @override
  String get onboardingHowStep1Body =>
      'Bildiklerini atla, öğrenmek istediklerine Öğren de.';

  @override
  String get onboardingHowStep2Title => '2. Kartla öğren';

  @override
  String get onboardingHowStep2Body => 'Görsel, ses ve örnek cümleyle.';

  @override
  String get onboardingHowStep3Title => '3. Tekrar et';

  @override
  String get onboardingHowStep3Body => 'Zamanı gelen kelimeler sana sorulur.';

  @override
  String get onboardingReminderTitle => 'Her gün hatırlatalım mı?';

  @override
  String get onboardingReminderBody =>
      'Tekrarlar zamanında yapılınca kelimeler kalıcı olur.';

  @override
  String get onboardingReminderChangeHint =>
      'İstediğin zaman ayarlardan değiştirirsin.';

  @override
  String get onboardingRemindButton => 'Hatırlat';

  @override
  String get offlineAccountTitle => 'İnternet yok';

  @override
  String get offlineAccountBody =>
      'Hesabı bağlamak için internete bağlan. Kelimelerin telefonunda güvende, kaybolmaz.';

  @override
  String get profileNoAccountTitle => 'Hesap yok';

  @override
  String get profileNoAccountBody =>
      'İlerlemen sadece bu telefonda. Hesap açarsan yedeklenir.';

  @override
  String get profileSignedInTitle => 'Hesap';

  @override
  String get profileSignedInBody => 'Giriş yaptın, ilerlemen hesabına kayıtlı.';

  @override
  String get profileSignOutButton => 'Çıkış yap';

  @override
  String get profileDeleteAccountButton => 'Hesabı sil';

  @override
  String get profileSignOutConfirmTitle => 'Çıkış yapmak istiyor musun?';

  @override
  String get profileSignOutConfirmBody =>
      'Telefondaki veriler silinir. Tekrar giriş yapınca ilerlemen geri gelir.';

  @override
  String get profileUnsyncedWarningTitle =>
      'Bazı cevapların henüz kaydedilmedi';

  @override
  String get profileUnsyncedWarningBody =>
      'Önce internete bağlan, sonra çık. Şimdi çıkarsan henüz eşitlenmemiş verilerin kaybolur.';

  @override
  String get profileUnsyncedKeptNotice =>
      'Kaydedilmemiş verilerin bu telefonda duruyor, tekrar giriş yapınca yüklenecek.';

  @override
  String get profileForceSignOutButton => 'Yine de çık';

  @override
  String get profileDeleteConfirmTitle => 'Hesabını silmek istiyor musun?';

  @override
  String get profileDeleteConfirmBody =>
      'Hesabın, ilerlemen ve kendi kelimelerin kalıcı olarak silinir. Bu geri alınamaz. Aboneliğin varsa mağazadan ayrıca iptal etmen gerekir.';

  @override
  String get profileFreePlanBadge => 'Ücretsiz plan';

  @override
  String get profilePremiumBody =>
      'Sınırsız yeni kelime, kendi kelimelerinde sınır yok.';

  @override
  String get profileUpgradePremiumButton => 'Premium\'a geç';

  @override
  String get profileSettingSound => 'Ses';

  @override
  String get profileSettingReminder => 'Günlük hatırlatma';

  @override
  String get profileSettingDarkTheme => 'Koyu tema';

  @override
  String get downloadAllContentTitle => 'Tüm içeriği indir';

  @override
  String get downloadAllContentSubtitle =>
      'Tüm ses ve görsel paketlerini telefona indir';

  @override
  String get downloadAllContentDone => 'Tüm içerik cihazda hazır.';

  @override
  String get downloadAllContentOffline =>
      'İndirme için internet bağlantısı gerekli.';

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

  @override
  String get actionRemove => 'Kaldır';

  @override
  String get premiumActiveBadge => 'Aktif';

  @override
  String get profileSettingReminderHour => 'Hatırlatma saati';

  @override
  String get profileChooseCustomHour => 'Saat seç';

  @override
  String get profileSettingTheme => 'Tema';

  @override
  String get themeDarkName => 'Koyu';

  @override
  String get themeMidnightName => 'Gece';

  @override
  String get themeForestName => 'Orman';

  @override
  String get themeLightName => 'Açık';

  @override
  String get themeCreamName => 'Krem';

  @override
  String get addWordOptionalMediaTitle => 'Görsel ve ses (isteğe bağlı)';

  @override
  String get addWordEnterEnglishFirstForAudio =>
      'Ses eklemek için önce İngilizce kelimeyi yaz.';

  @override
  String playShowAllWords(int count) {
    return 'Tümünü göster ($count)';
  }

  @override
  String get playShowFewerWords => 'Daha az göster';

  @override
  String get playNeedAtLeastTwoWords =>
      'Oynamak için listede en az 2 kelime olmalı';

  @override
  String get actionSave => 'Kaydet';

  @override
  String get actionDelete => 'Sil';

  @override
  String get actionEdit => 'Düzenle';

  @override
  String get renameListTitle => 'Liste adını değiştir';

  @override
  String get deleteListOption => 'Listeyi sil';

  @override
  String get deleteListConfirmTitle => 'Listeyi silmek istiyor musun?';

  @override
  String get deleteListConfirmBody =>
      'Bu liste ve içindeki kelimeler silinecek.';

  @override
  String get editWordTitle => 'Kelimeyi düzenle';

  @override
  String get deleteWordOption => 'Kelimeyi sil';

  @override
  String get deleteWordConfirmTitle => 'Kelimeyi silmek istiyor musun?';

  @override
  String get deleteWordConfirmBody => 'Bu kelime listeden kaldırılacak.';

  @override
  String wordSelectionStartWithCount(int count) {
    return 'Başla ($count)';
  }

  @override
  String get searchWordsHint => 'Kelime veya anlam ara...';

  @override
  String get noMatchingWordsFound => 'Eşleşen kelime bulunamadı.';

  @override
  String get themeBordoName => 'Bordo';

  @override
  String get profileResetProgressButton => 'İlerlemeyi sil';

  @override
  String get profileResetProgressConfirmTitle =>
      'İlerlemeyi silmek istiyor musun?';

  @override
  String get profileResetProgressConfirmBody =>
      'Öğrenilen kelime ilerlemen ve tekrar geçmişin sıfırlanır. Kendi eklediğin kelime listeleri korunur.';

  @override
  String get profileNoAccountToDeleteNotice =>
      'Silinecek bağlı bir hesap bulunmuyor.';

  @override
  String get profileSettingLevel => 'Seviye';

  @override
  String get profileSettingLanguage => 'Dil';

  @override
  String get digitalTimePickerTitle => 'Hatırlatma saati';

  @override
  String get digitalTimeHourLabel => 'Saat';

  @override
  String get digitalTimeMinuteLabel => 'Dakika';

  @override
  String get addWordAdvancedButton => 'Gelişmiş';

  @override
  String get addWordAdvancedAttachedBadge => 'Medya eklendi';

  @override
  String get errorAudioRecordFailed => 'Ses kaydedilemedi. Tekrar dene.';

  @override
  String learnedWordsOnlyBadge(int count) {
    return '$count kelime öğrenildi';
  }

  @override
  String get noLearnedSystemWordsYet => 'Henüz öğrenilen sistem kelimesi yok.';

  @override
  String newWordsSelectRangeSubtitle(int recommended, int min, int max) {
    return 'Önerilen $recommended kelime · $min–$max arası seç';
  }

  @override
  String wordSelectionRangeInfo(int count, int max, int recommended) {
    return 'Seçilen $count / $max  •  Önerilen $recommended';
  }

  @override
  String wordSelectionNeedMinHint(int min) {
    return 'Başlamak için en az $min kelime seç';
  }

  @override
  String get wordSelectionAutoSelect => 'Otomatik seç';

  @override
  String wordSelectionAutoCountOption(int count) {
    return '$count kelime seç';
  }

  @override
  String sessionFlashcardsRoundTitle(int current, int total) {
    return 'Kartlar · $current / $total';
  }

  @override
  String get flashcardNextCard => 'Sonraki';

  @override
  String get flashcardStartExercises => 'Egzersizlere geç';

  @override
  String get sessionSummaryCelebrationNote =>
      'Tebrikler! Kelimeler tekrar takvimine eklendi.';

  @override
  String get playOwnWordsTab => 'Kendi kelimelerin';

  @override
  String get themeSystemName => 'Sistem';

  @override
  String get themeBeigeName => 'Bej';

  @override
  String get paywallTitle => 'Dillia Premium';

  @override
  String get paywallPlaceholderHeading => 'Bu özellik Premium ile açık';

  @override
  String get paywallPlaceholderBody =>
      'Sınırsız günlük yeni kelime, fotoğraftan kelime çıkarma, dizi paketleri ve reklamsız deneyim için Premium\'u açabilirsin.';

  @override
  String paywallLockedFeatureLabel(String feature) {
    return 'Kilitli özellik: $feature';
  }

  @override
  String paywallDailyLimitReached(int limit) {
    return 'Bugünlük $limit yeni kelime hakkın doldu';
  }

  @override
  String get paywallMockUnlockButton => 'Geçici olarak Premium\'u Aç (Mock)';

  @override
  String get paywallCloseButton => 'Daha sonra';

  @override
  String get featureDailyNewWords => 'Sınırsız günlük yeni kelime';

  @override
  String get featurePhotoExtraction => 'Fotoğraftan kelime çıkarma';

  @override
  String get featureSeriesPacks => 'Dizi paketleri';

  @override
  String get featureAdsRemoved => 'Reklamsız kullanım';

  @override
  String get photoExtractionButton => 'Fotoğraftan kelime çıkar';

  @override
  String get photoExtractionReadyNotice =>
      'Fotoğraftan kelime çıkarma hazır (Premium aktif).';

  @override
  String get seriesPacksTitle => 'Dizi paketleri';

  @override
  String get seriesPacksSubtitle =>
      'Popüler dizilerden kelime ve kalıp paketleri';

  @override
  String get seriesPacksUnlockedBody =>
      'Dizi paketleri erişimin açık! Yeni paketlerden istediğini seçip çalışabilirsin.';

  @override
  String get profileGuestName => 'Misafir Kullanıcı';

  @override
  String get profileGuestEmail => 'E-posta bağlı değil';

  @override
  String profileUserIdLabel(String id) {
    return 'ID: $id';
  }

  @override
  String get profileIdCopiedNotice => 'ID panoya kopyalandı.';

  @override
  String get profileSignOutAction => 'Oturumu kapat';

  @override
  String get profileSubscriptionSectionTitle => 'Abonelik';

  @override
  String get profileSubscriptionStatusLabel => 'Abonelik bilgisi';

  @override
  String profileSubscriptionFreeValue(int limit) {
    return 'Ücretsiz Plan (Günde $limit yeni kelime)';
  }

  @override
  String get profileSubscriptionPremiumValue => 'Premium Aktif (Sınırsız)';

  @override
  String get profileMockPremiumSwitchTitle => 'Premium aç/kapat';

  @override
  String get profileMockPremiumSwitchSubtitle =>
      'Geçici sahte (mock) abonelik anahtarı';

  @override
  String get profileRestorePurchasesTitle => 'Satın alımları geri yükle';

  @override
  String get profileRestorePurchasesSuccess => 'Satın alımlar geri yüklendi.';

  @override
  String get profileRestorePurchasesEmpty => 'Aktif bir satın alım bulunamadı.';

  @override
  String get profileNotificationsTitle => 'Bildirimler';

  @override
  String get profileDailyWordGoalTitle => 'Günlük kelime sayısı';

  @override
  String get profilePreferredNewWordsTitle => 'Yeni kelime sayısı tercihi';

  @override
  String get profilePreferredReviewWordsTitle => 'Tekrar kelime sayısı tercihi';

  @override
  String get profileSupportDilliaTitle => '❤️ Dillia\'ya destek ol';

  @override
  String get profileSupportDilliaBody =>
      'Dillia\'yı geliştirmemize destek olmak için Premium\'u inceleyebilir veya mağazada değerlendirebilirsin.';

  @override
  String get profileSuggestionTitle => 'İyileştirme önerisi';

  @override
  String get profileSuggestionHint =>
      'Dillia\'yı nasıl daha iyi yapabiliriz? Önerini yaz...';

  @override
  String get profileSuggestionSentNotice =>
      'Önerin kaydedildi, teşekkür ederiz!';

  @override
  String get profileInviteFriendTitle => 'Arkadaş daveti';

  @override
  String get profileInviteFriendShareText =>
      'Dillia ile İngilizce kelimeleri kalıcı öğreniyorum! Sen de katıl: https://play.google.com/store/apps/details?id=com.dillia.app';

  @override
  String get profileInviteCopiedNotice => 'Davet mesajı panoya kopyalandı!';

  @override
  String get profileRatePlayStoreTitle => 'Play Store\'da değerlendir';

  @override
  String get profileRatePlayStoreNotice =>
      'Play Store değerlendirme sayfası açıldı, teşekkürler!';

  @override
  String get profileOpenSourceLicensesTitle => 'Açık Kaynak Lisansları';

  @override
  String profileVersionLabel(String version) {
    return 'Sürüm $version';
  }

  @override
  String get actionSend => 'Gönder';

  @override
  String get actionCopy => 'Kopyala';

  @override
  String get homeNewWordsBigButton => 'Yeni kelimeler';

  @override
  String get homeReviewBigButton => 'Tekrar';

  @override
  String get homeOwnWordsBigButton => 'Kendi kelimelerim';

  @override
  String get homeLearnedWordsSectionTitle => 'Öğrenilen kelimeler';

  @override
  String get homeLearnedFilterToday => 'Bugün';

  @override
  String get homeLearnedFilterYesterday => 'Dün';

  @override
  String get homeLearnedFilterAll => 'Tümü';

  @override
  String get homeNoLearnedWordsInFilter => 'Bu dönemde öğrenilen kelime yok.';

  @override
  String dailyRemainingBadge(int remaining) {
    return 'Günlük kalan yeni kelime: $remaining';
  }

  @override
  String get dailyUnlimitedBadge => 'Günlük yeni kelime: Sınırsız';

  @override
  String get flashcardPresentationMode => 'Sunum';

  @override
  String get flashcardPresentationActive => 'Sunum açık';

  @override
  String get flashcardFinishLearning => 'Öğrenmeyi bitir';

  @override
  String get flashcardTapForNextHint => 'Diğer karta geçmek için dokun';

  @override
  String get gameReinforcedTitle => 'Kelimeler pekişti!';

  @override
  String gameReinforcedBody(int count) {
    return '$count kelimenin tamamı bu turda pekişti. Devam etmek ister misin?';
  }

  @override
  String get gameContinueButton => 'Devam et';

  @override
  String get gameFinishButton => 'Bitir';

  @override
  String get exampleSwipeHint => 'Örnekler arasında sağa veya sola kaydır';

  @override
  String get legalSectionTitle => 'Yasal ve Gizlilik';

  @override
  String get legalPrivacyPolicyTitle => 'Gizlilik Politikası';

  @override
  String get legalTermsOfUseTitle => 'Kullanım Koşulları';

  @override
  String get legalKvkkTitle => 'KVKK Aydınlatma Metni';

  @override
  String get legalOpenWebVersion => 'Web sayfasında aç';

  @override
  String get subscriptionAutoRenewNote =>
      'Abonelik, dönem bitiminden en az 24 saat önce iptal edilmediği sürece seçilen plan üzerinden otomatik yenilenir. Mağaza hesap ayarlarından istediğin zaman iptal edebilirsin.';

  @override
  String get paywallSubscribeButton => 'Premium\'a Geç';

  @override
  String get paywallPriceUnavailableNote =>
      'Mağaza bağlantısı kurulamadı. Lütfen daha sonra tekrar dene.';

  @override
  String get errorAccountDeleteFailed =>
      'Hesap silinemedi. İnternet bağlantını kontrol edip tekrar dene.';

  @override
  String get errorResetProgressFailed => 'İlerleme sıfırlanamadı. Tekrar dene.';

  @override
  String get reminderNotificationTitle => 'Dillia';

  @override
  String get reminderNotificationBody =>
      'Bugünkü kelimelerin ve tekrarların seni bekliyor.';

  @override
  String get profileReminderToggleLabel => 'Günlük hatırlatma bildirimi';

  @override
  String get accountActionInProgress => 'İşlem yapılıyor...';

  @override
  String get onboardingUnlimitedInfo =>
      'Kendi hızında, sınırsız öğren.\nİnternetsiz, telefonunda.';

  @override
  String get reminderPermissionDeniedBanner =>
      'Bildirim izni kapalı. Hatırlatmaların gelmesi için uygulama ayarlarından bildirimlere izin ver.';

  @override
  String reminderScheduledNotice(String time) {
    return 'Günlük hatırlatma $time için kuruldu.';
  }

  @override
  String get reminderTestButton => 'Bildirimi test et';

  @override
  String get reminderTestSentNotice => 'Test bildirimi gönderildi.';

  @override
  String get supportDilliaFreeBody =>
      'Dillia\'yı beğendiysen mağazada değerlendirerek veya arkadaşlarınla paylaşarak bize destek olabilirsin.';

  @override
  String onboardingStepCounter(int current, int total) {
    return 'Adım $current / $total';
  }

  @override
  String get onboardingLevelTitle => 'İngilizce seviyen nedir?';

  @override
  String get onboardingLevelBody =>
      'Kelime önerilerini seviyene uygun hazırlayalım. İstediğin zaman ayarlardan değiştirebilirsin.';

  @override
  String get onboardingLevelA1Title => 'A1 · Başlangıç';

  @override
  String get onboardingLevelA1Desc =>
      'Temel günlük kelimelerle sıfırdan veya en baştan başla.';

  @override
  String get onboardingLevelA2Title => 'A2 · Temel';

  @override
  String get onboardingLevelA2Desc =>
      'Basit ifadeleri biliyorum, günlük kelime haznemi büyütmek istiyorum.';

  @override
  String get onboardingLevelB1Title => 'B1 · Orta';

  @override
  String get onboardingLevelB1Desc =>
      'Günlük konuşmaları anlıyorum, daha akıcı ifade kurmak istiyorum.';

  @override
  String get onboardingLevelB2Title => 'B2 · İyi (Üst Orta)';

  @override
  String get onboardingLevelB2Desc =>
      'İleri düzey, akademik ve iş hayatı kelimelerinde ustalaşmak istiyorum.';

  @override
  String get onboardingLevelAllTitle => 'Tümü · Karışık';

  @override
  String get onboardingLevelAllDesc =>
      'Seviye sınırı olmadan tüm kelimeleri sırayla gör.';

  @override
  String get onboardingGoalTitle => 'Günlük hedefin kaç kelime?';

  @override
  String get onboardingGoalBody =>
      'Düzenli bir tempo belirle. Seçimin ayarlara kaydedilir ve istediğin an güncellenebilir.';

  @override
  String get onboardingGoalPreset5Title => '5 kelime / gün';

  @override
  String get onboardingGoalPreset5Desc => 'Hafif tempo · Günde ~3 dk';

  @override
  String get onboardingGoalPreset10Title => '10 kelime / gün';

  @override
  String get onboardingGoalPreset10Desc => 'Düzenli tempo · Günde ~5 dk';

  @override
  String get onboardingGoalPreset15Title => '15 kelime / gün';

  @override
  String get onboardingGoalPreset15Desc => 'Kararlı tempo · Günde ~8 dk';

  @override
  String get onboardingGoalPreset20Title => '20 kelime / gün';

  @override
  String get onboardingGoalPreset20Desc => 'Yoğun tempo · Günde ~10 dk';

  @override
  String get onboardingGoalPreset30Title => '30 kelime / gün';

  @override
  String get onboardingGoalPreset30Desc => 'Hızlı ilerleme · Günde ~15 dk';

  @override
  String get onboardingGoalRecommendedBadge => 'Önerilen';

  @override
  String get onboardingGoalCustomLabel => 'Özel günlük kelime sayısı';

  @override
  String get onboardingPrefsTitle => 'Çalışma tercihlerin';

  @override
  String get onboardingPrefsBody =>
      'Oturum kelime sayısını, ses ve görünüm tercihlerini kendine göre belirle.';

  @override
  String get onboardingPrefsSoundSubtitle =>
      'Telaffuz seslendirmesi ve geri bildirim sesleri';

  @override
  String get onboardingPrefsSavedHint =>
      'Seçtiğin tüm bilgiler Profil ve Ayarlar bölümüne kaydedilir.';

  @override
  String get onboardingStartWithoutAccount => 'Şimdi değil, hemen başla';

  @override
  String get profileRerunOnboardingTitle => 'Başlangıç tercihleri (Onboarding)';

  @override
  String get fieldNoteOptional => 'Not (isteğe bağlı)';

  @override
  String get fieldNoteHint => 'İpucu, eş anlamlı veya hatırlatıcı not...';

  @override
  String get wordNoteSectionTitle => 'Not';

  @override
  String validationNoteTooLong(int max) {
    return 'Not en fazla $max karakter olabilir.';
  }

  @override
  String validationDuplicateWord(String word, String listName) {
    return '\"$word\" kelimesi zaten ekli ($listName).';
  }

  @override
  String validationDuplicateWordSimple(String word) {
    return '\"$word\" kelimesi zaten ekli.';
  }

  @override
  String get addWordDbSuggestionsHeader => 'Veritabanı önerileri';

  @override
  String get addWordSuggestionAppliedNotice => 'Veritabanından dolduruldu';

  @override
  String wordAddedRichTitle(String word) {
    return '\"$word\" eklendi';
  }

  @override
  String wordAddedRichSubtitle(String meaning, String listName) {
    return '$meaning · $listName';
  }

  @override
  String get wordAddedViewListAction => 'Listeyi gör';

  @override
  String get markDifficultTooltip => 'Zorlanılanlara ekle';

  @override
  String get unmarkDifficultTooltip => 'Zorlanılanlardan çıkar';

  @override
  String markedDifficultNotice(String word) {
    return '\"$word\" zorlanılanlara eklendi.';
  }

  @override
  String unmarkedDifficultNotice(String word) {
    return '\"$word\" zorlanılanlardan çıkarıldı.';
  }

  @override
  String get difficultWordsTitle => 'Zorlanılan kelimeler';

  @override
  String difficultWordsSubtitle(int count) {
    return '$count kelime işaretli · tekrar çalış';
  }

  @override
  String get difficultWordsEmptyTitle => 'Henüz zorlanılan kelime yok';

  @override
  String get difficultWordsEmptyBody =>
      'Egzersizlerde veya kelime listelerinde zorlandığın kelimeleri yer imi ikonuyla işaretleyip buradan istediğin zaman tekrar çalışabilirsin.';

  @override
  String studyDifficultWordsButton(int count) {
    return 'Zorlanılanları çalış ($count)';
  }

  @override
  String get difficultFilterLabel => 'Zorlanılan';

  @override
  String get deleteLearnedSystemWordConfirmTitle =>
      'Kelimeyi silmek istiyor musun?';

  @override
  String deleteLearnedSystemWordConfirmBody(String word) {
    return '\"$word\" öğrenilen kelimelerinden ve tekrar takviminden kaldırılacak.';
  }

  @override
  String wordDeletedNotice(String word) {
    return '\"$word\" silindi.';
  }

  @override
  String get reviewFoldersTitle => 'Biriken tekrarlar';

  @override
  String get reviewFoldersButton => 'Klasörler';

  @override
  String reviewFoldersHeroSubtitle(int total) {
    return '$total tekrar birikti · klasör seçip çalış';
  }

  @override
  String get reviewFoldersTabBatches => 'Paketler';

  @override
  String get reviewFoldersTabTopics => 'Konular';

  @override
  String get reviewFoldersTabStage => 'Durum';

  @override
  String get reviewFoldersTabCustom => 'Özel';

  @override
  String reviewFolderBatchName(int index) {
    return '$index. Tekrar Klasörü';
  }

  @override
  String get reviewFolderOverdueTitle => 'Gecikmiş tekrarlar';

  @override
  String get reviewFolderTodayDueTitle => 'Bugün gelen tekrarlar';

  @override
  String get reviewFolderDifficultDueTitle => 'Zorlanılan tekrarlar';

  @override
  String get reviewFolderGeneralTopic => 'Genel';

  @override
  String reviewFolderStartFirstButton(int count) {
    return 'İlk klasörden başla ($count)';
  }

  @override
  String get reviewFolderCreateCustomButton => '+ Özel klasör oluştur';

  @override
  String get reviewFolderCustomNameHint => 'Klasör adı (ör. Sınav Öncesi)';

  @override
  String get reviewFolderSelectWordsLabel => 'Klasöre eklenecek tekrarları seç';

  @override
  String get reviewFolderCustomEmpty =>
      'Biriken kelimeleri kendi özel klasörlerine ayırıp istediğin sırayla çalışabilirsin.';

  @override
  String get reviewFolderStudyAction => 'Çalış';

  @override
  String get exerciseSettingsTitle => 'Egzersiz ayarları';

  @override
  String get exerciseSettingsTooltip => 'Ayarlar';

  @override
  String get exerciseOpenFullSettings => 'Tüm ayarları aç';

  @override
  String get feedbackCategorySuggestion => 'Öneri';

  @override
  String get feedbackCategoryBug => 'Hata bildirimi';

  @override
  String get feedbackCategoryContent => 'İçerik / Kelime';

  @override
  String get feedbackSendViaEmailButton => 'E-posta ile gönder';

  @override
  String get feedbackEmptyWarning => 'Lütfen göndermeden önce mesajını yaz.';

  @override
  String get feedbackEmailFallbackNotice =>
      'Önerin kaydedildi ve e-posta uygulaması açıldı.';

  @override
  String get feedbackQueuedOfflineNotice => 'İnternet gelince gönderilecek.';

  @override
  String get addOrEditNoteTooltip => 'Not ekle / düzenle';

  @override
  String wordNoteSheetTitle(String word) {
    return '\"$word\" için not';
  }

  @override
  String get wordNoteSavedNotice => 'Not kaydedildi.';

  @override
  String get wordNoteRemovedNotice => 'Not kaldırıldı.';

  @override
  String get addWordAlreadyAddedBadge => 'Zaten ekli';

  @override
  String get datePickerSheetTitle => 'Tarih seç';

  @override
  String get datePickerSelectButton => 'Tarih';

  @override
  String datePickerWordCount(int count) {
    return '$count kelime';
  }

  @override
  String get digitalTimeDoneAction => 'Tamam';

  @override
  String get dateFilterLast7Days => 'Son 7 gün';
}
