import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/database_providers.dart';
import '../../core/quota/local_day.dart';
import '../../core/repositories/review_repository.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/screen_title.dart';
import '../../l10n/app_localizations.dart';
import 'list_detail_screen.dart';

/// Listeler sekmesi (çizim: ekran çizimleri MVP, sayfa 4 & 29).
class ListsScreen extends ConsumerWidget {
  const ListsScreen({super.key});

  Future<void> _showCreateListDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final ctrl = TextEditingController();
    final created = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Text('Yeni liste'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Liste adı',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('new_list_name_input'),
              controller: ctrl,
              autofocus: true,
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.background,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.accent),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.accent, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Kelimeleri sonra eklersin. Çalış düğmesi listede en az 5 kelime olunca açılır.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            key: const Key('new_list_create_button'),
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            style: FilledButton.styleFrom(minimumSize: const Size(96, 42)),
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );

    if (created != null && created.trim().isNotEmpty) {
      await ref.read(userWordsRepositoryProvider).createList(created);
      ref.invalidate(userListSummariesProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final listsAsync = ref.watch(userListSummariesProvider);
    final stats = ref.watch(homeDashboardStatsProvider).asData?.value;
    final totalSystem = ref.watch(contentWordCountProvider).asData?.value ?? 100;
    final learnedSystem = stats?.learnedSystemCount ?? 0;
    final dateCounts = ref.watch(_learnedDateCountsProvider).asData?.value ?? {};

    return SafeArea(
      key: const Key('screen_lists'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ScreenTitle(
              l10n.listsTitle,
              trailing: OutlinedButton(
                key: const Key('new_list_button'),
                onPressed: () => _showCreateListDialog(context, ref),
                style: OutlinedButton.styleFrom(
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                ),
                child: const Text('+ Yeni liste'),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: listsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => const SizedBox.shrink(),
                data: (lists) => ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    // Sistem kelimeleri kartı (çizim sayfa 4 & 29)
                    Card(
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
                                      const Text(
                                        'Sistem kelimeleri',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '$learnedSystem / $totalSystem öğrenildi',
                                        style: const TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (lists.isNotEmpty)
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
                              const Text(
                                'Henüz listen yok',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Kendi kelimelerinle liste yap. 5 kelimeden sonra çalışabilirsin.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 22),
                              FilledButton(
                                onPressed: () =>
                                    _showCreateListDialog(context, ref),
                                child: const Text('İlk listeni oluştur'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else ...[
                      for (final summary in lists) ...[
                        _UserListCard(
                          summary: summary,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  ListDetailScreen(summary: summary),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (dateCounts.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        const Text(
                          'Tarihe göre kelimeler',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Card(
                          child: Column(
                            children: _buildDateRows(dateCounts),
                          ),
                        ),
                      ],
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

  List<Widget> _buildDateRows(Map<String, int> dateCounts) {
    final today = LocalDay.fromDateTime(DateTime.now());
    final yesterday = today.addDays(-1);
    final sortedDays = dateCounts.keys.toList()..sort((a, b) => b.compareTo(a));

    String labelFor(String iso) {
      if (iso == today.iso) return 'Bugün';
      if (iso == yesterday.iso) return 'Dün';
      return iso;
    }

    final widgets = <Widget>[];
    for (var i = 0; i < sortedDays.length; i++) {
      final day = sortedDays[i];
      if (i > 0) {
        widgets.add(const Divider(height: 1, color: AppColors.divider));
      }
      widgets.add(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  labelFor(day),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              Text(
                '${dateCounts[day]} kelime',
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
  const _UserListCard({required this.summary, required this.onTap});

  final UserListSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitle = summary.canStudy
        ? '${summary.learnedWords} / ${summary.totalWords} öğrenildi'
        : '${summary.totalWords} / 5 · çalışmak için ${summary.missingForStudy} kelime daha ekle';
    final ratio = summary.canStudy
        ? (summary.totalWords > 0
            ? summary.learnedWords / summary.totalWords
            : 0.0)
        : (summary.totalWords / 5.0);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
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
