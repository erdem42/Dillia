import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/database_providers.dart';
import '../../core/navigation/navigation_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';

/// Oturum özeti ekranı (çizim: Oturum özeti, sayfa 15, P10 & P11).
/// - Çalışılan kelime sayısı, Yeni / Pekişiyor / Oturmuş kutuları.
/// - "Yarın X kelime tekrar seni bekliyor" satırı.
/// - Alt kısımda yan yana "Oyna" ve "Bitir" düğmeleri.
class SessionSummaryScreen extends ConsumerWidget {
  const SessionSummaryScreen({
    super.key,
    required this.totalWorked,
    required this.newCount,
    this.reinforcingCount = 0,
    this.masteredCount = 0,
    this.tomorrowDueCount,
    this.onPlay,
    required this.onFinish,
  });

  final int totalWorked;
  final int newCount;
  final int reinforcingCount;
  final int masteredCount;
  final int? tomorrowDueCount;
  final VoidCallback? onPlay;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final statsTomorrow =
        ref.watch(homeDashboardStatsProvider).asData?.value.tomorrowDueCount;
    final effectiveTomorrow = tomorrowDueCount ?? statsTomorrow ?? 0;

    return Scaffold(
      key: const Key('screen_session_summary'),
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
                l10n.sessionSummaryTitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.sessionSummarySubtitle(totalWorked),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(
                    child: _StageBox(
                      count: newCount,
                      label: l10n.sessionStageNew,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StageBox(
                      count: reinforcingCount,
                      label: l10n.sessionStageReinforcing,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StageBox(
                      count: masteredCount,
                      label: l10n.sessionStageMastered,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                key: const Key('session_summary_tomorrow_banner'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  l10n.sessionSummaryTomorrowDue(effectiveTomorrow),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Spacer(),
              // Sayfa 15: Yan yana Oyna ve Bitir düğmeleri
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 56,
                      child: OutlinedButton(
                        key: const Key('session_summary_play_button'),
                        onPressed: onPlay ??
                            () {
                              ref
                                  .read(selectedTabProvider.notifier)
                                  .select(AppTab.play);
                              onFinish();
                            },
                        child: Text(l10n.sessionSummaryPlayButton),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: const Key('session_summary_finish_button'),
                      onPressed: onFinish,
                      child: Text(l10n.sessionSummaryFinish),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StageBox extends StatelessWidget {
  const _StageBox({required this.count, required this.label});

  final int count;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Text(
            '$count',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
          ),
        ],
      ),
    );
  }
}
