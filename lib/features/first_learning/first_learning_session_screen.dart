import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/learning/distractor_picker.dart';
import '../../core/learning/first_learning_session.dart';
import '../../core/repositories/review_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/photo_slide_switcher.dart';
import '../../l10n/app_localizations.dart';
import '../exercises/matching_screen.dart';
import '../exercises/multiple_choice_screen.dart';
import '../exercises/speak_screen.dart';
import '../exercises/speech_service.dart';
import '../word_selection/flashcard_screen.dart';
import '../word_selection/pronunciation_player.dart';
import '../word_selection/word_selection_controller.dart';
import 'session_summary_screen.dart';

/// İlk öğrenme oturumu:
/// Seçim bitince önce Flash kartlarla başlar (`tur0Flashcards`), ardından
/// Tur 1 (2 şık) → Tur 2 (3 şık) → Tur 3 (Eşleştirme) → Tur 4 (isteğe bağlı Söyle)
/// → Son (Örnek cümle tekrarı) → Konfetili oturum özeti ekranı.
///
/// Her adımda ilerleme kaydedilir; öğrenmeden çıkılırsa kaldığı kart veya
/// egzersizden devam edilir.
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
  bool _savingCompletion = false;
  bool _showSummary = false;

  @override
  void initState() {
    super.initState();
    _progress = widget.initialProgress;
    _wordMap = {for (final w in widget.allWords) w.id: w};
    _persistProgress();
  }

  Future<void> _persistProgress() async {
    if (_progress.isCompleted) return;
    await ref
        .read(firstLearningRepositoryProvider)
        .saveInProgress(_progress, nowUtc: DateTime.now().toUtc());
  }

  Future<void> _advance({required bool wasCorrect}) async {
    final next = _progress.advance(wasCorrect: wasCorrect);
    setState(() {
      _progress = next;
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
    ref
      ..invalidate(dailyQuotaProvider)
      ..invalidate(homeDashboardStatsProvider)
      ..invalidate(userListSummariesProvider)
      ..invalidate(allWordProgressMapProvider);
    ref.read(wordSelectionProvider.notifier).clear();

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

    final headerText = switch (_progress.round) {
      FirstLearningRound.tur0Flashcards => l10n.sessionFlashcardsRoundTitle(
          _progress.currentStepIndex,
          _progress.totalStepsInRound,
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
      FirstLearningRound.tur3Matching =>
        l10n.sessionRoundNamed(3, l10n.exerciseMatchingTitle),
      FirstLearningRound.tur4Speak =>
        l10n.sessionRoundNamed(4, l10n.exerciseSpeakTitle),
      FirstLearningRound.finalExamples => l10n.sessionExamplesTitle,
      FirstLearningRound.completed => '',
    };

    final progressRatio = _progress.totalStepsInRound > 0
        ? _progress.currentStepIndex / _progress.totalStepsInRound
        : 1.0;

    return Scaffold(
      key: const Key('screen_first_learning'),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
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
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progressRatio.clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: AppColors.card,
                  color: AppColors.accent,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: PhotoSlideSwitcher(
                child: KeyedSubtree(
                  key: ValueKey('step_${_progress.round.name}_$_stepNonce'),
                  child: _buildCurrentExercise(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentExercise() {
    final soundEnabled =
        ref.watch(soundEnabledProvider).asData?.value ?? true;
    switch (_progress.round) {
      case FirstLearningRound.tur0Flashcards:
        final word = _wordMap[_progress.currentWordId]!;
        final isLastCard = _progress.roundQueue.length <= 1;
        return _FirstLearningFlashcardStep(
          word: word,
          isLastCard: isLastCard,
          soundEnabled: soundEnabled,
          onNext: () => _advance(wasCorrect: true),
        );

      case FirstLearningRound.tur1Choice2:
        final word = _wordMap[_progress.currentWordId]!;
        final distractors = pickDistractors(
          target: word,
          allWords: widget.allWords,
          count: 1,
          random: _rng,
        );
        final options = [word, ...distractors]..shuffle(_rng);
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
        final distractors = pickDistractors(
          target: word,
          allWords: widget.allWords,
          count: 2,
          random: _rng,
        );
        final options = [word, ...distractors]..shuffle(_rng);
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
        final groupWords = _progress.groupWordIds
            .map((id) => _wordMap[id])
            .whereType<ContentWord>()
            .toList();
        return MatchingExercise(
          words: groupWords,
          audioEnabled: soundEnabled,
          onCompleted: () => _advance(wasCorrect: true),
        );

      case FirstLearningRound.tur4Speak:
        final word = _wordMap[_progress.currentWordId]!;
        return SpeakExercise(
          promptText: word.en,
          autoSkipWhenUnavailable: true,
          onCompleted: () => _advance(wasCorrect: true),
        );

      case FirstLearningRound.finalExamples:
        final word = _wordMap[_progress.currentWordId]!;
        return _ExampleReviewStep(
          word: word,
          onNext: () => _advance(wasCorrect: true),
        );

      case FirstLearningRound.completed:
        return const SizedBox.shrink();
    }
  }
}

class _FirstLearningFlashcardStep extends ConsumerStatefulWidget {
  const _FirstLearningFlashcardStep({
    required this.word,
    required this.isLastCard,
    required this.soundEnabled,
    required this.onNext,
  });

  final ContentWord word;
  final bool isLastCard;
  final bool soundEnabled;
  final VoidCallback onNext;

  @override
  ConsumerState<_FirstLearningFlashcardStep> createState() =>
      _FirstLearningFlashcardStepState();
}

class _FirstLearningFlashcardStepState
    extends ConsumerState<_FirstLearningFlashcardStep> {
  bool _flipped = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.soundEnabled) return;
      ref.read(pronunciationPlayerProvider).playWord(widget.word);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      key: const Key('first_learning_flashcard_step'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: FlashcardSurface(
              key: const Key('flashcard_card'),
              word: widget.word,
              isFlipped: _flipped,
              onTap: () => setState(() => _flipped = !_flipped),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              if (widget.soundEnabled) ...[
                Expanded(
                  child: SizedBox(
                    height: 56,
                    child: OutlinedButton.icon(
                      key: const Key('flashcard_listen_button'),
                      onPressed: () => ref
                          .read(pronunciationPlayerProvider)
                          .playWord(widget.word),
                      icon: const Icon(Icons.volume_up_outlined, size: 20),
                      label: Text(l10n.flashcardListen),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: FilledButton(
                  key: const Key('flashcard_done_button'),
                  onPressed: widget.onNext,
                  child: Text(
                    widget.isLastCard
                        ? l10n.flashcardStartExercises
                        : l10n.flashcardNextCard,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExampleReviewStep extends ConsumerWidget {
  const _ExampleReviewStep({required this.word, required this.onNext});

  final ContentWord word;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final soundOn = ref.watch(soundEnabledProvider).asData?.value ?? true;
    final sentence = word.ornekEn ?? word.en;

    return Padding(
      key: const Key('exercise_example_review'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              children: [
                Text(
                  word.en,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.accentLight,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 14),
                Text(
                  sentence,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                if (word.ornekTr != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    word.ornekTr!,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                ],
                if (soundOn) ...[
                  const SizedBox(height: 18),
                  OutlinedButton.icon(
                    onPressed: () => ref
                        .read(pronunciationPlayerProvider)
                        .playSentence(word),
                    icon: const Icon(Icons.volume_up_outlined, size: 20),
                    label: Text(l10n.flashcardListen),
                  ),
                ],
              ],
            ),
          ),
          const Spacer(),
          FilledButton(
            key: const Key('example_review_next_button'),
            onPressed: onNext,
            child: Text(l10n.exerciseSpeakContinue),
          ),
        ],
      ),
    );
  }
}

/// Yardımcı: konuşma tanıma hazır mı kontrol edip [FirstLearningSessionScreen] açar.
/// `includeFlashcards: true` ile seçilen kelimeler önce flash kartlarla tanıtılır,
/// ardından egzersiz turlarına geçilir.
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
  final progress = FirstLearningProgress.start(
    groupWordIds: groupWordIds,
    speechAvailable: soundEnabled && speechStatus == SpeechStatus.ready,
    exampleWordIds: exampleIds,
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
