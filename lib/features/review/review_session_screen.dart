import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/error/app_failure.dart';
import '../../core/learning/distractor_picker.dart';
import '../../core/learning/exercise_selector.dart';
import '../../core/learning/review_session.dart';
import '../../core/learning/word_state.dart';
import '../../core/repositories/review_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/photo_slide_switcher.dart';
import '../../l10n/app_localizations.dart';
import '../exercises/fill_in_blank_screen.dart';
import '../exercises/letter_scramble_screen.dart';
import '../exercises/matching_screen.dart';
import '../exercises/multiple_choice_screen.dart';
import '../exercises/typing_screen.dart';
import '../first_learning/session_summary_screen.dart';

/// Tekrar oturumu ekranı (spec bölüm 3, 4, 5, 17, 19, P11).
///
/// - Her puanlı cevap tek transaction'da kaydedilir; kayıt bitmeden sonraki
///   soruya geçilmez.
/// - Kayıt başarısız olursa soru aynı kalır ve "Kaydedilemedi. Tekrar dene."
///   gösterilir.
class ReviewSessionScreen extends ConsumerStatefulWidget {
  const ReviewSessionScreen({
    super.key,
    required this.initialState,
    required this.allWords,
  });

  final ReviewSessionState initialState;
  final List<ContentWord> allWords;

  @override
  ConsumerState<ReviewSessionScreen> createState() =>
      _ReviewSessionScreenState();
}

class _ReviewSessionScreenState extends ConsumerState<ReviewSessionScreen> {
  late ReviewSessionState _session;
  late final Map<String, ContentWord> _wordMap;
  final Random _rng = Random();
  int _stepNonce = 0;
  bool _showingMidMatching = false;
  String? _saveErrorMessage;
  int _newCount = 0;
  int _reinforcingCount = 0;
  int _masteredCount = 0;

  @override
  void initState() {
    super.initState();
    _session = widget.initialState;
    _wordMap = {for (final w in widget.allWords) w.id: w};
    _persistSession();
  }

  Future<void> _persistSession() async {
    if (_session.isCompleted) {
      await ref.read(reviewSessionRepositoryProvider).clearInProgress();
    } else {
      await ref
          .read(reviewSessionRepositoryProvider)
          .saveInProgress(_session, nowUtc: DateTime.now().toUtc());
    }
  }

  Future<void> _handleAnswer({
    required String wordId,
    required String exerciseName,
    required AnswerResult result,
  }) async {
    final l10n = AppLocalizations.of(context);
    final isScored = !_session.inEndRetryPhase;
    WordStage stageBefore = WordStage.yeni;

    if (isScored) {
      try {
        final existing =
            await ref.read(reviewRepositoryProvider).getProgress(wordId);
        stageBefore = WordStage.fromDogruSayaci(existing?.dogruSayaci ?? 0);

        final nextState = await ref
            .read(reviewSessionRepositoryProvider)
            .submitScoredAnswer(
              kelimeId: wordId,
              kaynak: _session.kaynak,
              cihazId: ref.read(deviceIdProvider),
              egzersiz: exerciseName,
              sonuc: result,
              nowLocal: DateTime.now(),
            );

        switch (nextState.basamak) {
          case WordStage.yeni:
            _newCount++;
          case WordStage.pekisiyor:
            _reinforcingCount++;
          case WordStage.oturmus:
            _masteredCount++;
        }
      } on AppFailure catch (f) {
        // Spec bölüm 19: kayıt başarısızsa soru aynı kalır.
        if (mounted) {
          setState(() => _saveErrorMessage = f.userMessage(l10n));
        }
        return;
      }
    }

    final nextSession = _session.advance(
      wasCorrect: result == AnswerResult.dogru,
      stageBeforeAnswer: stageBefore,
    );
    final config = ref.read(appConfigProvider);
    final showMatch = nextSession.shouldShowMidMatching(config);

    if (mounted) {
      setState(() {
        _saveErrorMessage = null;
        _session = showMatch ? nextSession.markMatchingShown() : nextSession;
        _showingMidMatching = showMatch;
        _stepNonce++;
      });
    }

    await _persistSession();
    ref.invalidate(homeDashboardStatsProvider);
  }

  @override
  Widget build(BuildContext context) {
    if (_session.isCompleted && !_showingMidMatching) {
      return SessionSummaryScreen(
        totalWorked: _session.completedWordIds.length,
        newCount: _newCount,
        reinforcingCount: _reinforcingCount,
        masteredCount: _masteredCount,
        onFinish: () => Navigator.of(context).pop(),
      );
    }

    final wordId = _session.currentWordId;
    final word = wordId != null ? _wordMap[wordId] : null;

    return Scaffold(
      key: const Key('screen_review_session'),
      appBar: AppBar(
        leading: IconButton(
          onPressed: () async {
            await _persistSession();
            if (context.mounted) Navigator.of(context).pop();
          },
          icon: const Icon(Icons.close),
        ),
        title: Text(
          '${_session.completedWordIds.length + 1} / ${_session.totalOriginalCount}',
          style: const TextStyle(fontSize: 15, color: AppColors.textSecondary),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_saveErrorMessage != null)
              Container(
                key: const Key('review_save_error_banner'),
                margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.wrong.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.wrong),
                ),
                child: Text(
                  _saveErrorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.wrong),
                ),
              ),
            Expanded(
              child: PhotoSlideSwitcher(
                child: KeyedSubtree(
                  key: ValueKey('review_$_stepNonce'),
                  child: _showingMidMatching
                      ? MatchingExercise(
                          words: _session.completedWordIds
                              .map((id) => _wordMap[id])
                              .whereType<ContentWord>()
                              .take(5)
                              .toList(),
                          onCompleted: () => setState(() {
                            _showingMidMatching = false;
                            _stepNonce++;
                          }),
                        )
                      : (word != null
                          ? _buildExerciseForWord(word)
                          : const SizedBox.shrink()),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExerciseForWord(ContentWord word) {
    final distractors = pickDistractors(
      target: word,
      allWords: widget.allWords,
      count: 3,
      random: _rng,
    );
    final options = [word, ...distractors]..shuffle(_rng);

    final type = const ExerciseSelector().selectReviewExercise(
      kaynak: _session.kaynak,
      dogruSayaci: 0,
      word: WordCapabilities(
        hasVisual: word.gorsel != null,
        hasAudio: true,
        hasExample: word.ornekEn != null,
        hasOrnekForm: word.ornekForm != null,
      ),
      soundEnabled: true,
      random: _rng,
    );

    return switch (type) {
      ExerciseType.cumledeBosluk => FillInBlankExercise(
          target: word,
          options: options,
          onCompleted: (ok) => _handleAnswer(
            wordId: word.id,
            exerciseName: type.name,
            result: ok ? AnswerResult.dogru : AnswerResult.yanlis,
          ),
        ),
      ExerciseType.harfSirala => LetterScrambleExercise(
          target: word,
          onCompleted: (ok) => _handleAnswer(
            wordId: word.id,
            exerciseName: type.name,
            result: ok ? AnswerResult.dogru : AnswerResult.yanlis,
          ),
        ),
      ExerciseType.yazmaGorselli || ExerciseType.yazmaSade => TypingExercise(
          target: word,
          showVisual: type == ExerciseType.yazmaGorselli,
          showLetterBoxes: type == ExerciseType.yazmaGorselli,
          onCompleted: (res) => _handleAnswer(
            wordId: word.id,
            exerciseName: type.name,
            result: res,
          ),
        ),
      _ => MultipleChoiceExercise(
          target: word,
          options: options,
          mode: type == ExerciseType.secmeliEnToTr
              ? MultipleChoiceMode.enToTr
              : MultipleChoiceMode.trToEn,
          onCompleted: (ok) => _handleAnswer(
            wordId: word.id,
            exerciseName: type.name,
            result: ok ? AnswerResult.dogru : AnswerResult.yanlis,
          ),
        ),
    };
  }
}
