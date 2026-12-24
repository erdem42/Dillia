import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/content_database.dart';
import '../../core/learning/answer_normalizer.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/dashed_rounded_box.dart';
import '../../l10n/app_localizations.dart';

/// Cümle kur egzersizi (spec bölüm 7, çizim: Cümle kur).
/// - Türkçe cümle üstte; kelimeler dokunarak sıraya dizilir, yerleri silik kalır.
/// - Çeldirici kelime yok (v1). Puansızdır.
/// - `alt_siralar` sütunundaki alternatif sıralamalar da kabul edilir.
class SentenceBuildExercise extends ConsumerStatefulWidget {
  const SentenceBuildExercise({
    super.key,
    required this.target,
    this.random,
    required this.onCompleted,
  });

  final ContentWord target;
  final Random? random;
  final ValueChanged<bool> onCompleted;

  @override
  ConsumerState<SentenceBuildExercise> createState() =>
      _SentenceBuildExerciseState();
}

class _SentenceBuildExerciseState extends ConsumerState<SentenceBuildExercise> {
  late final List<String> _bank;
  final List<int> _selectedIndices = [];
  bool? _isCorrect;
  Timer? _advanceTimer;

  @override
  void initState() {
    super.initState();
    final tokens = tokenizeSentence(widget.target.ornekEn ?? widget.target.en);
    final rng = widget.random ?? Random();
    _bank = List<String>.from(tokens)..shuffle(rng);
    if (_bank.length > 1 && _bank.join(' ') == tokens.join(' ')) {
      final first = _bank.removeAt(0);
      _bank.add(first);
    }
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    super.dispose();
  }

  void _pick(int index) {
    if (_isCorrect != null || _selectedIndices.contains(index)) return;
    setState(() => _selectedIndices.add(index));
  }

  void _remove(int slotIndex) {
    if (_isCorrect != null || slotIndex >= _selectedIndices.length) return;
    setState(() => _selectedIndices.removeAt(slotIndex));
  }

  void _check() {
    if (_isCorrect != null || _selectedIndices.isEmpty) return;
    final userTokens = _selectedIndices.map((i) => _bank[i]).toList();
    final ok = isSentenceOrderAccepted(
      userTokens: userTokens,
      primarySentence: widget.target.ornekEn ?? widget.target.en,
      altSiralar: widget.target.altSiralar,
    );
    setState(() => _isCorrect = ok);

    final delay = ref.read(appConfigProvider).cevapSonrasiBekleme;
    _advanceTimer = Timer(delay, () {
      if (mounted) widget.onCompleted(ok);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final answered = _isCorrect != null;

    return LayoutBuilder(
      key: const Key('exercise_sentence_build'),
      builder: (context, constraints) {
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
                  Text(
                    widget.target.ornekTr ?? widget.target.tr,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.exerciseSentenceBuildHint,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    constraints: const BoxConstraints(minHeight: 112),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: answered
                            ? (_isCorrect!
                                ? AppColors.correct
                                : AppColors.wrong)
                            : AppColors.divider,
                        width: answered ? 2 : 1,
                      ),
                    ),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < _selectedIndices.length; i++)
                          ActionChip(
                            key: Key('sentence_placed_$i'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            label: Text(
                              _bank[_selectedIndices[i]],
                              style: const TextStyle(
                                fontSize: 17.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            backgroundColor: AppColors.background,
                            side: BorderSide(color: AppColors.accentLight),
                            onPressed: answered ? null : () => _remove(i),
                          ),
                      ],
                    ),
                  ),
                  if (answered && !_isCorrect!) ...[
                    const SizedBox(height: 12),
                    Text(
                      widget.target.ornekEn ?? '',
                      key: const Key('sentence_correct_answer'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: AppColors.correct,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (var i = 0; i < _bank.length; i++)
                        _WordChip(
                          key: Key('sentence_bank_$i'),
                          word: _bank[i],
                          used: _selectedIndices.contains(i),
                          onTap: () => _pick(i),
                        ),
                    ],
                  ),
                  const Spacer(),
                  const SizedBox(height: 16),
                  FilledButton(
                    key: const Key('sentence_check_button'),
                    onPressed:
                        answered || _selectedIndices.isEmpty ? null : _check,
                    child: Text(l10n.exerciseCheck),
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

class _WordChip extends StatelessWidget {
  const _WordChip({
    super.key,
    required this.word,
    required this.used,
    required this.onTap,
  });

  final String word;
  final bool used;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (used) {
      return DashedRoundedBox(
        borderColor: AppColors.divider.withValues(alpha: 0.55),
        radius: 16,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          child: Text(
            word,
            style: const TextStyle(
              color: Colors.transparent,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }

    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.divider, width: 1.3),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          child: Text(
            word,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
