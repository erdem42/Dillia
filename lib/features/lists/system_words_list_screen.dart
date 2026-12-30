import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/learning/word_state.dart';
import '../../core/repositories/review_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../word_selection/flashcard_screen.dart';
import '../word_selection/pronunciation_player.dart';
import '../word_selection/word_selection_screen.dart';
import 'difficult_words_screen.dart';
import 'word_note_sheet.dart';

enum _SystemStageFilter { all, yeni, pekisiyor, oturmus, zor }

final _learnedSystemWordsProvider = StreamProvider<List<ContentWord>>((ref) {
  final progressMap =
      ref.watch(allWordProgressMapProvider).asData?.value ?? const {};
  final learnedIds = [
    for (final entry in progressMap.entries)
      if (entry.value.ilkOgrenmeBitti) entry.key,
  ];
  if (learnedIds.isEmpty) return Stream.value(const []);
  return ref.watch(contentRepositoryProvider).watchWordsByIds(learnedIds);
});

/// Listeler → "Sistem kelimeleri" ekranı:
/// - Tüm sistem kelimeleri yerine YALNIZCA öğrenilen sistem kelimelerini gösterir.
/// - Minimal kelime satırları, arama kutusu, basamak/durum filtreleri ve tek dokunuş ses içerir.
class SystemWordsListScreen extends ConsumerStatefulWidget {
  const SystemWordsListScreen({super.key});

  @override
  ConsumerState<SystemWordsListScreen> createState() =>
      _SystemWordsListScreenState();
}

class _SystemWordsListScreenState extends ConsumerState<SystemWordsListScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  _SystemStageFilter _filter = _SystemStageFilter.all;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final learnedAsync = ref.watch(_learnedSystemWordsProvider);
    final progressMap =
        ref.watch(allWordProgressMapProvider).asData?.value ?? const {};
    final difficultIds = ref.watch(effectiveDifficultWordIdsProvider);
    final wordNotesMap = ref.watch(effectiveWordNotesMapProvider);
    final soundEnabled =
        ref.watch(soundEnabledProvider).asData?.value ?? true;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 80;

    final learnedWords = learnedAsync.asData?.value ?? const [];
    final difficultSystemWords =
        learnedWords.where((w) => difficultIds.contains(w.id)).toList();
    final needle = _query.trim().toLowerCase();

    final visibleWords = learnedWords.where((w) {
      final row = progressMap[w.id];
      final stage = WordStage.fromDogruSayaci(row?.dogruSayaci ?? 0);
      final isDifficult = difficultIds.contains(w.id);
      final matchesFilter = switch (_filter) {
        _SystemStageFilter.all => true,
        _SystemStageFilter.yeni => stage == WordStage.yeni,
        _SystemStageFilter.pekisiyor => stage == WordStage.pekisiyor,
        _SystemStageFilter.oturmus => stage == WordStage.oturmus,
        _SystemStageFilter.zor => isDifficult,
      };
      if (!matchesFilter) return false;
      if (needle.isNotEmpty) {
        final matchEn = w.en.toLowerCase().contains(needle);
        final matchTr = w.tr.toLowerCase().contains(needle);
        final matchNote =
            (wordNotesMap[w.id] ?? '').toLowerCase().contains(needle);
        if (!matchEn && !matchTr && !matchNote) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      key: const Key('screen_system_words_list'),
      appBar: AppBar(
        title: Text(
          l10n.systemWordsTitle,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                l10n.learnedWordsOnlyBadge(learnedWords.length),
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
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
                FilledButton(
                  key: const Key('system_words_select_new_button'),
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const WordSelectionScreen(),
                      ),
                    );
                  },
                  child: Text(l10n.systemWordsSelectNewButton),
                ),
                const SizedBox(height: 12),
              ],
              if (learnedWords.isNotEmpty) ...[
                TextField(
                  key: const Key('system_words_search_input'),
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
                      borderSide: BorderSide(color: AppColors.divider),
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
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (f, label, keyName) in [
                        (_SystemStageFilter.all, l10n.levelFilterAll, 'all'),
                        (_SystemStageFilter.yeni, l10n.sessionStageNew, 'new'),
                        (
                          _SystemStageFilter.pekisiyor,
                          l10n.sessionStageReinforcing,
                          'reinforcing',
                        ),
                        (
                          _SystemStageFilter.oturmus,
                          l10n.sessionStageMastered,
                          'mastered',
                        ),
                        (
                          _SystemStageFilter.zor,
                          difficultSystemWords.isNotEmpty
                              ? '${l10n.difficultFilterLabel} (${difficultSystemWords.length})'
                              : l10n.difficultFilterLabel,
                          'hard',
                        ),
                      ]) ...[
                        _SystemFilterPill(
                          key: Key('system_stage_filter_$keyName'),
                          label: label,
                          selected: _filter == f,
                          onTap: () => setState(() => _filter = f),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                if (_filter == _SystemStageFilter.zor &&
                    difficultSystemWords.isNotEmpty &&
                    !keyboardOpen) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('system_words_study_difficult_button'),
                    onPressed: () => launchDifficultWordsSession(
                      context,
                      ref,
                      targetWords: difficultSystemWords,
                      sourceByWordId: {
                        for (final w in difficultSystemWords)
                          w.id: WordSource.sistem,
                      },
                    ),
                    icon: const Icon(Icons.replay_rounded, size: 18),
                    label: Text(
                      l10n.studyDifficultWordsButton(
                        difficultSystemWords.length,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
              ],
              Expanded(
                child: learnedAsync.isLoading && !learnedAsync.hasValue
                    ? const Center(child: CircularProgressIndicator())
                    : learnedWords.isEmpty
                        ? Center(
                            child: Text(
                              l10n.noLearnedSystemWordsYet,
                              key: const Key('system_words_empty_learned'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 15,
                              ),
                            ),
                          )
                        : visibleWords.isEmpty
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
                                  itemCount: visibleWords.length,
                                  separatorBuilder: (_, _) => Divider(
                                    height: 1,
                                    color: AppColors.divider
                                        .withValues(alpha: 0.55),
                                  ),
                                  itemBuilder: (context, index) {
                                    final w = visibleWords[index];
                                    final row = progressMap[w.id];
                                    final stage = WordStage.fromDogruSayaci(
                                      row?.dogruSayaci ?? 0,
                                    );
                                    final isDifficult =
                                        difficultIds.contains(w.id);
                                    final noteText = wordNotesMap[w.id];
                                    final hasNote = noteText != null &&
                                        noteText.trim().isNotEmpty;
                                    final (label, dotColor) = switch (stage) {
                                      WordStage.oturmus => (
                                          l10n.sessionStageMastered,
                                          AppColors.correct,
                                        ),
                                      WordStage.pekisiyor => (
                                          l10n.sessionStageReinforcing,
                                          AppColors.accentLight,
                                        ),
                                      WordStage.yeni => (
                                          l10n.sessionStageNew,
                                          AppColors.textSecondary,
                                        ),
                                    };

                                    return InkWell(
                                      key: Key('system_word_row_${w.id}'),
                                      onTap: () => Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => FlashcardScreen(
                                            word: w,
                                            words: visibleWords,
                                            initialIndex: index,
                                          ),
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 9,
                                        ),
                                        child: Row(
                                          children: [
                                            if (soundEnabled) ...[
                                              GestureDetector(
                                                key: Key(
                                                  'system_word_speak_${w.id}',
                                                ),
                                                behavior:
                                                    HitTestBehavior.opaque,
                                                onTap: () => ref
                                                    .read(
                                                      pronunciationPlayerProvider,
                                                    )
                                                    .playWord(w),
                                                child: Padding(
                                                  padding: const EdgeInsets
                                                      .fromLTRB(2, 6, 10, 6),
                                                  child: Icon(
                                                    Icons.volume_up_outlined,
                                                    size: 18,
                                                    color:
                                                        AppColors.accentLight,
                                                  ),
                                                ),
                                              ),
                                            ],
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text.rich(
                                                    TextSpan(
                                                      children: [
                                                        TextSpan(
                                                          text: w.en,
                                                          style: TextStyle(
                                                            color: AppColors
                                                                .textPrimary,
                                                            fontSize: 15.5,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                        ),
                                                        TextSpan(
                                                          text:
                                                              '  ·  ${w.tr}',
                                                          style: TextStyle(
                                                            color: AppColors
                                                                .textSecondary,
                                                            fontSize: 14,
                                                            fontWeight:
                                                                FontWeight.w500,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                  if (hasNote)
                                                    Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                            top: 2,
                                                          ),
                                                      child: Text(
                                                        noteText.trim(),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          color: AppColors
                                                              .accentLight,
                                                          fontSize: 11.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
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
                                              key: Key(
                                                'system_word_note_${w.id}',
                                              ),
                                              behavior: HitTestBehavior.opaque,
                                              onTap: () => showWordNoteSheet(
                                                context,
                                                ref,
                                                wordId: w.id,
                                                wordEn: w.en,
                                                wordTr: w.tr,
                                              ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.all(6),
                                                child: Icon(
                                                  hasNote
                                                      ? Icons
                                                          .sticky_note_2_rounded
                                                      : Icons.note_add_outlined,
                                                  size: 18,
                                                  color: hasNote
                                                      ? AppColors.accentLight
                                                      : AppColors.textSecondary,
                                                ),
                                              ),
                                            ),
                                            GestureDetector(
                                              key: Key(
                                                'system_word_difficult_${w.id}',
                                              ),
                                              behavior: HitTestBehavior.opaque,
                                              onTap: () =>
                                                  toggleDifficultWordAction(
                                                    context,
                                                    ref,
                                                    wordId: w.id,
                                                    wordEn: w.en,
                                                  ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.all(6),
                                                child: Icon(
                                                  isDifficult
                                                      ? Icons.bookmark_rounded
                                                      : Icons
                                                          .bookmark_border_rounded,
                                                  size: 19,
                                                  color: isDifficult
                                                      ? AppColors.reviewAccent
                                                      : AppColors.textSecondary,
                                                ),
                                              ),
                                            ),
                                            GestureDetector(
                                              key: Key(
                                                'system_word_delete_${w.id}',
                                              ),
                                              behavior: HitTestBehavior.opaque,
                                              onTap: () =>
                                                  confirmAndDeleteLearnedSystemWord(
                                                    context,
                                                    ref,
                                                    w,
                                                  ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.fromLTRB(
                                                      4,
                                                      6,
                                                      2,
                                                      6,
                                                    ),
                                                child: Icon(
                                                  Icons.delete_outline,
                                                  size: 19,
                                                  color: AppColors.wrong
                                                      .withValues(alpha: 0.85),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SystemFilterPill extends StatelessWidget {
  const _SystemFilterPill({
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
