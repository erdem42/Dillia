import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../config/app_environment.dart';

/// AdMob ödüllü reklam + Google UMP onay servisi (spec bölüm 11, 19, 20, P14).
///
/// - `prod` ortamında yalnızca yapılandırılmış gerçek reklam birimi kullanılır;
///   tanımsızsa test reklamı gösterilmez, düğme gizlenir.
/// - `dev` / `staging` ortamlarında yapılandırma yoksa Google resmi test
///   kimliklerine düşer.
/// - Reklam veya UMP yanıt vermezse zaman aşımıyla güvenli şekilde `false` döner.
abstract interface class RewardedAdService {
  Future<void> initializeSdk();
  Future<void> requestConsentIfNeeded();
  Future<bool> loadRewardedAd();
  bool get isReady;
  Future<bool> showRewardedAd();
}

class AdMobRewardedAdService implements RewardedAdService {
  AdMobRewardedAdService({
    AppEnvironment? environment,
    this.loadTimeout = const Duration(seconds: 10),
  }) : _env = environment ?? AppEnvironment.fromDartDefines();

  final AppEnvironment _env;
  final Duration loadTimeout;

  RewardedAd? _ad;
  bool _sdkInitialized = false;

  @override
  bool get isReady => _ad != null;

  @override
  Future<void> initializeSdk() async {
    if (_sdkInitialized) return;
    if (_env.activeRewardedAdUnitId == null) return;
    try {
      await MobileAds.instance.initialize().timeout(loadTimeout);
      _sdkInitialized = true;
    } catch (_) {
      // Masaüstü / çevrimdışı ortamda sessiz kalır (spec bölüm 19).
    }
  }

  @override
  Future<void> requestConsentIfNeeded() async {
    if (_env.activeRewardedAdUnitId == null) return;
    await initializeSdk();
    final completer = Completer<void>();
    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () {
          ConsentForm.loadAndShowConsentFormIfRequired((_) {
            if (!completer.isCompleted) completer.complete();
          });
        },
        (_) {
          if (!completer.isCompleted) completer.complete();
        },
      );
      await completer.future.timeout(loadTimeout, onTimeout: () {});
    } catch (_) {
      if (!completer.isCompleted) completer.complete();
    }
  }

  @override
  Future<bool> loadRewardedAd() async {
    final unitId = _env.activeRewardedAdUnitId;
    if (unitId == null || unitId.isEmpty) return false;

    await initializeSdk();
    final completer = Completer<bool>();
    try {
      await RewardedAd.load(
        adUnitId: unitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            _ad = ad;
            if (!completer.isCompleted) completer.complete(true);
          },
          onAdFailedToLoad: (_) {
            _ad = null;
            if (!completer.isCompleted) completer.complete(false);
          },
        ),
      );
      return await completer.future.timeout(
        loadTimeout,
        onTimeout: () {
          _ad?.dispose();
          _ad = null;
          return false;
        },
      );
    } catch (_) {
      _ad = null;
      return false;
    }
  }

  @override
  Future<bool> showRewardedAd() async {
    final ad = _ad;
    if (ad == null) return false;
    _ad = null;

    var rewarded = false;
    final completer = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!completer.isCompleted) completer.complete(rewarded);
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        if (!completer.isCompleted) completer.complete(false);
      },
    );
    try {
      await ad.show(
        onUserEarnedReward: (_, _) => rewarded = true,
      );
      return await completer.future;
    } catch (_) {
      ad.dispose();
      return false;
    }
  }
}
