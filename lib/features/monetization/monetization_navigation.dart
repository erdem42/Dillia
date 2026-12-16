import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/quota/local_day.dart';
import 'premium_screen.dart';
import 'quota_exhausted_screen.dart';

/// RevenueCat üzerinden gerçek satın alma ve geri yükleme akışlı [PremiumScreen] açar.
Future<void> openPremiumFlow(BuildContext context, WidgetRef ref) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (ctx) => PremiumScreen(
        onPurchase: ({required annual}) async {
          final purchased = await ref
              .read(premiumServiceProvider)
              .purchase(annual: annual);
          if (purchased) {
            ref.invalidate(dailyQuotaProvider);
            if (ctx.mounted) Navigator.of(ctx).pop();
          }
        },
        onRestore: () async {
          final restored = await ref.read(premiumServiceProvider).restore();
          ref.invalidate(dailyQuotaProvider);
          if (restored && ctx.mounted) Navigator.of(ctx).pop();
        },
      ),
    ),
  );
}

/// Günlük hak dolduğunda ödüllü reklam (+5 hak, günde 1) ve Premium kapısını açar (P14).
Future<void> openQuotaExhaustedFlow(BuildContext context, WidgetRef ref) async {
  final config = ref.read(appConfigProvider);
  final quota = await ref.read(quotaRepositoryProvider).loadTodayStatus(
        nowLocal: DateTime.now(),
        isPremium: false,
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
                  ref.invalidate(dailyQuotaProvider);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                }
              }
            : null,
        onGoPremium: () async {
          await openPremiumFlow(ctx, ref);
          final updated = await ref.read(dailyQuotaProvider.future);
          if (updated.isPremium && ctx.mounted) {
            Navigator.of(ctx).pop();
          }
        },
        onContinueTomorrow: () => Navigator.of(ctx).pop(),
      ),
    ),
  );
}
