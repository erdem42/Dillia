import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content_update/content_updater.dart';
import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import 'pronunciation_player.dart';

/// Tek yüzlü (arkaya çevrilmeyen) flaş kart yüzeyi:
/// - Üstte görsel (varsa)
/// - Altta İngilizce kelime, Türkçe anlamı, örnek cümle ve örnek cümlenin anlamı
/// - Karta dokunulduğunda (`onTap`) sola doğru kayarak bir sonraki karta geçer.
class FlashcardSurface extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hasVisual = _hasValidVisual;
    final hasExample =
        word.ornekEn != null && word.ornekEn!.trim().isNotEmpty;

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
                            const SizedBox(height: 10),
                            Text(
                              l10n.flashcardTapForNextHint,
                              style: TextStyle(
                                color: AppColors.textSecondary
                                    .withValues(alpha: 0.75),
                                fontSize: 12,
                              ),
                            ),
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
/// ortak Reels tarzı sonsuz döngü + Sunum modu + gösterme süresi Progress bar bileşeni.
class ReelsFlashcardDeck extends ConsumerStatefulWidget {
  const ReelsFlashcardDeck({
    super.key,
    required this.words,
    this.initialIndex = 0,
    required this.finishButtonLabel,
    required this.onFinish,
    this.onIndexChanged,
    this.presentationDuration = const Duration(seconds: 4),
    this.cardTransitionDuration = const Duration(milliseconds: 680),
  });

  final List<ContentWord> words;
  final int initialIndex;
  final String finishButtonLabel;
  final VoidCallback onFinish;
  final ValueChanged<int>? onIndexChanged;
  final Duration presentationDuration;
  final Duration cardTransitionDuration;

  @override
  ConsumerState<ReelsFlashcardDeck> createState() => _ReelsFlashcardDeckState();
}

class _ReelsFlashcardDeckState extends ConsumerState<ReelsFlashcardDeck>
    with SingleTickerProviderStateMixin {
  static const int _kLoopSeedMultiplier = 1000;

  late final PageController _pageController;
  late final AnimationController _presentationController;
  late int _virtualPage;
  bool _presentationActive = false;
  final Set<String> _audioUnavailableWordIds = {};

  int get _realIndex => _virtualPage % widget.words.length;
  ContentWord get _activeWord => widget.words[_realIndex];

  @override
  void initState() {
    super.initState();
    final safeInit = widget.initialIndex.clamp(0, widget.words.length - 1);
    _virtualPage =
        (widget.words.length * _kLoopSeedMultiplier) + safeInit;
    _pageController = PageController(initialPage: _virtualPage);
    _presentationController = AnimationController(
      vsync: this,
      duration: widget.presentationDuration,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed &&
            _presentationActive &&
            mounted) {
          _advanceToNextCard();
        }
      });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _playWordAudio(_activeWord);
    });
  }

  @override
  void dispose() {
    _presentationController.dispose();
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

  void _restartPresentationTimerIfActive() {
    if (_presentationActive) {
      _presentationController.forward(from: 0.0);
    } else {
      _presentationController.reset();
    }
  }

  void _togglePresentationMode() {
    setState(() {
      _presentationActive = !_presentationActive;
      if (_presentationActive) {
        _presentationController.forward(from: 0.0);
      } else {
        _presentationController.stop();
        _presentationController.reset();
      }
    });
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
      _restartPresentationTimerIfActive();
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Üst gösterme süresi Progress bar + kaçıncı kelime olduğu + Sunum butonu
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AnimatedBuilder(
                animation: _presentationController,
                builder: (context, _) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      key: const Key('flashcard_duration_progress_bar'),
                      value: _presentationActive
                          ? _presentationController.value
                          : 0.0,
                      minHeight: 5,
                      backgroundColor:
                          AppColors.divider.withValues(alpha: 0.45),
                      color: AppColors.accent,
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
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
                  const Spacer(),
                  OutlinedButton.icon(
                    key: const Key('flashcard_presentation_toggle'),
                    onPressed: _togglePresentationMode,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: _presentationActive
                          ? AppColors.accent.withValues(alpha: 0.16)
                          : Colors.transparent,
                      foregroundColor: _presentationActive
                          ? AppColors.accentLight
                          : AppColors.textSecondary,
                      side: BorderSide(
                        color: _presentationActive
                            ? AppColors.accent
                            : AppColors.divider,
                      ),
                      minimumSize: const Size(96, 36),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: Icon(
                      _presentationActive
                          ? Icons.pause_circle_outline
                          : Icons.slideshow_rounded,
                      size: 17,
                    ),
                    label: Text(
                      _presentationActive
                          ? l10n.flashcardPresentationActive
                          : l10n.flashcardPresentationMode,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),

        // Sonsuz döngülü yatay PageView (dokunarak veya sola kaydırarak yavaşça geçer)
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
              _restartPresentationTimerIfActive();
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
                    key: const Key('flashcard_done_button'),
                    onPressed: widget.onFinish,
                    child: Text(widget.finishButtonLabel),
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
class FlashcardScreen extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final deck =
        (words != null && words!.isNotEmpty) ? words! : <ContentWord>[word];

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
                  ],
                ),
              ),
              Expanded(
                child: ReelsFlashcardDeck(
                  words: deck,
                  initialIndex: initialIndex,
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
