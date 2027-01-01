import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/learning/answer_normalizer.dart';
import '../../core/repositories/review_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../word_selection/pronunciation_player.dart';
import 'word_visual_widget.dart';

/// Yazma egzersizi (spec bölüm 7, çizim: Yazma).
class TypingExercise extends ConsumerStatefulWidget {
  const TypingExercise({
    super.key,
    required this.target,
    this.showVisual = true,
    this.showLetterBoxes = true,
    this.showAudio = true,
    required this.onCompleted,
  });

  final ContentWord target;
  final bool showVisual;
  final bool showLetterBoxes;
  final bool showAudio;
  final ValueChanged<AnswerResult> onCompleted;

  @override
  ConsumerState<TypingExercise> createState() => _TypingExerciseState();
}

class _TypingExerciseState extends ConsumerState<TypingExercise> {
  final TextEditingController _controller = TextEditingController();
  bool _emptyWarning = false;
  AnswerResult? _result;
  Timer? _advanceTimer;

  @override
  void dispose() {
    _advanceTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _check() {
    if (_result != null) return;
    final raw = _controller.text;
    if (raw.trim().isEmpty) {
      setState(() => _emptyWarning = true);
      return;
    }

    final ok = isExactTypingMatch(input: raw, expected: widget.target.en);
    _finish(ok ? AnswerResult.dogru : AnswerResult.yanlis);
  }

  void _dontKnow() {
    if (_result != null) return;
    _finish(AnswerResult.bilmiyorum);
  }

  void _finish(AnswerResult result) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _emptyWarning = false;
      _result = result;
    });
    final cfg = ref.read(appConfigProvider);
    final delay = result == AnswerResult.dogru
        ? cfg.cevapSonrasiBekleme
        : cfg.yanlisCevapBekleme;
    _advanceTimer = Timer(delay, () {
      if (mounted) widget.onCompleted(result);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final soundOn = ref.watch(soundEnabledProvider).asData?.value ?? true;
    final effectiveShowAudio = widget.showAudio && soundOn;
    final answered = _result != null;
    final isCorrect = _result == AnswerResult.dogru;
    final typedChars = _controller.text.characters.toList();
    final boxCount = widget.target.en.characters.length;

    return LayoutBuilder(
      key: const Key('exercise_typing'),
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 500;
        final visualHeight = compact
            ? 124.0
            : (constraints.maxHeight * 0.30).clamp(188.0, 240.0);
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight:
                  (constraints.maxHeight - 28).clamp(0.0, double.infinity),
            ),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.showVisual &&
                      widget.target.gorselTip != null &&
                      widget.target.gorsel != null) ...[
                    WordVisualCard(
                      word: widget.target,
                      height: visualHeight,
                    ),
                    SizedBox(height: compact ? 10 : 18),
                  ] else
                    SizedBox(height: compact ? 12 : 24),
                  Text(
                    widget.target.tr,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  if (widget.showLetterBoxes) ...[
                    SizedBox(height: compact ? 12 : 18),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < boxCount; i++)
                          Container(
                            width: 40,
                            height: 48,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.card,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: i == typedChars.length
                                    ? AppColors.accent
                                    : AppColors.divider,
                                width: i == typedChars.length ? 2 : 1,
                              ),
                            ),
                            child: Text(
                              i < typedChars.length ? typedChars[i] : '',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  SizedBox(height: compact ? 12 : 18),
                  TextField(
                    key: const Key('typing_input'),
                    controller: _controller,
                    enabled: !answered,
                    autocorrect: false,
                    enableSuggestions: false,
                    textCapitalization: TextCapitalization.none,
                    keyboardType: TextInputType.visiblePassword,
                    onChanged: (_) => setState(() => _emptyWarning = false),
                    onSubmitted: (_) => _check(),
                    decoration: InputDecoration(
                      hintText: l10n.exerciseTypingHint,
                      filled: true,
                      fillColor: AppColors.card,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color:
                              _emptyWarning ? AppColors.wrong : AppColors.accent,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            BorderSide(color: AppColors.accent, width: 2),
                      ),
                      disabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: isCorrect ? AppColors.correct : AppColors.wrong,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                  if (_emptyWarning) ...[
                    const SizedBox(height: 8),
                    Text(
                      l10n.exerciseTypingEmptyWarning,
                      key: const Key('typing_empty_warning'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.wrong),
                    ),
                  ],
                  if (answered && !isCorrect) ...[
                    const SizedBox(height: 12),
                    Text(
                      widget.target.en,
                      key: const Key('typing_correct_answer'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            color: AppColors.correct,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ],
                  if (effectiveShowAudio) ...[
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton.icon(
                        key: const Key('typing_listen_button'),
                        onPressed: () => ref
                            .read(pronunciationPlayerProvider)
                            .playWord(widget.target),
                        icon: Icon(
                          Icons.volume_up_outlined,
                          color: AppColors.accentLight,
                          size: 20,
                        ),
                        label: Text(
                          l10n.flashcardListen,
                          style: TextStyle(color: AppColors.accentLight),
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 54,
                          child: OutlinedButton(
                            key: const Key('typing_dont_know_button'),
                            onPressed: answered ? null : _dontKnow,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.textPrimary,
                              overlayColor: Colors.transparent,
                              splashFactory: NoSplash.splashFactory,
                              side: BorderSide(color: AppColors.divider),
                            ),
                            child: Text(l10n.exerciseDontKnow),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          key: const Key('typing_check_button'),
                          onPressed: answered ? null : _check,
                          child: Text(l10n.exerciseCheck),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
