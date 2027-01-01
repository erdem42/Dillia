import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/learning/answer_normalizer.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/dashed_rounded_box.dart';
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
    if (widget.showAudio) {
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

  void _pickFromBank(int index) {
    if (_isCorrect != null || _selectedIndices.contains(index)) return;
    setState(() => _selectedIndices.add(index));
    if (_selectedIndices.length == _bank.length) {
      _check();
    }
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

    final cfg = ref.read(appConfigProvider);
    final delay = ok ? cfg.cevapSonrasiBekleme : cfg.yanlisCevapBekleme;
    _advanceTimer = Timer(delay, () {
      if (mounted) widget.onCompleted(ok);
    });
  }

  @override
  Widget build(BuildContext context) {
    final soundOn = ref.watch(soundEnabledProvider).asData?.value ?? true;
    final effectiveShowAudio = widget.showAudio && soundOn;
    final answered = _isCorrect != null;

    return LayoutBuilder(
      key: const Key('exercise_letter_scramble'),
      builder: (context, constraints) {
        final maxH = constraints.maxHeight;
        final maxW = constraints.maxWidth;
        final hPad = (maxW * 0.055).clamp(18.0, 44.0);
        final tileSize =
            min(maxW / 5.8, maxH * 0.105).clamp(58.0, 76.0);
        final slotWidth = (tileSize * 0.84).clamp(50.0, 66.0);
        final slotHeight = (tileSize * 1.02).clamp(60.0, 78.0);
        final tileFontSize = (tileSize * 0.41).clamp(24.0, 30.0);

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (maxH - 32).clamp(0.0, double.infinity),
            ),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Spacer(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          widget.target.tr,
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .displaySmall
                              ?.copyWith(fontWeight: FontWeight.w800),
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
                            key: const Key('scramble_audio'),
                            onTap: () => ref
                                .read(pronunciationPlayerProvider)
                                .playWord(widget.target),
                            child: SizedBox(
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
                            width: slotWidth,
                            height: slotHeight,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.card,
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(
                                color: answered
                                    ? (_isCorrect!
                                        ? AppColors.correct
                                        : AppColors.wrong)
                                    : (i == _selectedIndices.length
                                        ? AppColors.accent
                                        : AppColors.divider),
                                width: i == _selectedIndices.length || answered
                                    ? 2
                                    : 1.2,
                              ),
                            ),
                            child: Text(
                              i < _selectedIndices.length
                                  ? _bank[_selectedIndices[i]]
                                  : '',
                              style: TextStyle(
                                fontSize: tileFontSize,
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
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (var i = 0; i < _bank.length; i++)
                        _BankTile(
                          key: Key('scramble_bank_$i'),
                          letter: _bank[i],
                          tileSize: tileSize,
                          fontSize: tileFontSize,
                          used: _selectedIndices.contains(i),
                          onTap: () => _pickFromBank(i),
                        ),
                    ],
                  ),
                  const Spacer(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BankTile extends StatelessWidget {
  const _BankTile({
    super.key,
    required this.letter,
    required this.tileSize,
    required this.fontSize,
    required this.used,
    required this.onTap,
  });

  final String letter;
  final double tileSize;
  final double fontSize;
  final bool used;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = (tileSize * 0.27).clamp(16.0, 20.0);
    if (used) {
      return DashedRoundedBox(
        borderColor: AppColors.divider.withValues(alpha: 0.55),
        radius: radius,
        child: SizedBox(width: tileSize, height: tileSize),
      );
    }

    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: AppColors.divider, width: 1.4),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: tileSize,
          height: tileSize,
          child: Center(
            child: Text(
              letter,
              style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }
}
