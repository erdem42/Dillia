import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/learning/answer_normalizer.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../word_selection/pronunciation_player.dart';
import 'speech_service.dart';

/// Söyle ve Cümle telaffuz egzersizi (spec bölüm 7, 19, çizim: Söyle dinleme /
/// sonuç / mikrofon izni kapalı).
///
/// - Puan vermez, FSRS'e girmez, olay yazmaz.
/// - Mikrofon izni reddedilirse çökme yok: tek mesaj + "Ayarlara git" + "Atla".
class SpeakExercise extends ConsumerStatefulWidget {
  const SpeakExercise({
    super.key,
    required this.promptText,
    this.isSentence = false,
    this.onOpenSettings,
    required this.onCompleted,
  });

  final String promptText;
  final bool isSentence;
  final VoidCallback? onOpenSettings;
  final VoidCallback onCompleted;

  @override
  ConsumerState<SpeakExercise> createState() => _SpeakExerciseState();
}

class _SpeakExerciseState extends ConsumerState<SpeakExercise> {
  late final SpeechRecognitionService _speechService;
  SpeechStatus? _status;
  bool _isListening = false;
  String? _heard;

  @override
  void initState() {
    super.initState();
    _speechService = ref.read(speechServiceProvider);
    _initSpeech();
  }

  Future<void> _initSpeech() async {
    final status = await _speechService.checkAvailability();
    if (!mounted) return;
    setState(() => _status = status);
    if (status == SpeechStatus.unavailable) {
      // Konuşma tanıma hazır değilse egzersiz gösterilmez; hemen geç.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onCompleted();
      });
    }
  }

  @override
  void dispose() {
    _speechService.stopListening();
    super.dispose();
  }

  Future<void> _startListening() async {
    if (_isListening) {
      await _speechService.stopListening();
      if (mounted) setState(() => _isListening = false);
      return;
    }

    setState(() {
      _isListening = true;
      _heard = null;
    });

    await _speechService.startListening(
      onResult: (words, isFinal) {
        if (!mounted) return;
        setState(() {
          _heard = words;
          if (isFinal) _isListening = false;
        });
      },
      onError: () {
        if (!mounted) return;
        setState(() => _isListening = false);
      },
    );
  }

  bool get _isUnderstood {
    final heard = _heard;
    if (heard == null || heard.trim().isEmpty) return false;
    final normHeard = normalizeEnglishAnswer(heard);
    final normPrompt = normalizeEnglishAnswer(widget.promptText)
        .replaceAll(RegExp(r'[.?!,;]+'), '')
        .trim();
    return normHeard.contains(normPrompt) || normPrompt.contains(normHeard);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    if (_status == SpeechStatus.permissionDenied) {
      return Padding(
        key: const Key('speak_permission_denied'),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.promptText,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const Spacer(),
            Center(
              child: Container(
                width: 96,
                height: 96,
                decoration: const BoxDecoration(
                  color: AppColors.card,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.mic_off_outlined,
                  size: 40,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              l10n.exerciseMicDeniedTitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.errorMicPermission,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
            const Spacer(),
            FilledButton(
              key: const Key('speak_open_settings_button'),
              onPressed: widget.onOpenSettings ?? () {},
              child: Text(l10n.actionGoToSettings),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 52,
              child: OutlinedButton(
                key: const Key('speak_skip_button'),
                onPressed: widget.onCompleted,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.divider),
                ),
                child: Text(l10n.exerciseSpeakSkip),
              ),
            ),
          ],
        ),
      );
    }

    final hasResult = !_isListening && _heard != null && _heard!.isNotEmpty;

    return Padding(
      key: const Key('exercise_speak'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.promptText,
            textAlign: TextAlign.center,
            style: (widget.isSentence
                    ? Theme.of(context).textTheme.headlineSmall
                    : Theme.of(context).textTheme.displaySmall)
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Center(
            child: TextButton.icon(
              key: const Key('speak_listen_button'),
              onPressed: () => ref
                  .read(pronunciationPlayerProvider)
                  .speakEnglish(widget.promptText),
              icon: const Icon(
                Icons.volume_up_outlined,
                color: AppColors.accentLight,
                size: 20,
              ),
              label: Text(
                l10n.flashcardListen,
                style: const TextStyle(color: AppColors.accentLight),
              ),
            ),
          ),
          const Spacer(),
          if (hasResult) ...[
            Center(
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: _isUnderstood
                      ? AppColors.correct.withValues(alpha: 0.16)
                      : AppColors.card,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _isUnderstood
                        ? AppColors.correct
                        : AppColors.divider,
                    width: 2,
                  ),
                ),
                child: Icon(
                  _isUnderstood ? Icons.check : Icons.mic_none,
                  size: 40,
                  color: _isUnderstood
                      ? AppColors.correct
                      : AppColors.accentLight,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _isUnderstood
                  ? l10n.exerciseSpeakUnderstood
                  : l10n.exerciseSpeakNotMatched,
              key: const Key('speak_result_label'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Text(
                    l10n.exerciseSpeakHeard,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _heard!,
                    key: const Key('speak_heard_text'),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              l10n.exerciseSpeakNoScore,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
          ] else ...[
            Center(
              child: GestureDetector(
                key: const Key('speak_mic_button'),
                onTap: _startListening,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.accent.withValues(alpha: 0.4),
                      width: 2,
                    ),
                  ),
                  padding: const EdgeInsets.all(14),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: _isListening ? AppColors.accent : AppColors.card,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.mic_none,
                      size: 44,
                      color: _isListening
                          ? AppColors.onAccent
                          : AppColors.accentLight,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              _isListening
                  ? l10n.exerciseSpeakListening
                  : l10n.exerciseSpeakTapToStart,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.exerciseSpeakOptionalNote,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
          ],
          const Spacer(),
          if (hasResult)
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 54,
                    child: OutlinedButton(
                      key: const Key('speak_retry_button'),
                      onPressed: _startListening,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        side: const BorderSide(color: AppColors.divider),
                      ),
                      child: Text(l10n.exerciseSpeakRetry),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    key: const Key('speak_continue_button'),
                    onPressed: widget.onCompleted,
                    child: Text(l10n.exerciseSpeakContinue),
                  ),
                ),
              ],
            )
          else
            SizedBox(
              height: 54,
              child: OutlinedButton(
                key: const Key('speak_skip_button'),
                onPressed: widget.onCompleted,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.divider),
                ),
                child: Text(l10n.exerciseSpeakSkip),
              ),
            ),
        ],
      ),
    );
  }
}
