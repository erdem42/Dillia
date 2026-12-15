import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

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
                'Bugünlük $dailyQuota kelime tamam',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 10),
              Text(
                'Yeni kelimeler yarın yeniden açılır.\nTekrarların her zaman açık.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
              const SizedBox(height: 32),
              if (showAdButton && onWatchAd != null) ...[
                FilledButton(
                  key: const Key('watch_ad_button'),
                  onPressed: onWatchAd,
                  child: Text('Reklam izle, $adBonus kelime daha'),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 54,
                  child: OutlinedButton(
                    key: const Key('go_premium_button'),
                    onPressed: onGoPremium,
                    child: const Text('Premium ile sınırsız'),
                  ),
                ),
              ] else
                FilledButton(
                  key: const Key('go_premium_button'),
                  onPressed: onGoPremium,
                  child: const Text('Premium ile sınırsız'),
                ),
              const SizedBox(height: 12),
              TextButton(
                key: const Key('continue_tomorrow_button'),
                onPressed: onContinueTomorrow,
                child: const Text(
                  'Yarın devam ederim',
                  style: TextStyle(color: AppColors.textSecondary),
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
