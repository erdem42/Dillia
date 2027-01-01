import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum BuildEnvironment {
  dev('dev'),
  staging('staging'),
  prod('prod');

  const BuildEnvironment(this.value);
  final String value;

  static BuildEnvironment parse(String raw) {
    return switch (raw.trim().toLowerCase()) {
      'prod' || 'production' => BuildEnvironment.prod,
      'staging' || 'stage' => BuildEnvironment.staging,
      'dev' || 'development' => BuildEnvironment.dev,
      _ => kReleaseMode ? BuildEnvironment.prod : BuildEnvironment.dev,
    };
  }
}

/// Derleme zamanı (`--dart-define`) ve çalışma zamanı ortam yapılandırması.
///
/// Gizli sunucu anahtarları burada veya uygulamada ASLA tutulmaz;
/// yalnızca istemci tarafı açık SDK kimlikleri, uç noktalar ve yasal bağlantılar
/// ortam bazlı (`dev` / `staging` / `prod`) ayrıştırılır.
class AppEnvironment {
  const AppEnvironment({
    required this.environment,
    required this.r2BaseUrl,
    required this.revenueCatAndroidApiKey,
    required this.revenueCatIosApiKey,
    required this.admobRewardedAndroidId,
    required this.admobRewardedIosId,
    required this.privacyPolicyUrl,
    required this.termsOfUseUrl,
    this.kvkkUrl = 'https://dillia.web.app/kvkk',
    required this.accountDeletionWebUrl,
    required this.supportEmail,
    required this.storePackageId,
    required this.appStoreAppId,
    this.firebaseApiKey = '',
    this.firebaseAppId = '',
    this.firebaseMessagingSenderId = '',
    this.firebaseProjectId = '',
    this.firebaseStorageBucket = '',
    this.firebaseIosBundleId = '',
    this.googleClientId = '',
    this.googleServerClientId = '',
    this.appCheckDebugToken = '',
  });

  factory AppEnvironment.fromDartDefines() {
    const rawEnv = String.fromEnvironment('DILLIA_ENV');
    return AppEnvironment(
      environment: BuildEnvironment.parse(rawEnv),
      r2BaseUrl: const String.fromEnvironment(
        'DILLIA_R2_BASE_URL',
        defaultValue: 'https://dillia.yuksekstudio.workers.dev',
      ).trim(),
      revenueCatAndroidApiKey:
          const String.fromEnvironment('DILLIA_RC_ANDROID_API_KEY').trim(),
      revenueCatIosApiKey:
          const String.fromEnvironment('DILLIA_RC_IOS_API_KEY').trim(),
      admobRewardedAndroidId:
          const String.fromEnvironment('DILLIA_ADMOB_REWARDED_ANDROID_ID')
              .trim(),
      admobRewardedIosId:
          const String.fromEnvironment('DILLIA_ADMOB_REWARDED_IOS_ID').trim(),
      privacyPolicyUrl: const String.fromEnvironment(
        'DILLIA_PRIVACY_POLICY_URL',
        defaultValue: 'https://dillia.web.app/gizlilik',
      ),
      termsOfUseUrl: const String.fromEnvironment(
        'DILLIA_TERMS_URL',
        defaultValue: 'https://dillia.web.app/kullanim-kosullari',
      ),
      kvkkUrl: const String.fromEnvironment(
        'DILLIA_KVKK_URL',
        defaultValue: 'https://dillia.web.app/kvkk',
      ),
      accountDeletionWebUrl: const String.fromEnvironment(
        'DILLIA_ACCOUNT_DELETE_URL',
        defaultValue: 'https://dillia.web.app/hesap-sil',
      ),
      supportEmail: const String.fromEnvironment(
        'DILLIA_SUPPORT_EMAIL',
        defaultValue: 'yuksekstudio@gmail.com',
      ),
      storePackageId: const String.fromEnvironment(
        'DILLIA_STORE_PACKAGE_ID',
        defaultValue: 'com.dillia.app',
      ),
      appStoreAppId: const String.fromEnvironment('DILLIA_APP_STORE_ID').trim(),
      firebaseApiKey:
          const String.fromEnvironment('DILLIA_FIREBASE_API_KEY').trim(),
      firebaseAppId:
          const String.fromEnvironment('DILLIA_FIREBASE_APP_ID').trim(),
      firebaseMessagingSenderId: const String.fromEnvironment(
        'DILLIA_FIREBASE_MESSAGING_SENDER_ID',
      ).trim(),
      firebaseProjectId:
          const String.fromEnvironment('DILLIA_FIREBASE_PROJECT_ID').trim(),
      firebaseStorageBucket:
          const String.fromEnvironment('DILLIA_FIREBASE_STORAGE_BUCKET').trim(),
      firebaseIosBundleId: const String.fromEnvironment(
        'DILLIA_FIREBASE_IOS_BUNDLE_ID',
        defaultValue: 'com.dillia.app',
      ).trim(),
      googleClientId:
          const String.fromEnvironment('DILLIA_GOOGLE_CLIENT_ID').trim(),
      googleServerClientId:
          const String.fromEnvironment('DILLIA_GOOGLE_SERVER_CLIENT_ID').trim(),
      appCheckDebugToken:
          const String.fromEnvironment('DILLIA_APP_CHECK_DEBUG_TOKEN').trim(),
    );
  }

  /// Google'ın resmi herkese açık test ödüllü reklam birimi kimlikleri
  /// (yalnızca `dev`/`staging` ortamlarında yedek olarak kullanılır).
  static const String googleTestRewardedAndroid =
      'ca-app-pub-3940256099942544/5224354917';
  static const String googleTestRewardedIos =
      'ca-app-pub-3940256099942544/1712485313';

  final BuildEnvironment environment;
  final String r2BaseUrl;
  final String revenueCatAndroidApiKey;
  final String revenueCatIosApiKey;
  final String admobRewardedAndroidId;
  final String admobRewardedIosId;
  final String privacyPolicyUrl;
  final String termsOfUseUrl;
  final String kvkkUrl;
  final String accountDeletionWebUrl;
  final String supportEmail;
  final String storePackageId;
  final String appStoreAppId;

  final String firebaseApiKey;
  final String firebaseAppId;
  final String firebaseMessagingSenderId;
  final String firebaseProjectId;
  final String firebaseStorageBucket;
  final String firebaseIosBundleId;
  final String googleClientId;
  final String googleServerClientId;
  final String appCheckDebugToken;

  bool get isProduction => environment == BuildEnvironment.prod;

  /// Debug/geliştirme araçlarına (örn. mock abonelik anahtarı) izin var mı?
  /// Yayın sürümünde (`kReleaseMode`) kesinlikle `false` döner.
  bool get allowDebugMocks => kDebugMode && !kReleaseMode && !isProduction;

  String get activeRevenueCatApiKey {
    if (kIsWeb) return '';
    if (Platform.isIOS) return revenueCatIosApiKey;
    if (Platform.isAndroid) return revenueCatAndroidApiKey;
    return '';
  }

  bool get hasRevenueCatKey => activeRevenueCatApiKey.isNotEmpty;

  /// Aktif platform için ödüllü reklam birimi kimliği.
  /// - Üretim (`prod`) ortamında gerçek kimlik tanımlı değilse test reklamı
  ///   ASLA gösterilmez (`null` döner, reklam düğmesi gizlenir).
  /// - `dev` ve `staging` ortamlarında gerçek kimlik yoksa resmi test kimliği döner.
  String? get activeRewardedAdUnitId {
    if (kIsWeb) return null;
    final configured =
        Platform.isIOS ? admobRewardedIosId : admobRewardedAndroidId;
    if (configured.isNotEmpty) {
      if (isProduction &&
          (configured == googleTestRewardedAndroid ||
              configured == googleTestRewardedIos)) {
        return null;
      }
      return configured;
    }
    if (isProduction) return null;
    if (Platform.isIOS) return googleTestRewardedIos;
    if (Platform.isAndroid) return googleTestRewardedAndroid;
    return null;
  }

  /// `google-services.json` / `GoogleService-Info.plist` olmadan `--dart-define`
  /// üzerinden Firebase başlatılabilmesi için isteğe bağlı [FirebaseOptions].
  FirebaseOptions? get explicitFirebaseOptions {
    if (firebaseApiKey.isEmpty ||
        firebaseAppId.isEmpty ||
        firebaseMessagingSenderId.isEmpty ||
        firebaseProjectId.isEmpty) {
      return null;
    }
    return FirebaseOptions(
      apiKey: firebaseApiKey,
      appId: firebaseAppId,
      messagingSenderId: firebaseMessagingSenderId,
      projectId: firebaseProjectId,
      storageBucket:
          firebaseStorageBucket.isEmpty ? null : firebaseStorageBucket,
      iosBundleId: (!kIsWeb && Platform.isIOS && firebaseIosBundleId.isNotEmpty)
          ? firebaseIosBundleId
          : null,
    );
  }
}

final appEnvironmentProvider = Provider<AppEnvironment>(
  (ref) => AppEnvironment.fromDartDefines(),
);
