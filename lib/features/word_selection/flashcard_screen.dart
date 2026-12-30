import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content_update/content_updater.dart';
import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../exercises/exercise_settings_sheet.dart';
import '../lists/difficult_words_screen.dart';
import '../lists/word_note_sheet.dart';
import 'pronunciation_player.dart';

/// Tek yüzlü (arkaya çevrilmeyen) flaş kart yüzeyi:
/// - Üstte görsel (varsa)
/// - Altta İngilizce kelime, Türkçe anlamı, örnek cümle ve örnek cümlenin anlamı
/// - Karta dokunulduğunda (`onTap`) sola doğru kayarak bir sonraki karta geçer.
class FlashcardSurface extends ConsumerWidget {
  const FlashcardSurface({
    super.key,
    required this.word,
    required this.onTap,
  });

  final ContentWord word;
  final VoidCallback onTap;

  bool get _hasValidVisual {
    final tip = word.gorselTip;
    final val = word.gorsel;
    if (tip == null || val == null || val.trim().isEmpty) return false;
    if (tip == 'dosya') {
      final f = File(val);
      return f.existsSync() && f.lengthSync() > 0;
    }
    return true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasVisual = _hasValidVisual;
    final hasExample =
        word.ornekEn != null && word.ornekEn!.trim().isNotEmpty;
    String? noteText;
    try {
      noteText = ref.watch(effectiveWordNotesMapProvider)[word.id];
    } catch (_) {}
    final hasNote = noteText != null && noteText.trim().isNotEmpty;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (hasVisual)
                Expanded(
                  flex: 1,
                  child: _VisualHalf(
                    key: const Key('flashcard_visual_half'),
                    gorselTip: word.gorselTip!,
                    gorsel: word.gorsel!,
                  ),
                ),
              Expanded(
                flex: 1,
                child: DecoratedBox(
                  key: const Key('flashcard_word_half'),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    border: hasVisual
                        ? Border(top: BorderSide(color: AppColors.divider))
                        : null,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    child: Center(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              word.en,
                              key: const Key('flashcard_front_word'),
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              word.tr,
                              key: const Key('flashcard_front_meaning'),
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    color: AppColors.accentLight,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            if (hasExample) ...[
                              const SizedBox(height: 12),
                              Divider(height: 1, color: AppColors.divider),
                              const SizedBox(height: 10),
                              Text(
                                word.ornekEn!,
                                key: const Key('flashcard_front_example_en'),
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyLarge
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              if (word.ornekTr != null &&
                                  word.ornekTr!.trim().isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  word.ornekTr!,
                                  key: const Key('flashcard_front_example_tr'),
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                ),
                              ],
                            ],
                            if (hasNote) ...[
                              const SizedBox(height: 10),
                              Container(
                                key: const Key('flashcard_front_note'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(color: AppColors.divider),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.sticky_note_2_outlined,
                                      size: 14,
                                      color: AppColors.accentLight,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        noteText.trim(),
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hem bağımsız [FlashcardScreen] hem de ilk öğrenme oturumu içinde kullanılan
/// ortak Reels tarzı sonsuz döngü + kelimeye göre çalışan tek ilerleme çubuğu bileşeni.
class ReelsFlashcardDeck extends ConsumerStatefulWidget {
  const ReelsFlashcardDeck({
    super.key,
    required this.words,
    this.initialIndex = 0,
    required this.finishButtonLabel,
    required this.onFinish,
    this.onIndexChanged,
    this.showWordProgressBar = true,
    this.cardTransitionDuration = const Duration(milliseconds: 520),
  });

  final List<ContentWord> words;
  final int initialIndex;
  final String finishButtonLabel;
  final VoidCallback onFinish;
  final ValueChanged<int>? onIndexChanged;
  final bool showWordProgressBar;
  final Duration cardTransitionDuration;

  @override
  ConsumerState<ReelsFlashcardDeck> createState() => _ReelsFlashcardDeckState();
}

class _ReelsFlashcardDeckState extends ConsumerState<ReelsFlashcardDeck> {
  static const int _kLoopSeedMultiplier = 1000;

  late final PageController _pageController;
  late int _virtualPage;
  final Set<String> _audioUnavailableWordIds = {};

  int get _realIndex => widget.words.isEmpty ? 0 : _virtualPage % widget.words.length;
  ContentWord get _activeWord => widget.words[_realIndex];

  @override
  void initState() {
    super.initState();
    final safeInit = widget.initialIndex.clamp(0, widget.words.length - 1);
    _virtualPage =
        (widget.words.length * _kLoopSeedMultiplier) + safeInit;
    _pageController = PageController(initialPage: _virtualPage);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _playWordAudio(_activeWord);
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _playWordAudio(ContentWord word) async {
    final soundOn = ref.read(soundEnabledProvider).asData?.value ?? true;
    if (!soundOn) return;
    final updater = ref.read(contentUpdaterProvider);
    if (updater != null && !updater.isWordMediaReady(word.id)) {
      final redownloaded = await updater.ensureWordPackageDownloaded(word.id);
      if (!redownloaded) {
        if (mounted) {
          setState(() => _audioUnavailableWordIds.add(word.id));
        }
        return;
      }
    }
    if (!mounted) return;
    await ref.read(pronunciationPlayerProvider).playWord(word);
  }

  void _advanceToNextCard() {
    final nextVirtual = _virtualPage + 1;
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        nextVirtual,
        duration: widget.cardTransitionDuration,
        curve: Curves.easeInOutCubic,
      );
    } else {
      setState(() => _virtualPage = nextVirtual);
      widget.onIndexChanged?.call(_realIndex);
      _playWordAudio(_activeWord);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final soundEnabled =
        ref.watch(soundEnabledProvider).asData?.value ?? true;
    final activeWord = _activeWord;
    final listenEnabled =
        soundEnabled && !_audioUnavailableWordIds.contains(activeWord.id);
    final wordProgress = widget.words.isNotEmpty
        ? ((_realIndex + 1) / widget.words.length).clamp(0.0, 1.0)
        : 1.0;
    final isLastWord =
        widget.words.isEmpty || _realIndex == widget.words.length - 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showWordProgressBar) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: wordProgress),
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  builder: (context, val, _) {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        key: const Key('flashcard_word_progress_bar'),
                        value: val,
                        minHeight: 6,
                        backgroundColor:
                            AppColors.divider.withValues(alpha: 0.45),
                        color: AppColors.accent,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Text(
                      '${_realIndex + 1} / ${widget.words.length}',
                      key: const Key('flashcard_word_index_badge'),
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],

        // Sonsuz döngülü yatay PageView (dokunarak veya sola kaydırarak geçer)
        Expanded(
          child: PageView.builder(
            key: const Key('flashcard_page_view'),
            controller: _pageController,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(
              parent: _SlowFlashcardPageScrollPhysics(),
            ),
            onPageChanged: (vPage) {
              setState(() => _virtualPage = vPage);
              widget.onIndexChanged?.call(_realIndex);
              _playWordAudio(_activeWord);
            },
            itemBuilder: (context, vPage) {
              final idx = vPage % widget.words.length;
              final word = widget.words[idx];
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 4,
                ),
                child: FlashcardSurface(
                  key: vPage == _virtualPage
                      ? const Key('flashcard_card')
                      : ValueKey('flashcard_card_$vPage'),
                  word: word,
                  onTap: _advanceToNextCard,
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),

        // Alt kontroller: Dinle + İstediği zaman Öğrenmeyi bitir
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              if (soundEnabled) ...[
                SizedBox(
                  height: 54,
                  child: OutlinedButton.icon(
                    key: const Key('flashcard_listen_button'),
                    onPressed: listenEnabled
                        ? () => _playWordAudio(activeWord)
                        : null,
                    icon: const Icon(Icons.volume_up_outlined, size: 20),
                    label: Text(l10n.flashcardListen),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: FilledButton(
                    key: Key(
                      isLastWord
                          ? 'flashcard_done_button'
                          : 'flashcard_next_button',
                    ),
                    onPressed:
                        isLastWord ? widget.onFinish : _advanceToNextCard,
                    child: Text(
                      isLastWord
                          ? widget.finishButtonLabel
                          : l10n.exerciseSpeakContinue,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Bağımsız Flash kart ekranı:
/// - Sadece ön yüz, açılışta kelime sesi, Reels tarzı dokunarak geçiş,
///   sonsuz döngü, kaçıncı kelime göstergesi, Sunum butonu ve süre Progress bar.
class FlashcardScreen extends ConsumerStatefulWidget {
  const FlashcardScreen({
    super.key,
    required this.word,
    this.words,
    this.initialIndex = 0,
  });

  final ContentWord word;
  final List<ContentWord>? words;
  final int initialIndex;

  @override
  ConsumerState<FlashcardScreen> createState() => _FlashcardScreenState();
}

class _FlashcardScreenState extends ConsumerState<FlashcardScreen> {
  late int _activeIndex = widget.initialIndex;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final deck = (widget.words != null && widget.words!.isNotEmpty)
        ? widget.words!
        : <ContentWord>[widget.word];
    final safeIdx = _activeIndex.clamp(0, deck.length - 1);
    final activeWord = deck[safeIdx];
    final difficultIds = ref.watch(effectiveDifficultWordIdsProvider);
    final wordNotes = ref.watch(effectiveWordNotesMapProvider);
    final isDifficult = difficultIds.contains(activeWord.id);
    final hasNote = (wordNotes[activeWord.id]?.trim().isNotEmpty ?? false);

    return Scaffold(
      key: const Key('screen_flashcard'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    IconButton(
                      key: const Key('flashcard_close_button'),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(
                        Icons.close,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      key: const Key('flashcard_note_button'),
                      tooltip: l10n.addOrEditNoteTooltip,
                      onPressed: () => showWordNoteSheet(
                        context,
                        ref,
                        wordId: activeWord.id,
                        wordEn: activeWord.en,
                        wordTr: activeWord.tr,
                      ),
                      icon: Icon(
                        hasNote
                            ? Icons.sticky_note_2_rounded
                            : Icons.note_add_outlined,
                        size: 20,
                        color: hasNote
                            ? AppColors.accentLight
                            : AppColors.textSecondary,
                      ),
                    ),
                    IconButton(
                      key: const Key('flashcard_difficult_button'),
                      tooltip: isDifficult
                          ? l10n.unmarkDifficultTooltip
                          : l10n.markDifficultTooltip,
                      onPressed: () => toggleDifficultWordAction(
                        context,
                        ref,
                        wordId: activeWord.id,
                        wordEn: activeWord.en,
                      ),
                      icon: Icon(
                        isDifficult
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        size: 21,
                        color: isDifficult
                            ? AppColors.reviewAccent
                            : AppColors.textSecondary,
                      ),
                    ),
                    const ExerciseSettingsIconButton(),
                  ],
                ),
              ),
              Expanded(
                child: ReelsFlashcardDeck(
                  words: deck,
                  initialIndex: widget.initialIndex,
                  onIndexChanged: (idx) => setState(() => _activeIndex = idx),
                  finishButtonLabel: l10n.flashcardFinishLearning,
                  onFinish: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VisualHalf extends StatelessWidget {
  const _VisualHalf({
    super.key,
    required this.gorselTip,
    required this.gorsel,
  });

  final String gorselTip;
  final String gorsel;

  @override
  Widget build(BuildContext context) {
    if (gorselTip == 'dosya') {
      final f = File(gorsel);
      if (!f.existsSync() || f.lengthSync() == 0) {
        return const SizedBox.shrink();
      }
      return ColoredBox(
        color: AppColors.background,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.file(
                f,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );
    }

    return ColoredBox(
      color: AppColors.background,
      child: Center(
        child: switch (gorselTip) {
          'renk' => Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                color: _parseHexColor(gorsel),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.divider, width: 2),
              ),
            ),
          'yazi' => Text(
              gorsel,
              style: Theme.of(context).textTheme.displayLarge?.copyWith(
                    color: AppColors.accentLight,
                    fontWeight: FontWeight.w800,
                  ),
            ),
          _ => Text(
              gorsel,
              style: const TextStyle(
                fontSize: 84,
                fontFamily: AppTheme.emojiFontFamily,
                fontFamilyFallback: AppTheme.emojiFontFallback,
              ),
            ),
        },
      ),
    );
  }

  static Color _parseHexColor(String hex) {
    final cleaned = hex.replaceFirst('#', '');
    final value = int.tryParse('FF$cleaned', radix: 16);
    return value != null ? Color(value) : AppColors.accent;
  }
}

class _SlowFlashcardPageScrollPhysics extends PageScrollPhysics {
  const _SlowFlashcardPageScrollPhysics({super.parent});

  @override
  _SlowFlashcardPageScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _SlowFlashcardPageScrollPhysics(parent: buildParent(ancestor));
  }

  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(
        mass: 1.35,
        stiffness: 85.0,
        ratio: 1.0,
      );
}
