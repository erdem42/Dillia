import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../legal/legal_documents_screen.dart';

/// Dillia Premium ekranı (çizim: sayfa 21).
class PremiumScreen extends StatefulWidget {
  const PremiumScreen({
    super.key,
    required this.onPurchase,
    required this.onRestore,
    this.monthlyPriceOverride,
    this.annualPriceOverride,
  });

  final Future<void> Function({required bool annual}) onPurchase;
  final Future<void> Function() onRestore;
  final String? monthlyPriceOverride;
  final String? annualPriceOverride;

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  bool _annual = true;
  bool _busy = false;
  String? _errorText;

  Future<void> _handlePurchase() async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      await widget.onPurchase(annual: _annual);
    } catch (_) {
      if (mounted) setState(() => _errorText = l10n.errorPurchaseFailed);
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
      await widget.onRestore();
    } catch (_) {
      if (mounted) setState(() => _errorText = l10n.errorPurchaseFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hasLivePrice =
        (widget.monthlyPriceOverride?.isNotEmpty ?? false) ||
        (widget.annualPriceOverride?.isNotEmpty ?? false);

    return Scaffold(
      key: const Key('screen_premium'),
      appBar: AppBar(
        leading: IconButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close),
        ),
        title: Text(l10n.premiumTitle),
        centerTitle: true,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight:
                      (constraints.maxHeight - 32).clamp(0.0, double.infinity),
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.premiumHeading,
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 24),
                      _BenefitRow(l10n.premiumBenefitUnlimitedNew),
                      const SizedBox(height: 12),
                      _BenefitRow(l10n.premiumBenefitUnlimitedOwn),
                      const SizedBox(height: 12),
                      _BenefitRow(l10n.premiumBenefitNoAds),
                      const SizedBox(height: 28),
                      Row(
                        children: [
                          Expanded(
                            child: _PlanCard(
                              title: l10n.premiumPlanMonthly,
                              price: widget.monthlyPriceOverride ??
                                  l10n.premiumPlanMonthlyPrice,
                              selected: !_annual,
                              onTap: () => setState(() => _annual = false),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _PlanCard(
                              title: l10n.premiumPlanAnnual,
                              price: widget.annualPriceOverride ??
                                  l10n.premiumPlanAnnualPrice,
                              badge: l10n.premiumPlanBestBadge,
                              selected: _annual,
                              onTap: () => setState(() => _annual = true),
                            ),
                          ),
                        ],
                      ),
                      if (!hasLivePrice) ...[
                        const SizedBox(height: 10),
                        Text(
                          l10n.premiumSamplePricesNote,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                      if (_errorText != null) ...[
                        const SizedBox(height: 14),
                        Text(
                          _errorText!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.wrong),
                        ),
                      ],
                      const Spacer(),
                      const SizedBox(height: 16),
                      FilledButton(
                        key: const Key('premium_continue_button'),
                        onPressed: _busy ? null : _handlePurchase,
                        child: Text(l10n.premiumContinueButton),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          TextButton(
                            key: const Key('premium_restore_button'),
                            onPressed: _busy ? null : _handleRestore,
                            child: Text(
                              l10n.premiumRestoreButton,
                              style:
                                  TextStyle(color: AppColors.textSecondary),
                            ),
                          ),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => Navigator.of(context).pop(),
                            child: Text(
                              l10n.actionNotNow,
                              style:
                                  TextStyle(color: AppColors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.subscriptionAutoRenewNote,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11.5,
                          height: 1.35,
                        ),
                      ),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 12,
                        children: [
                          TextButton(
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

class _BenefitRow extends StatelessWidget {
  const _BenefitRow(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.check, color: AppColors.accentLight, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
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
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppColors.accentLight : AppColors.divider,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Text(
              price,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            if (badge != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.reviewAccent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge!,
                  style: TextStyle(
                    color: AppColors.reviewAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
