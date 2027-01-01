import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('tr')];

  /// Uygulama adı, ana sayfa başlığı
  ///
  /// In tr, this message translates to:
  /// **'Dillia'**
  String get appTitle;

  /// No description provided for @tabHome.
  ///
  /// In tr, this message translates to:
  /// **'Ana sayfa'**
  String get tabHome;

  /// No description provided for @tabAddWord.
  ///
  /// In tr, this message translates to:
  /// **'Kelime ekle'**
  String get tabAddWord;

  /// No description provided for @tabLists.
  ///
  /// In tr, this message translates to:
  /// **'Listeler'**
  String get tabLists;

  /// No description provided for @tabPlay.
  ///
  /// In tr, this message translates to:
  /// **'Oyunlar'**
  String get tabPlay;

  /// No description provided for @profileButtonTooltip.
  ///
  /// In tr, this message translates to:
  /// **'Profil ve ayarlar'**
  String get profileButtonTooltip;

  /// No description provided for @profileTitle.
  ///
  /// In tr, this message translates to:
  /// **'Profil ve ayarlar'**
  String get profileTitle;

  /// No description provided for @addWordTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kelime ekle'**
  String get addWordTitle;

  /// No description provided for @listsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Listeler'**
  String get listsTitle;

  /// No description provided for @systemWordsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Sistem kelimeleri'**
  String get systemWordsTitle;

  /// No description provided for @systemWordsCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} kelime'**
  String systemWordsCount(int count);

  /// No description provided for @learnedProgressBadge.
  ///
  /// In tr, this message translates to:
  /// **'{learned} / {total} öğrenildi'**
  String learnedProgressBadge(int learned, int total);

  /// No description provided for @newWordsSectionTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yeni kelimeler'**
  String get newWordsSectionTitle;

  /// No description provided for @systemWordsRowTitle.
  ///
  /// In tr, this message translates to:
  /// **'Sistem'**
  String get systemWordsRowTitle;

  /// No description provided for @todayGroupCount.
  ///
  /// In tr, this message translates to:
  /// **'Bugünün grubu: {count} kelime'**
  String todayGroupCount(int count);

  /// No description provided for @ownWordsSectionTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kendi kelimelerim'**
  String get ownWordsSectionTitle;

  /// No description provided for @ownWordsPendingCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} kelime bekliyor'**
  String ownWordsPendingCount(int count);

  /// No description provided for @noWordsYet.
  ///
  /// In tr, this message translates to:
  /// **'Henüz kelime yok'**
  String get noWordsYet;

  /// No description provided for @actionAdd.
  ///
  /// In tr, this message translates to:
  /// **'Ekle'**
  String get actionAdd;

  /// No description provided for @reviewSectionTitle.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar'**
  String get reviewSectionTitle;

  /// No description provided for @dueWordsCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} kelime zamanı geldi'**
  String dueWordsCount(int count);

  /// No description provided for @noDueWordsNow.
  ///
  /// In tr, this message translates to:
  /// **'Şimdilik tekrar yok'**
  String get noDueWordsNow;

  /// No description provided for @learnFewWordsFirst.
  ///
  /// In tr, this message translates to:
  /// **'Önce birkaç kelime öğren'**
  String get learnFewWordsFirst;

  /// No description provided for @actionReview.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar et'**
  String get actionReview;

  /// No description provided for @playSectionTitle.
  ///
  /// In tr, this message translates to:
  /// **'Oyna'**
  String get playSectionTitle;

  /// No description provided for @playTodayLearnedSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugün öğrendiğin {count} kelimeyle'**
  String playTodayLearnedSubtitle(int count);

  /// No description provided for @playLearnedWordsSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Öğrendiğin kelimelerle oyna'**
  String get playLearnedWordsSubtitle;

  /// No description provided for @resumeFirstLearningTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yarıda kalan öğrenme grubu'**
  String get resumeFirstLearningTitle;

  /// No description provided for @resumeReviewTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yarıda kalan tekrar oturumu'**
  String get resumeReviewTitle;

  /// No description provided for @backupCardTitle.
  ///
  /// In tr, this message translates to:
  /// **'İlerlemeni yedekle'**
  String get backupCardTitle;

  /// No description provided for @backupCardBody.
  ///
  /// In tr, this message translates to:
  /// **'Hesap aç, telefonu değiştirsen de kelimelerin kaybolmasın.'**
  String get backupCardBody;

  /// No description provided for @backupCardButton.
  ///
  /// In tr, this message translates to:
  /// **'Hesap oluştur'**
  String get backupCardButton;

  /// No description provided for @backupCardShortButton.
  ///
  /// In tr, this message translates to:
  /// **'Hesap aç'**
  String get backupCardShortButton;

  /// No description provided for @quotaBadge.
  ///
  /// In tr, this message translates to:
  /// **'Hak {remaining} / {total}'**
  String quotaBadge(int remaining, int total);

  /// No description provided for @quotaUnlimited.
  ///
  /// In tr, this message translates to:
  /// **'Sınırsız'**
  String get quotaUnlimited;

  /// No description provided for @actionStart.
  ///
  /// In tr, this message translates to:
  /// **'Başla'**
  String get actionStart;

  /// No description provided for @wordSelectionUndo.
  ///
  /// In tr, this message translates to:
  /// **'Geri'**
  String get wordSelectionUndo;

  /// No description provided for @wordSelectionDone.
  ///
  /// In tr, this message translates to:
  /// **'Bitti'**
  String get wordSelectionDone;

  /// No description provided for @wordSelectionSelectedCount.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen {count}'**
  String wordSelectionSelectedCount(int count);

  /// No description provided for @wordSelectionRemainingQuota.
  ///
  /// In tr, this message translates to:
  /// **'Kalan hak {count}'**
  String wordSelectionRemainingQuota(int count);

  /// No description provided for @wordSelectionQuotaFullTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugünlük hakkın doldu. Yeni kelimeler yarın açılır.'**
  String get wordSelectionQuotaFullTitle;

  /// No description provided for @wordSelectionQuotaFullSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Biliyorum ile kelimeleri yine de atlayabilirsin.'**
  String get wordSelectionQuotaFullSubtitle;

  /// No description provided for @wordSelectionKnow.
  ///
  /// In tr, this message translates to:
  /// **'Biliyorum'**
  String get wordSelectionKnow;

  /// No description provided for @wordSelectionLearn.
  ///
  /// In tr, this message translates to:
  /// **'Öğren'**
  String get wordSelectionLearn;

  /// No description provided for @levelFilterAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümü'**
  String get levelFilterAll;

  /// No description provided for @packageMissingOfflineNote.
  ///
  /// In tr, this message translates to:
  /// **'Bu kelimenin ses paketi henüz inmedi (internet gerekli).'**
  String get packageMissingOfflineNote;

  /// No description provided for @flashcardTapToFlip.
  ///
  /// In tr, this message translates to:
  /// **'Türkçesi için dokun'**
  String get flashcardTapToFlip;

  /// No description provided for @flashcardListen.
  ///
  /// In tr, this message translates to:
  /// **'Dinle'**
  String get flashcardListen;

  /// No description provided for @flashcardDone.
  ///
  /// In tr, this message translates to:
  /// **'Tamam'**
  String get flashcardDone;

  /// No description provided for @exerciseWhichEnglish.
  ///
  /// In tr, this message translates to:
  /// **'İngilizcesi hangisi?'**
  String get exerciseWhichEnglish;

  /// No description provided for @exerciseWhichTurkish.
  ///
  /// In tr, this message translates to:
  /// **'Türkçesi hangisi?'**
  String get exerciseWhichTurkish;

  /// No description provided for @exerciseMultipleChoiceTitle.
  ///
  /// In tr, this message translates to:
  /// **'Seçmeli'**
  String get exerciseMultipleChoiceTitle;

  /// No description provided for @exerciseMatchingTitle.
  ///
  /// In tr, this message translates to:
  /// **'Eşleştirme'**
  String get exerciseMatchingTitle;

  /// No description provided for @exerciseMatchingRemaining.
  ///
  /// In tr, this message translates to:
  /// **'Kalan çift: {count}'**
  String exerciseMatchingRemaining(int count);

  /// No description provided for @exerciseMatchingHint.
  ///
  /// In tr, this message translates to:
  /// **'Soldan bir kelime, sağdan anlamını seç'**
  String get exerciseMatchingHint;

  /// No description provided for @exerciseFillBlankTitle.
  ///
  /// In tr, this message translates to:
  /// **'Cümlede boşluk'**
  String get exerciseFillBlankTitle;

  /// No description provided for @exerciseTypingTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yazma'**
  String get exerciseTypingTitle;

  /// No description provided for @exerciseTypingHint.
  ///
  /// In tr, this message translates to:
  /// **'İngilizce kelimeyi yaz'**
  String get exerciseTypingHint;

  /// No description provided for @exerciseTypingEmptyWarning.
  ///
  /// In tr, this message translates to:
  /// **'Bir kelime yaz'**
  String get exerciseTypingEmptyWarning;

  /// No description provided for @exerciseDontKnow.
  ///
  /// In tr, this message translates to:
  /// **'Bilmiyorum'**
  String get exerciseDontKnow;

  /// No description provided for @exerciseCheck.
  ///
  /// In tr, this message translates to:
  /// **'Kontrol et'**
  String get exerciseCheck;

  /// No description provided for @exerciseScrambleTitle.
  ///
  /// In tr, this message translates to:
  /// **'Harf sırala'**
  String get exerciseScrambleTitle;

  /// No description provided for @exerciseScrambleHint.
  ///
  /// In tr, this message translates to:
  /// **'Harfleri sırala'**
  String get exerciseScrambleHint;

  /// No description provided for @exerciseSentenceBuildTitle.
  ///
  /// In tr, this message translates to:
  /// **'Cümle kur'**
  String get exerciseSentenceBuildTitle;

  /// No description provided for @exerciseSentenceBuildHint.
  ///
  /// In tr, this message translates to:
  /// **'Kelimelere dokunarak cümleyi kur'**
  String get exerciseSentenceBuildHint;

  /// No description provided for @exerciseSpeakTitle.
  ///
  /// In tr, this message translates to:
  /// **'Söyle'**
  String get exerciseSpeakTitle;

  /// No description provided for @exerciseSentenceSpeakTitle.
  ///
  /// In tr, this message translates to:
  /// **'Cümle telaffuz'**
  String get exerciseSentenceSpeakTitle;

  /// No description provided for @exerciseSpeakListening.
  ///
  /// In tr, this message translates to:
  /// **'Dinliyorum'**
  String get exerciseSpeakListening;

  /// No description provided for @exerciseSpeakTapToStart.
  ///
  /// In tr, this message translates to:
  /// **'Konuşmak için mikrofona dokun'**
  String get exerciseSpeakTapToStart;

  /// No description provided for @exerciseSpeakOptionalNote.
  ///
  /// In tr, this message translates to:
  /// **'İsteğe bağlı, puan vermez'**
  String get exerciseSpeakOptionalNote;

  /// No description provided for @exerciseSpeakSkip.
  ///
  /// In tr, this message translates to:
  /// **'Geç'**
  String get exerciseSpeakSkip;

  /// No description provided for @exerciseSpeakCheckInternet.
  ///
  /// In tr, this message translates to:
  /// **'İnternet bağlantını kontrol et'**
  String get exerciseSpeakCheckInternet;

  /// No description provided for @exerciseSpeakUnderstood.
  ///
  /// In tr, this message translates to:
  /// **'Anlaşıldı'**
  String get exerciseSpeakUnderstood;

  /// No description provided for @exerciseSpeakNotMatched.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar deneyebilirsin'**
  String get exerciseSpeakNotMatched;

  /// No description provided for @exerciseSpeakHeard.
  ///
  /// In tr, this message translates to:
  /// **'Duyduğum'**
  String get exerciseSpeakHeard;

  /// No description provided for @exerciseSpeakNoScore.
  ///
  /// In tr, this message translates to:
  /// **'Puan vermez'**
  String get exerciseSpeakNoScore;

  /// No description provided for @exerciseSpeakRetry.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar söyle'**
  String get exerciseSpeakRetry;

  /// No description provided for @exerciseSpeakContinue.
  ///
  /// In tr, this message translates to:
  /// **'Devam'**
  String get exerciseSpeakContinue;

  /// No description provided for @exerciseMicDeniedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Mikrofon izni kapalı'**
  String get exerciseMicDeniedTitle;

  /// No description provided for @exerciseSpeakUnavailableBody.
  ///
  /// In tr, this message translates to:
  /// **'Telaffuz için internet ve telefonun İngilizce konuşma paketi gerekir.'**
  String get exerciseSpeakUnavailableBody;

  /// No description provided for @sessionRoundProgress.
  ///
  /// In tr, this message translates to:
  /// **'Tur {round} · {current} / {total}'**
  String sessionRoundProgress(int round, int current, int total);

  /// No description provided for @sessionRoundNamed.
  ///
  /// In tr, this message translates to:
  /// **'Tur {round} · {title}'**
  String sessionRoundNamed(int round, String title);

  /// No description provided for @sessionExamplesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Örnek cümleler'**
  String get sessionExamplesTitle;

  /// No description provided for @sessionPauseLater.
  ///
  /// In tr, this message translates to:
  /// **'Sonra devam'**
  String get sessionPauseLater;

  /// No description provided for @sessionResumeButton.
  ///
  /// In tr, this message translates to:
  /// **'Devam et'**
  String get sessionResumeButton;

  /// No description provided for @sessionSummaryTitle.
  ///
  /// In tr, this message translates to:
  /// **'Oturum tamam'**
  String get sessionSummaryTitle;

  /// No description provided for @sessionSummarySubtitle.
  ///
  /// In tr, this message translates to:
  /// **'{count} kelime çalıştın'**
  String sessionSummarySubtitle(int count);

  /// No description provided for @sessionSummaryTomorrowDue.
  ///
  /// In tr, this message translates to:
  /// **'Yarın {count} kelime tekrar seni bekliyor'**
  String sessionSummaryTomorrowDue(int count);

  /// No description provided for @sessionStageNew.
  ///
  /// In tr, this message translates to:
  /// **'Yeni'**
  String get sessionStageNew;

  /// No description provided for @sessionStageReinforcing.
  ///
  /// In tr, this message translates to:
  /// **'Pekişiyor'**
  String get sessionStageReinforcing;

  /// No description provided for @sessionStageMastered.
  ///
  /// In tr, this message translates to:
  /// **'Oturmuş'**
  String get sessionStageMastered;

  /// No description provided for @sessionSummaryPlayButton.
  ///
  /// In tr, this message translates to:
  /// **'Oyna'**
  String get sessionSummaryPlayButton;

  /// No description provided for @sessionSummaryFinish.
  ///
  /// In tr, this message translates to:
  /// **'Bitir'**
  String get sessionSummaryFinish;

  /// No description provided for @targetListLabel.
  ///
  /// In tr, this message translates to:
  /// **'Eklenecek liste'**
  String get targetListLabel;

  /// No description provided for @selectListPlaceholder.
  ///
  /// In tr, this message translates to:
  /// **'Liste seç'**
  String get selectListPlaceholder;

  /// No description provided for @noListsYetHint.
  ///
  /// In tr, this message translates to:
  /// **'Henüz listen yok. Aşağıdan yeni liste oluşturabilirsin.'**
  String get noListsYetHint;

  /// No description provided for @newListPlusButton.
  ///
  /// In tr, this message translates to:
  /// **'+ Yeni liste'**
  String get newListPlusButton;

  /// No description provided for @newListDialogTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yeni liste'**
  String get newListDialogTitle;

  /// No description provided for @listNameHint.
  ///
  /// In tr, this message translates to:
  /// **'Liste adı'**
  String get listNameHint;

  /// No description provided for @newListMinWordsNote.
  ///
  /// In tr, this message translates to:
  /// **'Kelimeleri sonra eklersin. Çalış düğmesi listede en az {min} kelime olunca açılır.'**
  String newListMinWordsNote(int min);

  /// No description provided for @actionCancel.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeç'**
  String get actionCancel;

  /// No description provided for @actionCreate.
  ///
  /// In tr, this message translates to:
  /// **'Oluştur'**
  String get actionCreate;

  /// No description provided for @fieldEnglish.
  ///
  /// In tr, this message translates to:
  /// **'İngilizce'**
  String get fieldEnglish;

  /// No description provided for @fieldTurkish.
  ///
  /// In tr, this message translates to:
  /// **'Türkçe'**
  String get fieldTurkish;

  /// No description provided for @fieldExampleOptional.
  ///
  /// In tr, this message translates to:
  /// **'Örnek cümle (isteğe bağlı)'**
  String get fieldExampleOptional;

  /// No description provided for @addWordMediaHint.
  ///
  /// In tr, this message translates to:
  /// **'Görsel ve ses sonra kelimenin kartından eklenir.\nEklersen daha çok egzersiz açılır.'**
  String get addWordMediaHint;

  /// No description provided for @wordAddedSuccess.
  ///
  /// In tr, this message translates to:
  /// **'Kelime eklendi.'**
  String get wordAddedSuccess;

  /// No description provided for @validationEmptyWord.
  ///
  /// In tr, this message translates to:
  /// **'İngilizce ve Türkçe alanlarını doldur.'**
  String get validationEmptyWord;

  /// No description provided for @validationWordTooLong.
  ///
  /// In tr, this message translates to:
  /// **'Kelime en fazla {max} karakter olabilir.'**
  String validationWordTooLong(int max);

  /// No description provided for @validationSentenceTooLong.
  ///
  /// In tr, this message translates to:
  /// **'Örnek cümle en fazla {max} karakter olabilir.'**
  String validationSentenceTooLong(int max);

  /// No description provided for @validationEmptyListName.
  ///
  /// In tr, this message translates to:
  /// **'Liste adı boş olamaz.'**
  String get validationEmptyListName;

  /// No description provided for @noListsEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz listen yok'**
  String get noListsEmptyTitle;

  /// No description provided for @noListsEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'Kendi kelimelerinle liste yap. {min} kelimeden sonra çalışabilirsin.'**
  String noListsEmptyBody(int min);

  /// No description provided for @createFirstListButton.
  ///
  /// In tr, this message translates to:
  /// **'İlk listeni oluştur'**
  String get createFirstListButton;

  /// No description provided for @wordsByDateTitle.
  ///
  /// In tr, this message translates to:
  /// **'Tarihe göre kelimeler'**
  String get wordsByDateTitle;

  /// No description provided for @dayToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugün'**
  String get dayToday;

  /// No description provided for @dayYesterday.
  ///
  /// In tr, this message translates to:
  /// **'Dün'**
  String get dayYesterday;

  /// No description provided for @actionStudy.
  ///
  /// In tr, this message translates to:
  /// **'Çalış'**
  String get actionStudy;

  /// No description provided for @listMissingWordsHint.
  ///
  /// In tr, this message translates to:
  /// **'{current} / {min} · çalışmak için {missing} kelime daha ekle'**
  String listMissingWordsHint(int current, int min, int missing);

  /// No description provided for @listEmptyWordsText.
  ///
  /// In tr, this message translates to:
  /// **'Bu listede henüz kelime yok.'**
  String get listEmptyWordsText;

  /// No description provided for @listAllLearnedNote.
  ///
  /// In tr, this message translates to:
  /// **'Bu listedeki tüm kelimelerin ilk öğrenmesi tamamlandı.'**
  String get listAllLearnedNote;

  /// No description provided for @defaultUserListName.
  ///
  /// In tr, this message translates to:
  /// **'Kelimelerim'**
  String get defaultUserListName;

  /// No description provided for @systemWordsSelectNewButton.
  ///
  /// In tr, this message translates to:
  /// **'Yeni kelime seç'**
  String get systemWordsSelectNewButton;

  /// No description provided for @playSampleWordsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Başlangıç kelimeleri'**
  String get playSampleWordsTitle;

  /// No description provided for @reviewRoundNamed.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar {round} · {title}'**
  String reviewRoundNamed(int round, String title);

  /// No description provided for @wordDetailTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kelime'**
  String get wordDetailTitle;

  /// No description provided for @difficultBadge.
  ///
  /// In tr, this message translates to:
  /// **'Zor'**
  String get difficultBadge;

  /// No description provided for @visualSectionTitle.
  ///
  /// In tr, this message translates to:
  /// **'Görsel'**
  String get visualSectionTitle;

  /// No description provided for @addImageButton.
  ///
  /// In tr, this message translates to:
  /// **'Görsel ekle'**
  String get addImageButton;

  /// No description provided for @changeImageButton.
  ///
  /// In tr, this message translates to:
  /// **'Görseli değiştir'**
  String get changeImageButton;

  /// No description provided for @imageSourceGallery.
  ///
  /// In tr, this message translates to:
  /// **'Galeriden seç'**
  String get imageSourceGallery;

  /// No description provided for @imageSourceCamera.
  ///
  /// In tr, this message translates to:
  /// **'Kamerayla çek'**
  String get imageSourceCamera;

  /// No description provided for @audioSectionTitle.
  ///
  /// In tr, this message translates to:
  /// **'Ses'**
  String get audioSectionTitle;

  /// No description provided for @myVoiceTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kendi sesim'**
  String get myVoiceTitle;

  /// No description provided for @myVoiceSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Kısa kayıt'**
  String get myVoiceSubtitle;

  /// No description provided for @myVoiceBadge.
  ///
  /// In tr, this message translates to:
  /// **'Kendi kaydın'**
  String get myVoiceBadge;

  /// No description provided for @phoneVoiceTitle.
  ///
  /// In tr, this message translates to:
  /// **'Telefon sesi'**
  String get phoneVoiceTitle;

  /// No description provided for @phoneVoiceSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Cihaza göre'**
  String get phoneVoiceSubtitle;

  /// No description provided for @phoneVoiceBadge.
  ///
  /// In tr, this message translates to:
  /// **'Telefon sesi'**
  String get phoneVoiceBadge;

  /// No description provided for @wordDetailMediaHint.
  ///
  /// In tr, this message translates to:
  /// **'Görsel ve ses eklersen daha çok egzersiz açılır.'**
  String get wordDetailMediaHint;

  /// No description provided for @localMediaNoSyncNotice.
  ///
  /// In tr, this message translates to:
  /// **'Telefonda saklanan kendi ses ve görsellerin bulut yedeğine girmez.'**
  String get localMediaNoSyncNotice;

  /// No description provided for @recordDialogTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kendi sesini kaydet'**
  String get recordDialogTitle;

  /// No description provided for @recordStartButton.
  ///
  /// In tr, this message translates to:
  /// **'Kaydı başlat'**
  String get recordStartButton;

  /// No description provided for @recordStopButton.
  ///
  /// In tr, this message translates to:
  /// **'Kaydı bitir'**
  String get recordStopButton;

  /// No description provided for @recordRerecordButton.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar kaydet'**
  String get recordRerecordButton;

  /// No description provided for @recordSaveButton.
  ///
  /// In tr, this message translates to:
  /// **'Kaydet'**
  String get recordSaveButton;

  /// No description provided for @errorRecordMicPermission.
  ///
  /// In tr, this message translates to:
  /// **'Kayıt için mikrofon izni gerekir.'**
  String get errorRecordMicPermission;

  /// No description provided for @playLearnedThatDay.
  ///
  /// In tr, this message translates to:
  /// **'O gün öğrendiğin kelimeler'**
  String get playLearnedThatDay;

  /// No description provided for @playGamesHeader.
  ///
  /// In tr, this message translates to:
  /// **'Oyunlar'**
  String get playGamesHeader;

  /// No description provided for @playDoneBadge.
  ///
  /// In tr, this message translates to:
  /// **'✓ Bitti'**
  String get playDoneBadge;

  /// No description provided for @playAgainButton.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar oyna'**
  String get playAgainButton;

  /// No description provided for @playMatchingSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'İngilizce ve Türkçeyi eşleştir'**
  String get playMatchingSubtitle;

  /// No description provided for @playSpeakTitle.
  ///
  /// In tr, this message translates to:
  /// **'Telaffuz kontrol'**
  String get playSpeakTitle;

  /// No description provided for @playSpeakSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Sesli söyle'**
  String get playSpeakSubtitle;

  /// No description provided for @playSpeakUnavailable.
  ///
  /// In tr, this message translates to:
  /// **'Konuşma tanıma hazır değil'**
  String get playSpeakUnavailable;

  /// No description provided for @playExamplesSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Sesle ve Türkçesiyle'**
  String get playExamplesSubtitle;

  /// No description provided for @playZiplaTitle.
  ///
  /// In tr, this message translates to:
  /// **'Zıpla Kelime 3D'**
  String get playZiplaTitle;

  /// No description provided for @playZiplaSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Doğru kelimeye zıpla'**
  String get playZiplaSubtitle;

  /// No description provided for @playFooterReady.
  ///
  /// In tr, this message translates to:
  /// **'Oyunlar isteğe bağlıdır. Puan vermez, tekrar zamanını değiştirmez.'**
  String get playFooterReady;

  /// No description provided for @playFooterNoSpeech.
  ///
  /// In tr, this message translates to:
  /// **'Telaffuz için internet ve telefonun İngilizce ses paketi gerekir. Hazır olunca açılır.'**
  String get playFooterNoSpeech;

  /// No description provided for @ziplaScoreLabel.
  ///
  /// In tr, this message translates to:
  /// **'Skor: {score}'**
  String ziplaScoreLabel(int score);

  /// No description provided for @ziplaGameOver.
  ///
  /// In tr, this message translates to:
  /// **'Yandın!'**
  String get ziplaGameOver;

  /// No description provided for @ziplaFinalScore.
  ///
  /// In tr, this message translates to:
  /// **'Toplam skor: {score}'**
  String ziplaFinalScore(int score);

  /// No description provided for @ziplaTapHint.
  ///
  /// In tr, this message translates to:
  /// **'Doğru anlamın olduğu platforma dokun'**
  String get ziplaTapHint;

  /// No description provided for @ziplaLevelHeader.
  ///
  /// In tr, this message translates to:
  /// **'Seviye {level}  ·  {hearts}'**
  String ziplaLevelHeader(int level, String hearts);

  /// No description provided for @ziplaBestLevel.
  ///
  /// In tr, this message translates to:
  /// **'En iyi seviye: {best}'**
  String ziplaBestLevel(int best);

  /// No description provided for @ziplaHoldInstruction.
  ///
  /// In tr, this message translates to:
  /// **'Sol ya da sağ yarıya basılı tut, bırak.'**
  String get ziplaHoldInstruction;

  /// No description provided for @ziplaLevelComplete.
  ///
  /// In tr, this message translates to:
  /// **'Seviye {level} tamam!'**
  String ziplaLevelComplete(int level);

  /// No description provided for @ziplaOutOfLives.
  ///
  /// In tr, this message translates to:
  /// **'Canın bitti'**
  String get ziplaOutOfLives;

  /// No description provided for @ziplaStarsScore.
  ///
  /// In tr, this message translates to:
  /// **'{stars}  ·  Skor {score}'**
  String ziplaStarsScore(String stars, int score);

  /// No description provided for @ziplaLevelProgress.
  ///
  /// In tr, this message translates to:
  /// **'Seviye {level}  ·  {got}/{goal}'**
  String ziplaLevelProgress(int level, int got, int goal);

  /// No description provided for @ziplaNoMistakes.
  ///
  /// In tr, this message translates to:
  /// **'Hiç hata yapmadın!'**
  String get ziplaNoMistakes;

  /// No description provided for @ziplaReviewMissed.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar et: {items}'**
  String ziplaReviewMissed(String items);

  /// No description provided for @ziplaNextLevelTap.
  ///
  /// In tr, this message translates to:
  /// **'Sıradaki seviye için dokun'**
  String get ziplaNextLevelTap;

  /// No description provided for @ziplaRetryTap.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar denemek için dokun'**
  String get ziplaRetryTap;

  /// No description provided for @quotaExhaustedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugünlük {count} kelime tamam'**
  String quotaExhaustedTitle(int count);

  /// No description provided for @quotaExhaustedBody.
  ///
  /// In tr, this message translates to:
  /// **'Yeni kelimeler yarın yeniden açılır.\nTekrarların her zaman açık.'**
  String get quotaExhaustedBody;

  /// No description provided for @watchAdBonusButton.
  ///
  /// In tr, this message translates to:
  /// **'Reklam izle, {bonus} kelime daha'**
  String watchAdBonusButton(int bonus);

  /// No description provided for @goPremiumUnlimitedButton.
  ///
  /// In tr, this message translates to:
  /// **'Premium ile sınırsız'**
  String get goPremiumUnlimitedButton;

  /// No description provided for @continueTomorrowButton.
  ///
  /// In tr, this message translates to:
  /// **'Yarın devam ederim'**
  String get continueTomorrowButton;

  /// No description provided for @premiumTitle.
  ///
  /// In tr, this message translates to:
  /// **'Premium'**
  String get premiumTitle;

  /// No description provided for @premiumHeading.
  ///
  /// In tr, this message translates to:
  /// **'Dillia Premium'**
  String get premiumHeading;

  /// No description provided for @premiumBenefitUnlimitedNew.
  ///
  /// In tr, this message translates to:
  /// **'Sınırsız yeni kelime'**
  String get premiumBenefitUnlimitedNew;

  /// No description provided for @premiumBenefitUnlimitedOwn.
  ///
  /// In tr, this message translates to:
  /// **'Kendi kelimelerinde de sınır yok'**
  String get premiumBenefitUnlimitedOwn;

  /// No description provided for @premiumBenefitNoAds.
  ///
  /// In tr, this message translates to:
  /// **'Reklam izlemek yok'**
  String get premiumBenefitNoAds;

  /// No description provided for @premiumPlanMonthly.
  ///
  /// In tr, this message translates to:
  /// **'Aylık'**
  String get premiumPlanMonthly;

  /// No description provided for @premiumPlanMonthlyPrice.
  ///
  /// In tr, this message translates to:
  /// **'₺00 / ay'**
  String get premiumPlanMonthlyPrice;

  /// No description provided for @premiumPlanAnnual.
  ///
  /// In tr, this message translates to:
  /// **'Yıllık'**
  String get premiumPlanAnnual;

  /// No description provided for @premiumPlanAnnualPrice.
  ///
  /// In tr, this message translates to:
  /// **'₺00 / yıl'**
  String get premiumPlanAnnualPrice;

  /// No description provided for @premiumPlanBestBadge.
  ///
  /// In tr, this message translates to:
  /// **'En uygun'**
  String get premiumPlanBestBadge;

  /// No description provided for @premiumSamplePricesNote.
  ///
  /// In tr, this message translates to:
  /// **'Fiyatlar örnektir'**
  String get premiumSamplePricesNote;

  /// No description provided for @premiumContinueButton.
  ///
  /// In tr, this message translates to:
  /// **'Devam et'**
  String get premiumContinueButton;

  /// No description provided for @premiumRestoreButton.
  ///
  /// In tr, this message translates to:
  /// **'Satın alımı geri yükle'**
  String get premiumRestoreButton;

  /// No description provided for @actionNotNow.
  ///
  /// In tr, this message translates to:
  /// **'Şimdi değil'**
  String get actionNotNow;

  /// No description provided for @onboardingTagline.
  ///
  /// In tr, this message translates to:
  /// **'Kelimeleri sen seç, kalıcı öğren'**
  String get onboardingTagline;

  /// No description provided for @onboardingDailyInfo.
  ///
  /// In tr, this message translates to:
  /// **'Günde {count} yeni kelime.\nİnternetsiz, telefonunda.'**
  String onboardingDailyInfo(int count);

  /// No description provided for @onboardingAlreadyHaveAccount.
  ///
  /// In tr, this message translates to:
  /// **'Zaten hesabım var'**
  String get onboardingAlreadyHaveAccount;

  /// No description provided for @onboardingLanguageTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hangi dili biliyorsun?'**
  String get onboardingLanguageTitle;

  /// No description provided for @onboardingLanguageBody.
  ///
  /// In tr, this message translates to:
  /// **'Arayüz ve çeviriler bu dilde olacak. İngilizce öğreneceksin.'**
  String get onboardingLanguageBody;

  /// No description provided for @onboardingLanguageTurkish.
  ///
  /// In tr, this message translates to:
  /// **'Türkçe'**
  String get onboardingLanguageTurkish;

  /// No description provided for @onboardingOtherLanguagesSoon.
  ///
  /// In tr, this message translates to:
  /// **'Diğer diller yakında.'**
  String get onboardingOtherLanguagesSoon;

  /// No description provided for @onboardingCreateAccountTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hesabını oluştur'**
  String get onboardingCreateAccountTitle;

  /// No description provided for @onboardingCreateAccountBody.
  ///
  /// In tr, this message translates to:
  /// **'İlerlemen hesabına kaydedilir, telefonu değiştirsen de kaybolmaz. Hesap açmazsan ilerlemen sadece bu telefonda kalır.'**
  String get onboardingCreateAccountBody;

  /// No description provided for @onboardingContinueWithGoogle.
  ///
  /// In tr, this message translates to:
  /// **'Google ile devam et'**
  String get onboardingContinueWithGoogle;

  /// No description provided for @onboardingAccountExistsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu hesapla kayıt var'**
  String get onboardingAccountExistsTitle;

  /// No description provided for @onboardingAccountExistsBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu hesapla daha önce Dillia\'ya kayıt olmuşsun. Giriş yapıp ilerlemene devam edebilirsin.'**
  String get onboardingAccountExistsBody;

  /// No description provided for @onboardingSignInButton.
  ///
  /// In tr, this message translates to:
  /// **'Giriş yap'**
  String get onboardingSignInButton;

  /// No description provided for @onboardingChooseAnotherAccount.
  ///
  /// In tr, this message translates to:
  /// **'Başka hesap seç'**
  String get onboardingChooseAnotherAccount;

  /// No description provided for @onboardingWelcomeBackTitle.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar hoş geldin'**
  String get onboardingWelcomeBackTitle;

  /// No description provided for @onboardingWelcomeBackBody.
  ///
  /// In tr, this message translates to:
  /// **'Hesabınla giriş yap, ilerlemen geri gelsin.'**
  String get onboardingWelcomeBackBody;

  /// No description provided for @onboardingSignInWithGoogle.
  ///
  /// In tr, this message translates to:
  /// **'Google ile giriş yap'**
  String get onboardingSignInWithGoogle;

  /// No description provided for @onboardingNoAccountStartLearn.
  ///
  /// In tr, this message translates to:
  /// **'Hesabın yok mu? Öğren ile başla'**
  String get onboardingNoAccountStartLearn;

  /// No description provided for @onboardingAccountNotFoundTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu hesapla kayıt bulunamadı'**
  String get onboardingAccountNotFoundTitle;

  /// No description provided for @onboardingAccountNotFoundBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu hesapta Dillia ilerlemesi yok. Yeni başlamak için Öğren\'i seç.'**
  String get onboardingAccountNotFoundBody;

  /// No description provided for @onboardingTryAnotherAccount.
  ///
  /// In tr, this message translates to:
  /// **'Başka hesap dene'**
  String get onboardingTryAnotherAccount;

  /// No description provided for @onboardingLoadingTitle.
  ///
  /// In tr, this message translates to:
  /// **'İlerlemen yükleniyor'**
  String get onboardingLoadingTitle;

  /// No description provided for @onboardingLoadingBody.
  ///
  /// In tr, this message translates to:
  /// **'Kelimelerin ve tekrar zamanların geri geliyor. Biraz sürebilir.'**
  String get onboardingLoadingBody;

  /// No description provided for @actionSkip.
  ///
  /// In tr, this message translates to:
  /// **'Geç'**
  String get actionSkip;

  /// No description provided for @actionNext.
  ///
  /// In tr, this message translates to:
  /// **'İleri'**
  String get actionNext;

  /// No description provided for @onboardingHowItWorksTitle.
  ///
  /// In tr, this message translates to:
  /// **'Nasıl çalışır?'**
  String get onboardingHowItWorksTitle;

  /// No description provided for @onboardingHowStep1Title.
  ///
  /// In tr, this message translates to:
  /// **'1. Kelimeni seç'**
  String get onboardingHowStep1Title;

  /// No description provided for @onboardingHowStep1Body.
  ///
  /// In tr, this message translates to:
  /// **'Bildiklerini atla, öğrenmek istediklerine Öğren de.'**
  String get onboardingHowStep1Body;

  /// No description provided for @onboardingHowStep2Title.
  ///
  /// In tr, this message translates to:
  /// **'2. Kartla öğren'**
  String get onboardingHowStep2Title;

  /// No description provided for @onboardingHowStep2Body.
  ///
  /// In tr, this message translates to:
  /// **'Görsel, ses ve örnek cümleyle.'**
  String get onboardingHowStep2Body;

  /// No description provided for @onboardingHowStep3Title.
  ///
  /// In tr, this message translates to:
  /// **'3. Tekrar et'**
  String get onboardingHowStep3Title;

  /// No description provided for @onboardingHowStep3Body.
  ///
  /// In tr, this message translates to:
  /// **'Zamanı gelen kelimeler sana sorulur.'**
  String get onboardingHowStep3Body;

  /// No description provided for @onboardingReminderTitle.
  ///
  /// In tr, this message translates to:
  /// **'Her gün hatırlatalım mı?'**
  String get onboardingReminderTitle;

  /// No description provided for @onboardingReminderBody.
  ///
  /// In tr, this message translates to:
  /// **'Tekrarlar zamanında yapılınca kelimeler kalıcı olur.'**
  String get onboardingReminderBody;

  /// No description provided for @onboardingReminderChangeHint.
  ///
  /// In tr, this message translates to:
  /// **'İstediğin zaman ayarlardan değiştirirsin.'**
  String get onboardingReminderChangeHint;

  /// No description provided for @onboardingRemindButton.
  ///
  /// In tr, this message translates to:
  /// **'Hatırlat'**
  String get onboardingRemindButton;

  /// No description provided for @offlineAccountTitle.
  ///
  /// In tr, this message translates to:
  /// **'İnternet yok'**
  String get offlineAccountTitle;

  /// No description provided for @offlineAccountBody.
  ///
  /// In tr, this message translates to:
  /// **'Hesabı bağlamak için internete bağlan. Kelimelerin telefonunda güvende, kaybolmaz.'**
  String get offlineAccountBody;

  /// No description provided for @profileNoAccountTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hesap yok'**
  String get profileNoAccountTitle;

  /// No description provided for @profileNoAccountBody.
  ///
  /// In tr, this message translates to:
  /// **'İlerlemen sadece bu telefonda. Hesap açarsan yedeklenir.'**
  String get profileNoAccountBody;

  /// No description provided for @profileSignedInTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hesap'**
  String get profileSignedInTitle;

  /// No description provided for @profileSignedInBody.
  ///
  /// In tr, this message translates to:
  /// **'Giriş yaptın, ilerlemen hesabına kayıtlı.'**
  String get profileSignedInBody;

  /// No description provided for @profileSignOutButton.
  ///
  /// In tr, this message translates to:
  /// **'Çıkış yap'**
  String get profileSignOutButton;

  /// No description provided for @profileDeleteAccountButton.
  ///
  /// In tr, this message translates to:
  /// **'Hesabı sil'**
  String get profileDeleteAccountButton;

  /// No description provided for @profileSignOutConfirmTitle.
  ///
  /// In tr, this message translates to:
  /// **'Çıkış yapmak istiyor musun?'**
  String get profileSignOutConfirmTitle;

  /// No description provided for @profileSignOutConfirmBody.
  ///
  /// In tr, this message translates to:
  /// **'Telefondaki veriler silinir. Tekrar giriş yapınca ilerlemen geri gelir.'**
  String get profileSignOutConfirmBody;

  /// No description provided for @profileUnsyncedWarningTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bazı cevapların henüz kaydedilmedi'**
  String get profileUnsyncedWarningTitle;

  /// No description provided for @profileUnsyncedWarningBody.
  ///
  /// In tr, this message translates to:
  /// **'Önce internete bağlan, sonra çık. Şimdi çıkarsan henüz eşitlenmemiş verilerin kaybolur.'**
  String get profileUnsyncedWarningBody;

  /// No description provided for @profileUnsyncedKeptNotice.
  ///
  /// In tr, this message translates to:
  /// **'Kaydedilmemiş verilerin bu telefonda duruyor, tekrar giriş yapınca yüklenecek.'**
  String get profileUnsyncedKeptNotice;

  /// No description provided for @profileForceSignOutButton.
  ///
  /// In tr, this message translates to:
  /// **'Yine de çık'**
  String get profileForceSignOutButton;

  /// No description provided for @profileDeleteConfirmTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hesabını silmek istiyor musun?'**
  String get profileDeleteConfirmTitle;

  /// No description provided for @profileDeleteConfirmBody.
  ///
  /// In tr, this message translates to:
  /// **'Hesabın, ilerlemen ve kendi kelimelerin kalıcı olarak silinir. Bu geri alınamaz. Aboneliğin varsa mağazadan ayrıca iptal etmen gerekir.'**
  String get profileDeleteConfirmBody;

  /// No description provided for @profileFreePlanBadge.
  ///
  /// In tr, this message translates to:
  /// **'Ücretsiz plan'**
  String get profileFreePlanBadge;

  /// No description provided for @profilePremiumBody.
  ///
  /// In tr, this message translates to:
  /// **'Sınırsız yeni kelime, kendi kelimelerinde sınır yok.'**
  String get profilePremiumBody;

  /// No description provided for @profileUpgradePremiumButton.
  ///
  /// In tr, this message translates to:
  /// **'Premium\'a geç'**
  String get profileUpgradePremiumButton;

  /// No description provided for @profileSettingSound.
  ///
  /// In tr, this message translates to:
  /// **'Ses'**
  String get profileSettingSound;

  /// No description provided for @profileSettingReminder.
  ///
  /// In tr, this message translates to:
  /// **'Günlük hatırlatma'**
  String get profileSettingReminder;

  /// No description provided for @profileSettingDarkTheme.
  ///
  /// In tr, this message translates to:
  /// **'Koyu tema'**
  String get profileSettingDarkTheme;

  /// No description provided for @downloadAllContentTitle.
  ///
  /// In tr, this message translates to:
  /// **'Tüm içeriği indir'**
  String get downloadAllContentTitle;

  /// No description provided for @downloadAllContentSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Tüm ses ve görsel paketlerini telefona indir'**
  String get downloadAllContentSubtitle;

  /// No description provided for @downloadAllContentDone.
  ///
  /// In tr, this message translates to:
  /// **'Tüm içerik cihazda hazır.'**
  String get downloadAllContentDone;

  /// No description provided for @downloadAllContentOffline.
  ///
  /// In tr, this message translates to:
  /// **'İndirme için internet bağlantısı gerekli.'**
  String get downloadAllContentOffline;

  /// No description provided for @exercisePlaygroundTitle.
  ///
  /// In tr, this message translates to:
  /// **'Egzersiz deneme'**
  String get exercisePlaygroundTitle;

  /// No description provided for @exercisePlaygroundOpen.
  ///
  /// In tr, this message translates to:
  /// **'Egzersizleri dene'**
  String get exercisePlaygroundOpen;

  /// No description provided for @errorUnexpectedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bir şey ters gitti'**
  String get errorUnexpectedTitle;

  /// No description provided for @errorUnexpectedBody.
  ///
  /// In tr, this message translates to:
  /// **'Merak etme, kaydettiğin ilerleme duruyor. Ana sayfaya dönebilirsin.'**
  String get errorUnexpectedBody;

  /// No description provided for @errorBackToHome.
  ///
  /// In tr, this message translates to:
  /// **'Ana sayfaya dön'**
  String get errorBackToHome;

  /// No description provided for @errorNoInternetFirstLaunchTitle.
  ///
  /// In tr, this message translates to:
  /// **'İnternet gerekli'**
  String get errorNoInternetFirstLaunchTitle;

  /// No description provided for @errorNoInternetFirstLaunchBody.
  ///
  /// In tr, this message translates to:
  /// **'İlk açılışta kelime paketi indirilir. Sonrasında internetsiz çalışır.'**
  String get errorNoInternetFirstLaunchBody;

  /// No description provided for @errorUserDbRebuilding.
  ///
  /// In tr, this message translates to:
  /// **'Verilerin yeniden kuruluyor.'**
  String get errorUserDbRebuilding;

  /// No description provided for @errorUserDbUnavailable.
  ///
  /// In tr, this message translates to:
  /// **'Verilerine ulaşılamadı.'**
  String get errorUserDbUnavailable;

  /// No description provided for @errorSaveFailed.
  ///
  /// In tr, this message translates to:
  /// **'Kaydedilemedi. Tekrar dene.'**
  String get errorSaveFailed;

  /// No description provided for @errorSignInFailed.
  ///
  /// In tr, this message translates to:
  /// **'Giriş yapılamadı. Tekrar dene.'**
  String get errorSignInFailed;

  /// No description provided for @errorMicPermission.
  ///
  /// In tr, this message translates to:
  /// **'Telaffuz için mikrofon izni gerekir.'**
  String get errorMicPermission;

  /// No description provided for @errorStorageFull.
  ///
  /// In tr, this message translates to:
  /// **'Yeterli yer yok.'**
  String get errorStorageFull;

  /// No description provided for @errorPurchaseFailed.
  ///
  /// In tr, this message translates to:
  /// **'Satın alma tamamlanamadı.'**
  String get errorPurchaseFailed;

  /// No description provided for @actionRetry.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar dene'**
  String get actionRetry;

  /// No description provided for @actionGoToSettings.
  ///
  /// In tr, this message translates to:
  /// **'Ayarlara git'**
  String get actionGoToSettings;

  /// No description provided for @actionRemove.
  ///
  /// In tr, this message translates to:
  /// **'Kaldır'**
  String get actionRemove;

  /// No description provided for @premiumActiveBadge.
  ///
  /// In tr, this message translates to:
  /// **'Aktif'**
  String get premiumActiveBadge;

  /// No description provided for @profileSettingReminderHour.
  ///
  /// In tr, this message translates to:
  /// **'Hatırlatma saati'**
  String get profileSettingReminderHour;

  /// No description provided for @profileChooseCustomHour.
  ///
  /// In tr, this message translates to:
  /// **'Saat seç'**
  String get profileChooseCustomHour;

  /// No description provided for @profileSettingTheme.
  ///
  /// In tr, this message translates to:
  /// **'Tema'**
  String get profileSettingTheme;

  /// No description provided for @themeDarkName.
  ///
  /// In tr, this message translates to:
  /// **'Koyu'**
  String get themeDarkName;

  /// No description provided for @themeMidnightName.
  ///
  /// In tr, this message translates to:
  /// **'Gece'**
  String get themeMidnightName;

  /// No description provided for @themeForestName.
  ///
  /// In tr, this message translates to:
  /// **'Orman'**
  String get themeForestName;

  /// No description provided for @themeLightName.
  ///
  /// In tr, this message translates to:
  /// **'Açık'**
  String get themeLightName;

  /// No description provided for @themeCreamName.
  ///
  /// In tr, this message translates to:
  /// **'Krem'**
  String get themeCreamName;

  /// No description provided for @addWordOptionalMediaTitle.
  ///
  /// In tr, this message translates to:
  /// **'Görsel ve ses (isteğe bağlı)'**
  String get addWordOptionalMediaTitle;

  /// No description provided for @addWordEnterEnglishFirstForAudio.
  ///
  /// In tr, this message translates to:
  /// **'Ses eklemek için önce İngilizce kelimeyi yaz.'**
  String get addWordEnterEnglishFirstForAudio;

  /// No description provided for @playShowAllWords.
  ///
  /// In tr, this message translates to:
  /// **'Tümünü göster ({count})'**
  String playShowAllWords(int count);

  /// No description provided for @playShowFewerWords.
  ///
  /// In tr, this message translates to:
  /// **'Daha az göster'**
  String get playShowFewerWords;

  /// No description provided for @playNeedAtLeastTwoWords.
  ///
  /// In tr, this message translates to:
  /// **'Oynamak için listede en az 2 kelime olmalı'**
  String get playNeedAtLeastTwoWords;

  /// No description provided for @actionSave.
  ///
  /// In tr, this message translates to:
  /// **'Kaydet'**
  String get actionSave;

  /// No description provided for @actionDelete.
  ///
  /// In tr, this message translates to:
  /// **'Sil'**
  String get actionDelete;

  /// No description provided for @actionEdit.
  ///
  /// In tr, this message translates to:
  /// **'Düzenle'**
  String get actionEdit;

  /// No description provided for @renameListTitle.
  ///
  /// In tr, this message translates to:
  /// **'Liste adını değiştir'**
  String get renameListTitle;

  /// No description provided for @deleteListOption.
  ///
  /// In tr, this message translates to:
  /// **'Listeyi sil'**
  String get deleteListOption;

  /// No description provided for @deleteListConfirmTitle.
  ///
  /// In tr, this message translates to:
  /// **'Listeyi silmek istiyor musun?'**
  String get deleteListConfirmTitle;

  /// No description provided for @deleteListConfirmBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu liste ve içindeki kelimeler silinecek.'**
  String get deleteListConfirmBody;

  /// No description provided for @editWordTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kelimeyi düzenle'**
  String get editWordTitle;

  /// No description provided for @deleteWordOption.
  ///
  /// In tr, this message translates to:
  /// **'Kelimeyi sil'**
  String get deleteWordOption;

  /// No description provided for @deleteWordConfirmTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kelimeyi silmek istiyor musun?'**
  String get deleteWordConfirmTitle;

  /// No description provided for @deleteWordConfirmBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu kelime listeden kaldırılacak.'**
  String get deleteWordConfirmBody;

  /// No description provided for @wordSelectionStartWithCount.
  ///
  /// In tr, this message translates to:
  /// **'Başla ({count})'**
  String wordSelectionStartWithCount(int count);

  /// No description provided for @searchWordsHint.
  ///
  /// In tr, this message translates to:
  /// **'Kelime veya anlam ara...'**
  String get searchWordsHint;

  /// No description provided for @noMatchingWordsFound.
  ///
  /// In tr, this message translates to:
  /// **'Eşleşen kelime bulunamadı.'**
  String get noMatchingWordsFound;

  /// No description provided for @themeBordoName.
  ///
  /// In tr, this message translates to:
  /// **'Bordo'**
  String get themeBordoName;

  /// No description provided for @profileResetProgressButton.
  ///
  /// In tr, this message translates to:
  /// **'İlerlemeyi sil'**
  String get profileResetProgressButton;

  /// No description provided for @profileResetProgressConfirmTitle.
  ///
  /// In tr, this message translates to:
  /// **'İlerlemeyi silmek istiyor musun?'**
  String get profileResetProgressConfirmTitle;

  /// No description provided for @profileResetProgressConfirmBody.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenilen kelime ilerlemen ve tekrar geçmişin sıfırlanır. Kendi eklediğin kelime listeleri korunur.'**
  String get profileResetProgressConfirmBody;

  /// No description provided for @profileNoAccountToDeleteNotice.
  ///
  /// In tr, this message translates to:
  /// **'Silinecek bağlı bir hesap bulunmuyor.'**
  String get profileNoAccountToDeleteNotice;

  /// No description provided for @profileSettingLevel.
  ///
  /// In tr, this message translates to:
  /// **'Seviye'**
  String get profileSettingLevel;

  /// No description provided for @profileSettingLanguage.
  ///
  /// In tr, this message translates to:
  /// **'Dil'**
  String get profileSettingLanguage;

  /// No description provided for @digitalTimePickerTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hatırlatma saati'**
  String get digitalTimePickerTitle;

  /// No description provided for @digitalTimeHourLabel.
  ///
  /// In tr, this message translates to:
  /// **'Saat'**
  String get digitalTimeHourLabel;

  /// No description provided for @digitalTimeMinuteLabel.
  ///
  /// In tr, this message translates to:
  /// **'Dakika'**
  String get digitalTimeMinuteLabel;

  /// No description provided for @addWordAdvancedButton.
  ///
  /// In tr, this message translates to:
  /// **'Gelişmiş'**
  String get addWordAdvancedButton;

  /// No description provided for @addWordAdvancedAttachedBadge.
  ///
  /// In tr, this message translates to:
  /// **'Medya eklendi'**
  String get addWordAdvancedAttachedBadge;

  /// No description provided for @errorAudioRecordFailed.
  ///
  /// In tr, this message translates to:
  /// **'Ses kaydedilemedi. Tekrar dene.'**
  String get errorAudioRecordFailed;

  /// No description provided for @learnedWordsOnlyBadge.
  ///
  /// In tr, this message translates to:
  /// **'{count} kelime öğrenildi'**
  String learnedWordsOnlyBadge(int count);

  /// No description provided for @noLearnedSystemWordsYet.
  ///
  /// In tr, this message translates to:
  /// **'Henüz öğrenilen sistem kelimesi yok.'**
  String get noLearnedSystemWordsYet;

  /// No description provided for @newWordsSelectRangeSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Önerilen {recommended} kelime · {min}–{max} arası seç'**
  String newWordsSelectRangeSubtitle(int recommended, int min, int max);

  /// No description provided for @wordSelectionRangeInfo.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen {count} / {max}  •  Önerilen {recommended}'**
  String wordSelectionRangeInfo(int count, int max, int recommended);

  /// No description provided for @wordSelectionNeedMinHint.
  ///
  /// In tr, this message translates to:
  /// **'Başlamak için en az {min} kelime seç'**
  String wordSelectionNeedMinHint(int min);

  /// No description provided for @wordSelectionAutoSelect.
  ///
  /// In tr, this message translates to:
  /// **'Otomatik seç'**
  String get wordSelectionAutoSelect;

  /// No description provided for @wordSelectionAutoCountOption.
  ///
  /// In tr, this message translates to:
  /// **'{count} kelime seç'**
  String wordSelectionAutoCountOption(int count);

  /// No description provided for @sessionFlashcardsRoundTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kartlar · {current} / {total}'**
  String sessionFlashcardsRoundTitle(int current, int total);

  /// No description provided for @flashcardNextCard.
  ///
  /// In tr, this message translates to:
  /// **'Sonraki'**
  String get flashcardNextCard;

  /// No description provided for @flashcardStartExercises.
  ///
  /// In tr, this message translates to:
  /// **'Egzersizlere geç'**
  String get flashcardStartExercises;

  /// No description provided for @sessionSummaryCelebrationNote.
  ///
  /// In tr, this message translates to:
  /// **'Tebrikler! Kelimeler tekrar takvimine eklendi.'**
  String get sessionSummaryCelebrationNote;

  /// No description provided for @playOwnWordsTab.
  ///
  /// In tr, this message translates to:
  /// **'Kendi kelimelerin'**
  String get playOwnWordsTab;

  /// No description provided for @themeSystemName.
  ///
  /// In tr, this message translates to:
  /// **'Sistem'**
  String get themeSystemName;

  /// No description provided for @themeBeigeName.
  ///
  /// In tr, this message translates to:
  /// **'Bej'**
  String get themeBeigeName;

  /// No description provided for @paywallTitle.
  ///
  /// In tr, this message translates to:
  /// **'Dillia Premium'**
  String get paywallTitle;

  /// No description provided for @paywallPlaceholderHeading.
  ///
  /// In tr, this message translates to:
  /// **'Bu özellik Premium ile açık'**
  String get paywallPlaceholderHeading;

  /// No description provided for @paywallPlaceholderBody.
  ///
  /// In tr, this message translates to:
  /// **'Sınırsız günlük yeni kelime, fotoğraftan kelime çıkarma, dizi paketleri ve reklamsız deneyim için Premium\'u açabilirsin.'**
  String get paywallPlaceholderBody;

  /// No description provided for @paywallLockedFeatureLabel.
  ///
  /// In tr, this message translates to:
  /// **'Kilitli özellik: {feature}'**
  String paywallLockedFeatureLabel(String feature);

  /// No description provided for @paywallDailyLimitReached.
  ///
  /// In tr, this message translates to:
  /// **'Bugünlük {limit} yeni kelime hakkın doldu'**
  String paywallDailyLimitReached(int limit);

  /// No description provided for @paywallMockUnlockButton.
  ///
  /// In tr, this message translates to:
  /// **'Geçici olarak Premium\'u Aç (Mock)'**
  String get paywallMockUnlockButton;

  /// No description provided for @paywallCloseButton.
  ///
  /// In tr, this message translates to:
  /// **'Daha sonra'**
  String get paywallCloseButton;

  /// No description provided for @featureDailyNewWords.
  ///
  /// In tr, this message translates to:
  /// **'Sınırsız günlük yeni kelime'**
  String get featureDailyNewWords;

  /// No description provided for @featurePhotoExtraction.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraftan kelime çıkarma'**
  String get featurePhotoExtraction;

  /// No description provided for @featureSeriesPacks.
  ///
  /// In tr, this message translates to:
  /// **'Dizi paketleri'**
  String get featureSeriesPacks;

  /// No description provided for @featureAdsRemoved.
  ///
  /// In tr, this message translates to:
  /// **'Reklamsız kullanım'**
  String get featureAdsRemoved;

  /// No description provided for @photoExtractionButton.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraftan kelime çıkar'**
  String get photoExtractionButton;

  /// No description provided for @photoExtractionReadyNotice.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraftan kelime çıkarma hazır (Premium aktif).'**
  String get photoExtractionReadyNotice;

  /// No description provided for @seriesPacksTitle.
  ///
  /// In tr, this message translates to:
  /// **'Dizi paketleri'**
  String get seriesPacksTitle;

  /// No description provided for @seriesPacksSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Popüler dizilerden kelime ve kalıp paketleri'**
  String get seriesPacksSubtitle;

  /// No description provided for @seriesPacksUnlockedBody.
  ///
  /// In tr, this message translates to:
  /// **'Dizi paketleri erişimin açık! Yeni paketlerden istediğini seçip çalışabilirsin.'**
  String get seriesPacksUnlockedBody;

  /// No description provided for @profileGuestName.
  ///
  /// In tr, this message translates to:
  /// **'Misafir Kullanıcı'**
  String get profileGuestName;

  /// No description provided for @profileGuestEmail.
  ///
  /// In tr, this message translates to:
  /// **'E-posta bağlı değil'**
  String get profileGuestEmail;

  /// No description provided for @profileUserIdLabel.
  ///
  /// In tr, this message translates to:
  /// **'ID: {id}'**
  String profileUserIdLabel(String id);

  /// No description provided for @profileIdCopiedNotice.
  ///
  /// In tr, this message translates to:
  /// **'ID panoya kopyalandı.'**
  String get profileIdCopiedNotice;

  /// No description provided for @profileSignOutAction.
  ///
  /// In tr, this message translates to:
  /// **'Oturumu kapat'**
  String get profileSignOutAction;

  /// No description provided for @profileSubscriptionSectionTitle.
  ///
  /// In tr, this message translates to:
  /// **'Abonelik'**
  String get profileSubscriptionSectionTitle;

  /// No description provided for @profileSubscriptionStatusLabel.
  ///
  /// In tr, this message translates to:
  /// **'Abonelik bilgisi'**
  String get profileSubscriptionStatusLabel;

  /// No description provided for @profileSubscriptionFreeValue.
  ///
  /// In tr, this message translates to:
  /// **'Ücretsiz Plan (Günde {limit} yeni kelime)'**
  String profileSubscriptionFreeValue(int limit);

  /// No description provided for @profileSubscriptionPremiumValue.
  ///
  /// In tr, this message translates to:
  /// **'Premium Aktif (Sınırsız)'**
  String get profileSubscriptionPremiumValue;

  /// No description provided for @profileMockPremiumSwitchTitle.
  ///
  /// In tr, this message translates to:
  /// **'Premium aç/kapat'**
  String get profileMockPremiumSwitchTitle;

  /// No description provided for @profileMockPremiumSwitchSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Geçici sahte (mock) abonelik anahtarı'**
  String get profileMockPremiumSwitchSubtitle;

  /// No description provided for @profileRestorePurchasesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Satın alımları geri yükle'**
  String get profileRestorePurchasesTitle;

  /// No description provided for @profileRestorePurchasesSuccess.
  ///
  /// In tr, this message translates to:
  /// **'Satın alımlar geri yüklendi.'**
  String get profileRestorePurchasesSuccess;

  /// No description provided for @profileRestorePurchasesEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Aktif bir satın alım bulunamadı.'**
  String get profileRestorePurchasesEmpty;

  /// No description provided for @profileNotificationsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bildirimler'**
  String get profileNotificationsTitle;

  /// No description provided for @profileDailyWordGoalTitle.
  ///
  /// In tr, this message translates to:
  /// **'Günlük kelime sayısı'**
  String get profileDailyWordGoalTitle;

  /// No description provided for @profilePreferredNewWordsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yeni kelime sayısı tercihi'**
  String get profilePreferredNewWordsTitle;

  /// No description provided for @profilePreferredReviewWordsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar kelime sayısı tercihi'**
  String get profilePreferredReviewWordsTitle;

  /// No description provided for @profileSupportDilliaTitle.
  ///
  /// In tr, this message translates to:
  /// **'❤️ Dillia\'ya destek ol'**
  String get profileSupportDilliaTitle;

  /// No description provided for @profileSupportDilliaBody.
  ///
  /// In tr, this message translates to:
  /// **'Dillia\'yı geliştirmemize destek olmak için Premium\'u inceleyebilir veya mağazada değerlendirebilirsin.'**
  String get profileSupportDilliaBody;

  /// No description provided for @profileSuggestionTitle.
  ///
  /// In tr, this message translates to:
  /// **'İyileştirme önerisi'**
  String get profileSuggestionTitle;

  /// No description provided for @profileSuggestionHint.
  ///
  /// In tr, this message translates to:
  /// **'Dillia\'yı nasıl daha iyi yapabiliriz? Önerini yaz...'**
  String get profileSuggestionHint;

  /// No description provided for @profileSuggestionSentNotice.
  ///
  /// In tr, this message translates to:
  /// **'Önerin kaydedildi, teşekkür ederiz!'**
  String get profileSuggestionSentNotice;

  /// No description provided for @profileInviteFriendTitle.
  ///
  /// In tr, this message translates to:
  /// **'Arkadaş daveti'**
  String get profileInviteFriendTitle;

  /// No description provided for @profileInviteFriendShareText.
  ///
  /// In tr, this message translates to:
  /// **'Dillia ile İngilizce kelimeleri kalıcı öğreniyorum! Sen de katıl: https://play.google.com/store/apps/details?id=com.dillia.app'**
  String get profileInviteFriendShareText;

  /// No description provided for @profileInviteCopiedNotice.
  ///
  /// In tr, this message translates to:
  /// **'Davet mesajı panoya kopyalandı!'**
  String get profileInviteCopiedNotice;

  /// No description provided for @profileRatePlayStoreTitle.
  ///
  /// In tr, this message translates to:
  /// **'Play Store\'da değerlendir'**
  String get profileRatePlayStoreTitle;

  /// No description provided for @profileRatePlayStoreNotice.
  ///
  /// In tr, this message translates to:
  /// **'Play Store değerlendirme sayfası açıldı, teşekkürler!'**
  String get profileRatePlayStoreNotice;

  /// No description provided for @profileOpenSourceLicensesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Açık Kaynak Lisansları'**
  String get profileOpenSourceLicensesTitle;

  /// No description provided for @profileVersionLabel.
  ///
  /// In tr, this message translates to:
  /// **'Sürüm {version}'**
  String profileVersionLabel(String version);

  /// No description provided for @actionSend.
  ///
  /// In tr, this message translates to:
  /// **'Gönder'**
  String get actionSend;

  /// No description provided for @actionCopy.
  ///
  /// In tr, this message translates to:
  /// **'Kopyala'**
  String get actionCopy;

  /// No description provided for @homeNewWordsBigButton.
  ///
  /// In tr, this message translates to:
  /// **'Yeni kelimeler'**
  String get homeNewWordsBigButton;

  /// No description provided for @homeReviewBigButton.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar'**
  String get homeReviewBigButton;

  /// No description provided for @homeOwnWordsBigButton.
  ///
  /// In tr, this message translates to:
  /// **'Kendi kelimelerim'**
  String get homeOwnWordsBigButton;

  /// No description provided for @homeLearnedWordsSectionTitle.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenilen kelimeler'**
  String get homeLearnedWordsSectionTitle;

  /// No description provided for @homeLearnedFilterToday.
  ///
  /// In tr, this message translates to:
  /// **'Bugün'**
  String get homeLearnedFilterToday;

  /// No description provided for @homeLearnedFilterYesterday.
  ///
  /// In tr, this message translates to:
  /// **'Dün'**
  String get homeLearnedFilterYesterday;

  /// No description provided for @homeLearnedFilterAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümü'**
  String get homeLearnedFilterAll;

  /// No description provided for @homeNoLearnedWordsInFilter.
  ///
  /// In tr, this message translates to:
  /// **'Bu dönemde öğrenilen kelime yok.'**
  String get homeNoLearnedWordsInFilter;

  /// No description provided for @dailyRemainingBadge.
  ///
  /// In tr, this message translates to:
  /// **'Günlük kalan yeni kelime: {remaining}'**
  String dailyRemainingBadge(int remaining);

  /// No description provided for @dailyUnlimitedBadge.
  ///
  /// In tr, this message translates to:
  /// **'Günlük yeni kelime: Sınırsız'**
  String get dailyUnlimitedBadge;

  /// No description provided for @flashcardPresentationMode.
  ///
  /// In tr, this message translates to:
  /// **'Sunum'**
  String get flashcardPresentationMode;

  /// No description provided for @flashcardPresentationActive.
  ///
  /// In tr, this message translates to:
  /// **'Sunum açık'**
  String get flashcardPresentationActive;

  /// No description provided for @flashcardFinishLearning.
  ///
  /// In tr, this message translates to:
  /// **'Öğrenmeyi bitir'**
  String get flashcardFinishLearning;

  /// No description provided for @flashcardTapForNextHint.
  ///
  /// In tr, this message translates to:
  /// **'Diğer karta geçmek için dokun'**
  String get flashcardTapForNextHint;

  /// No description provided for @gameReinforcedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kelimeler pekişti!'**
  String get gameReinforcedTitle;

  /// No description provided for @gameReinforcedBody.
  ///
  /// In tr, this message translates to:
  /// **'{count} kelimenin tamamı bu turda pekişti. Devam etmek ister misin?'**
  String gameReinforcedBody(int count);

  /// No description provided for @gameContinueButton.
  ///
  /// In tr, this message translates to:
  /// **'Devam et'**
  String get gameContinueButton;

  /// No description provided for @gameFinishButton.
  ///
  /// In tr, this message translates to:
  /// **'Bitir'**
  String get gameFinishButton;

  /// No description provided for @exampleSwipeHint.
  ///
  /// In tr, this message translates to:
  /// **'Örnekler arasında sağa veya sola kaydır'**
  String get exampleSwipeHint;

  /// No description provided for @legalSectionTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yasal ve Gizlilik'**
  String get legalSectionTitle;

  /// No description provided for @legalPrivacyPolicyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Gizlilik Politikası'**
  String get legalPrivacyPolicyTitle;

  /// No description provided for @legalTermsOfUseTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kullanım Koşulları'**
  String get legalTermsOfUseTitle;

  /// No description provided for @legalKvkkTitle.
  ///
  /// In tr, this message translates to:
  /// **'KVKK Aydınlatma Metni'**
  String get legalKvkkTitle;

  /// No description provided for @legalOpenWebVersion.
  ///
  /// In tr, this message translates to:
  /// **'Web sayfasında aç'**
  String get legalOpenWebVersion;

  /// No description provided for @subscriptionAutoRenewNote.
  ///
  /// In tr, this message translates to:
  /// **'Abonelik, dönem bitiminden en az 24 saat önce iptal edilmediği sürece seçilen plan üzerinden otomatik yenilenir. Mağaza hesap ayarlarından istediğin zaman iptal edebilirsin.'**
  String get subscriptionAutoRenewNote;

  /// No description provided for @paywallSubscribeButton.
  ///
  /// In tr, this message translates to:
  /// **'Premium\'a Geç'**
  String get paywallSubscribeButton;

  /// No description provided for @paywallPriceUnavailableNote.
  ///
  /// In tr, this message translates to:
  /// **'Mağaza bağlantısı kurulamadı. Lütfen daha sonra tekrar dene.'**
  String get paywallPriceUnavailableNote;

  /// No description provided for @errorAccountDeleteFailed.
  ///
  /// In tr, this message translates to:
  /// **'Hesap silinemedi. İnternet bağlantını kontrol edip tekrar dene.'**
  String get errorAccountDeleteFailed;

  /// No description provided for @errorResetProgressFailed.
  ///
  /// In tr, this message translates to:
  /// **'İlerleme sıfırlanamadı. Tekrar dene.'**
  String get errorResetProgressFailed;

  /// No description provided for @reminderNotificationTitle.
  ///
  /// In tr, this message translates to:
  /// **'Dillia'**
  String get reminderNotificationTitle;

  /// No description provided for @reminderNotificationBody.
  ///
  /// In tr, this message translates to:
  /// **'Bugünkü kelimelerin ve tekrarların seni bekliyor.'**
  String get reminderNotificationBody;

  /// No description provided for @profileReminderToggleLabel.
  ///
  /// In tr, this message translates to:
  /// **'Günlük hatırlatma bildirimi'**
  String get profileReminderToggleLabel;

  /// No description provided for @accountActionInProgress.
  ///
  /// In tr, this message translates to:
  /// **'İşlem yapılıyor...'**
  String get accountActionInProgress;

  /// No description provided for @onboardingUnlimitedInfo.
  ///
  /// In tr, this message translates to:
  /// **'Kendi hızında, sınırsız öğren.\nİnternetsiz, telefonunda.'**
  String get onboardingUnlimitedInfo;

  /// No description provided for @reminderPermissionDeniedBanner.
  ///
  /// In tr, this message translates to:
  /// **'Bildirim izni kapalı. Hatırlatmaların gelmesi için uygulama ayarlarından bildirimlere izin ver.'**
  String get reminderPermissionDeniedBanner;

  /// No description provided for @reminderScheduledNotice.
  ///
  /// In tr, this message translates to:
  /// **'Günlük hatırlatma {time} için kuruldu.'**
  String reminderScheduledNotice(String time);

  /// No description provided for @reminderTestButton.
  ///
  /// In tr, this message translates to:
  /// **'Bildirimi test et'**
  String get reminderTestButton;

  /// No description provided for @reminderTestSentNotice.
  ///
  /// In tr, this message translates to:
  /// **'Test bildirimi gönderildi.'**
  String get reminderTestSentNotice;

  /// No description provided for @supportDilliaFreeBody.
  ///
  /// In tr, this message translates to:
  /// **'Dillia\'yı beğendiysen mağazada değerlendirerek veya arkadaşlarınla paylaşarak bize destek olabilirsin.'**
  String get supportDilliaFreeBody;

  /// No description provided for @onboardingStepCounter.
  ///
  /// In tr, this message translates to:
  /// **'Adım {current} / {total}'**
  String onboardingStepCounter(int current, int total);

  /// No description provided for @onboardingLevelTitle.
  ///
  /// In tr, this message translates to:
  /// **'İngilizce seviyen nedir?'**
  String get onboardingLevelTitle;

  /// No description provided for @onboardingLevelBody.
  ///
  /// In tr, this message translates to:
  /// **'Kelime önerilerini seviyene uygun hazırlayalım. İstediğin zaman ayarlardan değiştirebilirsin.'**
  String get onboardingLevelBody;

  /// No description provided for @onboardingLevelA1Title.
  ///
  /// In tr, this message translates to:
  /// **'A1 · Başlangıç'**
  String get onboardingLevelA1Title;

  /// No description provided for @onboardingLevelA1Desc.
  ///
  /// In tr, this message translates to:
  /// **'Temel günlük kelimelerle sıfırdan veya en baştan başla.'**
  String get onboardingLevelA1Desc;

  /// No description provided for @onboardingLevelA2Title.
  ///
  /// In tr, this message translates to:
  /// **'A2 · Temel'**
  String get onboardingLevelA2Title;

  /// No description provided for @onboardingLevelA2Desc.
  ///
  /// In tr, this message translates to:
  /// **'Basit ifadeleri biliyorum, günlük kelime haznemi büyütmek istiyorum.'**
  String get onboardingLevelA2Desc;

  /// No description provided for @onboardingLevelB1Title.
  ///
  /// In tr, this message translates to:
  /// **'B1 · Orta'**
  String get onboardingLevelB1Title;

  /// No description provided for @onboardingLevelB1Desc.
  ///
  /// In tr, this message translates to:
  /// **'Günlük konuşmaları anlıyorum, daha akıcı ifade kurmak istiyorum.'**
  String get onboardingLevelB1Desc;

  /// No description provided for @onboardingLevelB2Title.
  ///
  /// In tr, this message translates to:
  /// **'B2 · İyi (Üst Orta)'**
  String get onboardingLevelB2Title;

  /// No description provided for @onboardingLevelB2Desc.
  ///
  /// In tr, this message translates to:
  /// **'İleri düzey, akademik ve iş hayatı kelimelerinde ustalaşmak istiyorum.'**
  String get onboardingLevelB2Desc;

  /// No description provided for @onboardingLevelAllTitle.
  ///
  /// In tr, this message translates to:
  /// **'Tümü · Karışık'**
  String get onboardingLevelAllTitle;

  /// No description provided for @onboardingLevelAllDesc.
  ///
  /// In tr, this message translates to:
  /// **'Seviye sınırı olmadan tüm kelimeleri sırayla gör.'**
  String get onboardingLevelAllDesc;

  /// No description provided for @onboardingGoalTitle.
  ///
  /// In tr, this message translates to:
  /// **'Günlük hedefin kaç kelime?'**
  String get onboardingGoalTitle;

  /// No description provided for @onboardingGoalBody.
  ///
  /// In tr, this message translates to:
  /// **'Düzenli bir tempo belirle. Seçimin ayarlara kaydedilir ve istediğin an güncellenebilir.'**
  String get onboardingGoalBody;

  /// No description provided for @onboardingGoalPreset5Title.
  ///
  /// In tr, this message translates to:
  /// **'5 kelime / gün'**
  String get onboardingGoalPreset5Title;

  /// No description provided for @onboardingGoalPreset5Desc.
  ///
  /// In tr, this message translates to:
  /// **'Hafif tempo · Günde ~3 dk'**
  String get onboardingGoalPreset5Desc;

  /// No description provided for @onboardingGoalPreset10Title.
  ///
  /// In tr, this message translates to:
  /// **'10 kelime / gün'**
  String get onboardingGoalPreset10Title;

  /// No description provided for @onboardingGoalPreset10Desc.
  ///
  /// In tr, this message translates to:
  /// **'Düzenli tempo · Günde ~5 dk'**
  String get onboardingGoalPreset10Desc;

  /// No description provided for @onboardingGoalPreset15Title.
  ///
  /// In tr, this message translates to:
  /// **'15 kelime / gün'**
  String get onboardingGoalPreset15Title;

  /// No description provided for @onboardingGoalPreset15Desc.
  ///
  /// In tr, this message translates to:
  /// **'Kararlı tempo · Günde ~8 dk'**
  String get onboardingGoalPreset15Desc;

  /// No description provided for @onboardingGoalPreset20Title.
  ///
  /// In tr, this message translates to:
  /// **'20 kelime / gün'**
  String get onboardingGoalPreset20Title;

  /// No description provided for @onboardingGoalPreset20Desc.
  ///
  /// In tr, this message translates to:
  /// **'Yoğun tempo · Günde ~10 dk'**
  String get onboardingGoalPreset20Desc;

  /// No description provided for @onboardingGoalPreset30Title.
  ///
  /// In tr, this message translates to:
  /// **'30 kelime / gün'**
  String get onboardingGoalPreset30Title;

  /// No description provided for @onboardingGoalPreset30Desc.
  ///
  /// In tr, this message translates to:
  /// **'Hızlı ilerleme · Günde ~15 dk'**
  String get onboardingGoalPreset30Desc;

  /// No description provided for @onboardingGoalRecommendedBadge.
  ///
  /// In tr, this message translates to:
  /// **'Önerilen'**
  String get onboardingGoalRecommendedBadge;

  /// No description provided for @onboardingGoalCustomLabel.
  ///
  /// In tr, this message translates to:
  /// **'Özel günlük kelime sayısı'**
  String get onboardingGoalCustomLabel;

  /// No description provided for @onboardingPrefsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Çalışma tercihlerin'**
  String get onboardingPrefsTitle;

  /// No description provided for @onboardingPrefsBody.
  ///
  /// In tr, this message translates to:
  /// **'Oturum kelime sayısını, ses ve görünüm tercihlerini kendine göre belirle.'**
  String get onboardingPrefsBody;

  /// No description provided for @onboardingPrefsSoundSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Telaffuz seslendirmesi ve geri bildirim sesleri'**
  String get onboardingPrefsSoundSubtitle;

  /// No description provided for @onboardingPrefsSavedHint.
  ///
  /// In tr, this message translates to:
  /// **'Seçtiğin tüm bilgiler Profil ve Ayarlar bölümüne kaydedilir.'**
  String get onboardingPrefsSavedHint;

  /// No description provided for @onboardingStartWithoutAccount.
  ///
  /// In tr, this message translates to:
  /// **'Şimdi değil, hemen başla'**
  String get onboardingStartWithoutAccount;

  /// No description provided for @profileRerunOnboardingTitle.
  ///
  /// In tr, this message translates to:
  /// **'Başlangıç tercihleri (Onboarding)'**
  String get profileRerunOnboardingTitle;

  /// No description provided for @fieldNoteOptional.
  ///
  /// In tr, this message translates to:
  /// **'Not (isteğe bağlı)'**
  String get fieldNoteOptional;

  /// No description provided for @fieldNoteHint.
  ///
  /// In tr, this message translates to:
  /// **'İpucu, eş anlamlı veya hatırlatıcı not...'**
  String get fieldNoteHint;

  /// No description provided for @wordNoteSectionTitle.
  ///
  /// In tr, this message translates to:
  /// **'Not'**
  String get wordNoteSectionTitle;

  /// No description provided for @validationNoteTooLong.
  ///
  /// In tr, this message translates to:
  /// **'Not en fazla {max} karakter olabilir.'**
  String validationNoteTooLong(int max);

  /// No description provided for @validationDuplicateWord.
  ///
  /// In tr, this message translates to:
  /// **'\"{word}\" kelimesi zaten ekli ({listName}).'**
  String validationDuplicateWord(String word, String listName);

  /// No description provided for @validationDuplicateWordSimple.
  ///
  /// In tr, this message translates to:
  /// **'\"{word}\" kelimesi zaten ekli.'**
  String validationDuplicateWordSimple(String word);

  /// No description provided for @addWordDbSuggestionsHeader.
  ///
  /// In tr, this message translates to:
  /// **'Veritabanı önerileri'**
  String get addWordDbSuggestionsHeader;

  /// No description provided for @addWordSuggestionAppliedNotice.
  ///
  /// In tr, this message translates to:
  /// **'Veritabanından dolduruldu'**
  String get addWordSuggestionAppliedNotice;

  /// No description provided for @wordAddedRichTitle.
  ///
  /// In tr, this message translates to:
  /// **'\"{word}\" eklendi'**
  String wordAddedRichTitle(String word);

  /// No description provided for @wordAddedRichSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'{meaning} · {listName}'**
  String wordAddedRichSubtitle(String meaning, String listName);

  /// No description provided for @wordAddedViewListAction.
  ///
  /// In tr, this message translates to:
  /// **'Listeyi gör'**
  String get wordAddedViewListAction;

  /// No description provided for @markDifficultTooltip.
  ///
  /// In tr, this message translates to:
  /// **'Zorlanılanlara ekle'**
  String get markDifficultTooltip;

  /// No description provided for @unmarkDifficultTooltip.
  ///
  /// In tr, this message translates to:
  /// **'Zorlanılanlardan çıkar'**
  String get unmarkDifficultTooltip;

  /// No description provided for @markedDifficultNotice.
  ///
  /// In tr, this message translates to:
  /// **'\"{word}\" zorlanılanlara eklendi.'**
  String markedDifficultNotice(String word);

  /// No description provided for @unmarkedDifficultNotice.
  ///
  /// In tr, this message translates to:
  /// **'\"{word}\" zorlanılanlardan çıkarıldı.'**
  String unmarkedDifficultNotice(String word);

  /// No description provided for @difficultWordsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Zorlanılan kelimeler'**
  String get difficultWordsTitle;

  /// No description provided for @difficultWordsSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'{count} kelime işaretli · tekrar çalış'**
  String difficultWordsSubtitle(int count);

  /// No description provided for @difficultWordsEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz zorlanılan kelime yok'**
  String get difficultWordsEmptyTitle;

  /// No description provided for @difficultWordsEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'Egzersizlerde veya kelime listelerinde zorlandığın kelimeleri yer imi ikonuyla işaretleyip buradan istediğin zaman tekrar çalışabilirsin.'**
  String get difficultWordsEmptyBody;

  /// No description provided for @studyDifficultWordsButton.
  ///
  /// In tr, this message translates to:
  /// **'Zorlanılanları çalış ({count})'**
  String studyDifficultWordsButton(int count);

  /// No description provided for @difficultFilterLabel.
  ///
  /// In tr, this message translates to:
  /// **'Zorlanılan'**
  String get difficultFilterLabel;

  /// No description provided for @deleteLearnedSystemWordConfirmTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kelimeyi silmek istiyor musun?'**
  String get deleteLearnedSystemWordConfirmTitle;

  /// No description provided for @deleteLearnedSystemWordConfirmBody.
  ///
  /// In tr, this message translates to:
  /// **'\"{word}\" öğrenilen kelimelerinden ve tekrar takviminden kaldırılacak.'**
  String deleteLearnedSystemWordConfirmBody(String word);

  /// No description provided for @wordDeletedNotice.
  ///
  /// In tr, this message translates to:
  /// **'\"{word}\" silindi.'**
  String wordDeletedNotice(String word);

  /// No description provided for @reviewFoldersTitle.
  ///
  /// In tr, this message translates to:
  /// **'Biriken tekrarlar'**
  String get reviewFoldersTitle;

  /// No description provided for @reviewFoldersButton.
  ///
  /// In tr, this message translates to:
  /// **'Klasörler'**
  String get reviewFoldersButton;

  /// No description provided for @reviewFoldersHeroSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'{total} tekrar birikti · klasör seçip çalış'**
  String reviewFoldersHeroSubtitle(int total);

  /// No description provided for @reviewFoldersTabBatches.
  ///
  /// In tr, this message translates to:
  /// **'Paketler'**
  String get reviewFoldersTabBatches;

  /// No description provided for @reviewFoldersTabTopics.
  ///
  /// In tr, this message translates to:
  /// **'Konular'**
  String get reviewFoldersTabTopics;

  /// No description provided for @reviewFoldersTabStage.
  ///
  /// In tr, this message translates to:
  /// **'Durum'**
  String get reviewFoldersTabStage;

  /// No description provided for @reviewFoldersTabCustom.
  ///
  /// In tr, this message translates to:
  /// **'Özel'**
  String get reviewFoldersTabCustom;

  /// No description provided for @reviewFolderBatchName.
  ///
  /// In tr, this message translates to:
  /// **'{index}. Tekrar Klasörü'**
  String reviewFolderBatchName(int index);

  /// No description provided for @reviewFolderOverdueTitle.
  ///
  /// In tr, this message translates to:
  /// **'Gecikmiş tekrarlar'**
  String get reviewFolderOverdueTitle;

  /// No description provided for @reviewFolderTodayDueTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bugün gelen tekrarlar'**
  String get reviewFolderTodayDueTitle;

  /// No description provided for @reviewFolderDifficultDueTitle.
  ///
  /// In tr, this message translates to:
  /// **'Zorlanılan tekrarlar'**
  String get reviewFolderDifficultDueTitle;

  /// No description provided for @reviewFolderGeneralTopic.
  ///
  /// In tr, this message translates to:
  /// **'Genel'**
  String get reviewFolderGeneralTopic;

  /// No description provided for @reviewFolderStartFirstButton.
  ///
  /// In tr, this message translates to:
  /// **'İlk klasörden başla ({count})'**
  String reviewFolderStartFirstButton(int count);

  /// No description provided for @reviewFolderCreateCustomButton.
  ///
  /// In tr, this message translates to:
  /// **'+ Özel klasör oluştur'**
  String get reviewFolderCreateCustomButton;

  /// No description provided for @reviewFolderCustomNameHint.
  ///
  /// In tr, this message translates to:
  /// **'Klasör adı (ör. Sınav Öncesi)'**
  String get reviewFolderCustomNameHint;

  /// No description provided for @reviewFolderSelectWordsLabel.
  ///
  /// In tr, this message translates to:
  /// **'Klasöre eklenecek tekrarları seç'**
  String get reviewFolderSelectWordsLabel;

  /// No description provided for @reviewFolderCustomEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Biriken kelimeleri kendi özel klasörlerine ayırıp istediğin sırayla çalışabilirsin.'**
  String get reviewFolderCustomEmpty;

  /// No description provided for @reviewFolderStudyAction.
  ///
  /// In tr, this message translates to:
  /// **'Çalış'**
  String get reviewFolderStudyAction;

  /// No description provided for @exerciseSettingsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Egzersiz ayarları'**
  String get exerciseSettingsTitle;

  /// No description provided for @exerciseSettingsTooltip.
  ///
  /// In tr, this message translates to:
  /// **'Ayarlar'**
  String get exerciseSettingsTooltip;

  /// No description provided for @exerciseOpenFullSettings.
  ///
  /// In tr, this message translates to:
  /// **'Tüm ayarları aç'**
  String get exerciseOpenFullSettings;

  /// No description provided for @feedbackCategorySuggestion.
  ///
  /// In tr, this message translates to:
  /// **'Öneri'**
  String get feedbackCategorySuggestion;

  /// No description provided for @feedbackCategoryBug.
  ///
  /// In tr, this message translates to:
  /// **'Hata bildirimi'**
  String get feedbackCategoryBug;

  /// No description provided for @feedbackCategoryContent.
  ///
  /// In tr, this message translates to:
  /// **'İçerik / Kelime'**
  String get feedbackCategoryContent;

  /// No description provided for @feedbackSendViaEmailButton.
  ///
  /// In tr, this message translates to:
  /// **'E-posta ile gönder'**
  String get feedbackSendViaEmailButton;

  /// No description provided for @feedbackEmptyWarning.
  ///
  /// In tr, this message translates to:
  /// **'Lütfen göndermeden önce mesajını yaz.'**
  String get feedbackEmptyWarning;

  /// No description provided for @feedbackEmailFallbackNotice.
  ///
  /// In tr, this message translates to:
  /// **'Önerin kaydedildi ve e-posta uygulaması açıldı.'**
  String get feedbackEmailFallbackNotice;

  /// No description provided for @feedbackQueuedOfflineNotice.
  ///
  /// In tr, this message translates to:
  /// **'İnternet gelince gönderilecek.'**
  String get feedbackQueuedOfflineNotice;

  /// No description provided for @addOrEditNoteTooltip.
  ///
  /// In tr, this message translates to:
  /// **'Not ekle / düzenle'**
  String get addOrEditNoteTooltip;

  /// No description provided for @wordNoteSheetTitle.
  ///
  /// In tr, this message translates to:
  /// **'\"{word}\" için not'**
  String wordNoteSheetTitle(String word);

  /// No description provided for @wordNoteSavedNotice.
  ///
  /// In tr, this message translates to:
  /// **'Not kaydedildi.'**
  String get wordNoteSavedNotice;

  /// No description provided for @wordNoteRemovedNotice.
  ///
  /// In tr, this message translates to:
  /// **'Not kaldırıldı.'**
  String get wordNoteRemovedNotice;

  /// No description provided for @addWordAlreadyAddedBadge.
  ///
  /// In tr, this message translates to:
  /// **'Zaten ekli'**
  String get addWordAlreadyAddedBadge;

  /// No description provided for @datePickerSheetTitle.
  ///
  /// In tr, this message translates to:
  /// **'Tarih seç'**
  String get datePickerSheetTitle;

  /// No description provided for @datePickerSelectButton.
  ///
  /// In tr, this message translates to:
  /// **'Tarih'**
  String get datePickerSelectButton;

  /// No description provided for @datePickerWordCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} kelime'**
  String datePickerWordCount(int count);

  /// No description provided for @digitalTimeDoneAction.
  ///
  /// In tr, this message translates to:
  /// **'Tamam'**
  String get digitalTimeDoneAction;

  /// No description provided for @dateFilterLast7Days.
  ///
  /// In tr, this message translates to:
  /// **'Son 7 gün'**
  String get dateFilterLast7Days;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
