import 'dart:math';

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/analytics/analytics_service.dart';
import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/database/user_database.dart';
import '../../core/error/app_failure.dart';
import '../../core/learning/distractor_picker.dart';
import '../../core/learning/due_schedule.dart';
import '../../core/learning/exercise_selector.dart';
import '../../core/learning/review_session.dart';
import '../../core/learning/word_state.dart';
import '../../core/repositories/review_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/photo_slide_switcher.dart';
import '../../l10n/app_localizations.dart';
import '../exercises/exercise_settings_sheet.dart';
import '../exercises/fill_in_blank_screen.dart';
import '../exercises/letter_scramble_screen.dart';
import '../exercises/multiple_choice_screen.dart';
import '../exercises/sentence_build_screen.dart';
import '../exercises/speak_screen.dart';
import '../exercises/speech_service.dart';
import '../exercises/typing_screen.dart';
import '../first_learning/session_summary_screen.dart';
import '../lists/difficult_words_screen.dart';
import '../lists/word_note_sheet.dart';

/// Tekrar oturumu ekranı (spec bölüm 3, 4, 5, 17, 19, P11).
///
/// - Sistem ve kendi kelimelerini destekler.
/// - Her puanlı cevap tek transaction'da kaydedilir; kayıt bitmeden sonraki
///   soruya geçilmez.
/// - Kayıt başarısız olursa soru aynı kalır, "Kaydedilemedi. Tekrar dene." ve
///   "Tekrar dene" düğmesiyle aynı cevabı yeniden kaydetmeye izin verir.
/// - Basamağa göre puansız ek egzersizleri (Cümle telaffuz, Cümle kur) ve
///   oturumda bir kez ara eşleştirmeyi çalıştırır.
class ReviewSessionScreen extends ConsumerStatefulWidget {
  const ReviewSessionScreen({
    super.key,
    required this.initialState,
    required this.allWords,
    this.wordSourcesByWordId,
    this.scoreOnlyWhenDue = false,
  });

  final ReviewSessionState initialState;
  final List<ContentWord> allWords;

  /// Zorlanılan kelimeler gibi karma oturumlarda kelime bazlı gerçek kaynak.
  final Map<String, WordSource>? wordSourcesByWordId;

  /// İsteğe bağlı pratik oturumlarında (ör. Zorlanılanları çalış) yalnızca
  /// tekrar vakti gerçekten gelmiş kelimelerin FSRS puanlamasına girmesi.
  final bool scoreOnlyWhenDue;

  @override
  ConsumerState<ReviewSessionScreen> createState() =>
      _ReviewSessionScreenState();
}

class _ReviewSessionScreenState extends ConsumerState<ReviewSessionScreen> {
  late ReviewSessionState _session;
  late final Map<String, ContentWord> _wordMap;
  final Random _rng = Random();

  int _stepNonce = 0;
  SpeechStatus _speechStatus = SpeechStatus.unavailable;

  /// Aktif adım için seçilmiş egzersiz ve şıklar (yeniden çizimde değişmez).
  int? _lockedNonce;
  ExerciseType? _lockedType;
  List<ContentWord>? _lockedOptions;

  /// Puansız ek egzersiz kuyruğu (puanlı cevap kaydedildikten hemen sonra).
  final List<({ContentWord word, ExerciseType bonus})> _pendingBonuses = [];
  final Set<String> _sentenceBuildShownWordIds = {};

  /// Kayıt hatası durumunda bekleyen cevap (soru ilerlemez, Tekrar dene ile denenir).
  ({String wordId, String exerciseName, AnswerResult result})?
      _failedSubmission;
  String? _saveErrorMessage;
  bool _saving = false;

  int _newCount = 0;
  int _reinforcingCount = 0;
  int _masteredCount = 0;

  @override
  void initState() {
    super.initState();
    _wordMap = {for (final w in widget.allWords) w.id: w};
    _session = _pruneMissingWords(widget.initialState);
    _persistSession();
    _checkSpeech();
  }

  ReviewSessionState _pruneMissingWords(ReviewSessionState s) {
    final validQueue = s.queueWordIds.where(_wordMap.containsKey).toList();
    final validRetry = s.endRetryWordIds.where(_wordMap.containsKey).toList();
    if (validQueue.length == s.queueWordIds.length &&
        validRetry.length == s.endRetryWordIds.length) {
      return s;
    }
    final removedQueueCount = s.queueWordIds.length - validQueue.length;
    final minTotal = s.completedWordIds.length + validQueue.length;
    final nextTotal = (s.totalOriginalCount - removedQueueCount).clamp(
      minTotal > 0 ? minTotal : 0,
      s.totalOriginalCount,
    );
    return ReviewSessionState(
      kaynak: s.kaynak,
      queueWordIds: List<String>.unmodifiable(validQueue),
      completedWordIds: s.completedWordIds,
      endRetryWordIds: List<String>.unmodifiable(validRetry),
      matchingShown: s.matchingShown,
      inEndRetryPhase: validQueue.isEmpty && validRetry.isNotEmpty,
      totalOriginalCount: nextTotal,
      wordSourcesByWordId: s.wordSourcesByWordId,
      scoreOnlyWhenDue: s.scoreOnlyWhenDue,
    );
  }

  Future<void> _checkSpeech() async {
    final status = await ref.read(speechServiceProvider).checkAvailability();
    if (mounted) setState(() => _speechStatus = status);
  }

  Future<void> _persistSession() async {
    if (_session.isCompleted) {
      await ref.read(reviewSessionRepositoryProvider).clearInProgress();
      unawaited(
        ref.read(analyticsServiceProvider).logReviewCompleted(
              source: _session.kaynak.value,
              wordCount: _session.totalOriginalCount,
            ),
      );
    } else {
      await ref
          .read(reviewSessionRepositoryProvider)
          .saveInProgress(_session, nowUtc: DateTime.now().toUtc());
    }
  }

  static ExerciseType? _parseExerciseType(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final v in ExerciseType.values) {
      if (v.name == raw) return v;
    }
    return null;
  }

  WordSource _sourceForWord(String wordId) =>
      widget.wordSourcesByWordId?[wordId] ??
      _session.wordSourcesByWordId?[wordId] ??
      _session.kaynak;

  bool get _effectiveScoreOnlyWhenDue =>
      widget.scoreOnlyWhenDue || _session.scoreOnlyWhenDue;

  WordCapabilities _capabilitiesFor(ContentWord word) => WordCapabilities(
        hasVisual: word.gorsel != null && word.gorsel!.isNotEmpty,
        hasAudio: word.sesKelime.isNotEmpty,
        hasExample: word.ornekEn != null && word.ornekEn!.trim().isNotEmpty,
        hasOrnekForm:
            word.ornekForm != null && word.ornekForm!.trim().isNotEmpty,
      );

  Future<void> _handleAnswer({
    required String wordId,
    required String exerciseName,
    required AnswerResult result,
  }) async {
    if (_saving) return;
    _saving = true;

    final l10n = AppLocalizations.of(context);
    final effectiveSource = _sourceForWord(wordId);
    var isScored = !_session.inEndRetryPhase;
    WordStage stageBefore = WordStage.yeni;
    var dogruSayaciBefore = 0;

    if (isScored) {
      try {
        final existing =
            await ref.read(reviewRepositoryProvider).getProgress(wordId);
        dogruSayaciBefore = existing?.dogruSayaci ?? 0;
        stageBefore = WordStage.fromDogruSayaci(dogruSayaciBefore);

        final nowLocal = DateTime.now();
        final nowUtcMs = nowLocal.toUtc().millisecondsSinceEpoch;
        final isCurrentlyDue = existing != null &&
            DueSchedule.isRowDue(existing, nowUtcMs: nowUtcMs);

        if (_effectiveScoreOnlyWhenDue && !isCurrentlyDue) {
          isScored = false;
        } else {
          final nextState = await ref
              .read(reviewSessionRepositoryProvider)
              .submitScoredAnswer(
                kelimeId: wordId,
                kaynak: effectiveSource,
                cihazId: ref.read(deviceIdProvider),
                egzersiz: exerciseName,
                sonuc: result,
                nowLocal: nowLocal,
              );

          switch (nextState.basamak) {
            case WordStage.yeni:
              _newCount++;
            case WordStage.pekisiyor:
              _reinforcingCount++;
            case WordStage.oturmus:
              _masteredCount++;
          }
        }
      } on AppFailure catch (f) {
        // Spec bölüm 19: kayıt başarısızsa soru aynı kalır, mesaj ve Tekrar dene çıkar.
        _saving = false;
        if (mounted) {
          setState(() {
            _failedSubmission = (
              wordId: wordId,
              exerciseName: exerciseName,
              result: result,
            );
            _saveErrorMessage = f.userMessage(l10n);
          });
        }
        return;
      }
    }

    _saving = false;
    _failedSubmission = null;

    // Doğru cevaplanan puanlı sorudan sonra puansız ek egzersiz var mı kontrol et.
    final answeredWord = _wordMap[wordId];
    if (isScored && result == AnswerResult.dogru && answeredWord != null) {
      final soundEnabled =
          ref.read(soundEnabledProvider).asData?.value ?? true;
      final bonuses = const ExerciseSelector().selectBonusExercises(
        kaynak: effectiveSource,
        dogruSayaci: dogruSayaciBefore,
        word: _capabilitiesFor(answeredWord),
        soundEnabled: soundEnabled,
        speechAvailable: _speechStatus == SpeechStatus.ready,
      );
      for (final b in bonuses) {
        if (b == ExerciseType.cumleKur &&
            !_sentenceBuildShownWordIds.add(wordId)) {
          continue;
        }
        _pendingBonuses.add((word: answeredWord, bonus: b));
      }
    }

    final nextSession = _session.advance(
      wasCorrect: result == AnswerResult.dogru,
      stageBeforeAnswer: stageBefore,
    );

    if (mounted) {
      setState(() {
        _saveErrorMessage = null;
        _session = nextSession;
        _stepNonce++;
      });
    }

    await _persistSession();
  }

  void _completeBonusStep() {
    if (_pendingBonuses.isNotEmpty) {
      _pendingBonuses.removeAt(0);
    }
    setState(() {
      _stepNonce++;
    });
    _persistSession();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final progressAsync = ref.watch(allWordProgressMapProvider);

    if (progressAsync.isLoading && !progressAsync.hasValue) {
      return const Scaffold(
        key: Key('screen_review_session'),
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final progressMap = progressAsync.asData?.value ?? const {};

    if (_session.isCompleted && _pendingBonuses.isEmpty) {
      var summaryNew = 0;
      var summaryReinforcing = 0;
      var summaryMastered = 0;
      if (_session.completedWordIds.isNotEmpty) {
        final seenCompleted = <String>{};
        for (final wid in _session.completedWordIds) {
          if (!seenCompleted.add(wid)) continue;
          final stage =
              WordStage.fromDogruSayaci(progressMap[wid]?.dogruSayaci ?? 0);
          switch (stage) {
            case WordStage.yeni:
              summaryNew++;
            case WordStage.pekisiyor:
              summaryReinforcing++;
            case WordStage.oturmus:
              summaryMastered++;
          }
        }
      } else {
        summaryNew = _newCount;
        summaryReinforcing = _reinforcingCount;
        summaryMastered = _masteredCount;
      }

      return SessionSummaryScreen(
        totalWorked: _session.completedWordIds.length,
        newCount: summaryNew,
        reinforcingCount: summaryReinforcing,
        masteredCount: summaryMastered,
        onFinish: () => Navigator.of(context).pop(),
      );
    }

    final difficultIds = ref.watch(effectiveDifficultWordIdsProvider);
    final wordNotes = ref.watch(effectiveWordNotesMapProvider);
    final soundEnabled =
        ref.watch(soundEnabledProvider).asData?.value ?? true;

    final wordId = _session.currentWordId;
    final word = wordId != null ? _wordMap[wordId] : null;
    if (wordId != null && word == null && _pendingBonuses.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final pruned = _pruneMissingWords(_session);
        if (!identical(pruned, _session)) {
          setState(() {
            _session = pruned;
            _stepNonce++;
          });
          _persistSession();
        }
      });
    }
    final stepDisplay = (_session.completedWordIds.length + 1)
        .clamp(1, _session.totalOriginalCount);
    final currentDogru =
        wordId != null ? (progressMap[wordId]?.dogruSayaci ?? 0) : 0;
    final roundNumber = currentDogru + 1;

    String exerciseHeaderTitle() {
      if (_pendingBonuses.isNotEmpty) {
        return _pendingBonuses.first.bonus == ExerciseType.cumleTelaffuz
            ? l10n.exerciseSentenceSpeakTitle
            : l10n.reviewRoundNamed(roundNumber, l10n.exerciseSentenceBuildTitle);
      }
      final t = _lockedNonce == _stepNonce ? _lockedType : null;
      final name = switch (t) {
        ExerciseType.cumledeBosluk => l10n.exerciseFillBlankTitle,
        ExerciseType.harfSirala => l10n.exerciseScrambleTitle,
        ExerciseType.yazmaGorselli || ExerciseType.yazmaSade =>
          l10n.exerciseTypingTitle,
        _ => l10n.exerciseMultipleChoiceTitle,
      };
      return l10n.reviewRoundNamed(roundNumber, name);
    }

    return Scaffold(
      key: const Key('screen_review_session'),
      appBar: AppBar(
        leading: IconButton(
          key: const Key('review_close_button'),
          onPressed: () async {
            await _persistSession();
            if (context.mounted) Navigator.of(context).pop();
          },
          icon: const Icon(Icons.close),
        ),
        title: Text(
          exerciseHeaderTitle(),
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.textSecondary,
          ),
        ),
        centerTitle: true,
        actions: [
          if (word != null) ...[
            IconButton(
              key: const Key('review_session_note_button'),
              tooltip: l10n.addOrEditNoteTooltip,
              visualDensity: VisualDensity.compact,
              onPressed: () => showWordNoteSheet(
                context,
                ref,
                wordId: word.id,
                wordEn: word.en,
                wordTr: word.tr,
              ),
              icon: Icon(
                (wordNotes[word.id]?.trim().isNotEmpty ?? false)
                    ? Icons.sticky_note_2_rounded
                    : Icons.note_add_outlined,
                size: 20,
                color: (wordNotes[word.id]?.trim().isNotEmpty ?? false)
                    ? AppColors.accentLight
                    : AppColors.textSecondary,
              ),
            ),
            IconButton(
              key: const Key('review_session_difficult_button'),
              tooltip: difficultIds.contains(word.id)
                  ? l10n.unmarkDifficultTooltip
                  : l10n.markDifficultTooltip,
              visualDensity: VisualDensity.compact,
              onPressed: () => toggleDifficultWordAction(
                context,
                ref,
                wordId: word.id,
                wordEn: word.en,
              ),
              icon: Icon(
                difficultIds.contains(word.id)
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                size: 21,
                color: difficultIds.contains(word.id)
                    ? AppColors.reviewAccent
                    : AppColors.textSecondary,
              ),
            ),
          ],
          const ExerciseSettingsIconButton(),
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(
              child: Text(
                '$stepDisplay / ${_session.totalOriginalCount}',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  key: const Key('review_progress_bar'),
                  value: _session.totalOriginalCount > 0
                      ? (stepDisplay / _session.totalOriginalCount)
                          .clamp(0.0, 1.0)
                      : 1.0,
                  minHeight: 6,
                  backgroundColor: AppColors.card,
                  color: AppColors.reviewAccent,
                ),
              ),
            ),
            if (_saveErrorMessage != null)
              Container(
                key: const Key('review_save_error_banner'),
                margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.wrong.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.wrong),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _saveErrorMessage!,
                        style: TextStyle(color: AppColors.wrong),
                      ),
                    ),
                    if (_failedSubmission != null)
                      TextButton(
                        key: const Key('review_save_retry_button'),
                        onPressed: () {
                          final pending = _failedSubmission!;
                          _handleAnswer(
                            wordId: pending.wordId,
                            exerciseName: pending.exerciseName,
                            result: pending.result,
                          );
                        },
                        child: Text(l10n.actionRetry),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: PhotoSlideSwitcher(
                child: KeyedSubtree(
                  key: ValueKey('review_$_stepNonce'),
                  child: _buildStepBody(
                    word: word,
                    progressMap: progressMap,
                    difficultIds: difficultIds,
                    soundEnabled: soundEnabled,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepBody({
    required ContentWord? word,
    required Map<String, UserWordProgressOrRow> progressMap,
    required Set<String> difficultIds,
    required bool soundEnabled,
  }) {
    if (_pendingBonuses.isNotEmpty) {
      final currentBonus = _pendingBonuses.first;
      if (currentBonus.bonus == ExerciseType.cumleTelaffuz) {
        return SpeakExercise(
          promptText: currentBonus.word.ornekEn ?? currentBonus.word.en,
          isSentence: true,
          autoSkipWhenUnavailable: true,
          onCompleted: _completeBonusStep,
        );
      }
      return SentenceBuildExercise(
        target: currentBonus.word,
        onCompleted: (_) => _completeBonusStep(),
      );
    }

    if (word == null) return const SizedBox.shrink();
    return _buildExerciseForWord(
      word: word,
      progressRow: progressMap[word.id],
      difficultIds: difficultIds,
      soundEnabled: soundEnabled,
    );
  }

  Widget _buildExerciseForWord({
    required ContentWord word,
    required WordProgressRow? progressRow,
    required Set<String> difficultIds,
    required bool soundEnabled,
  }) {
    final wordSource = _sourceForWord(word.id);
    final isDifficult =
        wordSource == WordSource.sistem && difficultIds.contains(word.id);

    if (_lockedNonce != _stepNonce ||
        _lockedType == null ||
        _lockedOptions == null) {
      final distractors = pickDistractors(
        target: word,
        allWords: widget.allWords,
        count: 3,
        random: _rng,
      );
      _lockedOptions = [word, ...distractors]..shuffle(_rng);
      _lockedType = const ExerciseSelector().selectReviewExercise(
        kaynak: wordSource,
        dogruSayaci: progressRow?.dogruSayaci ?? 0,
        word: _capabilitiesFor(word),
        soundEnabled: soundEnabled,
        isDifficult: isDifficult,
        lastExercise: _parseExerciseType(progressRow?.sonEgzersiz),
        random: _rng,
      );
      _lockedNonce = _stepNonce;
    }

    final type = _lockedType!;
    final options = _lockedOptions!;

    return switch (type) {
      ExerciseType.cumledeBosluk => FillInBlankExercise(
          target: word,
          options: options,
          showAudio: soundEnabled,
          onCompleted: (ok) => _handleAnswer(
            wordId: word.id,
            exerciseName: type.name,
            result: ok ? AnswerResult.dogru : AnswerResult.yanlis,
          ),
        ),
      ExerciseType.harfSirala => LetterScrambleExercise(
          target: word,
          showAudio: soundEnabled && word.sesKelime.isNotEmpty,
          onCompleted: (ok) => _handleAnswer(
            wordId: word.id,
            exerciseName: type.name,
            result: ok ? AnswerResult.dogru : AnswerResult.yanlis,
          ),
        ),
      ExerciseType.yazmaGorselli || ExerciseType.yazmaSade => TypingExercise(
          target: word,
          showVisual: type == ExerciseType.yazmaGorselli && word.gorsel != null,
          showLetterBoxes: type == ExerciseType.yazmaGorselli,
          showAudio: soundEnabled && word.sesKelime.isNotEmpty,
          onCompleted: (res) => _handleAnswer(
            wordId: word.id,
            exerciseName: type.name,
            result: res,
          ),
        ),
      ExerciseType.secmeliSesTrToEn => MultipleChoiceExercise(
          target: word,
          options: options,
          mode: MultipleChoiceMode.audioTrToEn,
          showVisual: isDifficult && word.gorsel != null,
          showAudio: soundEnabled && word.sesKelime.isNotEmpty,
          onCompleted: (ok) => _handleAnswer(
            wordId: word.id,
            exerciseName: type.name,
            result: ok ? AnswerResult.dogru : AnswerResult.yanlis,
          ),
        ),
      ExerciseType.secmeliEnToTr => MultipleChoiceExercise(
          target: word,
          options: options,
          mode: MultipleChoiceMode.enToTr,
          showVisual: word.gorsel != null,
          showAudio: soundEnabled && word.sesKelime.isNotEmpty,
          onCompleted: (ok) => _handleAnswer(
            wordId: word.id,
            exerciseName: type.name,
            result: ok ? AnswerResult.dogru : AnswerResult.yanlis,
          ),
        ),
      _ => MultipleChoiceExercise(
          target: word,
          options: options,
          mode: MultipleChoiceMode.trToEn,
          showVisual: word.gorsel != null,
          showAudio: isDifficult && soundEnabled && word.sesKelime.isNotEmpty,
          showOptionAudio: soundEnabled && word.sesKelime.isNotEmpty,
          onCompleted: (ok) => _handleAnswer(
            wordId: word.id,
            exerciseName: type.name,
            result: ok ? AnswerResult.dogru : AnswerResult.yanlis,
          ),
        ),
    };
  }
}

typedef UserWordProgressOrRow = WordProgressRow;
