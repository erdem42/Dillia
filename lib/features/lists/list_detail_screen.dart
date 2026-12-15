import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/database_providers.dart';
import '../../core/database/user_database.dart';
import '../../core/learning/word_state.dart';
import '../../core/navigation/navigation_providers.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import 'word_detail_screen.dart';

/// Liste içi ekranı (çizim: ekran çizimleri MVP, sayfa 26).
class ListDetailScreen extends ConsumerWidget {
  const ListDetailScreen({super.key, required this.summary});

  final UserListSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wordsAsync = ref.watch(_listWordsProvider(summary.list.id));
    final progressMap =
        ref.watch(_allWordProgressMapProvider).asData?.value ?? const {};

    final ratio = summary.totalWords > 0
        ? (summary.learnedWords / summary.totalWords).clamp(0.0, 1.0)
        : 0.0;

    return Scaffold(
      key: const Key('screen_list_detail'),
      appBar: AppBar(
        title: Text(
          summary.list.ad,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Üst ilerleme kartı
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
                              '${summary.totalWords} kelime',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            '${summary.learnedWords} / ${summary.totalWords} öğrenildi',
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
                          value: ratio,
                          minHeight: 7,
                          backgroundColor:
                              AppColors.divider.withValues(alpha: 0.5),
                          color: AppColors.accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Çalış düğmesi (5 kelimede açılır)
              FilledButton(
                key: const Key('list_detail_study_button'),
                onPressed: summary.canStudy ? () {} : null,
                child: const Text('Çalış'),
              ),
              if (!summary.canStudy) ...[
                const SizedBox(height: 8),
                Text(
                  '${summary.totalWords} / 5 · çalışmak için ${summary.missingForStudy} kelime daha ekle',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ],
              const SizedBox(height: 16),

              // Kelime listesi (tek yuvarlatılmış kart, aralarda ince çizgi)
              Expanded(
                child: wordsAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => const SizedBox.shrink(),
                  data: (words) {
                    if (words.isEmpty) {
                      return const Center(
                        child: Text(
                          'Bu listede henüz kelime yok.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      );
                    }
                    return SingleChildScrollView(
                      child: Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            for (var i = 0; i < words.length; i++) ...[
                              if (i > 0)
                                const Divider(
                                  height: 1,
                                  color: AppColors.divider,
                                ),
                              _WordRow(
                                word: words[i],
                                stage: WordStage.fromDogruSayaci(
                                  progressMap[words[i].id]?.dogruSayaci ?? 0,
                                ),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => WordDetailScreen(
                                      word: words[i],
                                      stage: WordStage.fromDogruSayaci(
                                        progressMap[words[i].id]?.dogruSayaci ??
                                            0,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),

              // Alt çerçeveli "Kelime ekle" düğmesi
              SizedBox(
                height: 54,
                child: OutlinedButton(
                  key: const Key('list_detail_add_word_button'),
                  onPressed: () {
                    ref.read(selectedTabProvider.notifier).select(AppTab.addWord);
                    Navigator.of(context).pop();
                  },
                  child: const Text('Kelime ekle'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final _listWordsProvider =
    FutureProvider.family<List<UserWordRow>, String>((ref, listId) {
  return ref.watch(userWordsRepositoryProvider).getWordsInList(listId);
});

final _allWordProgressMapProvider =
    FutureProvider<Map<String, WordProgressRow>>((ref) async {
  final db = ref.watch(userDatabaseProvider);
  final rows = await db.select(db.wordProgress).get();
  return {for (final r in rows) r.kelimeId: r};
});

class _WordRow extends StatelessWidget {
  const _WordRow({
    required this.word,
    required this.stage,
    required this.onTap,
  });

  final UserWordRow word;
  final WordStage stage;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = switch (stage) {
      WordStage.oturmus => (
          'Oturmuş',
          AppColors.correct.withValues(alpha: 0.16),
          AppColors.correct,
        ),
      WordStage.pekisiyor => (
          'Pekişiyor',
          AppColors.accent.withValues(alpha: 0.18),
          AppColors.accentLight,
        ),
      WordStage.yeni => (
          'Yeni',
          AppColors.background,
          AppColors.textSecondary,
        ),
    };

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    word.en,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    word.tr,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
