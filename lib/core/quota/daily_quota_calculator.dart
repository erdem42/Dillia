import 'dart:math' as math;

import '../config/app_config.dart';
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

/// Günlük hak hesap sonucu.
class DailyQuotaStatus {
  const DailyQuotaStatus({
    required this.effectiveDay,
    required this.updatedMaxSeenDay,
    required this.isPremium,
    required this.totalAllowance,
    required this.usedToday,
    required this.adRewardsToday,
    required this.remaining,
    required this.canWatchAd,
  });

  final LocalDay effectiveDay;
  final LocalDay updatedMaxSeenDay;
  final bool isPremium;
  final int totalAllowance;
  final int usedToday;
  final int adRewardsToday;

  /// Ücretsiz kullanıcıda kalan hak (0+). Premium kullanıcıda sınırsızdır.
  final int remaining;
  final bool canWatchAd;

  /// Kelime seçme ekranındaki "kalan hak − kuyruktaki kelime" hesabı (bölüm 3).
  int availableAfterQueue(int queuedCount) {
    if (isPremium) return remaining;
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
      final diff = deviceLocalDay.differenceInDays(serverLocalDay).abs();
      if (diff > config.sunucuZamaniFarkEsigiGun) {
        // Spec bölüm 17 & 21: fark 1 günden büyükse sunucu günü esas alınır.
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

  /// Verilen gün ve olay listesinden günlük hak durumunu hesaplar.
  /// İki cihazdan gelen olaylar `olayId` üzerinden tekilleştirilir.
  DailyQuotaStatus calculate({
    required LocalDay deviceLocalDay,
    required LocalDay? maxSeenDay,
    LocalDay? serverLocalDay,
    required Iterable<QuotaEvent> events,
    required bool isPremium,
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

    final cappedAds = math.min(adRewardsToday, config.gunlukReklamSiniri);
    final totalAllowance = config.gunlukYeniKelimeHakki +
        (cappedAds * config.reklamBonusKelime);
    final remaining = math.max(0, totalAllowance - usedToday);

    return DailyQuotaStatus(
      effectiveDay: dayResult.effectiveDay,
      updatedMaxSeenDay: dayResult.updatedMaxSeenDay,
      isPremium: isPremium,
      totalAllowance: totalAllowance,
      usedToday: usedToday,
      adRewardsToday: cappedAds,
      remaining: remaining,
      canWatchAd: !isPremium && cappedAds < config.gunlukReklamSiniri,
    );
  }
}
