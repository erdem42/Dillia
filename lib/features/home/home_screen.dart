import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/learning/review_session.dart';
import '../../core/navigation/navigation_providers.dart';
import '../../core/repositories/review_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../play/play_screen.dart';
import '../profile/profile_screen.dart';
import '../review/review_session_screen.dart';
import '../word_selection/word_selection_screen.dart';

/// Ana sayfa (çizim: ekran çizimleri MVP, sayfa 1 & 30).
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

          // 1. Sistem kelimeleri kartı (çizim sayfa 1 & 30)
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
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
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
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 14,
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
                      backgroundColor: AppColors.divider.withValues(alpha: 0.5),
                      color: AppColors.accent,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 2. Yeni kelimeler kartı (hak noktaları + Sistem + Kendi kelimelerim)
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
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (!isPremium) ...[
                        Row(
                          children: [
                            for (var i = 0; i < totalQuota.clamp(0, 5); i++)
                              Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.only(right: 5),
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
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Divider(height: 1, color: AppColors.divider),
                  ),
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
                            const SizedBox(height: 2),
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
                          minimumSize: const Size(98, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(l10n.actionStart),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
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
                            const SizedBox(height: 2),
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
                          minimumSize: const Size(98, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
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

          // 3. Tekrar kartı (çizim sayfa 1 & 30)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Tekrar',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Divider(height: 1, color: AppColors.divider),
                  ),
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
                            const SizedBox(height: 2),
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
                      _PassiveAwareOutlinedButton(
                        key: const Key('home_review_system_button'),
                        label: 'Tekrar et',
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
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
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
                            const SizedBox(height: 2),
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
                      _PassiveAwareOutlinedButton(
                        key: const Key('home_review_own_button'),
                        label: 'Tekrar et',
                        onPressed: dueOwn > 0 ? () {} : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 4. Oyna kartı (çizim sayfa 1 & 30)
          Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const Key('home_play_card'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const PlayScreen()),
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Oyna',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            todayLearned > 0
                                ? 'Bugün öğrendiğin $todayLearned kelimeyle'
                                : 'Önce birkaç kelime öğren',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PassiveAwareOutlinedButton extends StatelessWidget {
  const _PassiveAwareOutlinedButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(104, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        foregroundColor:
            enabled ? AppColors.accentLight : AppColors.textSecondary,
        disabledForegroundColor: AppColors.textSecondary.withValues(alpha: 0.5),
        side: BorderSide(
          color: enabled
              ? AppColors.accentLight
              : AppColors.divider.withValues(alpha: 0.7),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      child: Text(label),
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
