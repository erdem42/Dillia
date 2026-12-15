import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/content_database.dart';
import '../../core/learning/answer_normalizer.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../word_selection/pronunciation_player.dart';

/// Harf sırala egzersizi (spec bölüm 7, çizim: Harf sırala).
/// Karışık harfler dokunarak sıraya dizilir; kullanılan harfin yeri silik kalır.
class LetterScrambleExercise extends ConsumerStatefulWidget {
  const LetterScrambleExercise({
    super.key,
    required this.target,
    this.showAudio = true,
    this.random,
    required this.onCompleted,
  });

  final ContentWord target;
  final bool showAudio;
  final Random? random;
  final ValueChanged<bool> onCompleted;

  @override
  ConsumerState<LetterScrambleExercise> createState() =>
      _LetterScrambleExerciseState();
}

class _LetterScrambleExerciseState
    extends ConsumerState<LetterScrambleExercise> {
  late final List<String> _bank;
  final List<int> _selectedIndices = [];
  bool? _isCorrect;
  Timer? _advanceTimer;

  @override
  void initState() {
    super.initState();
    final chars = widget.target.en.characters.toList();
    final rng = widget.random ?? Random();
    _bank = List<String>.from(chars)..shuffle(rng);
    // Aynı sırada geldiyse bir kez kaydır.
    if (_bank.length > 1 && _bank.join() == chars.join()) {
      final first = _bank.removeAt(0);
      _bank.add(first);
    }
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    super.dispose();
  }

  void _pickFromBank(int index) {
    if (_isCorrect != null || _selectedIndices.contains(index)) return;
    setState(() => _selectedIndices.add(index));
  }

  void _removeFromSlot(int slotIndex) {
    if (_isCorrect != null || slotIndex >= _selectedIndices.length) return;
    setState(() => _selectedIndices.removeAt(slotIndex));
  }

  void _check() {
    if (_isCorrect != null || _selectedIndices.isEmpty) return;
    final built = _selectedIndices.map((i) => _bank[i]).join();
    final ok = isExactTypingMatch(input: built, expected: widget.target.en);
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

    return Padding(
      key: const Key('exercise_letter_scramble'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                widget.target.tr,
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              if (widget.showAudio) ...[
                const SizedBox(width: 12),
                Material(
                  color: AppColors.card,
                  shape: const CircleBorder(
                    side: BorderSide(color: AppColors.accentLight),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: const Key('scramble_audio'),
                    onTap: () => ref
                        .read(pronunciationPlayerProvider)
                        .speakEnglish(widget.target.en),
                    child: const SizedBox(
                      width: 48,
                      height: 48,
                      child: Icon(
                        Icons.volume_up_outlined,
                        color: AppColors.accentLight,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.exerciseScrambleHint,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
          ),
          const SizedBox(height: 24),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _bank.length; i++)
                GestureDetector(
                  key: Key('scramble_slot_$i'),
                  onTap: () => _removeFromSlot(i),
                  child: Container(
                    width: 44,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: answered
                            ? (_isCorrect! ? AppColors.correct : AppColors.wrong)
                            : (i == _selectedIndices.length
                                ? AppColors.accent
                                : AppColors.divider),
                        width: i == _selectedIndices.length || answered ? 2 : 1,
                      ),
                    ),
                    child: Text(
                      i < _selectedIndices.length
                          ? _bank[_selectedIndices[i]]
                          : '',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (answered && !_isCorrect!) ...[
            const SizedBox(height: 14),
            Text(
              widget.target.en,
              key: const Key('scramble_correct_answer'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: AppColors.correct,
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ],
          const SizedBox(height: 32),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var i = 0; i < _bank.length; i++)
                _BankTile(
                  key: Key('scramble_bank_$i'),
                  letter: _bank[i],
                  used: _selectedIndices.contains(i),
                  onTap: () => _pickFromBank(i),
                ),
            ],
          ),
          const Spacer(),
          FilledButton(
            key: const Key('scramble_check_button'),
            onPressed: answered || _selectedIndices.length < _bank.length
                ? null
                : _check,
            child: Text(l10n.exerciseCheck),
          ),
        ],
      ),
    );
  }
}

class _BankTile extends StatelessWidget {
  const _BankTile({
    super.key,
    required this.letter,
    required this.used,
    required this.onTap,
  });

  final String letter;
  final bool used;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (used) {
      return Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: AppColors.card.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppColors.divider.withValues(alpha: 0.4),
          ),
        ),
      );
    }

    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 52,
          height: 52,
          child: Center(
            child: Text(
              letter,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }
}
