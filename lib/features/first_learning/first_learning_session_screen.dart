import 'dart:math';

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/analytics/analytics_service.dart';
import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/learning/distractor_picker.dart';
import '../../core/learning/first_learning_session.dart';
import '../../core/repositories/review_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/photo_slide_switcher.dart';
import '../../l10n/app_localizations.dart';
import '../exercises/exercise_settings_sheet.dart';
import '../exercises/multiple_choice_screen.dart';
import '../exercises/speak_screen.dart';
import '../exercises/speech_service.dart';
import '../lists/difficult_words_screen.dart';
import '../lists/word_note_sheet.dart';
import '../word_selection/flashcard_screen.dart';
import '../word_selection/pronunciation_player.dart';
import '../word_selection/word_selection_controller.dart';
import 'session_summary_screen.dart';

/// İlk öğrenme oturumu:
/// Seçim bitince önce tek yüzlü Reels tarzı Flash kartlarla başlar (`tur0Flashcards` —
/// sonsuz döngü + Sunum modu + kullanıcı istediğinde bitirir), ardından:
/// Tur 1 (2 şık) → Tur 2 (3 şık) → Tur 3 (Eşleştirme) → Tur 4 (isteğe bağlı Söyle)
/// → Son (parmakla sağa-sola kaydırmalı Örnek cümle tekrarı) → Konfetili oturum özeti.
class FirstLearningSessionScreen extends ConsumerStatefulWidget {
  const FirstLearningSessionScreen({
    super.key,
    required this.initialProgress,
    required this.allWords,
    this.kaynak = WordSource.sistem,
  });

  final FirstLearningProgress initialProgress;
  final List<ContentWord> allWords;
  final WordSource kaynak;

  @override
  ConsumerState<FirstLearningSessionScreen> createState() =>
      _FirstLearningSessionScreenState();
}

class _FirstLearningSessionScreenState
    extends ConsumerState<FirstLearningSessionScreen> {
  late FirstLearningProgress _progress;
  late final Map<String, ContentWord> _wordMap;
  final Random _rng = Random();
  int _stepNonce = 0;
  int _flashcardActiveIndex = 0;
  int _examplePageIndex = 0;
  bool _savingCompletion = false;
  bool _showSummary = false;

  /// Aktif soru adımı için kilitlenmiş şıklar (ekran yeniden çizilse de şıklar değişmez).
  String? _lockedOptionsKey;
  List<ContentWord>? _lockedOptions;

  @override
  void initState() {
    super.initState();
    _progress = widget.initialProgress;
    _wordMap = {for (final w in widget.allWords) w.id: w};
    if (_progress.round == FirstLearningRound.tur3Matching) {
      _progress = _progress.advance(wasCorrect: true);
    }
    if (_progress.round == FirstLearningRound.tur0Flashcards &&
        _progress.currentWordId != null) {
      final idx = _progress.groupWordIds.indexOf(_progress.currentWordId!);
      if (idx >= 0) _flashcardActiveIndex = idx;
    }
    _persistProgress();
  }

  Future<void> _persistProgress() async {
    if (_progress.isCompleted) return;
    await ref
        .read(firstLearningRepositoryProvider)
        .saveInProgress(_progress, nowUtc: DateTime.now().toUtc());
  }

  void _onFlashcardIndexChanged(int newIndex) {
    _flashcardActiveIndex = newIndex;
    if (_progress.round != FirstLearningRound.tur0Flashcards) return;
    final rotated = [
      ..._progress.groupWordIds.sublist(newIndex),
      ..._progress.groupWordIds.sublist(0, newIndex),
    ];
    setState(() {
      _progress = FirstLearningProgress(
        groupWordIds: _progress.groupWordIds,
        round: FirstLearningRound.tur0Flashcards,
        roundQueue: rotated,
        retriedInRound: const {},
        speechAvailable: _progress.speechAvailable,
        exampleWordIds: _progress.exampleWordIds,
        kaynak: _progress.kaynak,
      );
    });
    _persistProgress();
  }

  Future<void> _finishFlashcardsAndStartExercises() async {
    setState(() {
      _progress = FirstLearningProgress(
        groupWordIds: _progress.groupWordIds,
        round: FirstLearningRound.tur1Choice2,
        roundQueue: _progress.groupWordIds,
        retriedInRound: const {},
        speechAvailable: _progress.speechAvailable,
        exampleWordIds: _progress.exampleWordIds,
        kaynak: _progress.kaynak,
      );
      _stepNonce++;
    });
    await _persistProgress();
  }

  Future<void> _completeExamplesRound() async {
    setState(() {
      _progress = FirstLearningProgress(
        groupWordIds: _progress.groupWordIds,
        round: FirstLearningRound.completed,
        roundQueue: const [],
        retriedInRound: const {},
        speechAvailable: _progress.speechAvailable,
        exampleWordIds: _progress.exampleWordIds,
        kaynak: _progress.kaynak,
      );
      _stepNonce++;
    });
    await _finishSession();
  }

  Future<void> _advance({required bool wasCorrect}) async {
    final next = _progress.advance(wasCorrect: wasCorrect);
    setState(() {
      _progress = next;
      if (next.round == FirstLearningRound.finalExamples &&
          _progress.round != FirstLearningRound.finalExamples) {
        _examplePageIndex = 0;
      }
      _stepNonce++;
    });

    if (next.isCompleted) {
      await _finishSession();
    } else {
      await _persistProgress();
    }
  }

  Future<void> _finishSession() async {
    if (_savingCompletion) return;
    setState(() => _savingCompletion = true);

    await ref.read(firstLearningRepositoryProvider).completeGroup(
          groupWordIds: _progress.groupWordIds,
          kaynak: widget.kaynak,
          cihazId: ref.read(deviceIdProvider),
          nowLocal: DateTime.now(),
        );
    ref.read(wordSelectionProvider.notifier).clear();
    unawaited(
      ref.read(analyticsServiceProvider).logFirstLearningCompleted(
            source: widget.kaynak.value,
            wordCount: _progress.groupWordIds.length,
          ),
    );

    if (mounted) {
      setState(() {
        _savingCompletion = false;
        _showSummary = true;
      });
    }
  }

  Future<void> _pauseLater() async {
    await _persistProgress();
    if (mounted) Navigator.of(context).pop();
  }

  /// Aktif tur içindeki kelimeye göre çalışan tek ilerleme oranı (`0.0` – `1.0`).
  double _computeWordProgress() {
    final n = _progress.groupWordIds.length;
    if (n <= 0) return 1.0;

    switch (_progress.round) {
      case FirstLearningRound.tur0Flashcards:
        return (((_flashcardActiveIndex % n) + 1) / n).clamp(0.0, 1.0);
      case FirstLearningRound.tur1Choice2:
      case FirstLearningRound.tur2Choice3:
      case FirstLearningRound.tur4Speak:
        final total = _progress.totalStepsInRound;
        if (total <= 0) return 1.0;
        return (_progress.currentStepIndex / total).clamp(0.0, 1.0);
      case FirstLearningRound.finalExamples:
        final exTotal = _progress.exampleWordIds.length;
        if (exTotal <= 0) return 1.0;
        return ((_examplePageIndex + 1) / exTotal).clamp(0.0, 1.0);
      case FirstLearningRound.tur3Matching:
      case FirstLearningRound.completed:
        return 1.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showSummary) {
      return SessionSummaryScreen(
        totalWorked: _progress.groupWordIds.length,
        newCount: _progress.groupWordIds.length,
        onFinish: () => Navigator.of(context).pop(),
      );
    }

    if (_savingCompletion) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final l10n = AppLocalizations.of(context);
    final difficultIds = ref.watch(effectiveDifficultWordIdsProvider);
    final wordNotes = ref.watch(effectiveWordNotesMapProvider);
    final n = _progress.groupWordIds.length;

    final String? activeWordId = switch (_progress.round) {
      FirstLearningRound.tur0Flashcards => n > 0
          ? _progress.groupWordIds[_flashcardActiveIndex % n]
          : null,
      FirstLearningRound.tur1Choice2 ||
      FirstLearningRound.tur2Choice3 ||
      FirstLearningRound.tur4Speak =>
        _progress.currentWordId,
      FirstLearningRound.finalExamples =>
        _examplePageIndex < _progress.exampleWordIds.length
            ? _progress.exampleWordIds[_examplePageIndex]
            : null,
      FirstLearningRound.tur3Matching || FirstLearningRound.completed => null,
    };
    final activeWord = activeWordId != null ? _wordMap[activeWordId] : null;

    final headerText = switch (_progress.round) {
      FirstLearningRound.tur0Flashcards => l10n.sessionFlashcardsRoundTitle(
          (_flashcardActiveIndex % n) + 1,
          n,
        ),
      FirstLearningRound.tur1Choice2 => l10n.sessionRoundProgress(
          1,
          _progress.currentStepIndex,
          _progress.totalStepsInRound,
        ),
      FirstLearningRound.tur2Choice3 => l10n.sessionRoundProgress(
          2,
          _progress.currentStepIndex,
          _progress.totalStepsInRound,
        ),
      FirstLearningRound.tur3Matching || FirstLearningRound.tur4Speak =>
        l10n.sessionRoundNamed(3, l10n.exerciseSpeakTitle),
      FirstLearningRound.finalExamples =>
        '${l10n.sessionExamplesTitle} · ${_examplePageIndex + 1} / ${_progress.exampleWordIds.length}',
      FirstLearningRound.completed => '',
    };

    final progressRatio = _computeWordProgress();
    final hasActiveNote = activeWord != null &&
        (wordNotes[activeWord.id]?.trim().isNotEmpty ?? false);

    return Scaffold(
      key: const Key('screen_first_learning'),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 6),
              child: Row(
                children: [
                  IconButton(
                    key: const Key('session_pause_button'),
                    tooltip: l10n.sessionPauseLater,
                    onPressed: _pauseLater,
                    icon: Icon(Icons.close, color: AppColors.textPrimary),
                  ),
                  Expanded(
                    child: Text(
                      headerText,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  if (activeWord != null) ...[
                    IconButton(
                      key: const Key('first_learning_note_button'),
                      visualDensity: VisualDensity.compact,
                      tooltip: l10n.addOrEditNoteTooltip,
                      onPressed: () => showWordNoteSheet(
                        context,
                        ref,
                        wordId: activeWord.id,
                        wordEn: activeWord.en,
                        wordTr: activeWord.tr,
                      ),
                      icon: Icon(
                        hasActiveNote
                            ? Icons.sticky_note_2_rounded
                            : Icons.note_add_outlined,
                        size: 20,
                        color: hasActiveNote
                            ? AppColors.accentLight
                            : AppColors.textSecondary,
                      ),
                    ),
                    IconButton(
                      key: const Key('first_learning_difficult_button'),
                      visualDensity: VisualDensity.compact,
                      tooltip: difficultIds.contains(activeWord.id)
                          ? l10n.unmarkDifficultTooltip
                          : l10n.markDifficultTooltip,
                      onPressed: () => toggleDifficultWordAction(
                        context,
                        ref,
                        wordId: activeWord.id,
                        wordEn: activeWord.en,
                      ),
                      icon: Icon(
                        difficultIds.contains(activeWord.id)
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        size: 21,
                        color: difficultIds.contains(activeWord.id)
                            ? AppColors.reviewAccent
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                  const ExerciseSettingsIconButton(),
                ],
              ),
            ),
            // Kelimeye göre ilerleyen tek Progress bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: progressRatio.clamp(0.0, 1.0)),
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                builder: (context, val, _) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      key: const Key('first_learning_progress_bar'),
                      value: val,
                      minHeight: 6,
                      backgroundColor: AppColors.card,
                      color: AppColors.accent,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _progress.round == FirstLearningRound.tur0Flashcards ||
                      _progress.round == FirstLearningRound.finalExamples
                  ? _buildCurrentExercise()
                  : PhotoSlideSwitcher(
                      child: KeyedSubtree(
                        key: ValueKey(
                          'step_${_progress.round.name}_$_stepNonce',
                        ),
                        child: _buildCurrentExercise(),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<ContentWord> _optionsForCurrentStep({
    required ContentWord target,
    required int distractorCount,
  }) {
    final stepKey =
        '${_progress.round.name}_${target.id}_${_progress.roundQueue.length}_$_stepNonce';
    if (_lockedOptionsKey != stepKey || _lockedOptions == null) {
      final distractors = pickDistractors(
        target: target,
        allWords: widget.allWords,
        count: distractorCount,
        random: _rng,
      );
      _lockedOptions = List<ContentWord>.unmodifiable(
        [target, ...distractors]..shuffle(_rng),
      );
      _lockedOptionsKey = stepKey;
    }
    return _lockedOptions!;
  }

  Widget _buildCurrentExercise() {
    final l10n = AppLocalizations.of(context);
    final soundEnabled =
        ref.watch(soundEnabledProvider).asData?.value ?? true;
    switch (_progress.round) {
      case FirstLearningRound.tur0Flashcards:
        final deckWords = _progress.groupWordIds
            .map((id) => _wordMap[id])
            .whereType<ContentWord>()
            .toList();
        return Padding(
          key: const Key('first_learning_flashcard_step'),
          padding: const EdgeInsets.only(bottom: 16),
          child: ReelsFlashcardDeck(
            words: deckWords,
            initialIndex: _flashcardActiveIndex,
            showWordProgressBar: false,
            finishButtonLabel: l10n.flashcardFinishLearning,
            onIndexChanged: _onFlashcardIndexChanged,
            onFinish: _finishFlashcardsAndStartExercises,
          ),
        );

      case FirstLearningRound.tur1Choice2:
        final word = _wordMap[_progress.currentWordId]!;
        final options = _optionsForCurrentStep(
          target: word,
          distractorCount: 1,
        );
        final hasAudio =
            widget.kaynak == WordSource.sistem || word.sesKelime.isNotEmpty;
        return MultipleChoiceExercise(
          target: word,
          options: options,
          mode: MultipleChoiceMode.trToEn,
          showVisual: word.gorsel != null,
          showOptionAudio: soundEnabled && hasAudio,
          onCompleted: (ok) => _advance(wasCorrect: ok),
        );

      case FirstLearningRound.tur2Choice3:
        final word = _wordMap[_progress.currentWordId]!;
        final options = _optionsForCurrentStep(
          target: word,
          distractorCount: 2,
        );
        final hasAudio =
            widget.kaynak == WordSource.sistem || word.sesKelime.isNotEmpty;
        return MultipleChoiceExercise(
          target: word,
          options: options,
          mode: MultipleChoiceMode.enToTr,
          showVisual: word.gorsel != null,
          showAudio: soundEnabled && hasAudio,
          onCompleted: (ok) => _advance(wasCorrect: ok),
        );

      case FirstLearningRound.tur3Matching:
        return const SizedBox.shrink();

      case FirstLearningRound.tur4Speak:
        final word = _wordMap[_progress.currentWordId]!;
        return SpeakExercise(
          promptText: word.en,
          autoSkipWhenUnavailable: true,
          onCompleted: () => _advance(wasCorrect: true),
        );

      case FirstLearningRound.finalExamples:
        final exampleWords = _progress.exampleWordIds
            .map((id) => _wordMap[id])
            .whereType<ContentWord>()
            .toList();
        return SwipeableExampleReviewCarousel(
          words: exampleWords,
          onPageChanged: (idx) => setState(() => _examplePageIndex = idx),
          onFinished: _completeExamplesRound,
        );

      case FirstLearningRound.completed:
        return const SizedBox.shrink();
    }
  }
}

/// Son egzersiz: parmakla sola-sağa kaydırarak (`PageView` horizontal) örnek cümle geçişleri.
class SwipeableExampleReviewCarousel extends ConsumerStatefulWidget {
  const SwipeableExampleReviewCarousel({
    super.key,
    required this.words,
    required this.onFinished,
    this.onPageChanged,
  });

  final List<ContentWord> words;
  final VoidCallback onFinished;
  final ValueChanged<int>? onPageChanged;

  @override
  ConsumerState<SwipeableExampleReviewCarousel> createState() =>
      _SwipeableExampleReviewCarouselState();
}

class _SwipeableExampleReviewCarouselState
    extends ConsumerState<SwipeableExampleReviewCarousel> {
  late final PageController _pageController = PageController();
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.words.isNotEmpty) {
        _playCurrentSentence();
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _playCurrentSentence() {
    final soundOn = ref.read(soundEnabledProvider).asData?.value ?? true;
    if (!soundOn || widget.words.isEmpty) return;
    ref.read(pronunciationPlayerProvider).playSentence(widget.words[_index]);
  }

  void _handleNextOrFinish() {
    if (_index + 1 < widget.words.length) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    } else {
      widget.onFinished();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final soundOn = ref.watch(soundEnabledProvider).asData?.value ?? true;
    final isLast = _index + 1 >= widget.words.length;

    if (widget.words.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      key: const Key('exercise_example_review'),
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: PageView.builder(
              key: const Key('examples_horizontal_page_view'),
              controller: _pageController,
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(
                parent: PageScrollPhysics(),
              ),
              itemCount: widget.words.length,
              onPageChanged: (idx) {
                setState(() => _index = idx);
                widget.onPageChanged?.call(idx);
                _playCurrentSentence();
              },
              itemBuilder: (context, idx) {
                final word = widget.words[idx];
                final sentence = (word.ornekEn != null &&
                        word.ornekEn!.trim().isNotEmpty)
                    ? word.ornekEn!
                    : word.en;
                final meaning = (word.ornekTr != null &&
                        word.ornekTr!.trim().isNotEmpty)
                    ? word.ornekTr!
                    : word.tr;

                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  child: Center(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            word.en,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  color: AppColors.accentLight,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            sentence,
                            textAlign: TextAlign.center,
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            meaning,
                            textAlign: TextAlign.center,
                            style:
                                Theme.of(context).textTheme.bodyLarge?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                          ),
                          if (soundOn) ...[
                            const SizedBox(height: 18),
                            OutlinedButton.icon(
                              onPressed: () => ref
                                  .read(pronunciationPlayerProvider)
                                  .playSentence(word),
                              icon: const Icon(
                                Icons.volume_up_outlined,
                                size: 20,
                              ),
                              label: Text(l10n.flashcardListen),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (widget.words.length > 1) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < widget.words.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _index ? 18 : 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: i == _index
                          ? AppColors.accent
                          : AppColors.divider,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: FilledButton(
              key: const Key('example_review_next_button'),
              onPressed: _handleNextOrFinish,
              child: Text(
                isLast ? l10n.sessionSummaryFinish : l10n.exerciseSpeakContinue,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Yardımcı: konuşma tanıma hazır mı kontrol edip [FirstLearningSessionScreen] açar.
Future<void> launchFirstLearningSession({
  required BuildContext context,
  required WidgetRef ref,
  required List<String> groupWordIds,
  required List<ContentWord> allWords,
  WordSource kaynak = WordSource.sistem,
  bool includeFlashcards = true,
}) async {
  final speechStatus =
      await ref.read(speechServiceProvider).checkAvailability();
  final soundEnabled =
      await ref.read(settingsRepositoryProvider).isSoundEnabled();
  final wordMap = {for (final w in allWords) w.id: w};
  final exampleIds = [
    for (final id in groupWordIds)
      if (wordMap[id]?.ornekEn != null && wordMap[id]!.ornekEn!.isNotEmpty) id,
  ];
  // Spec bölüm 13: Kendi kelimelerinde Söyle yalnızca ses eklenmiş kelimelerde çıkar.
  final speakIds = kaynak == WordSource.kendi
      ? [
          for (final id in groupWordIds)
            if (wordMap[id]?.sesKelime.isNotEmpty ?? false) id,
        ]
      : groupWordIds;
  final progress = FirstLearningProgress.start(
    groupWordIds: groupWordIds,
    speechAvailable: soundEnabled &&
        speechStatus == SpeechStatus.ready &&
        speakIds.isNotEmpty,
    exampleWordIds: exampleIds,
    speakWordIds: speakIds,
    kaynak: kaynak,
    includeFlashcards: includeFlashcards,
  );

  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => FirstLearningSessionScreen(
        initialProgress: progress,
        allWords: allWords,
        kaynak: kaynak,
      ),
    ),
  );
}
