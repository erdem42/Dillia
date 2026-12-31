import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/database/user_database.dart';
import '../../core/entitlements/entitlements_provider.dart';
import '../../core/learning/due_schedule.dart';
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
import '../word_selection/pronunciation_player.dart';
import 'create_list_screen.dart';
import 'difficult_words_screen.dart';
import 'list_word_manage_sheets.dart';
import 'word_detail_screen.dart';

/// Liste içi ekranı (çizim: ekran çizimleri MVP, sayfa 26, P12).
/// - Çalış düğmesi en az `setCalismaMinKelime` (5) kelimede açılır.
/// - Kelime arama, basamak filtresi (Tümü / Yeni / Pekişiyor / Oturmuş) ve
///   satır üzerinden tek dokunuşla ses dinleme içerir.
class ListDetailScreen extends ConsumerStatefulWidget {
  const ListDetailScreen({super.key, required this.summary});

  final UserListSummary summary;

  @override
  ConsumerState<ListDetailScreen> createState() => _ListDetailScreenState();
}

class _ListDetailScreenState extends ConsumerState<ListDetailScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  WordStage? _stageFilter;
  bool _onlyDifficult = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _startStudy(
    BuildContext context,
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
    if (exercisePool.length < 4) {
      try {
        final fallback = await ref
            .read(contentRepositoryProvider)
            .getWordsPage(limit: 12, offset: 0);
        exercisePool.addAll(fallback);
      } catch (_) {}
    }

    final unlearnedIds = [
      for (final w in words)
        if (!(progressMap[w.id]?.ilkOgrenmeBitti ?? false)) w.id,
    ];

    if (unlearnedIds.isNotEmpty) {
      final entitlements = ref.read(entitlementsProvider);
      final quota = await ref.read(quotaRepositoryProvider).loadTodayStatus(
            nowLocal: DateTime.now(),
            entitlements: entitlements,
          );
      if (quota.isDailyNewWordLocked) {
        if (!context.mounted) return;
        final unlocked = await openPaywall(
          context,
          dailyLimitReached: entitlements.dailyNewWords,
        );
        if (!unlocked || !context.mounted) return;
      }

      final refreshedEntitlements = ref.read(entitlementsProvider);
      final refreshedQuota =
          await ref.read(quotaRepositoryProvider).loadTodayStatus(
                nowLocal: DateTime.now(),
                entitlements: refreshedEntitlements,
              );
      final preferredNew = await ref
          .read(settingsRepositoryProvider)
          .getPreferredNewWordsCount();
      final maxNewBatch = refreshedQuota.hasUnlimitedNewWords
          ? preferredNew.clamp(config.kelimeSecimMin, config.kelimeSecimMax)
          : math.min(config.kelimeSecimMax, refreshedQuota.remaining);
      final batch = unlearnedIds.take(maxNewBatch).toList();
      if (batch.isEmpty || !context.mounted) return;

      await launchFirstLearningSession(
        context: context,
        ref: ref,
        groupWordIds: batch,
        allWords: exercisePool,
        kaynak: WordSource.kendi,
      );
    } else {
      // Yalnızca gerçekten tekrar zamanı gelmiş (`siradakiTekrar <= nowUtcMs`)
      // ve dinlenmede olmayan kelimeler puanlı tekrar oturumuna girer.
      final preferredReview = await ref
          .read(settingsRepositoryProvider)
          .getPreferredReviewWordsCount();
      final nowUtcMs = DateTime.now().toUtc().millisecondsSinceEpoch;
      final dueWords = [
        for (final w in words)
          if (progressMap[w.id] != null &&
              DueSchedule.isRowDue(progressMap[w.id]!, nowUtcMs: nowUtcMs))
            w,
      ]..sort(
          (a, b) =>
              (DueSchedule.effectiveDueUtcMsForRow(progressMap[a.id]!) ?? 0)
                  .compareTo(
                DueSchedule.effectiveDueUtcMsForRow(progressMap[b.id]!) ?? 0,
              ),
        );
      if (dueWords.isEmpty || !context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ReviewSessionScreen(
            initialState: ReviewSessionState.start(
              kaynak: WordSource.kendi,
              wordIds: dueWords.take(preferredReview).map((w) => w.id).toList(),
            ),
            allWords: exercisePool,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final minStudyWords = ref.watch(appConfigProvider).setCalismaMinKelime;
    final wordsAsync = ref.watch(listWordsProvider(widget.summary.list.id));
    final progressMap =
        ref.watch(allWordProgressMapProvider).asData?.value ?? const {};
    final difficultIds = ref.watch(effectiveDifficultWordIdsProvider);
    final liveSummaries =
        ref.watch(userListSummariesProvider).asData?.value ?? const [];
    final soundEnabled =
        ref.watch(soundEnabledProvider).asData?.value ?? true;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 80;
    final activeSummary = liveSummaries
            .where((s) => s.list.id == widget.summary.list.id)
            .firstOrNull ??
        widget.summary;

    final ratio = activeSummary.totalWords > 0
        ? (activeSummary.learnedWords / activeSummary.totalWords)
            .clamp(0.0, 1.0)
        : 0.0;

    final loadedWords = wordsAsync.asData?.value;
    final nowUtcMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final hasUnlearned = loadedWords != null
        ? loadedWords.any((w) => !(progressMap[w.id]?.ilkOgrenmeBitti ?? false))
        : activeSummary.learnedWords < activeSummary.totalWords;
    final dueInListCount = loadedWords != null
        ? loadedWords.where((w) {
            final p = progressMap[w.id];
            return p != null && DueSchedule.isRowDue(p, nowUtcMs: nowUtcMs);
          }).length
        : 0;
    final canTriggerStudy =
        activeSummary.canStudy && (hasUnlearned || dueInListCount > 0);
    final studyButtonLabel = !activeSummary.canStudy || hasUnlearned
        ? l10n.actionStudy
        : (dueInListCount > 0
            ? '${l10n.homeReviewBigButton} · $dueInListCount'
            : l10n.noDueWordsNow);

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
              if (!keyboardOpen) ...[
                // Üst ilerleme kartı
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.systemWordsCount(activeSummary.totalWords),
                                style: const TextStyle(
                                  fontSize: 15,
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
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 6,
                            backgroundColor:
                                AppColors.divider.withValues(alpha: 0.5),
                            color: AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Çalış / Tekrar düğmesi
                FilledButton(
                  key: const Key('list_detail_study_button'),
                  onPressed: canTriggerStudy
                      ? () => _startStudy(context, activeSummary.list.id)
                      : null,
                  child: Text(studyButtonLabel),
                ),
                if (!activeSummary.canStudy) ...[
                  const SizedBox(height: 6),
                  Text(
                    l10n.listMissingWordsHint(
                      activeSummary.totalWords,
                      minStudyWords,
                      activeSummary.missingForStudy,
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
              ],

              // Kelime listesi + arama + basamak filtresi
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

                    final needle = _query.trim().toLowerCase();
                    final difficultWordsInList = words
                        .where((w) => difficultIds.contains(w.id))
                        .toList();
                    final filtered = words.where((w) {
                      final stage = WordStage.fromDogruSayaci(
                        progressMap[w.id]?.dogruSayaci ?? 0,
                      );
                      if (_onlyDifficult) {
                        if (!difficultIds.contains(w.id)) return false;
                      } else if (_stageFilter != null &&
                          stage != _stageFilter) {
                        return false;
                      }
                      if (needle.isNotEmpty) {
                        final matchEn = w.en.toLowerCase().contains(needle);
                        final matchTr = w.tr.toLowerCase().contains(needle);
                        final matchNote = (w.notMetni ?? '')
                            .toLowerCase()
                            .contains(needle);
                        if (!matchEn && !matchTr && !matchNote) return false;
                      }
                      return true;
                    }).toList();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (words.length >= 3) ...[
                          TextField(
                            key: const Key('list_detail_search_input'),
                            controller: _searchCtrl,
                            onChanged: (v) => setState(() => _query = v),
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 15,
                            ),
                            decoration: InputDecoration(
                              hintText: l10n.searchWordsHint,
                              hintStyle: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 14,
                              ),
                              prefixIcon: Icon(
                                Icons.search,
                                size: 20,
                                color: AppColors.textSecondary,
                              ),
                              suffixIcon: _query.isNotEmpty
                                  ? IconButton(
                                      icon: Icon(
                                        Icons.close,
                                        size: 18,
                                        color: AppColors.textSecondary,
                                      ),
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        setState(() => _query = '');
                                      },
                                    )
                                  : null,
                              isDense: true,
                              filled: true,
                              fillColor: AppColors.card,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide:
                                    BorderSide(color: AppColors.divider),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: AppColors.accent,
                                  width: 1.6,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final (stage, label, keyName) in [
                                (null, l10n.levelFilterAll, 'all'),
                                (WordStage.yeni, l10n.sessionStageNew, 'new'),
                                (
                                  WordStage.pekisiyor,
                                  l10n.sessionStageReinforcing,
                                  'reinforcing',
                                ),
                                (
                                  WordStage.oturmus,
                                  l10n.sessionStageMastered,
                                  'mastered',
                                ),
                              ]) ...[
                                _FilterChipPill(
                                  key: Key('list_stage_filter_$keyName'),
                                  label: label,
                                  selected:
                                      !_onlyDifficult && _stageFilter == stage,
                                  onTap: () => setState(() {
                                    _onlyDifficult = false;
                                    _stageFilter = stage;
                                  }),
                                ),
                                const SizedBox(width: 8),
                              ],
                              _FilterChipPill(
                                key: const Key('list_stage_filter_hard'),
                                label: difficultWordsInList.isNotEmpty
                                    ? '${l10n.difficultFilterLabel} (${difficultWordsInList.length})'
                                    : l10n.difficultFilterLabel,
                                selected: _onlyDifficult,
                                onTap: () => setState(() {
                                  _onlyDifficult = !_onlyDifficult;
                                  if (_onlyDifficult) _stageFilter = null;
                                }),
                              ),
                            ],
                          ),
                        ),
                        if (_onlyDifficult &&
                            difficultWordsInList.isNotEmpty &&
                            !keyboardOpen) ...[
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            key: const Key('list_study_difficult_button'),
                            onPressed: () => launchDifficultWordsSession(
                              context,
                              ref,
                              targetWords: difficultWordsInList
                                  .map(UserWordsRepository.toExerciseWord)
                                  .toList(),
                              sourceByWordId: {
                                for (final w in difficultWordsInList)
                                  w.id: WordSource.kendi,
                              },
                            ),
                            icon: const Icon(Icons.replay_rounded, size: 18),
                            label: Text(
                              l10n.studyDifficultWordsButton(
                                difficultWordsInList.length,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Expanded(
                          child: filtered.isEmpty
                              ? Center(
                                  child: Text(
                                    l10n.noMatchingWordsFound,
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                )
                              : Card(
                                  clipBehavior: Clip.antiAlias,
                                  child: ListView.separated(
                                    itemCount: filtered.length,
                                    separatorBuilder: (_, _) => Divider(
                                      height: 1,
                                      color: AppColors.divider,
                                    ),
                                    itemBuilder: (context, i) {
                                      final item = filtered[i];
                                      final stage = WordStage.fromDogruSayaci(
                                        progressMap[item.id]?.dogruSayaci ?? 0,
                                      );
                                      final isDifficult =
                                          difficultIds.contains(item.id);
                                      return _WordRow(
                                        word: item,
                                        stage: stage,
                                        isDifficult: isDifficult,
                                        soundEnabled: soundEnabled,
                                        onSpeak: () => ref
                                            .read(pronunciationPlayerProvider)
                                            .playWord(
                                              UserWordsRepository
                                                  .toExerciseWord(item),
                                            ),
                                        onToggleDifficult: () =>
                                            toggleDifficultWordAction(
                                              context,
                                              ref,
                                              wordId: item.id,
                                              wordEn: item.en,
                                            ),
                                        onDelete: () =>
                                            confirmAndDeleteUserWord(
                                              context,
                                              ref,
                                              item,
                                            ),
                                        onTap: () async {
                                          await Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                              builder: (_) => WordDetailScreen(
                                                word: item,
                                                stage: stage,
                                              ),
                                            ),
                                          );
                                        },
                                      );
                                    },
                                  ),
                                ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              if (!keyboardOpen) ...[
                const SizedBox(height: 12),

                // Alt çerçeveli "Kelime ekle" düğmesi — bu listeyi otomatik seçer
                SizedBox(
                  height: 50,
                  child: OutlinedButton(
                    key: const Key('list_detail_add_word_button'),
                    onPressed: () {
                      ref
                          .read(preselectedAddWordListIdProvider.notifier)
                          .selectList(activeSummary.list.id);
                      ref
                          .read(selectedTabProvider.notifier)
                          .select(AppTab.addWord);
                      Navigator.of(context).pop();
                    },
                    child: Text(l10n.addWordTitle),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

final listWordsProvider =
    StreamProvider.family<List<UserWordRow>, String>((ref, listId) {
  return ref.watch(userWordsRepositoryProvider).watchWordsInList(listId);
});

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.accent.withValues(alpha: 0.18)
              : AppColors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.divider,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.accentLight : AppColors.textSecondary,
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}

class _WordRow extends StatelessWidget {
  const _WordRow({
    required this.word,
    required this.stage,
    required this.isDifficult,
    required this.soundEnabled,
    required this.onSpeak,
    required this.onToggleDifficult,
    required this.onDelete,
    required this.onTap,
  });

  final UserWordRow word;
  final WordStage stage;
  final bool isDifficult;
  final bool soundEnabled;
  final VoidCallback onSpeak;
  final VoidCallback onToggleDifficult;
  final VoidCallback onDelete;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hasNote =
        word.notMetni != null && word.notMetni!.trim().isNotEmpty;
    final (label, dotColor) = switch (stage) {
      WordStage.oturmus => (l10n.sessionStageMastered, AppColors.correct),
      WordStage.pekisiyor => (
          l10n.sessionStageReinforcing,
          AppColors.accentLight,
        ),
      WordStage.yeni => (l10n.sessionStageNew, AppColors.textSecondary),
    };

    return InkWell(
      key: Key('list_word_row_${word.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            if (soundEnabled)
              GestureDetector(
                key: Key('list_word_speak_${word.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: onSpeak,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(2, 6, 10, 6),
                  child: Icon(
                    Icons.volume_up_outlined,
                    size: 18,
                    color: AppColors.accentLight,
                  ),
                ),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          word.en,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '  ·  ',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 14,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          word.tr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (hasNote)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Row(
                        children: [
                          Icon(
                            Icons.sticky_note_2_outlined,
                            size: 12.5,
                            color: AppColors.accentLight,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              word.notMetni!.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: dotColor,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            GestureDetector(
              key: Key('list_word_difficult_${word.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: onToggleDifficult,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  isDifficult
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  size: 19,
                  color: isDifficult
                      ? AppColors.reviewAccent
                      : AppColors.textSecondary,
                ),
              ),
            ),
            GestureDetector(
              key: Key('list_word_delete_${word.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: onDelete,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 2, 6),
                child: Icon(
                  Icons.delete_outline,
                  size: 19,
                  color: AppColors.wrong.withValues(alpha: 0.85),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
