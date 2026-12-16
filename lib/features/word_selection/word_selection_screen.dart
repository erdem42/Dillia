import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/content_update/content_updater.dart';
import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/learning/first_learning_session.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../first_learning/first_learning_session_screen.dart';
import 'flashcard_screen.dart';
import 'word_selection_controller.dart';

/// Kelime seçme ekranı (spec bölüm 3 & 23, P5 & P16).
///
/// - Arama yok.
/// - 10.000 kelimede tembel yükleme (sayfalı SQLite sorgusu: `LIMIT`/`OFFSET`),
///   CEFR seviye + sıklık sırası ve seviye filtresi (`Tümü`, `A1`, `A2`...).
/// - Her kelime kendi dikdörtgeninde solda Biliyorum, sağda Öğren.
/// - Öğren basılınca kelimenin medya paketi kontrol edilir: cihazda yoksa
///   internet varsa indirilir; internet yoksa Öğren pasif olur ve kısa not çıkar.
/// - Sayaç: "kalan hak − kuyruktaki kelime"; hak bitince Öğren pasif olur.
class WordSelectionScreen extends ConsumerStatefulWidget {
  const WordSelectionScreen({super.key});

  @override
  ConsumerState<WordSelectionScreen> createState() =>
      _WordSelectionScreenState();
}

class _WordSelectionScreenState extends ConsumerState<WordSelectionScreen> {
  static const int _pageSize = 60;

  final ScrollController _scrollController = ScrollController();
  final List<ContentWord> _pagedWords = [];
  List<String> _availableLevels = const [];
  String? _selectedLevel;
  bool _initialLoading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _queryGeneration = 0;

  /// Önceki oturumlardan öğrenilmiş veya "Biliyorum" denmiş kelimeler.
  Set<String> _previouslyExcludedIds = const {};

  /// Çevrimdışıyken medya paketi indirilemeyen kelimeler (Öğren pasif + not).
  final Set<String> _offlineMissingPackageIds = {};

  @override
  void initState() {
    super.initState();
    _initScreen();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _initScreen() async {
    final contentRepo = ref.read(contentRepositoryProvider);
    final progressMap =
        await ref.read(reviewRepositoryProvider).getAllProgressMap();
    final knownIds =
        await ref.read(settingsRepositoryProvider).getKnownSystemWordIds();
    final levels = await contentRepo.getAvailableLevels();

    final learnedIds = {
      for (final p in progressMap.values)
        if (p.ilkOgrenmeBitti) p.kelimeId,
    };
    final currentChoices = ref.read(wordSelectionProvider);
    final excluded = <String>{
      ...learnedIds,
      ...knownIds,
    }..removeWhere((id) => currentChoices.choiceFor(id) != null);

    if (!mounted) return;
    setState(() {
      _availableLevels = levels;
      _previouslyExcludedIds = excluded;
    });
    await _resetAndLoadFirstPage();
  }

  Future<void> _resetAndLoadFirstPage() async {
    _queryGeneration++;
    _loadingMore = false;
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    setState(() {
      _pagedWords.clear();
      _hasMore = true;
      _initialLoading = true;
    });
    await _loadNextPage();
    if (mounted) {
      setState(() => _initialLoading = false);
    }
  }

  Future<void> _loadNextPage() async {
    if (_loadingMore || !_hasMore) return;
    final gen = _queryGeneration;
    final level = _selectedLevel;
    final offset = _pagedWords.length;
    _loadingMore = true;
    try {
      final page = await ref.read(contentRepositoryProvider).getWordsPage(
            seviye: level,
            limit: _pageSize,
            offset: offset,
          );
      if (!mounted || gen != _queryGeneration) return;
      setState(() {
        _pagedWords.addAll(page);
        if (page.length < _pageSize) {
          _hasMore = false;
        }
      });
    } finally {
      if (gen == _queryGeneration) {
        _loadingMore = false;
      }
    }
  }

  Future<void> _handleDone({
    required bool isPremium,
    required int baseRemaining,
  }) async {
    final selection = ref.read(wordSelectionProvider);
    if (selection.queuedCount == 0) {
      Navigator.of(context).pop();
      return;
    }

    final config = ref.read(appConfigProvider);
    final groups = splitIntoLearningGroups<String>(
      selection.queuedWordIds,
      isPremium: isPremium,
      freeQuota: baseRemaining,
      config: config,
    );
    if (groups.isEmpty) {
      Navigator.of(context).pop();
      return;
    }

    final contentRepo = ref.read(contentRepositoryProvider);
    final selectedWords =
        await contentRepo.getWordsByIds(selection.queuedWordIds);
    final poolMap = <String, ContentWord>{
      for (final w in _pagedWords.take(100)) w.id: w,
      for (final w in selectedWords) w.id: w,
    };

    if (!mounted) return;
    await launchFirstLearningSession(
      context: context,
      ref: ref,
      groupWordIds: groups.first,
      allWords: poolMap.values.toList(),
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _handleLearnTap({
    required ContentWord word,
    required List<ContentWord> visibleWords,
    required int visibleIndex,
    required int baseRemaining,
    required bool isPremium,
  }) async {
    final updater = ref.read(contentUpdaterProvider);
    if (updater != null && !updater.isWordMediaReady(word.id)) {
      final downloaded = await updater.ensureWordPackageDownloaded(word.id);
      if (!downloaded) {
        if (mounted) {
          setState(() => _offlineMissingPackageIds.add(word.id));
        }
        return;
      }
      _offlineMissingPackageIds.remove(word.id);
    }

    final ok = ref.read(wordSelectionProvider.notifier).markLearn(
          word.id,
          baseRemainingQuota: baseRemaining,
          isPremium: isPremium,
        );
    if (!ok || !mounted) return;

    await ref.read(settingsRepositoryProvider).removeKnownSystemWordId(word.id);
    if (!mounted) return;

    // Flash kart destesini makul pencerede tut (10.000 kelimede akıcılık için).
    final windowStart = (visibleIndex - 10).clamp(0, visibleWords.length);
    final windowEnd = (visibleIndex + 20).clamp(0, visibleWords.length);
    final deckWindow = visibleWords.sublist(windowStart, windowEnd);
    final deckIndex = visibleIndex - windowStart;

    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 520),
        reverseTransitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, _, _) => FlashcardScreen(
          word: word,
          words: deckWindow,
          initialIndex: deckIndex,
        ),
        transitionsBuilder: (_, anim, _, child) => SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(
            CurvedAnimation(
              parent: anim,
              curve: Curves.easeInOutCubic,
            ),
          ),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final quotaAsync = ref.watch(dailyQuotaProvider);
    final config = ref.watch(appConfigProvider);
    final selection = ref.watch(wordSelectionProvider);
    final updater = ref.watch(contentUpdaterProvider);

    final quota = quotaAsync.asData?.value;
    final isPremium = quota?.isPremium ?? false;
    final baseRemaining = quota?.remaining ?? config.gunlukYeniKelimeHakki;
    final remaining = selection.remainingAfterQueue(
      baseRemaining,
      isPremium: isPremium,
    );
    final quotaExhausted = !isPremium && remaining <= 0;

    final visibleWords = _pagedWords
        .where((w) => !_previouslyExcludedIds.contains(w.id))
        .toList();

    // Filtrelenmiş görünür liste çok azaldıysa arka planda sonraki sayfayı çek.
    if (!_initialLoading &&
        _hasMore &&
        !_loadingMore &&
        visibleWords.length < 20) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadNextPage());
    }

    return Scaffold(
      key: const Key('screen_word_selection'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  TextButton.icon(
                    key: const Key('word_selection_undo_button'),
                    onPressed: selection.canUndo
                        ? () async {
                            final lastBefore = selection;
                            ref.read(wordSelectionProvider.notifier).undoLast();
                            final after = ref.read(wordSelectionProvider);
                            for (final entry
                                in lastBefore.choices.entries) {
                              if (entry.value == WordChoice.known &&
                                  after.choiceFor(entry.key) == null) {
                                await ref
                                    .read(settingsRepositoryProvider)
                                    .removeKnownSystemWordId(entry.key);
                              }
                            }
                          }
                        : null,
                    icon: const Icon(Icons.undo, size: 20),
                    label: Text(l10n.wordSelectionUndo),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textPrimary,
                      overlayColor: Colors.transparent,
                      splashFactory: NoSplash.splashFactory,
                      disabledForegroundColor:
                          AppColors.textSecondary.withValues(alpha: 0.4),
                    ),
                  ),
                  const Spacer(),
                  OutlinedButton(
                    key: const Key('word_selection_done_button'),
                    onPressed: () => _handleDone(
                      isPremium: isPremium,
                      baseRemaining: baseRemaining,
                    ),
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                    ),
                    child: Text(l10n.wordSelectionDone),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  isPremium
                      ? '${l10n.wordSelectionSelectedCount(selection.queuedCount)}  •  ${l10n.quotaUnlimited}'
                      : '${l10n.wordSelectionSelectedCount(selection.queuedCount)}  •  ${l10n.wordSelectionRemainingQuota(remaining)}',
                  key: const Key('word_selection_counter'),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              if (_availableLevels.length > 1) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    ChoiceChip(
                      key: const Key('level_filter_all'),
                      label: Text(l10n.levelFilterAll),
                      selected: _selectedLevel == null,
                      selectedColor: AppColors.accent,
                      onSelected: (_) {
                        if (_selectedLevel != null) {
                          setState(() => _selectedLevel = null);
                          _resetAndLoadFirstPage();
                        }
                      },
                    ),
                    for (final lvl in _availableLevels)
                      ChoiceChip(
                        key: Key('level_filter_$lvl'),
                        label: Text(lvl),
                        selected: _selectedLevel == lvl,
                        selectedColor: AppColors.accent,
                        onSelected: (_) {
                          if (_selectedLevel != lvl) {
                            setState(() => _selectedLevel = lvl);
                            _resetAndLoadFirstPage();
                          }
                        },
                      ),
                  ],
                ),
              ],
              if (quotaExhausted) ...[
                const SizedBox(height: 12),
                Container(
                  key: const Key('word_selection_quota_banner'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Column(
                    children: [
                      Text(
                        l10n.wordSelectionQuotaFullTitle,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.wordSelectionQuotaFullSubtitle,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Expanded(
                child: _initialLoading
                    ? const Center(child: CircularProgressIndicator())
                    : ListView.separated(
                        key: const Key('word_selection_list'),
                        controller: _scrollController,
                        padding: const EdgeInsets.only(bottom: 24),
                        itemCount:
                            visibleWords.length + (_loadingMore ? 1 : 0),
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          if (index >= visibleWords.length - 12 &&
                              _hasMore &&
                              !_loadingMore) {
                            WidgetsBinding.instance
                                .addPostFrameCallback((_) => _loadNextPage());
                          }
                          if (index >= visibleWords.length) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Center(
                                child: SizedBox(
                                  width: 24,
                                  height: 24,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                ),
                              ),
                            );
                          }

                          final word = visibleWords[index];
                          final choice = selection.choiceFor(word.id);
                          final missingOffline =
                              _offlineMissingPackageIds.contains(word.id) &&
                                  (updater != null &&
                                      !updater.isWordMediaReady(word.id));
                          final canLearn = !missingOffline &&
                              (choice == WordChoice.learn || !quotaExhausted);

                          return _WordSelectionTile(
                            word: word,
                            choice: choice,
                            learnEnabled: canLearn,
                            missingPackageNote: missingOffline
                                ? l10n.packageMissingOfflineNote
                                : null,
                            knowLabel: l10n.wordSelectionKnow,
                            learnLabel: l10n.wordSelectionLearn,
                            onPreview: () {
                              final windowStart =
                                  (index - 10).clamp(0, visibleWords.length);
                              final windowEnd =
                                  (index + 20).clamp(0, visibleWords.length);
                              final deckWindow =
                                  visibleWords.sublist(windowStart, windowEnd);
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => FlashcardScreen(
                                    word: word,
                                    words: deckWindow,
                                    initialIndex: index - windowStart,
                                  ),
                                ),
                              );
                            },
                            onKnow: () {
                              ref
                                  .read(wordSelectionProvider.notifier)
                                  .markKnown(word.id);
                              ref
                                  .read(settingsRepositoryProvider)
                                  .addKnownSystemWordId(word.id);
                            },
                            onLearn: canLearn
                                ? () => _handleLearnTap(
                                      word: word,
                                      visibleWords: visibleWords,
                                      visibleIndex: index,
                                      baseRemaining: baseRemaining,
                                      isPremium: isPremium,
                                    )
                                : null,
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WordSelectionTile extends StatelessWidget {
  const _WordSelectionTile({
    required this.word,
    required this.choice,
    required this.learnEnabled,
    this.missingPackageNote,
    required this.knowLabel,
    required this.learnLabel,
    required this.onPreview,
    required this.onKnow,
    required this.onLearn,
  });

  final ContentWord word;
  final WordChoice? choice;
  final bool learnEnabled;
  final String? missingPackageNote;
  final String knowLabel;
  final String learnLabel;
  final VoidCallback onPreview;
  final VoidCallback onKnow;
  final VoidCallback? onLearn;

  @override
  Widget build(BuildContext context) {
    final isKnown = choice == WordChoice.known;
    final isLearn = choice == WordChoice.learn;

    final borderColor = switch (choice) {
      WordChoice.learn => AppColors.accentLight,
      WordChoice.known => AppColors.correct,
      null => AppColors.divider,
    };

    return Material(
      key: Key('word_tile_${word.id}'),
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onPreview,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        word.en,
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _ChoiceButton(
                  key: Key('know_btn_${word.id}'),
                  label: knowLabel,
                  selected: isKnown,
                  selectedColor: AppColors.correct,
                  onPressed: onKnow,
                ),
                const SizedBox(width: 8),
                _ChoiceButton(
                  key: Key('learn_btn_${word.id}'),
                  label: learnLabel,
                  selected: isLearn,
                  selectedColor: AppColors.accent,
                  onPressed: onLearn,
                ),
              ],
            ),
            if (missingPackageNote != null) ...[
              const SizedBox(height: 8),
              Text(
                missingPackageNote!,
                key: Key('missing_pkg_note_${word.id}'),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    super.key,
    required this.label,
    required this.selected,
    required this.selectedColor,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final Color selectedColor;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final bg = selected ? selectedColor : AppColors.background;
    final fg = selected
        ? AppColors.onAccent
        : (enabled
            ? AppColors.textPrimary
            : AppColors.textSecondary.withValues(alpha: 0.4));

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected
              ? selectedColor
              : AppColors.divider.withValues(alpha: enabled ? 1 : 0.4),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(
            label,
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}
