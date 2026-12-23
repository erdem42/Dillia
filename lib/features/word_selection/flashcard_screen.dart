import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content_update/content_updater.dart';
import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import 'pronunciation_player.dart';

/// Tek bir kelimenin 1:1 eşit oranlı, aralarında boşluk bulunmayan görsel + 3B
/// dönen kelime flash kartı yüzeyi.
/// Hem bağımsız [FlashcardScreen] içinde hem de ilk öğrenme oturumunun
/// başındaki flash kart turunda kullanılır.
class FlashcardSurface extends StatelessWidget {
  const FlashcardSurface({
    super.key,
    required this.word,
    required this.isFlipped,
    required this.onTap,
    this.flipKey,
  });

  final ContentWord word;
  final bool isFlipped;
  final VoidCallback onTap;
  final Key? flipKey;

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
              // Görsel alanı ve kelime alanı birebir aynı oranda (1:1) ve arada boşluk yok.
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
                child: _CardFlipHalf(
                  key: flipKey,
                  isFlipped: isFlipped,
                  hasTopNeighbor: hasVisual,
                  front: _CardFrontContent(
                    englishWord: word.en,
                    tapHint: l10n.flashcardTapToFlip,
                  ),
                  back: _CardBackContent(word: word),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Flash kart ekranı (spec bölüm 3 & 18).
/// - Görsel ve kelime kartı alanları 1:1 eşit orandadır, aralarında boşluk yoktur.
/// - Karta dokununca kelime alanı gerçek 3B kart çevirme (Y ekseninde 180°) ile arkasına döner.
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
  late final List<ContentWord> _deck;
  late final PageController _pageController;
  late int _currentIndex;
  final Set<int> _flippedIndices = {};
  final Set<String> _audioUnavailableWordIds = {};

  @override
  void initState() {
    super.initState();
    _deck = (widget.words != null && widget.words!.isNotEmpty)
        ? widget.words!
        : [widget.word];
    _currentIndex = widget.initialIndex.clamp(0, _deck.length - 1);
    _pageController = PageController(
      initialPage: _currentIndex,
      viewportFraction: _deck.length > 1 ? 0.92 : 1.0,
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _toggleFlip(int index) {
    setState(() {
      if (!_flippedIndices.remove(index)) {
        _flippedIndices.add(index);
      }
    });
  }

  Future<void> _handleListen(ContentWord activeWord) async {
    final soundOn = ref.read(soundEnabledProvider).asData?.value ?? true;
    if (!soundOn) return;
    final updater = ref.read(contentUpdaterProvider);
    if (updater != null && !updater.isWordMediaReady(activeWord.id)) {
      final redownloaded =
          await updater.ensureWordPackageDownloaded(activeWord.id);
      if (!redownloaded) {
        if (mounted) {
          setState(() => _audioUnavailableWordIds.add(activeWord.id));
        }
        return;
      }
    }
    await ref.read(pronunciationPlayerProvider).playWord(activeWord);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final activeWord = _deck[_currentIndex];
    final soundEnabled =
        ref.watch(soundEnabledProvider).asData?.value ?? true;
    final listenEnabled =
        soundEnabled && !_audioUnavailableWordIds.contains(activeWord.id);

    return Scaffold(
      key: const Key('screen_flashcard'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 12, 0, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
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
                    if (_deck.length > 1)
                      Text(
                        '${_currentIndex + 1} / ${_deck.length}',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: PageView.builder(
                  key: const Key('flashcard_page_view'),
                  controller: _pageController,
                  physics: const BouncingScrollPhysics(
                    parent: PageScrollPhysics(),
                  ),
                  itemCount: _deck.length,
                  onPageChanged: (index) =>
                      setState(() => _currentIndex = index),
                  itemBuilder: (context, index) {
                    final word = _deck[index];
                    final isFlipped = _flippedIndices.contains(index);

                    return Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: _deck.length > 1 ? 8 : 20,
                      ),
                      child: FlashcardSurface(
                        key: index == _currentIndex
                            ? const Key('flashcard_card')
                            : Key('flashcard_card_$index'),
                        flipKey: ValueKey('flip_face_$index'),
                        word: word,
                        isFlipped: isFlipped,
                        onTap: () => _toggleFlip(index),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    if (soundEnabled) ...[
                      Expanded(
                        child: SizedBox(
                          height: 56,
                          child: OutlinedButton.icon(
                            key: const Key('flashcard_listen_button'),
                            onPressed: listenEnabled
                                ? () => _handleListen(activeWord)
                                : null,
                            icon:
                                const Icon(Icons.volume_up_outlined, size: 20),
                            label: Text(l10n.flashcardListen),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: FilledButton(
                        key: const Key('flashcard_done_button'),
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(l10n.flashcardDone),
                      ),
                    ),
                  ],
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

class _CardFrontContent extends StatelessWidget {
  const _CardFrontContent({
    required this.englishWord,
    required this.tapHint,
  });

  final String englishWord;
  final String tapHint;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          englishWord,
          key: const Key('flashcard_front_word'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.sync,
              size: 16,
              color: AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              tapHint,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CardBackContent extends StatelessWidget {
  const _CardBackContent({required this.word});

  final ContentWord word;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          word.tr,
          key: const Key('flashcard_back_meaning'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        if (word.ornekEn != null) ...[
          const SizedBox(height: 14),
          Divider(height: 1, color: AppColors.divider),
          const SizedBox(height: 12),
          Text(
            word.ornekEn!,
            key: const Key('flashcard_back_example_en'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          if (word.ornekTr != null) ...[
            const SizedBox(height: 5),
            Text(
              word.ornekTr!,
              key: const Key('flashcard_back_example_tr'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
          ],
        ],
      ],
    );
  }
}

/// Kelime alanını kaydırmadan, gerçek bir fiziksel kart çevrilir gibi
/// 3B perspektifle Y ekseninde 180° döndüren alt yarı bileşeni (boşluksuz bitişik).
class _CardFlipHalf extends StatelessWidget {
  const _CardFlipHalf({
    super.key,
    required this.isFlipped,
    required this.hasTopNeighbor,
    required this.front,
    required this.back,
  });

  final bool isFlipped;
  final bool hasTopNeighbor;
  final Widget front;
  final Widget back;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: const Key('flashcard_3d_flip'),
      tween: Tween<double>(end: isFlipped ? math.pi : 0.0),
      duration: const Duration(milliseconds: 440),
      curve: Curves.easeInOutCubic,
      builder: (context, angle, _) {
        final showBack = angle > (math.pi / 2);
        final transform = Matrix4.identity()
          ..setEntry(3, 2, 0.0014)
          ..rotateY(angle);

        return Transform(
          alignment: Alignment.center,
          transform: transform,
          child: DecoratedBox(
            key: const Key('flashcard_word_half'),
            decoration: BoxDecoration(
              color: showBack
                  ? AppColors.accent.withValues(alpha: 0.08)
                  : AppColors.card,
              border: hasTopNeighbor
                  ? Border(
                      top: BorderSide(
                        color: showBack
                            ? AppColors.accent.withValues(alpha: 0.45)
                            : AppColors.divider,
                      ),
                    )
                  : null,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Center(
                child: SingleChildScrollView(
                  child: showBack
                      ? Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()..rotateY(math.pi),
                          child: back,
                        )
                      : front,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
