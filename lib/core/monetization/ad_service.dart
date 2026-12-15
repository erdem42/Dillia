import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// AdMob ödüllü reklam + Google UMP onay servisi (spec bölüm 11, 19, 20, P14).
///
/// - Google'ın resmi test reklam birimi kimliklerini kullanır.
/// - Reklam yüklenemezse düğme gizlenir, kullanıcıya hata gösterilmez.
abstract interface class RewardedAdService {
  Future<void> requestConsentIfNeeded();
  Future<bool> loadRewardedAd();
  bool get isReady;
  Future<bool> showRewardedAd();
}

class AdMobRewardedAdService implements RewardedAdService {
  /// Google'ın resmi herkese açık test ödüllü reklam birimi kimlikleri.
  static String get testRewardedAdUnitId {
    if (!kIsWeb && Platform.isIOS) {
      return 'ca-app-pub-3940256099942544/1712485313';
    }
    return 'ca-app-pub-3940256099942544/5224354917';
  }

  RewardedAd? _ad;

  @override
  bool get isReady => _ad != null;

  @override
  Future<void> requestConsentIfNeeded() async {
    final completer = Completer<void>();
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
    await completer.future;
  }

  @override
  Future<bool> loadRewardedAd() async {
    final completer = Completer<bool>();
    await RewardedAd.load(
      adUnitId: testRewardedAdUnitId,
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
    return completer.future;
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
    await ad.show(
      onUserEarnedReward: (_, _) => rewarded = true,
    );
    return completer.future;
  }
}
