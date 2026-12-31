import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/content_update/content_updater.dart';
import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/entitlements/entitlements_provider.dart';
import '../../core/learning/due_schedule.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../first_learning/first_learning_session_screen.dart';
import '../monetization/monetization_navigation.dart';
import '../profile/profile_screen.dart';
import 'word_selection_controller.dart';

/// Tekli dikey kelime seçme ekranı:
/// - Her kelime kartı tek olarak ekrana gelir; aşağıdan yukarıya doğru kayarak
///   değişir; bir önceki ve sonraki kartın bir kısmı üstte ve altta görünür.
/// - Kartta yalnızca kelime, "Biliyorum" ve "Öğren" bulunur.
/// - "Öğren"e basınca flash kart açılmaz; "Öğren" işaretlenir.
/// - "Biliyorum"a basınca "Öğren" aktifse iptal olur; "Biliyorum" tekrar basılırsa pasif olur.
/// - Önerilen 5, en az 2, en çok 10 kelime seçilebilir.
/// - "Otomatik seç" seçeneği hedef sayıda (2–10) kelimeyi tek dokunuşla seçer.
/// - Seçim bitince ("Başla") seçilen kelimeler flash kartlarla başlayan ve
///   kaldığı yerden devam edebilen ilk öğrenme + egzersiz akışına girer.
class WordSelectionScreen extends ConsumerStatefulWidget {
  const WordSelectionScreen({super.key});

  @override
  ConsumerState<WordSelectionScreen> createState() =>
      _WordSelectionScreenState();
}

class _WordSelectionScreenState extends ConsumerState<WordSelectionScreen> {
  static const int _pageSize = 60;

  late final PageController _pageController;
  int _currentIndex = 0;
  late int _autoTargetCount;

  final List<ContentWord> _pagedWords = [];
  String? _selectedLevel;
  bool _levelInitialized = false;
  bool _initialLoading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _queryGeneration = 0;

  /// Çevrimdışıyken medya paketi indirilemeyen kelimeler (Öğren pasif + not).
  final Set<String> _offlineMissingPackageIds = {};

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 0.64);
    _autoTargetCount = ref.read(appConfigProvider).kelimeSecimOnerilen;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _initializeFirstPage();
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _initializeFirstPage() async {
    final preferredLevel =
        await ref.read(settingsRepositoryProvider).getPreferredLevel();
    final preferredNewCount =
        await ref.read(settingsRepositoryProvider).getPreferredNewWordsCount();
    final levels =
        await ref.read(contentRepositoryProvider).getAvailableLevels();
    if (!mounted) return;
    _autoTargetCount = preferredNewCount;
    _selectedLevel =
        (preferredLevel != null && levels.contains(preferredLevel))
            ? preferredLevel
            : null;
    _levelInitialized = true;
    await _resetAndLoadFirstPage();
  }

  Future<void> _resetAndLoadFirstPage() async {
    _queryGeneration++;
    _loadingMore = false;
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
    setState(() {
      _currentIndex = 0;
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

  Future<void> _handleStart({
    required int effectiveMinWords,
    required int effectiveMaxWords,
  }) async {
    final selection = ref.read(wordSelectionProvider);
    final settings = ref.read(settingsRepositoryProvider);
    final entitlements = ref.read(entitlementsProvider);

    // "Biliyorum" işaretli kelimeleri kalıcı olarak kaydet.
    for (final knownId in selection.knownWordIds) {
      await settings.addKnownSystemWordId(knownId);
    }

    if (selection.queuedCount == 0) {
      if (mounted) Navigator.of(context).pop();
      return;
    }

    if (effectiveMaxWords <= 0) {
      if (!mounted) return;
      await openPaywall(
        context,
        dailyLimitReached: entitlements.dailyNewWords,
      );
      return;
    }

    if (selection.queuedCount < effectiveMinWords ||
        selection.queuedCount > effectiveMaxWords) {
      return;
    }

    final chosenIds =
        selection.queuedWordIds.take(effectiveMaxWords).toList();
    final contentRepo = ref.read(contentRepositoryProvider);
    final selectedWords = await contentRepo.getWordsByIds(chosenIds);
    final poolMap = <String, ContentWord>{
      for (final w in _pagedWords.take(100)) w.id: w,
      for (final w in selectedWords) w.id: w,
    };

    if (!mounted) return;
    await launchFirstLearningSession(
      context: context,
      ref: ref,
      groupWordIds: chosenIds,
      allWords: poolMap.values.toList(),
      includeFlashcards: true,
    );
    if (mounted) Navigator.of(context).pop();
  }

  void _advanceToNextWordIfPossible(int index, int totalVisible) {
    if (!mounted || !_pageController.hasClients) return;
    final nextIndex = index + 1;
    if (nextIndex < totalVisible) {
      _pageController.animateToPage(
        nextIndex,
        duration: const Duration(milliseconds: 640),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  Future<void> _handleLearnTap({
    required ContentWord word,
    required int maxWords,
    required int index,
    required int totalVisible,
  }) async {
    final currentChoice = ref.read(wordSelectionProvider).choiceFor(word.id);
    final entitlements = ref.read(entitlementsProvider);
    if (currentChoice != WordChoice.learn &&
        !entitlements.hasUnlimitedDailyNewWords &&
        (maxWords <= 0 || ref.read(wordSelectionProvider).queuedCount >= maxWords)) {
      await openPaywall(
        context,
        dailyLimitReached: entitlements.dailyNewWords,
      );
      return;
    }

    if (currentChoice != WordChoice.learn) {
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
    }

    final ok = ref.read(wordSelectionProvider.notifier).toggleLearn(
          word.id,
          maxWords: maxWords,
        );
    if (!ok || !mounted) return;

    await ref.read(settingsRepositoryProvider).removeKnownSystemWordId(word.id);
    final after = ref.read(wordSelectionProvider).choiceFor(word.id);
    if (after == WordChoice.learn) {
      _advanceToNextWordIfPossible(index, totalVisible);
    }
  }

  Future<void> _handleKnowTap(
    ContentWord word, {
    required int index,
    required int totalVisible,
  }) async {
    ref.read(wordSelectionProvider.notifier).toggleKnown(word.id);
    final after = ref.read(wordSelectionProvider).choiceFor(word.id);
    if (after == WordChoice.known) {
      await ref.read(settingsRepositoryProvider).addKnownSystemWordId(word.id);
      if (mounted) {
        _advanceToNextWordIfPossible(index, totalVisible);
      }
    } else {
      await ref
          .read(settingsRepositoryProvider)
          .removeKnownSystemWordId(word.id);
    }
  }

  Future<void> _handleAutoSelect(
    List<ContentWord> visibleWords, {
    required int maxWords,
  }) async {
    final entitlements = ref.read(entitlementsProvider);
    if (maxWords <= 0) {
      await openPaywall(
        context,
        dailyLimitReached: entitlements.dailyNewWords,
      );
      return;
    }
    final updater = ref.read(contentUpdaterProvider);
    final eligibleIds = <String>[];
    for (final w in visibleWords) {
      if (_offlineMissingPackageIds.contains(w.id)) continue;
      if (updater != null && !updater.isWordMediaReady(w.id)) {
        final ok = await updater.ensureWordPackageDownloaded(w.id);
        if (!ok) {
          if (mounted) setState(() => _offlineMissingPackageIds.add(w.id));
          continue;
        }
      }
      eligibleIds.add(w.id);
      if (eligibleIds.length >= maxWords + 5) break;
    }
    if (!mounted) return;
    ref.read(wordSelectionProvider.notifier).autoSelect(
          eligibleIds,
          targetCount: math.min(_autoTargetCount, maxWords),
          maxWords: maxWords,
        );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final config = ref.watch(appConfigProvider);
    final selection = ref.watch(wordSelectionProvider);
    final updater = ref.watch(contentUpdaterProvider);
    final entitlements = ref.watch(entitlementsProvider);
    final quota = ref.watch(dailyQuotaProvider).asData?.value;
    final preferredNewCount =
        ref.watch(preferredNewWordsCountProvider).asData?.value ??
            config.kelimeSecimOnerilen;
    final availableLevels =
        ref.watch(availableLevelsProvider).asData?.value ?? const [];
    final progressMap =
        ref.watch(allWordProgressMapProvider).asData?.value ?? const {};
    final knownIds =
        ref.watch(knownSystemWordIdsProvider).asData?.value ?? const {};

    ref.listen<AsyncValue<String?>>(preferredLevelProvider, (prev, next) {
      if (!_levelInitialized || !next.hasValue) return;
      final incoming = next.value;
      final normalized =
          (incoming != null && availableLevels.contains(incoming))
              ? incoming
              : null;
      if (normalized != _selectedLevel) {
        setState(() => _selectedLevel = normalized);
        _resetAndLoadFirstPage();
      }
    });

    final int maxWords = entitlements.hasUnlimitedDailyNewWords
        ? config.kelimeSecimMax
        : math.min(
            config.kelimeSecimMax,
            quota?.remaining ?? entitlements.dailyNewWords!,
          );
    final int minWords =
        maxWords > 0 ? math.min(config.kelimeSecimMin, maxWords) : config.kelimeSecimMin;
    final int recommended =
        maxWords > 0 ? math.min(preferredNewCount, maxWords) : preferredNewCount;
    final effectiveAutoTarget =
        maxWords > 0 ? _autoTargetCount.clamp(minWords, maxWords) : minWords;
    final selectedCount = selection.queuedCount;
    final maxReached =
        entitlements.hasUnlimitedDailyNewWords && selectedCount >= maxWords;
    final canStartLearning = maxWords > 0 &&
        selectedCount >= minWords &&
        selectedCount <= maxWords;

    final nowUtcMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final excludedIds = <String>{
      for (final p in progressMap.values)
        if (p.ilkOgrenmeBitti ||
            DueSchedule.isRowResting(p, nowUtcMs: nowUtcMs))
          p.kelimeId,
      ...knownIds,
    }..removeWhere((id) => selection.choiceFor(id) != null);

    final visibleWords =
        _pagedWords.where((w) => !excludedIds.contains(w.id)).toList();

    if (!_initialLoading &&
        _hasMore &&
        !_loadingMore &&
        (visibleWords.length < 24 ||
            _currentIndex >= visibleWords.length - 8)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadNextPage());
    }

    return Scaffold(
      key: const Key('screen_word_selection'),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Üst çubuk: Kapat ve Başla / Bitti
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 16, 4),
              child: Row(
                children: [
                  IconButton(
                    key: const Key('word_selection_close_button'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, color: AppColors.textPrimary),
                  ),
                  const Spacer(),
                  if (selectedCount > 0)
                    FilledButton(
                      key: const Key('word_selection_done_button'),
                      onPressed: canStartLearning
                          ? () => _handleStart(
                                effectiveMinWords: minWords,
                                effectiveMaxWords: maxWords,
                              )
                          : null,
                      style: FilledButton.styleFrom(
                        overlayColor: Colors.transparent,
                        splashFactory: NoSplash.splashFactory,
                        minimumSize: const Size(110, 42),
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                      ),
                      child: Text(
                        l10n.wordSelectionStartWithCount(selectedCount),
                      ),
                    )
                  else
                    OutlinedButton(
                      key: const Key('word_selection_done_button'),
                      onPressed: () => _handleStart(
                        effectiveMinWords: minWords,
                        effectiveMaxWords: maxWords,
                      ),
                      style: OutlinedButton.styleFrom(
                        overlayColor: Colors.transparent,
                        splashFactory: NoSplash.splashFactory,
                        minimumSize: const Size(84, 42),
                        foregroundColor: AppColors.textSecondary,
                        side: BorderSide(color: AppColors.divider),
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                      ),
                      child: Text(l10n.wordSelectionDone),
                    ),
                ],
              ),
            ),

            // Sayaç + Otomatik seç kontrolü
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Column(
                children: [
                  Text(
                    l10n.wordSelectionRangeInfo(
                      selectedCount,
                      maxWords,
                      recommended,
                    ),
                    key: const Key('word_selection_counter'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  if (selectedCount > 0 && selectedCount < minWords) ...[
                    const SizedBox(height: 3),
                    Text(
                      l10n.wordSelectionNeedMinHint(minWords),
                      key: const Key('word_selection_min_hint'),
                      style: TextStyle(
                        color: AppColors.reviewAccent,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Otomatik seçim hedef sayı ayarı (2–10, varsayılan 5)
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.divider),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GestureDetector(
                              key: const Key('word_selection_auto_minus'),
                              behavior: HitTestBehavior.opaque,
                              onTap: effectiveAutoTarget > minWords
                                  ? () => setState(
                                        () => _autoTargetCount =
                                            effectiveAutoTarget - 1,
                                      )
                                  : null,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                child: Icon(
                                  Icons.remove,
                                  size: 16,
                                  color: effectiveAutoTarget > minWords
                                      ? AppColors.textPrimary
                                      : AppColors.textSecondary
                                          .withValues(alpha: 0.35),
                                ),
                              ),
                            ),
                            Text(
                              '$effectiveAutoTarget',
                              key: const Key('word_selection_auto_count'),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: AppColors.accentLight,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            GestureDetector(
                              key: const Key('word_selection_auto_plus'),
                              behavior: HitTestBehavior.opaque,
                              onTap: effectiveAutoTarget < maxWords
                                  ? () => setState(
                                        () => _autoTargetCount =
                                            effectiveAutoTarget + 1,
                                      )
                                  : (!entitlements.hasUnlimitedDailyNewWords
                                      ? () => openPaywall(
                                            context,
                                            dailyLimitReached:
                                                entitlements.dailyNewWords,
                                          )
                                      : null),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                child: Icon(
                                  Icons.add,
                                  size: 16,
                                  color: (effectiveAutoTarget < maxWords ||
                                          !entitlements
                                              .hasUnlimitedDailyNewWords)
                                      ? AppColors.textPrimary
                                      : AppColors.textSecondary
                                          .withValues(alpha: 0.35),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        key: const Key('word_selection_auto_button'),
                        onPressed: visibleWords.isEmpty
                            ? null
                            : () => _handleAutoSelect(
                                  visibleWords,
                                  maxWords: maxWords,
                                ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(124, 38),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.auto_awesome_outlined, size: 16),
                        label: Text(
                          l10n.wordSelectionAutoSelect,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Seviye filtre şeridi
            if (availableLevels.length > 1) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 34,
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  scrollDirection: Axis.horizontal,
                  children: [
                    _LevelChip(
                      key: const Key('level_filter_all'),
                      label: l10n.levelFilterAll,
                      selected: _selectedLevel == null,
                      onTap: () {
                        if (_selectedLevel == null) return;
                        setState(() => _selectedLevel = null);
                        ref
                            .read(settingsRepositoryProvider)
                            .setPreferredLevel(null);
                        _resetAndLoadFirstPage();
                      },
                    ),
                    for (final lvl in availableLevels) ...[
                      const SizedBox(width: 8),
                      _LevelChip(
                        key: Key('level_filter_$lvl'),
                        label: lvl,
                        selected: _selectedLevel == lvl,
                        onTap: () {
                          if (_selectedLevel == lvl) return;
                          setState(() => _selectedLevel = lvl);
                          ref
                              .read(settingsRepositoryProvider)
                              .setPreferredLevel(lvl);
                          _resetAndLoadFirstPage();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 6),

            // Dikey tekli kelime kartı karuseli (aşağıdan yukarıya kayar, önceki ve sonraki kartın ucu görünür)
            Expanded(
              child: _initialLoading
                  ? const Center(child: CircularProgressIndicator())
                  : visibleWords.isEmpty
                      ? Center(
                          child: Text(
                            l10n.noWordsYet,
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        )
                      : PageView.builder(
                          key: const Key('word_selection_list'),
                          controller: _pageController,
                          scrollDirection: Axis.vertical,
                          physics: const BouncingScrollPhysics(
                            parent: _GentleWordSelectionPagePhysics(),
                          ),
                          itemCount: visibleWords.length,
                          onPageChanged: (index) {
                            setState(() => _currentIndex = index);
                            if (index >= visibleWords.length - 10 &&
                                _hasMore &&
                                !_loadingMore) {
                              _loadNextPage();
                            }
                          },
                          itemBuilder: (context, index) {
                            final word = visibleWords[index];
                            final choice = selection.choiceFor(word.id);
                            final missingOffline =
                                _offlineMissingPackageIds.contains(word.id);
                            final packageReady = updater == null ||
                                updater.isWordMediaReady(word.id);
                            final isCurrent = index == _currentIndex;

                            return AnimatedScale(
                              scale: isCurrent ? 1.0 : 0.92,
                              duration: const Duration(milliseconds: 380),
                              curve: Curves.easeInOutCubic,
                              child: AnimatedOpacity(
                                opacity: isCurrent ? 1.0 : 0.52,
                                duration: const Duration(milliseconds: 380),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 22,
                                    vertical: 8,
                                  ),
                                  child: _VerticalWordSelectionCard(
                                    word: word,
                                    choice: choice,
                                    learnDisabled:
                                        (maxReached &&
                                                choice != WordChoice.learn) ||
                                            missingOffline,
                                    showMissingOfflineNote:
                                        missingOffline && !packageReady,
                                    onKnow: () => _handleKnowTap(
                                      word,
                                      index: index,
                                      totalVisible: visibleWords.length,
                                    ),
                                    onLearn: () => _handleLearnTap(
                                      word: word,
                                      maxWords: maxWords,
                                      index: index,
                                      totalVisible: visibleWords.length,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LevelChip extends StatelessWidget {
  const _LevelChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.accent : AppColors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.divider,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.onAccent : AppColors.textSecondary,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
        ),
      ),
    );
  }
}

class _VerticalWordSelectionCard extends StatelessWidget {
  const _VerticalWordSelectionCard({
    required this.word,
    required this.choice,
    required this.learnDisabled,
    required this.showMissingOfflineNote,
    required this.onKnow,
    required this.onLearn,
  });

  final ContentWord word;
  final WordChoice? choice;
  final bool learnDisabled;
  final bool showMissingOfflineNote;
  final VoidCallback onKnow;
  final VoidCallback onLearn;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isKnown = choice == WordChoice.known;
    final isLearn = choice == WordChoice.learn;

    final borderColor = isLearn
        ? AppColors.accent
        : (isKnown ? AppColors.correct : AppColors.divider);

    return DecoratedBox(
      key: Key('word_tile_${word.id}'),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: borderColor,
          width: (isLearn || isKnown) ? 2.0 : 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 4),
            Center(
              child: Text(
                word.en,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showMissingOfflineNote) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      l10n.packageMissingOfflineNote,
                      key: Key('missing_pkg_note_${word.id}'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
                Row(
                  children: [
                    Expanded(
                      child: _CardChoiceButton(
                        key: Key('know_btn_${word.id}'),
                        label: l10n.wordSelectionKnow,
                        icon: isKnown ? Icons.check_rounded : null,
                        active: isKnown,
                        activeColor: AppColors.correct,
                        disabled: false,
                        onTap: onKnow,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _CardChoiceButton(
                        key: Key('learn_btn_${word.id}'),
                        label: l10n.wordSelectionLearn,
                        icon: isLearn ? Icons.check_rounded : null,
                        active: isLearn,
                        activeColor: AppColors.accent,
                        disabled: learnDisabled,
                        onTap: learnDisabled ? null : onLearn,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CardChoiceButton extends StatelessWidget {
  const _CardChoiceButton({
    super.key,
    required this.label,
    this.icon,
    required this.active,
    required this.activeColor,
    required this.disabled,
    required this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool active;
  final Color activeColor;
  final bool disabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final background = active ? activeColor : Colors.transparent;
    final border = active
        ? activeColor
        : (disabled
            ? AppColors.divider.withValues(alpha: 0.45)
            : AppColors.divider);
    final textColor = active
        ? AppColors.onAccent
        : (disabled
            ? AppColors.textSecondary.withValues(alpha: 0.4)
            : AppColors.textPrimary);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border, width: active ? 1.8 : 1.2),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: textColor),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                color: textColor,
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GentleWordSelectionPagePhysics extends PageScrollPhysics {
  const _GentleWordSelectionPagePhysics({super.parent});

  @override
  _GentleWordSelectionPagePhysics applyTo(ScrollPhysics? ancestor) {
    return _GentleWordSelectionPagePhysics(parent: buildParent(ancestor));
  }

  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(
        mass: 1.55,
        stiffness: 68.0,
        ratio: 1.0,
      );
}
