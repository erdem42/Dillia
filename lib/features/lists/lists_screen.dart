import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/navigation/navigation_providers.dart';
import '../../core/repositories/review_repository.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/screen_title.dart';
import '../../l10n/app_localizations.dart';
import '../play/play_screen.dart';
import 'create_list_screen.dart';
import 'list_detail_screen.dart';
import 'system_words_list_screen.dart';

/// Listeler sekmesi (çizim: ekran çizimleri MVP, sayfa 4, 25 & 29).
/// - "+ Yeni liste" ve "İlk listeni oluştur" sayfa 25'teki tam ekranı açar.
/// - "Sistem kelimeleri" kartı tıklanınca sistem kelimeleri listesini açar.
/// - "Tarihe göre kelimeler" satırları tıklanınca Oyunlar sekmesini o tarihle açar.
class ListsScreen extends ConsumerWidget {
  const ListsScreen({super.key});

  Future<void> _openCreateListPage(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const CreateListScreen(),
      ),
    );
    ref.invalidate(userListSummariesProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final config = ref.watch(appConfigProvider);
    final minStudyWords = config.setCalismaMinKelime;
    final listsAsync = ref.watch(userListSummariesProvider);
    final stats = ref.watch(homeDashboardStatsProvider).asData?.value;
    final totalSystem = ref.watch(contentWordCountProvider).asData?.value ?? 0;
    final learnedSystem = stats?.learnedSystemCount ?? 0;
    final dateCounts = ref.watch(_learnedDateCountsProvider).asData?.value ?? {};

    return SafeArea(
      key: const Key('screen_lists'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            listsAsync.maybeWhen(
              data: (lists) => ScreenTitle(
                l10n.listsTitle,
                trailing: lists.isEmpty
                    ? null
                    : OutlinedButton(
                        key: const Key('new_list_button'),
                        onPressed: () => _openCreateListPage(context, ref),
                        style: OutlinedButton.styleFrom(
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                        ),
                        child: Text(l10n.newListPlusButton),
                      ),
              ),
              orElse: () => ScreenTitle(l10n.listsTitle),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: listsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => const SizedBox.shrink(),
                data: (lists) => ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    // Sistem kelimeleri kartı (çizim sayfa 4 & 29 — tıklanabilir)
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const Key('lists_system_words_card'),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SystemWordsListScreen(),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          l10n.systemWordsTitle,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          l10n.learnedProgressBadge(
                                            learnedSystem,
                                            totalSystem,
                                          ),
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
                              if (lists.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: totalSystem > 0
                                        ? (learnedSystem / totalSystem)
                                            .clamp(0.0, 1.0)
                                        : 0,
                                    minHeight: 6,
                                    backgroundColor:
                                        AppColors.divider.withValues(alpha: 0.5),
                                    color: AppColors.accent,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (lists.isEmpty)
                      // Boş durum kartı (çizim sayfa 29)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 32,
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 68,
                                height: 68,
                                decoration: const BoxDecoration(
                                  color: AppColors.background,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.format_list_bulleted,
                                  size: 32,
                                  color: AppColors.accentLight,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                l10n.noListsEmptyTitle,
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l10n.noListsEmptyBody(minStudyWords),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 22),
                              FilledButton(
                                key: const Key('create_first_list_button'),
                                onPressed: () =>
                                    _openCreateListPage(context, ref),
                                child: Text(l10n.createFirstListButton),
                              ),
                            ],
                          ),
                        ),
                      )
                    else ...[
                      for (final summary in lists) ...[
                        _UserListCard(
                          summary: summary,
                          minStudyWords: minStudyWords,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  ListDetailScreen(summary: summary),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                    if (dateCounts.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text(
                        l10n.wordsByDateTitle,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: _buildDateRows(ref, l10n, dateCounts),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildDateRows(
    WidgetRef ref,
    AppLocalizations l10n,
    Map<String, int> dateCounts,
  ) {
    final sortedDays = dateCounts.keys.toList()..sort((a, b) => b.compareTo(a));
    final widgets = <Widget>[];

    for (var i = 0; i < sortedDays.length; i++) {
      final day = sortedDays[i];
      if (i > 0) {
        widgets.add(const Divider(height: 1, color: AppColors.divider));
      }
      widgets.add(
        InkWell(
          key: Key('lists_date_row_$day'),
          onTap: () {
            ref.read(selectedPlayDayProvider.notifier).selectDay(day);
            ref.read(selectedTabProvider.notifier).select(AppTab.play);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    formatTurkishDayLabel(day, l10n),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                Text(
                  l10n.systemWordsCount(dateCounts[day] ?? 0),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      );
    }
    return widgets;
  }
}

final _learnedDateCountsProvider = FutureProvider<Map<String, int>>((ref) async {
  final events = await ref.watch(reviewRepositoryProvider).getAllEvents();
  final counts = <String, int>{};
  for (final e in events) {
    if (e.tur != ReviewEventType.ilkOgrenmeTamam.value) continue;
    counts[e.yerelGun] = (counts[e.yerelGun] ?? 0) + 1;
  }
  return counts;
});

class _UserListCard extends StatelessWidget {
  const _UserListCard({
    required this.summary,
    required this.minStudyWords,
    required this.onTap,
  });

  final UserListSummary summary;
  final int minStudyWords;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final subtitle = summary.canStudy
        ? l10n.learnedProgressBadge(summary.learnedWords, summary.totalWords)
        : l10n.listMissingWordsHint(
            summary.totalWords,
            minStudyWords,
            summary.missingForStudy,
          );
    final ratio = summary.canStudy
        ? (summary.totalWords > 0
            ? summary.learnedWords / summary.totalWords
            : 0.0)
        : (minStudyWords > 0 ? summary.totalWords / minStudyWords : 0.0);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('user_list_card_${summary.list.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          summary.list.ad,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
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
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ratio.clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: AppColors.divider.withValues(alpha: 0.5),
                  color: summary.canStudy
                      ? AppColors.accent
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
