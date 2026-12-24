import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/entitlements/entitlements_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';

/// Kilitli özellikler ve günlük yeni kelime sınırı dolduğunda açılan
/// yer tutucu (placeholder) Paywall ekranı.
class PaywallScreen extends ConsumerWidget {
  const PaywallScreen({
    super.key,
    this.lockedFeatureName,
    this.dailyLimitReached,
  });

  final String? lockedFeatureName;
  final int? dailyLimitReached;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final entitlements = ref.watch(entitlementsProvider);

    return Scaffold(
      key: const Key('screen_paywall'),
      appBar: AppBar(
        leading: IconButton(
          key: const Key('paywall_close_icon_button'),
          onPressed: () => Navigator.of(context).pop(false),
          icon: const Icon(Icons.close),
        ),
        title: Text(
          l10n.paywallTitle,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight:
                      (constraints.maxHeight - 40).clamp(0.0, double.infinity),
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Spacer(),
                      Center(
                        child: Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                            border:
                                Border.all(color: AppColors.accent, width: 2),
                          ),
                          child: Icon(
                            Icons.workspace_premium_rounded,
                            size: 38,
                            color: AppColors.accentLight,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        dailyLimitReached != null
                            ? l10n.paywallDailyLimitReached(dailyLimitReached!)
                            : l10n.paywallPlaceholderHeading,
                        textAlign: TextAlign.center,
                        style:
                            Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                      ),
                      if (lockedFeatureName != null &&
                          lockedFeatureName!.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.card,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.divider),
                            ),
                            child: Text(
                              l10n.paywallLockedFeatureLabel(
                                lockedFeatureName!,
                              ),
                              style: TextStyle(
                                color: AppColors.accentLight,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Text(
                        l10n.paywallPlaceholderBody,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 14.5,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            children: [
                              _EntitlementRow(
                                label: l10n.featureDailyNewWords,
                                unlocked: entitlements.hasUnlimitedDailyNewWords,
                              ),
                              const SizedBox(height: 8),
                              _EntitlementRow(
                                label: l10n.featurePhotoExtraction,
                                unlocked: entitlements.photoExtraction,
                              ),
                              const SizedBox(height: 8),
                              _EntitlementRow(
                                label: l10n.featureSeriesPacks,
                                unlocked: entitlements.seriesPacks,
                              ),
                              const SizedBox(height: 8),
                              _EntitlementRow(
                                label: l10n.featureAdsRemoved,
                                unlocked: entitlements.adsRemoved,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(height: 14),
                      FilledButton(
                        key: const Key('paywall_mock_unlock_button'),
                        onPressed: () async {
                          await ref
                              .read(entitlementStatusSourceProvider)
                              .setSubscriptionActive(true);
                          if (context.mounted) Navigator.of(context).pop(true);
                        },
                        child: Text(l10n.paywallMockUnlockButton),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        key: const Key('paywall_later_button'),
                        onPressed: () => Navigator.of(context).pop(false),
                        child: Text(
                          l10n.paywallCloseButton,
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _EntitlementRow extends StatelessWidget {
  const _EntitlementRow({
    required this.label,
    required this.unlocked,
  });

  final String label;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          unlocked ? Icons.check_circle_rounded : Icons.lock_outline_rounded,
          size: 20,
          color: unlocked ? AppColors.correct : AppColors.accentLight,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
