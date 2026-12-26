import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_environment.dart';
import '../../core/database/database_providers.dart';
import '../../core/entitlements/entitlements_provider.dart';
import '../../core/error/app_failure.dart';
import '../../core/monetization/premium_service.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../legal/legal_documents_screen.dart';

/// Kilitli özellikler ve günlük yeni kelime sınırı dolduğunda açılan
/// Dillia Premium satın alma ekranı.
///
/// - Canlı mağaza fiyatlarını (`RevenueCat Offerings`) yükler.
/// - Gerçek satın alma, satın alımları geri yükleme, otomatik yenileme
///   yasal bilgilendirmesi ve Gizlilik / Kullanım Koşulları bağlantılarını sunar.
/// - Sahte (mock) açma düğmesi YALNIZCA geliştirme (`dev` + `kDebugMode` ve
///   RevenueCat anahtarı tanımlı değilken) görünür; üretim / yayın sürümünde
///   kesinlikle derlenmez ve gösterilmez.
class PaywallScreen extends ConsumerStatefulWidget {
  const PaywallScreen({
    super.key,
    this.lockedFeatureName,
    this.dailyLimitReached,
  });

  final String? lockedFeatureName;
  final int? dailyLimitReached;

  @override
  ConsumerState<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends ConsumerState<PaywallScreen> {
  bool _annual = true;
  bool _busy = false;
  String? _errorText;
  PremiumOfferingsPricing? _pricing;

  @override
  void initState() {
    super.initState();
    _loadOfferings();
  }

  Future<void> _loadOfferings() async {
    final pricing =
        await ref.read(premiumServiceProvider).fetchOfferingsPricing();
    if (mounted && pricing != null) {
      setState(() => _pricing = pricing);
    }
  }

  Future<void> _handleSubscribe() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      final purchased =
          await ref.read(premiumServiceProvider).purchase(annual: _annual);
      if (purchased && mounted) {
        Navigator.of(context).pop(true);
      }
    } on AppFailure catch (e) {
      if (mounted) {
        setState(() => _errorText = e.userMessage(l10n) ?? l10n.errorPurchaseFailed);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorText = l10n.errorPurchaseFailed);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleRestore() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      final restored =
          await ref.read(entitlementStatusSourceProvider).restorePurchases();
      if (!mounted) return;
      if (restored) {
        Navigator.of(context).pop(true);
      } else {
        setState(() => _errorText = l10n.profileRestorePurchasesEmpty);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorText = l10n.errorPurchaseFailed);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final entitlements = ref.watch(entitlementsProvider);
    final env = ref.watch(appEnvironmentProvider);
    final showDebugMockButton = env.allowDebugMocks && !env.hasRevenueCatKey;

    final monthlyPrice =
        _pricing?.monthlyPrice ?? (env.isProduction ? '—' : l10n.premiumPlanMonthlyPrice);
    final annualPrice =
        _pricing?.annualPrice ?? (env.isProduction ? '—' : l10n.premiumPlanAnnualPrice);

    return Scaffold(
      key: const Key('screen_paywall'),
      appBar: AppBar(
        leading: IconButton(
          key: const Key('paywall_close_icon_button'),
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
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
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight:
                      (constraints.maxHeight - 24).clamp(0.0, double.infinity),
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                            border:
                                Border.all(color: AppColors.accent, width: 2),
                          ),
                          child: Icon(
                            Icons.workspace_premium_rounded,
                            size: 26,
                            color: AppColors.accentLight,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        widget.dailyLimitReached != null
                            ? l10n.paywallDailyLimitReached(
                                widget.dailyLimitReached!,
                              )
                            : l10n.paywallPlaceholderHeading,
                        textAlign: TextAlign.center,
                        style:
                            Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                      ),
                      if (widget.lockedFeatureName != null &&
                          widget.lockedFeatureName!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.card,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.divider),
                            ),
                            child: Text(
                              l10n.paywallLockedFeatureLabel(
                                widget.lockedFeatureName!,
                              ),
                              style: TextStyle(
                                color: AppColors.accentLight,
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        l10n.paywallPlaceholderBody,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Column(
                            children: [
                              _EntitlementRow(
                                label: l10n.featureDailyNewWords,
                                unlocked:
                                    entitlements.hasUnlimitedDailyNewWords,
                              ),
                              const SizedBox(height: 5),
                              _EntitlementRow(
                                label: l10n.featurePhotoExtraction,
                                unlocked: entitlements.photoExtraction,
                              ),
                              const SizedBox(height: 5),
                              _EntitlementRow(
                                label: l10n.featureSeriesPacks,
                                unlocked: entitlements.seriesPacks,
                              ),
                              const SizedBox(height: 5),
                              _EntitlementRow(
                                label: l10n.featureAdsRemoved,
                                unlocked: entitlements.adsRemoved,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _PaywallPlanTile(
                              key: const Key('paywall_plan_monthly'),
                              title: l10n.premiumPlanMonthly,
                              price: monthlyPrice,
                              selected: !_annual,
                              onTap: _busy
                                  ? null
                                  : () => setState(() => _annual = false),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _PaywallPlanTile(
                              key: const Key('paywall_plan_annual'),
                              title: l10n.premiumPlanAnnual,
                              price: annualPrice,
                              badge: l10n.premiumPlanBestBadge,
                              selected: _annual,
                              onTap: _busy
                                  ? null
                                  : () => setState(() => _annual = true),
                            ),
                          ),
                        ],
                      ),
                      if (_errorText != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _errorText!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.wrong,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const Spacer(),
                      const SizedBox(height: 10),
                      FilledButton(
                        key: const Key('paywall_subscribe_button'),
                        onPressed: _busy ? null : _handleSubscribe,
                        child: _busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(l10n.paywallSubscribeButton),
                      ),
                      if (showDebugMockButton) ...[
                        const SizedBox(height: 6),
                        OutlinedButton(
                          key: const Key('paywall_mock_unlock_button'),
                          onPressed: _busy
                              ? null
                              : () async {
                                  await ref
                                      .read(entitlementStatusSourceProvider)
                                      .setSubscriptionActive(true);
                                  if (context.mounted) {
                                    Navigator.of(context).pop(true);
                                  }
                                },
                          child: Text(l10n.paywallMockUnlockButton),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          TextButton(
                            key: const Key('paywall_restore_button'),
                            onPressed: _busy ? null : _handleRestore,
                            child: Text(
                              l10n.premiumRestoreButton,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          TextButton(
                            key: const Key('paywall_later_button'),
                            onPressed: _busy
                                ? null
                                : () => Navigator.of(context).pop(false),
                            child: Text(
                              l10n.paywallCloseButton,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.subscriptionAutoRenewNote,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 12,
                        children: [
                          TextButton(
                            key: const Key('paywall_privacy_link'),
                            onPressed: () => openLegalDocument(
                              context,
                              LegalDocumentType.privacyPolicy,
                            ),
                            child: Text(
                              l10n.legalPrivacyPolicyTitle,
                              style: TextStyle(
                                color: AppColors.accentLight,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          TextButton(
                            key: const Key('paywall_terms_link'),
                            onPressed: () => openLegalDocument(
                              context,
                              LegalDocumentType.termsOfUse,
                            ),
                            child: Text(
                              l10n.legalTermsOfUseTitle,
                              style: TextStyle(
                                color: AppColors.accentLight,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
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

class _PaywallPlanTile extends StatelessWidget {
  const _PaywallPlanTile({
    super.key,
    required this.title,
    required this.price,
    this.badge,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String price;
  final String? badge;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.accentLight : AppColors.divider,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.reviewAccent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      badge!,
                      style: TextStyle(
                        color: AppColors.reviewAccent,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              price,
              style: const TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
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
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
