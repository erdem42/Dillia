import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/learning/word_state.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../word_selection/flashcard_screen.dart';
import '../word_selection/pronunciation_player.dart';
import '../word_selection/word_selection_screen.dart';

enum _SystemStageFilter { all, yeni, pekisiyor, oturmus, zor }

final _learnedSystemWordsProvider =
    FutureProvider<List<ContentWord>>((ref) async {
  final progressMap = await ref.watch(allWordProgressMapProvider.future);
  final learnedIds = [
    for (final entry in progressMap.entries)
      if (entry.value.ilkOgrenmeBitti) entry.key,
  ];
  if (learnedIds.isEmpty) return const [];
  return ref.watch(contentRepositoryProvider).getWordsByIds(learnedIds);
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
    final soundEnabled =
        ref.watch(soundEnabledProvider).asData?.value ?? true;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 80;

    final learnedWords = learnedAsync.asData?.value ?? const [];
    final needle = _query.trim().toLowerCase();

    final visibleWords = learnedWords.where((w) {
      final row = progressMap[w.id];
      final stage = WordStage.fromDogruSayaci(row?.dogruSayaci ?? 0);
      final isDifficult = row?.zor ?? false;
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
        if (!matchEn && !matchTr) return false;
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
                    ref
                      ..invalidate(allWordProgressMapProvider)
                      ..invalidate(_learnedSystemWordsProvider)
                      ..invalidate(homeDashboardStatsProvider);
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
                        (_SystemStageFilter.zor, l10n.difficultBadge, 'hard'),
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
                                    final isDifficult = row?.zor ?? false;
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
                                      onTap: () => Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              FlashcardScreen(word: w),
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 11,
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
                                                      .fromLTRB(2, 4, 10, 4),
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
                                              child: Text.rich(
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
                                                      text: '  ·  ${w.tr}',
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
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            if (isDifficult) ...[
                                              const SizedBox(width: 6),
                                              Text(
                                                l10n.difficultBadge,
                                                style: TextStyle(
                                                  color: AppColors.wrong,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                            const SizedBox(width: 8),
                                            Container(
                                              width: 7,
                                              height: 7,
                                              decoration: BoxDecoration(
                                                color: dotColor,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              label,
                                              style: TextStyle(
                                                color: dotColor,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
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
