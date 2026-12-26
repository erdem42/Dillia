import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/entitlements/entitlements_provider.dart';
import '../../core/quota/local_day.dart';
import 'paywall_screen.dart';
import 'premium_screen.dart';
import 'quota_exhausted_screen.dart';

/// Kilitli bir özellik veya günlük yeni kelime sınırı dolduğunda
/// [PaywallScreen] ekranını açar.
/// Satın alma veya geri yükleme tamamlanırsa `true` döner.
Future<bool> openPaywall(
  BuildContext context, {
  String? lockedFeatureName,
  int? dailyLimitReached,
}) async {
  final unlocked = await Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(
      builder: (_) => PaywallScreen(
        lockedFeatureName: lockedFeatureName,
        dailyLimitReached: dailyLimitReached,
      ),
    ),
  );
  return unlocked == true;
}

/// RevenueCat üzerinden gerçek satın alma ve geri yükleme akışlı [PremiumScreen] açar.
Future<void> openPremiumFlow(BuildContext context, WidgetRef ref) async {
  final pricing =
      await ref.read(premiumServiceProvider).fetchOfferingsPricing();
  if (!context.mounted) return;

  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (ctx) => PremiumScreen(
        monthlyPriceOverride: pricing?.monthlyPrice,
        annualPriceOverride: pricing?.annualPrice,
        onPurchase: ({required annual}) async {
          final purchased = await ref
              .read(premiumServiceProvider)
              .purchase(annual: annual);
          if (purchased && ctx.mounted) {
            Navigator.of(ctx).pop();
          }
        },
        onRestore: () async {
          final restored = await ref.read(premiumServiceProvider).restore();
          if (restored && ctx.mounted) {
            Navigator.of(ctx).pop();
          }
        },
      ),
    ),
  );
}

/// Günlük hak dolduğunda ödüllü reklam (+5 hak, günde 1) ve Paywall kapısını açar.
Future<void> openQuotaExhaustedFlow(BuildContext context, WidgetRef ref) async {
  final config = ref.read(appConfigProvider);
  final entitlements = ref.read(entitlementsProvider);
  final quota = await ref.read(quotaRepositoryProvider).loadTodayStatus(
        nowLocal: DateTime.now(),
        entitlements: entitlements,
      );

  var adReady = false;
  if (quota.canWatchAd) {
    try {
      final adService = ref.read(rewardedAdServiceProvider);
      await adService.requestConsentIfNeeded();
      adReady = await adService.loadRewardedAd();
    } catch (_) {
      adReady = false;
    }
  }

  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (ctx) => QuotaExhaustedScreen(
        dailyQuota: quota.totalAllowance,
        adBonus: config.reklamBonusKelime,
        showAdButton: quota.canWatchAd && adReady,
        onWatchAd: quota.canWatchAd && adReady
            ? () async {
                final rewarded =
                    await ref.read(rewardedAdServiceProvider).showRewardedAd();
                if (rewarded) {
                  final now = DateTime.now();
                  await ref.read(reviewRepositoryProvider).recordAdReward(
                        cihazId: ref.read(deviceIdProvider),
                        cihazZamaniMs: now.toUtc().millisecondsSinceEpoch,
                        yerelGun: LocalDay.fromDateTime(now).iso,
                      );
                  if (ctx.mounted) Navigator.of(ctx).pop();
                }
              }
            : null,
        onGoPremium: () async {
          final unlocked = await openPaywall(
            ctx,
            dailyLimitReached: entitlements.dailyNewWords,
          );
          if (unlocked && ctx.mounted) {
            Navigator.of(ctx).pop();
          }
        },
        onContinueTomorrow: () => Navigator.of(ctx).pop(),
      ),
    ),
  );
}
