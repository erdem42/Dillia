import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/database/user_database.dart';
import '../../core/learning/review_session.dart';
import '../../core/learning/word_state.dart';
import '../../core/repositories/review_repository.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../review/review_session_screen.dart';
import '../word_selection/flashcard_screen.dart';
import '../word_selection/pronunciation_player.dart';
import 'list_word_manage_sheets.dart';
import 'word_detail_screen.dart';
import 'word_note_sheet.dart';

final _activeOwnWordsForDifficultProvider = StreamProvider<List<UserWordRow>>(
  (ref) => ref.watch(userWordsRepositoryProvider).watchAllActiveWords(),
);

/// Kelimeyi "Zorlanılan" listesine ekler veya çıkarır.
Future<bool> toggleDifficultWordAction(
  BuildContext context,
  WidgetRef ref, {
  required String wordId,
  required String wordEn,
  bool showSnack = true,
}) async {
  final l10n = AppLocalizations.of(context);
  final currentSet = ref.read(effectiveDifficultWordIdsProvider);
  final nextMarked = !currentSet.contains(wordId);

  await ref
      .read(settingsRepositoryProvider)
      .setWordDifficultMarked(wordId, marked: nextMarked);
  await ref
      .read(reviewRepositoryProvider)
      .setWordDifficultFlag(wordId, zor: nextMarked);

  if (showSnack && context.mounted) {
    final msg = nextMarked
        ? l10n.markedDifficultNotice(wordEn)
        : l10n.unmarkedDifficultNotice(wordEn);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          duration: const Duration(milliseconds: 1600),
        ),
      );
  }
  return nextMarked;
}

/// Öğrenilen bir sistem kelimesini onay alarak öğrenilenler ve tekrar listesinden siler.
Future<bool> confirmAndDeleteLearnedSystemWord(
  BuildContext context,
  WidgetRef ref,
  ContentWord word,
) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDeleteConfirmSheet(
    context,
    title: l10n.deleteLearnedSystemWordConfirmTitle,
    body: l10n.deleteLearnedSystemWordConfirmBody(word.en),
    confirmKey: Key('confirm_delete_system_word_${word.id}'),
  );
  if (!confirmed) return false;

  await ref.read(reviewRepositoryProvider).deleteLearnedWordProgress(word.id);
  await ref
      .read(settingsRepositoryProvider)
      .recordDeletedLearnedSystemWord(word.id);
  await ref
      .read(settingsRepositoryProvider)
      .setWordDifficultMarked(word.id, marked: false);

  if (context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.wordDeletedNotice(word.en)),
          duration: const Duration(milliseconds: 1600),
        ),
      );
  }
  return true;
}

/// Kullanıcının kendi kelimesini onay alarak siler (`silindi = true` + `word_progress` temizliği).
Future<bool> confirmAndDeleteUserWord(
  BuildContext context,
  WidgetRef ref,
  UserWordRow word,
) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDeleteConfirmSheet(
    context,
    title: l10n.deleteWordConfirmTitle,
    body: l10n.deleteWordConfirmBody,
    confirmKey: const Key('confirm_delete_word_button'),
  );
  if (!confirmed) return false;

  await ref.read(userWordsRepositoryProvider).softDeleteWord(word.id);
  await ref
      .read(settingsRepositoryProvider)
      .setWordDifficultMarked(word.id, marked: false);

  if (context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.wordDeletedNotice(word.en)),
          duration: const Duration(milliseconds: 1600),
        ),
      );
  }
  return true;
}

/// Verilen zorlanılan kelimeler için odaklı tekrar oturumu başlatır.
Future<void> launchDifficultWordsSession(
  BuildContext context,
  WidgetRef ref, {
  required List<ContentWord> targetWords,
  required Map<String, WordSource> sourceByWordId,
}) async {
  if (targetWords.isEmpty) return;

  final systemWords = await ref.read(contentRepositoryProvider).getAllWords();
  final ownRows =
      await ref.read(userWordsRepositoryProvider).getAllActiveWords();
  final ownWords = ownRows.map(UserWordsRepository.toExerciseWord).toList();

  final allPoolMap = <String, ContentWord>{
    for (final w in systemWords) w.id: w,
    for (final w in ownWords) w.id: w,
    for (final w in targetWords) w.id: w,
  };

  final primarySource =
      sourceByWordId[targetWords.first.id] ?? WordSource.sistem;

  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ReviewSessionScreen(
        initialState: ReviewSessionState.start(
          kaynak: primarySource,
          wordIds: targetWords.map((w) => w.id).toList(),
          wordSourcesByWordId: sourceByWordId,
          scoreOnlyWhenDue: true,
        ),
        allWords: allPoolMap.values.toList(),
        wordSourcesByWordId: sourceByWordId,
        scoreOnlyWhenDue: true,
      ),
    ),
  );
}

/// Zorlanılan kelimeler ekranı:
/// - İşaretlenen ve otomatik zor olarak belirlenen tüm aktif kelimeleri listeler.
/// - Tek dokunuşla "Zorlanılanları çalış" oturumu başlatır.
/// - Satır üzerinden dinleme, işareti kaldırma ve kelime silme sunar.
class DifficultWordsScreen extends ConsumerWidget {
  const DifficultWordsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final difficultIds = ref.watch(effectiveDifficultWordIdsProvider);
    final systemWords =
        ref.watch(contentWordsProvider).asData?.value ?? const [];
    final ownRows = ref.watch(_activeOwnWordsForDifficultProvider).asData?.value ??
        const [];
    final progressMap =
        ref.watch(allWordProgressMapProvider).asData?.value ?? const {};
    final wordNotesMap = ref.watch(effectiveWordNotesMapProvider);
    final soundEnabled =
        ref.watch(soundEnabledProvider).asData?.value ?? true;

    final sysMap = {for (final w in systemWords) w.id: w};
    final ownRowMap = {for (final w in ownRows) w.id: w};

    final entries = <({
      ContentWord word,
      UserWordRow? ownRow,
      WordSource source,
    })>[];
    for (final id in difficultIds) {
      final own = ownRowMap[id];
      if (own != null) {
        entries.add((
          word: UserWordsRepository.toExerciseWord(own),
          ownRow: own,
          source: WordSource.kendi,
        ));
      } else {
        final sys = sysMap[id];
        if (sys != null) {
          entries.add((
            word: sys,
            ownRow: null,
            source: WordSource.sistem,
          ));
        }
      }
    }

    return Scaffold(
      key: const Key('screen_difficult_words'),
      appBar: AppBar(
        title: Text(
          l10n.difficultWordsTitle,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          if (entries.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  l10n.systemWordsCount(entries.length),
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
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: entries.isEmpty
              ? Center(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 32,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: AppColors.reviewAccent
                                  .withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.bookmark_border_rounded,
                              size: 32,
                              color: AppColors.reviewAccent,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            l10n.difficultWordsEmptyTitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l10n.difficultWordsEmptyBody,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      key: const Key('difficult_words_start_study_button'),
                      onPressed: () => launchDifficultWordsSession(
                        context,
                        ref,
                        targetWords: [for (final e in entries) e.word],
                        sourceByWordId: {
                          for (final e in entries) e.word.id: e.source,
                        },
                      ),
                      icon: const Icon(Icons.replay_rounded, size: 20),
                      label: Text(
                        l10n.studyDifficultWordsButton(entries.length),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Expanded(
                      child: Card(
                        clipBehavior: Clip.antiAlias,
                        child: ListView.separated(
                          itemCount: entries.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            color: AppColors.divider.withValues(alpha: 0.55),
                          ),
                          itemBuilder: (context, index) {
                            final item = entries[index];
                            final stage = WordStage.fromDogruSayaci(
                              progressMap[item.word.id]?.dogruSayaci ?? 0,
                            );
                            final noteText = wordNotesMap[item.word.id];
                            final hasNote = noteText != null &&
                                noteText.trim().isNotEmpty;
                            return InkWell(
                              key: Key('difficult_word_row_${item.word.id}'),
                              onTap: () {
                                if (item.ownRow != null) {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => WordDetailScreen(
                                        word: item.ownRow!,
                                        stage: stage,
                                      ),
                                    ),
                                  );
                                } else {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => FlashcardScreen(
                                        word: item.word,
                                        words: [
                                          for (final e in entries) e.word,
                                        ],
                                        initialIndex: index,
                                      ),
                                    ),
                                  );
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    if (soundEnabled)
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => ref
                                            .read(pronunciationPlayerProvider)
                                            .playWord(item.word),
                                        icon: Icon(
                                          Icons.volume_up_outlined,
                                          size: 19,
                                          color: AppColors.accentLight,
                                        ),
                                      ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text.rich(
                                            TextSpan(
                                              children: [
                                                TextSpan(
                                                  text: item.word.en,
                                                  style: TextStyle(
                                                    color:
                                                        AppColors.textPrimary,
                                                    fontSize: 15.5,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                TextSpan(
                                                  text:
                                                      '  ·  ${item.word.tr}',
                                                  style: TextStyle(
                                                    color: AppColors
                                                        .textSecondary,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          if (hasNote)
                                            Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 2),
                                              child: Text(
                                                noteText.trim(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: AppColors.accentLight,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      key: Key(
                                        'difficult_word_note_${item.word.id}',
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      tooltip: l10n.addOrEditNoteTooltip,
                                      onPressed: () => showWordNoteSheet(
                                        context,
                                        ref,
                                        wordId: item.word.id,
                                        wordEn: item.word.en,
                                        wordTr: item.word.tr,
                                      ),
                                      icon: Icon(
                                        hasNote
                                            ? Icons.sticky_note_2_rounded
                                            : Icons.note_add_outlined,
                                        size: 19,
                                        color: hasNote
                                            ? AppColors.accentLight
                                            : AppColors.textSecondary,
                                      ),
                                    ),
                                    IconButton(
                                      key: Key(
                                        'difficult_word_unmark_${item.word.id}',
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      tooltip: l10n.unmarkDifficultTooltip,
                                      onPressed: () =>
                                          toggleDifficultWordAction(
                                            context,
                                            ref,
                                            wordId: item.word.id,
                                            wordEn: item.word.en,
                                          ),
                                      icon: Icon(
                                        Icons.bookmark_rounded,
                                        size: 20,
                                        color: AppColors.reviewAccent,
                                      ),
                                    ),
                                    IconButton(
                                      key: Key(
                                        'difficult_word_delete_${item.word.id}',
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      tooltip: l10n.actionDelete,
                                      onPressed: () {
                                        if (item.ownRow != null) {
                                          confirmAndDeleteUserWord(
                                            context,
                                            ref,
                                            item.ownRow!,
                                          );
                                        } else {
                                          confirmAndDeleteLearnedSystemWord(
                                            context,
                                            ref,
                                            item.word,
                                          );
                                        }
                                      },
                                      icon: Icon(
                                        Icons.delete_outline,
                                        size: 20,
                                        color: AppColors.wrong,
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
