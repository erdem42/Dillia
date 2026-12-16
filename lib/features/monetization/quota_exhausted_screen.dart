import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';

/// Günlük hak bitti ekranı (çizim: sayfa 20 & 32).
/// Reklam yüklenemezse veya günlük 1 reklam hakkı kullanıldıysa reklam
/// düğmesi gizlenir, hata gösterilmez (spec bölüm 11, 19).
class QuotaExhaustedScreen extends StatelessWidget {
  const QuotaExhaustedScreen({
    super.key,
    required this.dailyQuota,
    required this.adBonus,
    required this.showAdButton,
    this.onWatchAd,
    required this.onGoPremium,
    required this.onContinueTomorrow,
  });

  final int dailyQuota;
  final int adBonus;
  final bool showAdButton;
  final VoidCallback? onWatchAd;
  final VoidCallback onGoPremium;
  final VoidCallback onContinueTomorrow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      key: const Key('screen_quota_exhausted'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Center(
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: const BoxDecoration(
                    color: AppColors.card,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check,
                    size: 40,
                    color: AppColors.accentLight,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                l10n.quotaExhaustedTitle(dailyQuota),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.quotaExhaustedBody,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
              const SizedBox(height: 32),
              if (showAdButton && onWatchAd != null) ...[
                FilledButton(
                  key: const Key('watch_ad_button'),
                  style: FilledButton.styleFrom(
                    shape: const StadiumBorder(),
                    minimumSize: const Size.fromHeight(50),
                  ),
                  onPressed: onWatchAd,
                  child: Text(l10n.watchAdBonusButton(adBonus)),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 50,
                  child: OutlinedButton(
                    key: const Key('go_premium_button'),
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                    ),
                    onPressed: onGoPremium,
                    child: Text(l10n.goPremiumUnlimitedButton),
                  ),
                ),
              ] else
                FilledButton(
                  key: const Key('go_premium_button'),
                  style: FilledButton.styleFrom(
                    shape: const StadiumBorder(),
                    minimumSize: const Size.fromHeight(50),
                  ),
                  onPressed: onGoPremium,
                  child: Text(l10n.goPremiumUnlimitedButton),
                ),
              const SizedBox(height: 12),
              TextButton(
                key: const Key('continue_tomorrow_button'),
                onPressed: onContinueTomorrow,
                child: Text(
                  l10n.continueTomorrowButton,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}
