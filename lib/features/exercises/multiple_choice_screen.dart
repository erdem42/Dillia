import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../word_selection/pronunciation_player.dart';
import 'word_visual_widget.dart';

enum MultipleChoiceMode {
  /// Türkçe (+ opsiyonel görsel) → İngilizce şıklar
  trToEn,

  /// İngilizce (+ opsiyonel ses & görsel) → Türkçe şıklar
  enToTr,

  /// Ses + Türkçe → İngilizce şıklar
  audioTrToEn,
}

/// Seçmeli egzersiz (spec bölüm 7, çizim: Seçmeli soru / yanlış cevap / 3 şık).
/// 2, 3 veya 4 şık destekler. "Doğru"/"Yanlış" yazısı yoktur; sadece renk.
class MultipleChoiceExercise extends ConsumerStatefulWidget {
  const MultipleChoiceExercise({
    super.key,
    required this.target,
    required this.options,
    required this.mode,
    this.showVisual = true,
    this.showAudio = true,
    this.showOptionAudio = false,
    required this.onCompleted,
  });

  final ContentWord target;
  final List<ContentWord> options;
  final MultipleChoiceMode mode;
  final bool showVisual;
  final bool showAudio;
  final bool showOptionAudio;
  final ValueChanged<bool> onCompleted;

  @override
  ConsumerState<MultipleChoiceExercise> createState() =>
      _MultipleChoiceExerciseState();
}

class _MultipleChoiceExerciseState
    extends ConsumerState<MultipleChoiceExercise> {
  String? _selectedId;
  Timer? _advanceTimer;

  @override
  void initState() {
    super.initState();
    // Sesli soru tiplerinde (Tur 2 enToTr ve Tekrar 2 audioTrToEn) soru açılınca otomatik oku.
    if (widget.showAudio && widget.mode != MultipleChoiceMode.trToEn) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final soundOn = ref.read(soundEnabledProvider).asData?.value ?? true;
        if (soundOn) {
          ref.read(pronunciationPlayerProvider).playWord(widget.target);
        }
      });
    }
  }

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
    final l10n = AppLocalizations.of(context);
    final soundOn = ref.watch(soundEnabledProvider).asData?.value ?? true;
    final effectiveShowAudio = widget.showAudio && soundOn;
    final effectiveShowOptionAudio = widget.showOptionAudio && soundOn;
    final isEnglishOptions = widget.mode != MultipleChoiceMode.enToTr;
    final promptText = widget.mode == MultipleChoiceMode.enToTr
        ? widget.target.en
        : widget.target.tr;
    final subtitleText = isEnglishOptions
        ? l10n.exerciseWhichEnglish
        : l10n.exerciseWhichTurkish;

    return LayoutBuilder(
      key: const Key('exercise_multiple_choice'),
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 560;
        final visualHeight = compact
            ? 172.0
            : (constraints.maxHeight *
                    (widget.options.length >= 4 ? 0.31 : 0.36))
                .clamp(212.0, 280.0);
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 28).clamp(0.0, double.infinity),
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
                    SizedBox(height: compact ? 14 : 20),
                  ] else
                    SizedBox(height: compact ? 18 : 32),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          promptText,
                          key: const Key('mc_prompt'),
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .displaySmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      if (effectiveShowAudio &&
                          widget.mode != MultipleChoiceMode.trToEn) ...[
                        const SizedBox(width: 12),
                        _SpeakerCircleButton(
                          key: const Key('mc_prompt_audio'),
                          onPressed: () => ref
                              .read(pronunciationPlayerProvider)
                              .playWord(widget.target),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitleText,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                  const Spacer(),
                  const SizedBox(height: 14),
                  for (var i = 0; i < widget.options.length; i++) ...[
                    if (i > 0) SizedBox(height: compact ? 10 : 14),
                    _OptionRow(
                      option: widget.options[i],
                      label: isEnglishOptions
                          ? widget.options[i].en
                          : widget.options[i].tr,
                      compact: compact,
                      showAudio: effectiveShowOptionAudio && isEnglishOptions,
                      isAnswered: _selectedId != null,
                      isSelected: _selectedId == widget.options[i].id,
                      isCorrectOption: widget.options[i].id == widget.target.id,
                      onSpeak: () => ref
                          .read(pronunciationPlayerProvider)
                          .playWord(widget.options[i]),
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

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.option,
    required this.label,
    this.compact = false,
    required this.showAudio,
    required this.isAnswered,
    required this.isSelected,
    required this.isCorrectOption,
    required this.onSpeak,
    required this.onTap,
  });

  final ContentWord option;
  final String label;
  final bool compact;
  final bool showAudio;
  final bool isAnswered;
  final bool isSelected;
  final bool isCorrectOption;
  final VoidCallback onSpeak;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final double optionHeight = compact ? 66 : 74;
    final double fontSize = compact ? 19.5 : 21.5;

    Color bg = AppColors.card;
    Color fg = AppColors.textPrimary;
    Color border = AppColors.divider;
    IconData? trailingIcon;

    if (isAnswered) {
      if (isCorrectOption) {
        bg = AppColors.correct;
        fg = AppColors.onAccent;
        border = AppColors.correct;
        trailingIcon = Icons.check;
      } else if (isSelected) {
        bg = AppColors.wrong;
        fg = AppColors.onAccent;
        border = AppColors.wrong;
        trailingIcon = Icons.close;
      }
    }

    return Row(
      children: [
        if (showAudio) ...[
          Material(
            color: AppColors.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: AppColors.divider, width: 1.3),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: Key('mc_option_audio_${option.id}'),
              onTap: onSpeak,
              child: SizedBox(
                width: compact ? 62 : 70,
                height: optionHeight,
                child: Icon(
                  Icons.volume_up_outlined,
                  size: 24,
                  color: AppColors.accentLight,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Material(
            color: bg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: border, width: 1.3),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: Key('mc_option_${option.id}'),
              onTap: isAnswered ? null : onTap,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: optionHeight),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: fg,
                              fontSize: fontSize,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (trailingIcon != null) ...[
                          const SizedBox(width: 10),
                          Icon(trailingIcon, color: fg, size: 24),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SpeakerCircleButton extends StatelessWidget {
  const _SpeakerCircleButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      shape: CircleBorder(
        side: BorderSide(color: AppColors.accentLight),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(
            Icons.volume_up_outlined,
            color: AppColors.accentLight,
          ),
        ),
      ),
    );
  }
}
