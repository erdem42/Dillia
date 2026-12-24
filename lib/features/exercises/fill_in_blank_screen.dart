import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/learning/answer_normalizer.dart';
import '../../core/theme/app_colors.dart';
import '../word_selection/pronunciation_player.dart';

/// Cümlede boşluk egzersizi (spec bölüm 7, çizim: Cümlede boşluk).
/// 4 şık, opsiyonel Türkçe anlam ve ses düğmesi.
class FillInBlankExercise extends ConsumerStatefulWidget {
  const FillInBlankExercise({
    super.key,
    required this.target,
    required this.options,
    this.showTurkish = true,
    this.showAudio = true,
    required this.onCompleted,
  });

  final ContentWord target;
  final List<ContentWord> options;
  final bool showTurkish;
  final bool showAudio;
  final ValueChanged<bool> onCompleted;

  @override
  ConsumerState<FillInBlankExercise> createState() =>
      _FillInBlankExerciseState();
}

class _FillInBlankExerciseState extends ConsumerState<FillInBlankExercise> {
  String? _selectedId;
  Timer? _advanceTimer;

  @override
  void dispose() {
    _advanceTimer?.cancel();
    super.dispose();
  }

  void _select(ContentWord option) {
    if (_selectedId != null) return;
    final isCorrect = option.id == widget.target.id;
    setState(() => _selectedId = option.id);

    final delay = ref.read(appConfigProvider).cevapSonrasiBekleme;
    _advanceTimer = Timer(delay, () {
      if (mounted) widget.onCompleted(isCorrect);
    });
  }

  @override
  Widget build(BuildContext context) {
    final soundOn = ref.watch(soundEnabledProvider).asData?.value ?? true;
    final effectiveShowAudio = widget.showAudio && soundOn;
    final sentence = widget.target.ornekEn ?? widget.target.en;
    final parts = splitSentenceForBlank(
      sentence: sentence,
      targetWord: widget.target.en,
    );

    return LayoutBuilder(
      key: const Key('exercise_fill_blank'),
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 560;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight:
                  (constraints.maxHeight - 32).clamp(0.0, double.infinity),
            ),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 28,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: RichText(
                      key: const Key('fill_blank_sentence'),
                      textAlign: TextAlign.center,
                      text: TextSpan(
                        style:
                            Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  height: 1.4,
                                ),
                        children: [
                          TextSpan(text: parts.before),
                          WidgetSpan(
                            alignment: PlaceholderAlignment.baseline,
                            baseline: TextBaseline.alphabetic,
                            child: Container(
                              width: 88,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: AppColors.accent,
                                    width: 3,
                                  ),
                                ),
                              ),
                              child: const Text(' '),
                            ),
                          ),
                          TextSpan(text: parts.after),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (widget.showTurkish || effectiveShowAudio)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (widget.showTurkish && widget.target.ornekTr != null)
                          Flexible(
                            child: Text(
                              widget.target.ornekTr!,
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyLarge
                                  ?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                            ),
                          ),
                        if (effectiveShowAudio) ...[
                          const SizedBox(width: 12),
                          Material(
                            color: AppColors.card,
                            shape: CircleBorder(
                              side: BorderSide(color: AppColors.accentLight),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              key: const Key('fill_blank_audio'),
                              onTap: () => ref
                                  .read(pronunciationPlayerProvider)
                                  .playSentence(widget.target),
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: Icon(
                                  Icons.volume_up_outlined,
                                  color: AppColors.accentLight,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  const Spacer(),
                  const SizedBox(height: 16),
                  for (var i = 0; i < widget.options.length; i++) ...[
                    if (i > 0) SizedBox(height: compact ? 10 : 14),
                    _BlankOption(
                      option: widget.options[i],
                      compact: compact,
                      isAnswered: _selectedId != null,
                      isSelected: _selectedId == widget.options[i].id,
                      isCorrectOption: widget.options[i].id == widget.target.id,
                      onTap: () => _select(widget.options[i]),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BlankOption extends StatelessWidget {
  const _BlankOption({
    required this.option,
    this.compact = false,
    required this.isAnswered,
    required this.isSelected,
    required this.isCorrectOption,
    required this.onTap,
  });

  final ContentWord option;
  final bool compact;
  final bool isAnswered;
  final bool isSelected;
  final bool isCorrectOption;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final double optionHeight = compact ? 64 : 72;
    final double fontSize = compact ? 19.5 : 21;

    Color bg = AppColors.card;
    Color fg = AppColors.textPrimary;
    Color border = AppColors.divider;

    if (isAnswered) {
      if (isCorrectOption) {
        bg = AppColors.correct;
        fg = AppColors.onAccent;
        border = AppColors.correct;
      } else if (isSelected) {
        bg = AppColors.wrong;
        fg = AppColors.onAccent;
        border = AppColors.wrong;
      }
    }

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border, width: 1.3),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('fill_option_${option.id}'),
        onTap: isAnswered ? null : onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: optionHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Center(
              child: Text(
                option.en,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: fg,
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
