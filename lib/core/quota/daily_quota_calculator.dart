import 'dart:math' as math;

import '../config/app_config.dart';
import '../entitlements/entitlements.dart';
import '../repositories/review_repository.dart';
import 'local_day.dart';

/// Günlük hak hesabında kullanılan sade olay görünümü.
class QuotaEvent {
  const QuotaEvent({
    required this.olayId,
    required this.yerelGun,
    required this.tur,
  });

  final String olayId;
  final String yerelGun;
  final ReviewEventType tur;
}

/// Günlük hak hesap sonucu (sistem + kendi kelimelerim ortak sayacı).
class DailyQuotaStatus {
  const DailyQuotaStatus({
    required this.effectiveDay,
    required this.updatedMaxSeenDay,
    required this.dailyLimit,
    required this.totalAllowance,
    required this.usedToday,
    required this.adRewardsToday,
    required this.remaining,
    required this.canWatchAd,
  });

  final LocalDay effectiveDay;
  final LocalDay updatedMaxSeenDay;

  /// `Entitlements.dailyNewWords` değeri (`null` ise sınırsız).
  final int? dailyLimit;
  final int totalAllowance;
  final int usedToday;
  final int adRewardsToday;

  /// Kalan günlük yeni kelime hakkı. Sınırsız planda yüksek tavan döner.
  final int remaining;
  final bool canWatchAd;

  bool get hasUnlimitedNewWords => dailyLimit == null;

  bool get isDailyNewWordLocked => !hasUnlimitedNewWords && remaining <= 0;

  /// Kelime seçme ekranındaki "kalan hak − kuyruktaki kelime" hesabı.
  int availableAfterQueue(int queuedCount) {
    if (hasUnlimitedNewWords) return remaining;
    return math.max(0, remaining - queuedCount);
  }
}

/// Günlük hak ve zaman kuralları (spec bölüm 3, 11, 17, 21, 22).
///
/// - Hak tamamen `tekrar_olaylari`ndan hesaplanır (sistem + kendi ortak).
/// - Saat geri alınırsa yeni gün sayılmaz (`en_buyuk_yerel_gun` korunur).
/// - Saat ileri alınıp geri alınırsa ek hak oluşmaz.
/// - Sunucu zamanıyla fark > `sunucuZamaniFarkEsigiGun` (1 gün) ise
///   gün kuralı sunucu gününe göre kurulur.
/// - Hak birikmez; 10 gün kapalı kalsa da ertesi gün hak 5'tir.
class DailyQuotaCalculator {
  const DailyQuotaCalculator(this.config);

  final AppConfig config;

  /// Etkin takvim gününü ve saklanacak yeni `en_buyuk_yerel_gun` değerini çözer.
  ({LocalDay effectiveDay, LocalDay updatedMaxSeenDay}) resolveEffectiveDay({
    required LocalDay deviceLocalDay,
    required LocalDay? maxSeenDay,
    LocalDay? serverLocalDay,
  }) {
    if (serverLocalDay != null) {
      final deviceDiff = deviceLocalDay.differenceInDays(serverLocalDay).abs();
      final maxSeenDiff = maxSeenDay != null
          ? maxSeenDay.differenceInDays(serverLocalDay).abs()
          : 0;
      if (deviceDiff > config.sunucuZamaniFarkEsigiGun ||
          maxSeenDiff > config.sunucuZamaniFarkEsigiGun) {
        // Spec bölüm 17 & 21: fark 1 günden büyükse sunucu günü esas alınır;
        // ileri alınmış takılı en_buyuk_yerel_gun değeri de sunucu gününe onarılır.
        return (
          effectiveDay: serverLocalDay,
          updatedMaxSeenDay: serverLocalDay,
        );
      }
    }

    final effective = (maxSeenDay != null && deviceLocalDay < maxSeenDay)
        ? maxSeenDay
        : deviceLocalDay;
    return (effectiveDay: effective, updatedMaxSeenDay: effective);
  }

  /// Verilen gün ve olay listesinden günlük ortak yeni kelime hakkını hesaplar.
  /// Sistem kelimeleri ve kendi kelimelerim ortak tek sayaç (`usedToday`) kullanır.
  /// İki cihazdan gelen olaylar `olayId` üzerinden tekilleştirilir.
  DailyQuotaStatus calculate({
    required LocalDay deviceLocalDay,
    required LocalDay? maxSeenDay,
    LocalDay? serverLocalDay,
    required Iterable<QuotaEvent> events,
    required Entitlements entitlements,
  }) {
    final dayResult = resolveEffectiveDay(
      deviceLocalDay: deviceLocalDay,
      maxSeenDay: maxSeenDay,
      serverLocalDay: serverLocalDay,
    );
    final todayIso = dayResult.effectiveDay.iso;

    final seenIds = <String>{};
    var usedToday = 0;
    var adRewardsToday = 0;

    for (final e in events) {
      if (e.yerelGun != todayIso) continue;
      if (!seenIds.add(e.olayId)) continue;

      if (e.tur == ReviewEventType.ilkOgrenmeTamam) {
        usedToday++;
      } else if (e.tur == ReviewEventType.reklamOdulu) {
        adRewardsToday++;
      }
    }

    final dailyLimit = entitlements.dailyNewWords;
    if (dailyLimit == null) {
      return DailyQuotaStatus(
        effectiveDay: dayResult.effectiveDay,
        updatedMaxSeenDay: dayResult.updatedMaxSeenDay,
        dailyLimit: null,
        totalAllowance: 999999,
        usedToday: usedToday,
        adRewardsToday: 0,
        remaining: 999999,
        canWatchAd: false,
      );
    }

    final cappedAds = entitlements.adsRemoved
        ? 0
        : math.min(adRewardsToday, config.gunlukReklamSiniri);
    final totalAllowance = dailyLimit + (cappedAds * config.reklamBonusKelime);
    final remaining = math.max(0, totalAllowance - usedToday);

    return DailyQuotaStatus(
      effectiveDay: dayResult.effectiveDay,
      updatedMaxSeenDay: dayResult.updatedMaxSeenDay,
      dailyLimit: dailyLimit,
      totalAllowance: totalAllowance,
      usedToday: usedToday,
      adRewardsToday: cappedAds,
      remaining: remaining,
      canWatchAd: !entitlements.adsRemoved &&
          cappedAds < config.gunlukReklamSiniri,
    );
  }
}
