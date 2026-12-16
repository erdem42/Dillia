import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/content_update/content_updater.dart';
import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/photo_slide_switcher.dart';
import '../../l10n/app_localizations.dart';
import 'pronunciation_player.dart';

/// Flash kart ekranı (spec bölüm 3 & 18, çizim: Flash kart ön & arka).
///
/// - Üstte görsel (emoji, renk veya sayı; soyut kelimede görsel alanı yok).
/// - Altta İngilizce kelime (okunuş yazısı yok, telaffuz Dinle düğmesiyle).
/// - Karta dokununca alt alan kayarak çevrilir: Türkçe anlam + örnek cümle.
/// - Birden fazla kelime verildiğinde kartlar arasında sağa/sola kayarak geçiş
///   yapılır (`PageView` + kayma animasyonu).
/// - Medya paketi eksik/bozuksa yeniden indirmeyi dener; çevrimdışıysa `Dinle`
///   pasif olur ve uygulama çökmez (P16).
class FlashcardScreen extends ConsumerStatefulWidget {
  const FlashcardScreen({
    super.key,
    required this.word,
    this.words,
    this.initialIndex = 0,
  });

  final ContentWord word;

  /// Opsiyonel: birden fazla kelime verilirse kartlar kayarak değişir.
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
    await ref.read(pronunciationPlayerProvider).speakEnglish(activeWord.en);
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
                      icon: const Icon(
                        Icons.close,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    if (_deck.length > 1)
                      Text(
                        '${_currentIndex + 1} / ${_deck.length}',
                        style: const TextStyle(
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
                    final hasVisual =
                        word.gorselTip != null && word.gorsel != null;

                    return Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: _deck.length > 1 ? 8 : 20,
                      ),
                      child: GestureDetector(
                        key: index == _currentIndex
                            ? const Key('flashcard_card')
                            : Key('flashcard_card_$index'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _toggleFlip(index),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.card,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              children: [
                                if (hasVisual)
                                  Expanded(
                                    flex: 6,
                                    child: _VisualBox(
                                      gorselTip: word.gorselTip!,
                                      gorsel: word.gorsel!,
                                    ),
                                  ),
                                Expanded(
                                  flex: hasVisual ? 4 : 10,
                                  child: PhotoSlideSwitcher(
                                    reverse: !isFlipped,
                                    child: Center(
                                      key: ValueKey('face_${index}_$isFlipped'),
                                      child: isFlipped
                                          ? _CardBackContent(word: word)
                                          : _CardFrontContent(
                                              englishWord: word.en,
                                              tapHint: l10n.flashcardTapToFlip,
                                            ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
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
                    Expanded(
                      child: SizedBox(
                        height: 56,
                        child: OutlinedButton.icon(
                          key: const Key('flashcard_listen_button'),
                          onPressed: listenEnabled
                              ? () => _handleListen(activeWord)
                              : null,
                          icon: const Icon(Icons.volume_up_outlined, size: 20),
                          label: Text(l10n.flashcardListen),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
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

class _VisualBox extends StatelessWidget {
  const _VisualBox({required this.gorselTip, required this.gorsel});

  final String gorselTip;
  final String gorsel;

  @override
  Widget build(BuildContext context) {
    if (gorselTip == 'dosya') {
      final f = File(gorsel);
      if (!f.existsSync() || f.lengthSync() == 0) {
        return const SizedBox.shrink();
      }
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(18),
        ),
        padding: const EdgeInsets.all(14),
        alignment: Alignment.center,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.file(
            f,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(18),
      ),
      alignment: Alignment.center,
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
            const Icon(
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
          const SizedBox(height: 16),
          const Divider(height: 1, color: AppColors.divider),
          const SizedBox(height: 14),
          Text(
            word.ornekEn!,
            key: const Key('flashcard_back_example_en'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          if (word.ornekTr != null) ...[
            const SizedBox(height: 6),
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
