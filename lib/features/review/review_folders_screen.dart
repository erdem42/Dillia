import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/database/user_database.dart';
import '../../core/learning/due_schedule.dart';
import '../../core/learning/review_session.dart';
import '../../core/learning/word_state.dart';
import '../../core/quota/local_day.dart';
import '../../core/repositories/review_repository.dart';
import '../../core/repositories/settings_repository.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../word_selection/pronunciation_player.dart';
import 'review_session_screen.dart';

enum _ReviewFolderMode { batches, topics, stage, custom }

final _activeOwnWordsForFoldersProvider = StreamProvider<List<UserWordRow>>(
  (ref) => ref.watch(userWordsRepositoryProvider).watchAllActiveWords(),
);

class _ReviewFolderGroup {
  const _ReviewFolderGroup({
    required this.id,
    required this.title,
    required this.icon,
    required this.accentColor,
    required this.words,
    this.isCustom = false,
  });

  final String id;
  final String title;
  final IconData icon;
  final Color accentColor;
  final List<ContentWord> words;
  final bool isCustom;
}

/// Biriken tekrarları anlamlı ve yönetilebilir klasörlere ayıran ekran:
/// 1. Paketler: Oturum kelime sayısına göre (örn. 10'arlı) sıralı tekrar klasörleri
/// 2. Konular / Listeler: Sistem kelimelerinde kategoriye, kendi kelimelerinde listeye göre klasörler
/// 3. Durum: Gecikmiş, Bugün gelen, Zorlanılan ve Basamak (Yeni/Pekişiyor/Oturmuş) klasörleri
/// 4. Özel: Kullanıcının kendi oluşturup kelimeleri seçerek grupladığı özel klasörler
class ReviewFoldersScreen extends ConsumerStatefulWidget {
  const ReviewFoldersScreen({
    super.key,
    this.initialSource = WordSource.sistem,
  });

  final WordSource initialSource;

  @override
  ConsumerState<ReviewFoldersScreen> createState() =>
      _ReviewFoldersScreenState();
}

class _ReviewFoldersScreenState extends ConsumerState<ReviewFoldersScreen> {
  late WordSource _source = widget.initialSource;
  _ReviewFolderMode _mode = _ReviewFolderMode.batches;

  static String _capitalizeLabel(String raw, String fallback) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return fallback;
    return trimmed[0].toUpperCase() + trimmed.substring(1);
  }

  Future<void> _startFolderReview(
    List<ContentWord> folderWords,
    List<ContentWord> fullSourcePool,
  ) async {
    if (folderWords.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReviewSessionScreen(
          initialState: ReviewSessionState.start(
            kaynak: _source,
            wordIds: folderWords.map((w) => w.id).toList(),
          ),
          allWords: fullSourcePool,
        ),
      ),
    );
  }

  Future<void> _openFolderPreviewSheet(
    _ReviewFolderGroup folder,
    List<ContentWord> fullSourcePool,
  ) async {
    final l10n = AppLocalizations.of(context);
    final soundEnabled =
        ref.read(soundEnabledProvider).asData?.value ?? true;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.76,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(folder.icon, color: folder.accentColor, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        folder.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      l10n.systemWordsCount(folder.words.length),
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: folder.words.length,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        color: AppColors.divider.withValues(alpha: 0.5),
                      ),
                      itemBuilder: (_, idx) {
                        final w = folder.words[idx];
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              if (soundEnabled)
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => ref
                                      .read(pronunciationPlayerProvider)
                                      .playWord(w),
                                  child: Padding(
                                    padding:
                                        const EdgeInsets.fromLTRB(2, 4, 10, 4),
                                    child: Icon(
                                      Icons.volume_up_outlined,
                                      size: 18,
                                      color: AppColors.accentLight,
                                    ),
                                  ),
                                ),
                              Expanded(
                                child: Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: w.en,
                                        style: TextStyle(
                                          color: AppColors.textPrimary,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                      ),
                                      TextSpan(
                                        text: '  ·  ${w.tr}',
                                        style: TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  key: const Key('review_folder_preview_start_button'),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _startFolderReview(folder.words, fullSourcePool);
                  },
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  label: Text(
                    '${l10n.reviewFolderStudyAction} (${folder.words.length})',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openCreateCustomFolderSheet(
    List<ContentWord> dueWords,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _CreateCustomReviewFolderSheet(
        kaynak: _source,
        dueWords: dueWords,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final progressMap =
        ref.watch(allWordProgressMapProvider).asData?.value ?? const {};
    final systemWords =
        ref.watch(contentWordsProvider).asData?.value ?? const [];
    final ownWordRows =
        ref.watch(_activeOwnWordsForFoldersProvider).asData?.value ?? const [];
    final listSummaries =
        ref.watch(userListSummariesProvider).asData?.value ?? const [];
    final preferredBatchSize =
        ref.watch(preferredReviewWordsCountProvider).asData?.value ?? 10;
    final difficultIds = ref.watch(effectiveDifficultWordIdsProvider);
    final deletedSysMap =
        ref.watch(deletedLearnedSystemWordsProvider).asData?.value ?? const {};
    final customFolders =
        ref.watch(customReviewFoldersProvider).asData?.value ?? const [];

    final nowLocal = DateTime.now();
    final nowMs = nowLocal.toUtc().millisecondsSinceEpoch;
    final todayDay = LocalDay.fromDateTime(nowLocal);

    final sysMap = {for (final w in systemWords) w.id: w};
    final ownRowMap = {for (final r in ownWordRows) r.id: r};
    final ownExerciseMap = {
      for (final r in ownWordRows) r.id: UserWordsRepository.toExerciseWord(r),
    };
    final listNameById = {
      for (final s in listSummaries) s.list.id: s.list.ad,
    };

    bool isDueRow(WordProgressRow p, WordSource targetSource) {
      if (p.kaynak != targetSource.value) return false;
      if (targetSource == WordSource.kendi &&
          !ownRowMap.containsKey(p.kelimeId)) {
        return false;
      }
      if (targetSource == WordSource.sistem &&
          (!sysMap.containsKey(p.kelimeId) ||
              deletedSysMap.containsKey(p.kelimeId))) {
        return false;
      }
      return DueSchedule.isRowDue(p, nowUtcMs: nowMs);
    }

    int compareDueRows(WordProgressRow a, WordProgressRow b) =>
        (DueSchedule.effectiveDueUtcMsForRow(a) ?? 0)
            .compareTo(DueSchedule.effectiveDueUtcMsForRow(b) ?? 0);

    final dueSystemRows = [
      for (final p in progressMap.values)
        if (isDueRow(p, WordSource.sistem)) p,
    ]..sort(compareDueRows);

    final dueOwnRows = [
      for (final p in progressMap.values)
        if (isDueRow(p, WordSource.kendi)) p,
    ]..sort(compareDueRows);

    final activeRows =
        _source == WordSource.sistem ? dueSystemRows : dueOwnRows;
    final activeWordLookup =
        _source == WordSource.sistem ? sysMap : ownExerciseMap;
    final ownPool = ownExerciseMap.values.toList();
    if (ownPool.length < 4 && systemWords.isNotEmpty) {
      final existingEn = {for (final w in ownPool) w.en.toLowerCase()};
      for (final sw in systemWords) {
        if (existingEn.add(sw.en.toLowerCase())) {
          ownPool.add(sw);
          if (ownPool.length >= 12) break;
        }
      }
    }
    final fullPool = _source == WordSource.sistem ? systemWords : ownPool;

    final dueWords = [
      for (final r in activeRows)
        if (activeWordLookup[r.kelimeId] != null)
          activeWordLookup[r.kelimeId]!,
    ];

    // Klasör gruplarını seçili sekmeye göre oluştur
    final folders = <_ReviewFolderGroup>[];
    final safeBatch = preferredBatchSize.clamp(5, 50);

    switch (_mode) {
      case _ReviewFolderMode.batches:
        for (var i = 0; i < dueWords.length; i += safeBatch) {
          final end = (i + safeBatch < dueWords.length)
              ? i + safeBatch
              : dueWords.length;
          final folderIdx = (i ~/ safeBatch) + 1;
          folders.add(
            _ReviewFolderGroup(
              id: 'batch_$folderIdx',
              title: l10n.reviewFolderBatchName(folderIdx),
              icon: Icons.folder_outlined,
              accentColor: AppColors.reviewAccent,
              words: dueWords.sublist(i, end),
            ),
          );
        }

      case _ReviewFolderMode.topics:
        final byTopic = <String, List<ContentWord>>{};
        for (final w in dueWords) {
          final topic = _source == WordSource.sistem
              ? _capitalizeLabel(w.kategori, l10n.reviewFolderGeneralTopic)
              : (listNameById[ownRowMap[w.id]?.listeId] ??
                  l10n.defaultUserListName);
          byTopic.putIfAbsent(topic, () => []).add(w);
        }
        final sortedTopics = byTopic.entries.toList()
          ..sort((a, b) => b.value.length.compareTo(a.value.length));
        for (final entry in sortedTopics) {
          folders.add(
            _ReviewFolderGroup(
              id: 'topic_${entry.key}',
              title: entry.key,
              icon: Icons.folder_special_outlined,
              accentColor: AppColors.accentLight,
              words: entry.value,
            ),
          );
        }

      case _ReviewFolderMode.stage:
        final overdue = <ContentWord>[];
        final todayDue = <ContentWord>[];
        final difficultDue = <ContentWord>[];
        final stageNew = <ContentWord>[];
        final stageReinforcing = <ContentWord>[];
        final stageMastered = <ContentWord>[];

        for (final r in activeRows) {
          final w = activeWordLookup[r.kelimeId];
          if (w == null) continue;
          final effDue = DueSchedule.effectiveDueUtcMsForRow(r) ?? nowMs;
          final dueDay = LocalDay.fromDateTime(
            DateTime.fromMillisecondsSinceEpoch(effDue, isUtc: true).toLocal(),
          );
          if (dueDay < todayDay) {
            overdue.add(w);
          } else {
            todayDue.add(w);
          }
          if (difficultIds.contains(w.id)) {
            difficultDue.add(w);
          }
          switch (WordStage.fromDogruSayaci(r.dogruSayaci)) {
            case WordStage.yeni:
              stageNew.add(w);
            case WordStage.pekisiyor:
              stageReinforcing.add(w);
            case WordStage.oturmus:
              stageMastered.add(w);
          }
        }

        if (overdue.isNotEmpty) {
          folders.add(
            _ReviewFolderGroup(
              id: 'stage_overdue',
              title: l10n.reviewFolderOverdueTitle,
              icon: Icons.history_toggle_off_rounded,
              accentColor: AppColors.wrong,
              words: overdue,
            ),
          );
        }
        if (todayDue.isNotEmpty) {
          folders.add(
            _ReviewFolderGroup(
              id: 'stage_today',
              title: l10n.reviewFolderTodayDueTitle,
              icon: Icons.today_rounded,
              accentColor: AppColors.reviewAccent,
              words: todayDue,
            ),
          );
        }
        if (difficultDue.isNotEmpty) {
          folders.add(
            _ReviewFolderGroup(
              id: 'stage_difficult',
              title: l10n.reviewFolderDifficultDueTitle,
              icon: Icons.bookmark_rounded,
              accentColor: AppColors.reviewAccent,
              words: difficultDue,
            ),
          );
        }
        if (stageNew.isNotEmpty) {
          folders.add(
            _ReviewFolderGroup(
              id: 'stage_new',
              title: l10n.sessionStageNew,
              icon: Icons.fiber_new_outlined,
              accentColor: AppColors.textSecondary,
              words: stageNew,
            ),
          );
        }
        if (stageReinforcing.isNotEmpty) {
          folders.add(
            _ReviewFolderGroup(
              id: 'stage_reinforcing',
              title: l10n.sessionStageReinforcing,
              icon: Icons.trending_up_rounded,
              accentColor: AppColors.accentLight,
              words: stageReinforcing,
            ),
          );
        }
        if (stageMastered.isNotEmpty) {
          folders.add(
            _ReviewFolderGroup(
              id: 'stage_mastered',
              title: l10n.sessionStageMastered,
              icon: Icons.verified_outlined,
              accentColor: AppColors.correct,
              words: stageMastered,
            ),
          );
        }

      case _ReviewFolderMode.custom:
        final dueWordLookup = {for (final w in dueWords) w.id: w};
        for (final cf in customFolders) {
          if (cf.kaynak != _source.value) continue;
          final resolved = [
            for (final wid in cf.wordIds)
              if (dueWordLookup[wid] != null) dueWordLookup[wid]!,
          ];
          if (resolved.isEmpty) continue;
          folders.add(
            _ReviewFolderGroup(
              id: cf.id,
              title: cf.name,
              icon: Icons.create_new_folder_outlined,
              accentColor: AppColors.accentLight,
              words: resolved,
              isCustom: true,
            ),
          );
        }
    }

    final firstBatchWords = dueWords.take(safeBatch).toList();

    return Scaffold(
      key: const Key('screen_review_folders'),
      appBar: AppBar(
        title: Text(
          l10n.reviewFoldersTitle,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Hem Sistem hem Kendi kelimeler varsa kaynak seçici
              if (dueSystemRows.isNotEmpty && dueOwnRows.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _ModeTabButton(
                          key: const Key('review_folders_source_system'),
                          label:
                              '${l10n.systemWordsTitle} (${dueSystemRows.length})',
                          selected: _source == WordSource.sistem,
                          onTap: () =>
                              setState(() => _source = WordSource.sistem),
                        ),
                      ),
                      Expanded(
                        child: _ModeTabButton(
                          key: const Key('review_folders_source_own'),
                          label:
                              '${l10n.ownWordsSectionTitle} (${dueOwnRows.length})',
                          selected: _source == WordSource.kendi,
                          onTap: () =>
                              setState(() => _source = WordSource.kendi),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Üst özet + Hızlı başlangıç kartı
              if (dueWords.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.reviewSurface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.reviewAccent.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.reviewAccent
                                  .withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.folder_copy_outlined,
                              color: AppColors.reviewAccent,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              l10n.reviewFoldersHeroSubtitle(dueWords.length),
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 46,
                        child: FilledButton.icon(
                          key: const Key('review_folders_start_first_button'),
                          onPressed: () =>
                              _startFolderReview(firstBatchWords, fullPool),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.reviewAccent,
                            foregroundColor: Colors.black87,
                            minimumSize: const Size.fromHeight(46),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.play_arrow_rounded, size: 20),
                          label: Text(
                            l10n.reviewFolderStartFirstButton(
                              firstBatchWords.length,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // 4 Klasörleme Görünümü Sekmesi
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Row(
                  children: [
                    for (final (m, label, keyName) in [
                      (
                        _ReviewFolderMode.batches,
                        l10n.reviewFoldersTabBatches,
                        'batches',
                      ),
                      (
                        _ReviewFolderMode.topics,
                        l10n.reviewFoldersTabTopics,
                        'topics',
                      ),
                      (
                        _ReviewFolderMode.stage,
                        l10n.reviewFoldersTabStage,
                        'stage',
                      ),
                      (
                        _ReviewFolderMode.custom,
                        l10n.reviewFoldersTabCustom,
                        'custom',
                      ),
                    ])
                      Expanded(
                        child: _ModeTabButton(
                          key: Key('review_folders_tab_$keyName'),
                          label: label,
                          selected: _mode == m,
                          onTap: () => setState(() => _mode = m),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              if (_mode == _ReviewFolderMode.custom && dueWords.isNotEmpty) ...[
                OutlinedButton.icon(
                  key: const Key('review_folder_create_custom_button'),
                  onPressed: () => _openCreateCustomFolderSheet(dueWords),
                  icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                  label: Text(l10n.reviewFolderCreateCustomButton),
                ),
                const SizedBox(height: 10),
              ],

              // Klasör Kartları Listesi
              Expanded(
                child: dueWords.isEmpty
                    ? Center(
                        child: Text(
                          l10n.noDueWordsNow,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 15,
                          ),
                        ),
                      )
                    : folders.isEmpty
                        ? Center(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              child: Text(
                                l10n.reviewFolderCustomEmpty,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: folders.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, idx) {
                              final folder = folders[idx];
                              final preview = folder.words
                                  .take(4)
                                  .map((w) => w.en)
                                  .join(', ');
                              return Card(
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  key: Key('review_folder_card_${folder.id}'),
                                  onTap: () => _openFolderPreviewSheet(
                                    folder,
                                    fullPool,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      14,
                                      12,
                                      14,
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 42,
                                          height: 42,
                                          decoration: BoxDecoration(
                                            color: folder.accentColor
                                                .withValues(alpha: 0.14),
                                            borderRadius:
                                                BorderRadius.circular(13),
                                          ),
                                          child: Icon(
                                            folder.icon,
                                            color: folder.accentColor,
                                            size: 21,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${folder.title} · ${folder.words.length}',
                                                style: const TextStyle(
                                                  fontSize: 15.5,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                preview,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color:
                                                      AppColors.textSecondary,
                                                  fontSize: 12.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (folder.isCustom)
                                          IconButton(
                                            key: Key(
                                              'review_folder_delete_${folder.id}',
                                            ),
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: () => ref
                                                .read(
                                                  settingsRepositoryProvider,
                                                )
                                                .deleteCustomReviewFolder(
                                                  folder.id,
                                                ),
                                            icon: Icon(
                                              Icons.delete_outline,
                                              size: 19,
                                              color: AppColors.wrong,
                                            ),
                                          ),
                                        const SizedBox(width: 4),
                                        OutlinedButton(
                                          key: Key(
                                            'review_folder_study_${folder.id}',
                                          ),
                                          onPressed: () => _startFolderReview(
                                            folder.words,
                                            fullPool,
                                          ),
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(74, 38),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                          child: Text(
                                            l10n.reviewFolderStudyAction,
                                            style: const TextStyle(
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  const _ModeTabButton({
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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? AppColors.onAccent : AppColors.textSecondary,
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}

class _CreateCustomReviewFolderSheet extends ConsumerStatefulWidget {
  const _CreateCustomReviewFolderSheet({
    required this.kaynak,
    required this.dueWords,
  });

  final WordSource kaynak;
  final List<ContentWord> dueWords;

  @override
  ConsumerState<_CreateCustomReviewFolderSheet> createState() =>
      _CreateCustomReviewFolderSheetState();
}

class _CreateCustomReviewFolderSheetState
    extends ConsumerState<_CreateCustomReviewFolderSheet> {
  final TextEditingController _nameCtrl = TextEditingController();
  late final Set<String> _selectedIds = {
    for (final w in widget.dueWords.take(10)) w.id,
  };
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = l10n.validationEmptyListName);
      return;
    }
    if (_selectedIds.isEmpty) return;

    final folder = CustomReviewFolder(
      id: const Uuid().v4(),
      name: name,
      kaynak: widget.kaynak.value,
      wordIds: _selectedIds.toList(),
      createdAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
    );
    await ref
        .read(settingsRepositoryProvider)
        .saveCustomReviewFolder(folder);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 20 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.reviewFolderCreateCustomButton,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('custom_review_folder_name_input'),
                controller: _nameCtrl,
                maxLength: 50,
                buildCounter: (
                  _, {
                  required int currentLength,
                  required bool isFocused,
                  required int? maxLength,
                }) =>
                    null,
                decoration: InputDecoration(
                  hintText: l10n.reviewFolderCustomNameHint,
                  filled: true,
                  fillColor: AppColors.background,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: BorderSide(color: AppColors.divider),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: BorderSide(color: AppColors.accent, width: 1.7),
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 6),
                Text(
                  _error!,
                  style: TextStyle(color: AppColors.wrong, fontSize: 12.5),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                '${l10n.reviewFolderSelectWordsLabel} (${_selectedIds.length})',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Flexible(
                child: Material(
                  color: AppColors.background,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: AppColors.divider),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: widget.dueWords.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      color: AppColors.divider.withValues(alpha: 0.45),
                    ),
                    itemBuilder: (_, idx) {
                      final w = widget.dueWords[idx];
                      final checked = _selectedIds.contains(w.id);
                      return CheckboxListTile(
                        dense: true,
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: AppColors.accent,
                        checkColor: AppColors.onAccent,
                        value: checked,
                        title: Text(
                          '${w.en}  ·  ${w.tr}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onChanged: (val) => setState(() {
                          if (val == true) {
                            _selectedIds.add(w.id);
                          } else {
                            _selectedIds.remove(w.id);
                          }
                        }),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                key: const Key('custom_review_folder_save_button'),
                onPressed: _selectedIds.isEmpty ? null : _save,
                child: Text(l10n.actionCreate),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
