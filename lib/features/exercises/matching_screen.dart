import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/learning/answer_normalizer.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../word_selection/pronunciation_player.dart';

/// Eşleştirme egzersizi (spec bölüm 7, çizim: Eşleştirme).
/// - En fazla 5 çift (`config.eslestirmeMaxCift`).
/// - Solda İngilizce (hoparlör simgeli), sağda Türkçe, ayrı karışık.
/// - Doğru çift yeşil olup silikleşir; yanlış çift 0,7 sn kırmızı yanıp döner.
/// - Puansızdır; hepsi eşleşince otomatik tamamlanır.
class MatchingExercise extends ConsumerStatefulWidget {
  const MatchingExercise({
    super.key,
    required this.words,
    this.audioEnabled = true,
    this.random,
    required this.onCompleted,
  });

  final List<ContentWord> words;
  final bool audioEnabled;
  final Random? random;
  final VoidCallback onCompleted;

  @override
  ConsumerState<MatchingExercise> createState() => _MatchingExerciseState();
}

class _MatchingExerciseState extends ConsumerState<MatchingExercise> {
  late final List<ContentWord> _leftWords;
  late final List<ContentWord> _rightWords;
  final Set<String> _matchedLeftIds = {};
  final Set<String> _matchedRightIds = {};

  String? _selectedLeftId;
  String? _selectedRightId;
  String? _wrongLeftId;
  String? _wrongRightId;
  Timer? _wrongTimer;
  Timer? _doneTimer;

  @override
  void initState() {
    super.initState();
    final rng = widget.random ?? Random();
    final maxPairs = ref.read(appConfigProvider).eslestirmeMaxCift;
    final List<ContentWord> subset;
    if (widget.words.length <= maxPairs) {
      subset = List<ContentWord>.from(widget.words);
    } else {
      final pool = List<ContentWord>.from(widget.words)..shuffle(rng);
      subset = pool.take(maxPairs).toList();
    }
    _leftWords = List<ContentWord>.from(subset)..shuffle(rng);
    _rightWords = List<ContentWord>.from(subset)..shuffle(rng);
  }

  @override
  void dispose() {
    _wrongTimer?.cancel();
    _doneTimer?.cancel();
    super.dispose();
  }

  void _tapLeft(ContentWord word) {
    if (_matchedLeftIds.contains(word.id) || _wrongLeftId != null) return;
    final soundOn = ref.read(soundEnabledProvider).asData?.value ?? true;
    if (widget.audioEnabled && soundOn) {
      ref.read(pronunciationPlayerProvider).playWord(word);
    }
    setState(() => _selectedLeftId = word.id);
    _checkPair();
  }

  void _tapRight(ContentWord word) {
    if (_matchedRightIds.contains(word.id) || _wrongRightId != null) return;
    setState(() => _selectedRightId = word.id);
    _checkPair();
  }

  static bool _areCardsEquivalent(
    ContentWord leftWord,
    ContentWord rightWord,
  ) {
    if (leftWord.id == rightWord.id) return true;
    final leftTr = normalizeTurkishText(leftWord.tr);
    final rightTr = normalizeTurkishText(rightWord.tr);
    if (leftTr.isNotEmpty && leftTr == rightTr) return true;
    final leftEn = normalizeEnglishAnswer(leftWord.en);
    final rightEn = normalizeEnglishAnswer(rightWord.en);
    return leftEn.isNotEmpty && leftEn == rightEn;
  }

  void _checkPair() {
    final left = _selectedLeftId;
    final right = _selectedRightId;
    if (left == null || right == null) return;

    final leftWord = _leftWords.where((w) => w.id == left).firstOrNull;
    final rightWord = _rightWords.where((w) => w.id == right).firstOrNull;
    if (leftWord == null || rightWord == null) return;

    if (_areCardsEquivalent(leftWord, rightWord)) {
      setState(() {
        _matchedLeftIds.add(left);
        _matchedRightIds.add(right);
        _selectedLeftId = null;
        _selectedRightId = null;
      });
      if (_matchedLeftIds.length == _leftWords.length) {
        _doneTimer = Timer(const Duration(milliseconds: 350), () {
          if (mounted) widget.onCompleted();
        });
      }
    } else {
      setState(() {
        _wrongLeftId = left;
        _wrongRightId = right;
        _selectedLeftId = null;
        _selectedRightId = null;
      });
      final flash = ref.read(appConfigProvider).eslestirmeYanlis;
      _wrongTimer = Timer(flash, () {
        if (!mounted) return;
        setState(() {
          _wrongLeftId = null;
          _wrongRightId = null;
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final remaining = _leftWords.length - _matchedLeftIds.length;
    final ratio = _leftWords.isNotEmpty
        ? (_matchedLeftIds.length / _leftWords.length).clamp(0.0, 1.0)
        : 1.0;

    return Padding(
      key: const Key('exercise_matching'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              key: const Key('matching_progress_bar'),
              value: ratio,
              minHeight: 5,
              backgroundColor: AppColors.divider.withValues(alpha: 0.4),
              color: AppColors.accent,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            l10n.exerciseMatchingRemaining(remaining),
            key: const Key('matching_remaining'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: ListView.separated(
              itemCount: _leftWords.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final leftWord = _leftWords[index];
                final rightWord = _rightWords[index];
                return Row(
                  children: [
                    Expanded(
                      child: _MatchTile(
                        key: Key('match_left_${leftWord.id}'),
                        text: leftWord.en,
                        showSpeaker: widget.audioEnabled,
                        checkmarkTrailing: false,
                        isMatched: _matchedLeftIds.contains(leftWord.id),
                        isSelected: _selectedLeftId == leftWord.id,
                        isWrong: _wrongLeftId == leftWord.id,
                        onTap: () => _tapLeft(leftWord),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MatchTile(
                        key: Key('match_right_${rightWord.id}'),
                        text: rightWord.tr,
                        showSpeaker: false,
                        checkmarkTrailing: true,
                        isMatched: _matchedRightIds.contains(rightWord.id),
                        isSelected: _selectedRightId == rightWord.id,
                        isWrong: _wrongRightId == rightWord.id,
                        onTap: () => _tapRight(rightWord),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MatchTile extends StatelessWidget {
  const _MatchTile({
    super.key,
    required this.text,
    required this.showSpeaker,
    this.checkmarkTrailing = false,
    required this.isMatched,
    required this.isSelected,
    required this.isWrong,
    required this.onTap,
  });

  final String text;
  final bool showSpeaker;
  final bool checkmarkTrailing;
  final bool isMatched;
  final bool isSelected;
  final bool isWrong;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Color bg = AppColors.card;
    Color border = AppColors.divider;
    Color fg = AppColors.textPrimary;

    if (isMatched) {
      bg = AppColors.correct.withValues(alpha: 0.14);
      border = AppColors.correct.withValues(alpha: 0.45);
      fg = AppColors.correct;
    } else if (isWrong) {
      bg = AppColors.wrong;
      border = AppColors.wrong;
      fg = AppColors.onAccent;
    } else if (isSelected) {
      border = AppColors.accentLight;
    }

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border, width: isSelected ? 2 : 1.3),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: isMatched ? null : onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 70),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: Row(
              children: [
                if (isMatched && !checkmarkTrailing) ...[
                  Icon(Icons.check, size: 20, color: AppColors.correct),
                  const SizedBox(width: 8),
                ] else if (!isMatched && showSpeaker) ...[
                  Icon(
                    Icons.volume_up_outlined,
                    size: 20,
                    color: isWrong ? AppColors.onAccent : AppColors.accentLight,
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (isMatched && checkmarkTrailing) ...[
                  const SizedBox(width: 8),
                  Icon(Icons.check, size: 20, color: AppColors.correct),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
