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
  /// **'Atla'**
  String get exerciseSpeakSkip;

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

  /// No description provided for @sessionRoundProgress.
  ///
  /// In tr, this message translates to:
  /// **'Tur {round} · {current} / {total}'**
  String sessionRoundProgress(int round, int current, int total);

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

  /// No description provided for @sessionSummaryFinish.
  ///
  /// In tr, this message translates to:
  /// **'Bitir'**
  String get sessionSummaryFinish;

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
