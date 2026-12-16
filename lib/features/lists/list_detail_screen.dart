import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/database/user_database.dart';
import '../../core/learning/first_learning_session.dart';
import '../../core/learning/review_session.dart';
import '../../core/learning/word_state.dart';
import '../../core/navigation/navigation_providers.dart';
import '../../core/repositories/review_repository.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../first_learning/first_learning_session_screen.dart';
import '../monetization/monetization_navigation.dart';
import '../review/review_session_screen.dart';
import 'create_list_screen.dart';
import 'list_word_manage_sheets.dart';
import 'word_detail_screen.dart';

/// Liste içi ekranı (çizim: ekran çizimleri MVP, sayfa 26, P12).
/// - Ekran veritabanına doğrudan erişmez; tüm veriler repository sağlayıcılarından okunur.
/// - Çalış düğmesi en az `setCalismaMinKelime` (5) kelimede açılır.
/// - Yeni kelimelerin öğrenilmesi günlük hakka bağlıdır; tamamlanmış kelimelerin
///   tekrar oturumu her zaman açıktır.
class ListDetailScreen extends ConsumerWidget {
  const ListDetailScreen({super.key, required this.summary});

  final UserListSummary summary;

  Future<void> _startStudy(
    BuildContext context,
    WidgetRef ref,
    String listId,
  ) async {
    final config = ref.read(appConfigProvider);
    final words =
        await ref.read(userWordsRepositoryProvider).getWordsInList(listId);
    if (words.length < config.setCalismaMinKelime) return;

    final progressMap =
        await ref.read(reviewRepositoryProvider).getAllProgressMap();
    final allOwnWords =
        await ref.read(userWordsRepositoryProvider).getAllActiveWords();
    final exercisePool =
        allOwnWords.map(UserWordsRepository.toExerciseWord).toList();

    final unlearnedIds = [
      for (final w in words)
        if (!(progressMap[w.id]?.ilkOgrenmeBitti ?? false)) w.id,
    ];

    if (unlearnedIds.isNotEmpty) {
      final quota = await ref.read(dailyQuotaProvider.future);
      if (!quota.isPremium && quota.remaining <= 0) {
        if (!context.mounted) return;
        await openQuotaExhaustedFlow(context, ref);
        return;
      }

      final groups = splitIntoLearningGroups<String>(
        unlearnedIds,
        isPremium: quota.isPremium,
        freeQuota: quota.remaining,
        config: config,
      );
      if (groups.isEmpty || !context.mounted) return;

      await launchFirstLearningSession(
        context: context,
        ref: ref,
        groupWordIds: groups.first,
        allWords: exercisePool,
        kaynak: WordSource.kendi,
      );
    } else {
      // Tüm kelimelerin ilk öğrenmesi tamamlandıysa set tekrar oturumu açılır.
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ReviewSessionScreen(
            initialState: ReviewSessionState.start(
              kaynak: WordSource.kendi,
              wordIds: words.map((w) => w.id).toList(),
            ),
            allWords: exercisePool,
          ),
        ),
      );
    }

    ref
      ..invalidate(listWordsProvider(listId))
      ..invalidate(userListSummariesProvider)
      ..invalidate(allWordProgressMapProvider)
      ..invalidate(homeDashboardStatsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final minStudyWords = ref.watch(appConfigProvider).setCalismaMinKelime;
    final wordsAsync = ref.watch(listWordsProvider(summary.list.id));
    final progressMap =
        ref.watch(allWordProgressMapProvider).asData?.value ?? const {};
    final liveSummaries =
        ref.watch(userListSummariesProvider).asData?.value ?? const [];
    final activeSummary = liveSummaries
            .where((s) => s.list.id == summary.list.id)
            .firstOrNull ??
        summary;

    final ratio = activeSummary.totalWords > 0
        ? (activeSummary.learnedWords / activeSummary.totalWords)
            .clamp(0.0, 1.0)
        : 0.0;

    return Scaffold(
      key: const Key('screen_list_detail'),
      appBar: AppBar(
        title: Text(
          activeSummary.list.ad,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            key: const Key('list_detail_rename_button'),
            tooltip: l10n.renameListTitle,
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              await Navigator.of(context).push<bool>(
                MaterialPageRoute<bool>(
                  builder: (_) => CreateListScreen(
                    editingListId: activeSummary.list.id,
                    initialName: activeSummary.list.ad,
                  ),
                ),
              );
              ref.invalidate(userListSummariesProvider);
            },
          ),
          IconButton(
            key: const Key('list_detail_delete_button'),
            tooltip: l10n.deleteListOption,
            icon: Icon(Icons.delete_outline, color: AppColors.wrong),
            onPressed: () async {
              final confirmed = await showDeleteConfirmSheet(
                context,
                title: l10n.deleteListConfirmTitle,
                body: l10n.deleteListConfirmBody,
                confirmKey: const Key('confirm_delete_list_button'),
              );
              if (!confirmed || !context.mounted) return;
              await ref
                  .read(userWordsRepositoryProvider)
                  .softDeleteList(activeSummary.list.id);
              ref
                ..invalidate(userListSummariesProvider)
                ..invalidate(homeDashboardStatsProvider);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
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
                              l10n.systemWordsCount(activeSummary.totalWords),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            l10n.learnedProgressBadge(
                              activeSummary.learnedWords,
                              activeSummary.totalWords,
                            ),
                            style: TextStyle(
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

              // Çalış düğmesi (setCalismaMinKelime = 5 kelimede açılır)
              FilledButton(
                key: const Key('list_detail_study_button'),
                onPressed: activeSummary.canStudy
                    ? () => _startStudy(context, ref, activeSummary.list.id)
                    : null,
                child: Text(l10n.actionStudy),
              ),
              if (!activeSummary.canStudy) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.listMissingWordsHint(
                    activeSummary.totalWords,
                    minStudyWords,
                    activeSummary.missingForStudy,
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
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
                      return Center(
                        child: Text(
                          l10n.listEmptyWordsText,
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
                                Divider(
                                  height: 1,
                                  color: AppColors.divider,
                                ),
                              _WordRow(
                                word: words[i],
                                stage: WordStage.fromDogruSayaci(
                                  progressMap[words[i].id]?.dogruSayaci ?? 0,
                                ),
                                onTap: () async {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => WordDetailScreen(
                                        word: words[i],
                                        stage: WordStage.fromDogruSayaci(
                                          progressMap[words[i].id]
                                                  ?.dogruSayaci ??
                                              0,
                                        ),
                                      ),
                                    ),
                                  );
                                  ref.invalidate(
                                    listWordsProvider(activeSummary.list.id),
                                  );
                                },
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
                    ref
                        .read(selectedTabProvider.notifier)
                        .select(AppTab.addWord);
                    Navigator.of(context).pop();
                  },
                  child: Text(l10n.addWordTitle),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final listWordsProvider =
    FutureProvider.family<List<UserWordRow>, String>((ref, listId) {
  return ref.watch(userWordsRepositoryProvider).getWordsInList(listId);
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
    final l10n = AppLocalizations.of(context);
    final (label, bg, fg) = switch (stage) {
      WordStage.oturmus => (
          l10n.sessionStageMastered,
          AppColors.correct.withValues(alpha: 0.16),
          AppColors.correct,
        ),
      WordStage.pekisiyor => (
          l10n.sessionStageReinforcing,
          AppColors.accent.withValues(alpha: 0.18),
          AppColors.accentLight,
        ),
      WordStage.yeni => (
          l10n.sessionStageNew,
          AppColors.background,
          AppColors.textSecondary,
        ),
    };

    return InkWell(
      key: Key('list_word_row_${word.id}'),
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
                    style: TextStyle(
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
