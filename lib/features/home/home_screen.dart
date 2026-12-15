import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/learning/review_session.dart';
import '../../core/navigation/navigation_providers.dart';
import '../../core/repositories/review_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../exercises/exercise_playground_screen.dart';
import '../play/play_screen.dart';
import '../profile/profile_screen.dart';
import '../review/review_session_screen.dart';
import '../word_selection/word_selection_screen.dart';

/// Ana sayfa (çizim: Ana sayfa & Ana sayfa boş, sayfa 1 & 30).
/// Ekran veritabanına doğrudan erişmez; tüm sayılar Riverpod sağlayıcılarından
/// (repository üzerinden) gelir.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final wordCountAsync = ref.watch(contentWordCountProvider);
    final quotaAsync = ref.watch(dailyQuotaProvider);
    final statsAsync = ref.watch(homeDashboardStatsProvider);
    final config = ref.watch(appConfigProvider);

    final totalSystemWords = wordCountAsync.asData?.value ?? 100;
    final stats = statsAsync.asData?.value;
    final learnedSystem = stats?.learnedSystemCount ?? 0;
    final dueSystem = stats?.dueSystemCount ?? 0;
    final dueOwn = stats?.dueOwnCount ?? 0;
    final pendingOwnNew = stats?.pendingOwnNewCount ?? 0;
    final todayLearned = stats?.todayLearnedCount ?? 0;

    final quota = quotaAsync.asData?.value;
    final remainingQuota = quota?.remaining ?? config.gunlukYeniKelimeHakki;
    final totalQuota = quota?.totalAllowance ?? config.gunlukYeniKelimeHakki;
    final isPremium = quota?.isPremium ?? false;

    final quotaText = isPremium
        ? l10n.quotaUnlimited
        : l10n.quotaBadge(remainingQuota, totalQuota);

    return SafeArea(
      key: const Key('screen_home'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.appTitle,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: AppColors.accentLight,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              _ProfileButton(
                tooltip: l10n.profileButtonTooltip,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProfileScreen(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Sistem kelimeleri ilerleme kartı
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.systemWordsTitle,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        key: const Key('content_word_count'),
                        wordCountAsync.when(
                          data: (count) => learnedSystem > 0
                              ? '$learnedSystem / $count öğrenildi'
                              : l10n.systemWordsCount(count),
                          loading: () => '—',
                          error: (_, _) => '—',
                        ),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: totalSystemWords > 0
                          ? (learnedSystem / totalSystemWords).clamp(0.0, 1.0)
                          : 0,
                      minHeight: 7,
                      backgroundColor: AppColors.background,
                      color: AppColors.accent,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Yeni kelimeler kartı (hak noktaları + Sistem + Kendi kelimelerim)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.newWordsSectionTitle,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (!isPremium) ...[
                        Row(
                          children: [
                            for (var i = 0; i < totalQuota.clamp(0, 5); i++)
                              Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.only(right: 4),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: i < remainingQuota
                                      ? AppColors.accent
                                      : AppColors.divider,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        quotaText,
                        key: const Key('home_quota_badge'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.systemWordsRowTitle,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              'Bugünün grubu: $remainingQuota kelime',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      FilledButton(
                        key: const Key('home_start_selection_button'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const WordSelectionScreen(),
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(104, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                        ),
                        child: Text(l10n.actionStart),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(height: 1, color: AppColors.divider),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Kendi kelimelerim',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              pendingOwnNew > 0
                                  ? '$pendingOwnNew kelime bekliyor'
                                  : 'Henüz kelime yok',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () => ref
                            .read(selectedTabProvider.notifier)
                            .select(
                              pendingOwnNew > 0 ? AppTab.lists : AppTab.addWord,
                            ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(104, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                        ),
                        child: Text(pendingOwnNew > 0 ? l10n.actionStart : 'Ekle'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Tekrar kartı (Sistem ve Kendi kelimelerim ayrı oturum)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Tekrar',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Sistem',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              dueSystem > 0
                                  ? '$dueSystem kelime zamanı geldi'
                                  : 'Önce birkaç kelime öğren',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton(
                        key: const Key('home_review_system_button'),
                        onPressed: dueSystem > 0
                            ? () async {
                                final words = await ref
                                    .read(contentRepositoryProvider)
                                    .getAllWords();
                                final dueIds = await ref
                                    .read(reviewSessionRepositoryProvider)
                                    .buildDueSessionWordIds(
                                      kaynak: WordSource.sistem,
                                      nowUtc: DateTime.now().toUtc(),
                                    );
                                if (!context.mounted || dueIds.isEmpty) return;
                                await Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => ReviewSessionScreen(
                                      initialState: ReviewSessionState.start(
                                        kaynak: WordSource.sistem,
                                        wordIds: dueIds,
                                      ),
                                      allWords: words,
                                    ),
                                  ),
                                );
                              }
                            : null,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(104, 44),
                        ),
                        child: const Text('Tekrar et'),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(height: 1, color: AppColors.divider),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Kendi kelimelerim',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              dueOwn > 0
                                  ? '$dueOwn kelime zamanı geldi'
                                  : 'Henüz kelime yok',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton(
                        key: const Key('home_review_own_button'),
                        onPressed: dueOwn > 0 ? () {} : null,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(104, 44),
                        ),
                        child: const Text('Tekrar et'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Oyna kartı
          Card(
            child: ListTile(
              key: const Key('home_play_card'),
              enabled: todayLearned > 0 || learnedSystem > 0 || kDebugMode,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              title: const Text(
                'Oyna',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                todayLearned > 0
                    ? 'Bugün öğrendiğin $todayLearned kelimeyle'
                    : 'Önce birkaç kelime öğren',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              trailing: const Icon(
                Icons.chevron_right,
                color: AppColors.textSecondary,
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const PlayScreen()),
              ),
            ),
          ),

          if (kDebugMode) ...[
            const SizedBox(height: 14),
            OutlinedButton(
              key: const Key('home_playground_button'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ExercisePlaygroundScreen(),
                ),
              ),
              child: Text(l10n.exercisePlaygroundOpen),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProfileButton extends StatelessWidget {
  const _ProfileButton({required this.tooltip, required this.onPressed});

  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.card,
        shape: const CircleBorder(
          side: BorderSide(color: AppColors.divider),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('profile_button'),
          onTap: onPressed,
          child: const SizedBox(
            width: 48,
            height: 48,
            child: Icon(Icons.person_outline, color: AppColors.textPrimary),
          ),
        ),
      ),
    );
  }
}
