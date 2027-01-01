import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/account_session_controller.dart';
import '../../core/config/app_config_provider.dart';
import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/database/user_database.dart';
import '../../core/entitlements/entitlements_provider.dart';
import '../../core/learning/first_learning_session.dart';
import '../../core/learning/review_session.dart';
import '../../core/navigation/navigation_providers.dart';
import '../../core/quota/local_day.dart';
import '../../core/repositories/review_repository.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../first_learning/first_learning_session_screen.dart';
import '../lists/difficult_words_screen.dart';
import '../lists/list_detail_screen.dart';
import '../lists/system_words_list_screen.dart';
import '../lists/word_note_sheet.dart';
import '../monetization/monetization_navigation.dart';
import '../onboarding/onboarding_flow_screen.dart';
import '../profile/profile_screen.dart';
import '../review/review_session_screen.dart';
import '../word_selection/flashcard_screen.dart';
import '../word_selection/pronunciation_player.dart';
import '../word_selection/word_selection_screen.dart';

final _inProgressFirstLearningProvider =
    StreamProvider<FirstLearningProgress?>(
  (ref) => ref.watch(firstLearningRepositoryProvider).watchInProgress(),
);

final _inProgressReviewProvider = StreamProvider<ReviewSessionState?>(
  (ref) => ref.watch(reviewSessionRepositoryProvider).watchInProgress(),
);

final _showBackupCardProvider = StreamProvider<bool>((ref) {
  final uid = ref.watch(activeAccountUidProvider);
  final totalLearned =
      ref.watch(homeDashboardStatsProvider).asData?.value.totalLearnedWords ??
          0;
  return ref.watch(settingsRepositoryProvider).watchShouldShowBackupCard(
        isSignedIn: uid != null,
        totalLearnedWords: totalLearned,
      );
});

final _homeLearnedEventsProvider = StreamProvider<List<TekrarOlayiRow>>(
  (ref) => ref.watch(reviewRepositoryProvider).watchLearnedEvents(),
);

final _homeActiveOwnWordsProvider = StreamProvider<List<UserWordRow>>(
  (ref) => ref.watch(userWordsRepositoryProvider).watchAllActiveWords(),
);

enum _LearnedWordsPeriod { today, yesterday, last7Days, all }

/// Sade, modern ve ticari UX odaklı Ana Sayfa:
/// - Üstte marka başlığı, kompakt günlük hak kapsülü ve profil ikonu
/// - Tek bir birleşik Ana Öğrenme (Hero) kartı: Sistem kelimeleri ilerlemesi +
///   birincil "Yeni kelimeler" CTA'sı ve akıllı "Tekrar" aksiyonu
/// - Kompakt, bütünleşik "Kendi kelimelerim" kartı ve "Dizi paketleri" satırı
/// - Alt kısımda segment kontrollü, sadeleştirilmiş "Öğrenilen kelimeler" özeti
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  static const int _kCollapsedLearnedLimit = 5;

  _LearnedWordsPeriod _learnedPeriod = _LearnedWordsPeriod.today;
  bool _learnedExpanded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      ref.invalidate(homeDashboardStatsProvider);
      ref.invalidate(_inProgressReviewProvider);
    }
  }

  void _clearAnyStrayFocus() {
    FocusManager.instance.primaryFocus?.unfocus();
    SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
  }

  Future<T?> _pushClean<T>(Widget page) async {
    _clearAnyStrayFocus();
    final result = await Navigator.of(context).push<T>(
      MaterialPageRoute<T>(builder: (_) => page),
    );
    if (mounted) {
      _clearAnyStrayFocus();
      ref.invalidate(homeDashboardStatsProvider);
      ref.invalidate(_inProgressReviewProvider);
    }
    return result;
  }

  Future<List<ContentWord>> _loadWordsForReviewState(
    ReviewSessionState state,
  ) async {
    final sources = state.wordSourcesByWordId?.values.toSet();
    if (sources != null &&
        sources.contains(WordSource.sistem) &&
        sources.contains(WordSource.kendi)) {
      final sysWords = await ref.read(contentRepositoryProvider).getAllWords();
      final ownRows =
          await ref.read(userWordsRepositoryProvider).getAllActiveWords();
      final merged = <String, ContentWord>{
        for (final w in sysWords) w.id: w,
        for (final uw in ownRows) uw.id: UserWordsRepository.toExerciseWord(uw),
      };
      return merged.values.toList();
    }
    return _loadWordsForSource(state.kaynak);
  }

  Future<List<ContentWord>> _loadWordsForSource(WordSource kaynak) async {
    if (kaynak == WordSource.sistem) {
      return ref.read(contentRepositoryProvider).getAllWords();
    }
    final userWords =
        await ref.read(userWordsRepositoryProvider).getAllActiveWords();
    final pool = userWords.map(UserWordsRepository.toExerciseWord).toList();
    if (pool.length < 4) {
      try {
        final fallback = await ref
            .read(contentRepositoryProvider)
            .getWordsPage(limit: 12, offset: 0);
        pool.addAll(fallback);
      } catch (_) {}
    }
    return pool;
  }

  Future<void> _handleSystemNewWordsTap() async {
    _clearAnyStrayFocus();
    final entitlements = ref.read(entitlementsProvider);
    final quota = await ref.read(quotaRepositoryProvider).loadTodayStatus(
          nowLocal: DateTime.now(),
          entitlements: entitlements,
        );
    if (quota.isDailyNewWordLocked) {
      if (!mounted) return;
      final unlocked = await openPaywall(
        context,
        dailyLimitReached: entitlements.dailyNewWords,
      );
      if (mounted) _clearAnyStrayFocus();
      if (!unlocked || !mounted) return;
    }
    if (!mounted) return;
    await _pushClean<void>(const WordSelectionScreen());
  }

  Future<void> _handleOwnWordsCardTap() async {
    _clearAnyStrayFocus();
    final lists = ref.read(userListSummariesProvider).asData?.value ?? const [];
    if (lists.length == 1) {
      await _pushClean<void>(ListDetailScreen(summary: lists.first));
    } else {
      ref.read(selectedTabProvider.notifier).select(AppTab.lists);
    }
  }

  Future<void> _handleOwnWordsActionTap(int pendingOwnNew) async {
    _clearAnyStrayFocus();
    if (pendingOwnNew <= 0) {
      ref.read(selectedTabProvider.notifier).select(AppTab.addWord);
      return;
    }
    final entitlements = ref.read(entitlementsProvider);
    final quota = await ref.read(quotaRepositoryProvider).loadTodayStatus(
          nowLocal: DateTime.now(),
          entitlements: entitlements,
        );
    if (quota.isDailyNewWordLocked) {
      if (!mounted) return;
      final unlocked = await openPaywall(
        context,
        dailyLimitReached: entitlements.dailyNewWords,
      );
      if (mounted) _clearAnyStrayFocus();
      if (!unlocked || !mounted) return;
    }
    final lists = ref.read(userListSummariesProvider).asData?.value ??
        await ref.read(userWordsRepositoryProvider).getListSummaries();
    if (!mounted) return;
    if (lists.length == 1) {
      await _pushClean<void>(ListDetailScreen(summary: lists.first));
    } else {
      ref.read(selectedTabProvider.notifier).select(AppTab.lists);
    }
  }

  Future<void> _handleStartReview(WordSource kaynak) async {
    _clearAnyStrayFocus();
    final words = await _loadWordsForSource(kaynak);
    final preferredReview = await ref
        .read(settingsRepositoryProvider)
        .getPreferredReviewWordsCount();
    final dueIds = await ref
        .read(reviewSessionRepositoryProvider)
        .buildDueSessionWordIds(
          kaynak: kaynak,
          nowUtc: DateTime.now().toUtc(),
          maxWordsLimit: preferredReview,
        );
    if (!mounted || dueIds.isEmpty) return;
    await _pushClean<void>(
      ReviewSessionScreen(
        initialState: ReviewSessionState.start(
          kaynak: kaynak,
          wordIds: dueIds,
        ),
        allWords: words,
      ),
    );
  }

  Future<void> _handleSeriesPacksTap() async {
    _clearAnyStrayFocus();
    final l10n = AppLocalizations.of(context);
    final entitlements = ref.read(entitlementsProvider);
    if (!entitlements.seriesPacks) {
      final unlocked = await openPaywall(
        context,
        lockedFeatureName: l10n.featureSeriesPacks,
      );
      if (mounted) _clearAnyStrayFocus();
      if (!unlocked || !mounted) return;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.seriesPacksTitle,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.seriesPacksUnlockedBody,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(l10n.flashcardDone),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted) _clearAnyStrayFocus();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AppTab>(selectedTabProvider, (prev, next) {
      if (next == AppTab.home && prev != AppTab.home) {
        ref.invalidate(homeDashboardStatsProvider);
        ref.invalidate(_inProgressReviewProvider);
      }
    });
    final l10n = AppLocalizations.of(context);
    final monetizationEnabled = ref.watch(monetizationEnabledProvider);
    final wordCountAsync = ref.watch(contentWordCountProvider);
    final statsAsync = ref.watch(homeDashboardStatsProvider);
    final entitlements = ref.watch(entitlementsProvider);
    final quota = ref.watch(dailyQuotaProvider).asData?.value;
    final soundEnabled =
        ref.watch(soundEnabledProvider).asData?.value ?? true;

    final rawResumeFirstLearning =
        ref.watch(_inProgressFirstLearningProvider).asData?.value;
    final resumeReview = ref.watch(_inProgressReviewProvider).asData?.value;
    final showBackupCard =
        ref.watch(_showBackupCardProvider).asData?.value ?? false;

    final totalSystemWords = wordCountAsync.asData?.value ?? 0;
    final stats = statsAsync.asData?.value;
    final learnedSystem = stats?.learnedSystemCount ?? 0;
    final learnedOwn = stats?.learnedOwnCount ?? 0;
    final totalOwn = stats?.totalOwnCount ?? 0;
    final dueSystem = stats?.dueSystemCount ?? 0;
    final dueOwn = stats?.dueOwnCount ?? 0;
    final pendingOwnNew = stats?.pendingOwnNewCount ?? 0;

    final learnedEvents =
        ref.watch(_homeLearnedEventsProvider).asData?.value ?? const [];
    final systemWordsAsync = ref.watch(contentWordsProvider);
    final systemWords = systemWordsAsync.asData?.value ?? const [];
    final activeOwnWordsAsync = ref.watch(_homeActiveOwnWordsProvider);
    final activeOwnWords = activeOwnWordsAsync.asData?.value ?? const [];

    FirstLearningProgress? resumeFirstLearning = rawResumeFirstLearning;
    if (rawResumeFirstLearning != null) {
      final canValidateIds = rawResumeFirstLearning.kaynak == WordSource.sistem
          ? systemWordsAsync.hasValue
          : activeOwnWordsAsync.hasValue;
      if (canValidateIds) {
        final validSourceIds =
            rawResumeFirstLearning.kaynak == WordSource.sistem
                ? {for (final w in systemWords) w.id}
                : {for (final uw in activeOwnWords) uw.id};
        final pruned =
            rawResumeFirstLearning.pruneAvailableWords(validSourceIds);
        if (pruned.groupWordIds.isEmpty) {
          resumeFirstLearning = null;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              ref.read(firstLearningRepositoryProvider).clearInProgress();
            }
          });
        } else {
          resumeFirstLearning = pruned;
        }
      }
    }
    final deletedSystemMap =
        ref.watch(deletedLearnedSystemWordsProvider).asData?.value ?? const {};
    final difficultIds = ref.watch(effectiveDifficultWordIdsProvider);
    final wordNotesMap = ref.watch(effectiveWordNotesMapProvider);

    final ownRowById = {for (final uw in activeOwnWords) uw.id: uw};
    final wordLookup = <String, ContentWord>{
      for (final w in systemWords) w.id: w,
      for (final uw in activeOwnWords)
        uw.id: UserWordsRepository.toExerciseWord(uw),
    };

    bool isDeletedSystemEvent(TekrarOlayiRow e) {
      final wid = e.kelimeId;
      if (wid == null) return true;
      final deletedAt = deletedSystemMap[wid];
      if (deletedAt != null && e.cihazZamani <= deletedAt) return true;
      return false;
    }

    final todayDay = LocalDay.fromDateTime(DateTime.now());
    final todayIso = todayDay.iso;
    final yesterdayIso = todayDay.addDays(-1).iso;
    final last7StartIso = todayDay.addDays(-6).iso;

    final seenLearnedIds = <String>{};
    final filteredLearnedWords = <ContentWord>[];
    for (final e in learnedEvents.reversed) {
      if (isDeletedSystemEvent(e)) continue;
      final wid = e.kelimeId;
      if (wid == null) continue;
      final matchesPeriod = switch (_learnedPeriod) {
        _LearnedWordsPeriod.today => e.yerelGun == todayIso,
        _LearnedWordsPeriod.yesterday => e.yerelGun == yesterdayIso,
        _LearnedWordsPeriod.last7Days =>
          e.yerelGun.compareTo(last7StartIso) >= 0 &&
              e.yerelGun.compareTo(todayIso) <= 0,
        _LearnedWordsPeriod.all => true,
      };
      if (!matchesPeriod) continue;
      final resolved = wordLookup[wid];
      if (resolved == null) continue;
      if (seenLearnedIds.add(wid)) {
        filteredLearnedWords.add(resolved);
      }
    }

    final systemRatio = totalSystemWords > 0
        ? (learnedSystem / totalSystemWords).clamp(0.0, 1.0)
        : 0.0;
    final systemPercent = (systemRatio * 100).round();
    final isLightSurface = AppColors.background.computeLuminance() > 0.45;
    final cardShadows = isLightSurface
        ? <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.045),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ]
        : const <BoxShadow>[];
    final visibleLearnedCount = _learnedExpanded
        ? filteredLearnedWords.length
        : filteredLearnedWords.length.clamp(0, _kCollapsedLearnedLimit);

    return SafeArea(
      key: const Key('screen_home'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
        children: [
          // ÜST BAR: Marka Logosu & Başlık + (Aktifse Günlük Hak) + Profil
          Row(
            children: [
              const DilliaLogoMark(size: 32),
              const SizedBox(width: 10),
              Text(
                l10n.appTitle,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
              ),
              const Spacer(),
              if (monetizationEnabled && quota != null) ...[
                _DailyQuotaPill(
                  isUnlimited: entitlements.hasUnlimitedDailyNewWords,
                  remaining: quota.remaining,
                  label: entitlements.hasUnlimitedDailyNewWords
                      ? l10n.quotaUnlimited
                      : '${quota.remaining}',
                  onTap: (!entitlements.hasUnlimitedDailyNewWords &&
                          quota.isDailyNewWordLocked)
                      ? () => openPaywall(
                            context,
                            dailyLimitReached: entitlements.dailyNewWords,
                          )
                      : null,
                ),
                const SizedBox(width: 10),
              ],
              _ProfileButton(
                tooltip: l10n.profileButtonTooltip,
                onPressed: () => _pushClean<void>(const ProfileScreen()),
              ),
            ],
          ),
          const SizedBox(height: 22),

          // YARIDA KALAN OTURUM BANNER'I (yalnızca aktif oturum varsa)
          if (resumeFirstLearning != null || resumeReview != null) ...[
            DecoratedBox(
              key: const Key('home_resume_session_card'),
              decoration: BoxDecoration(
                color: AppColors.newWordsSurface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.accent.withValues(alpha: 0.55),
                  width: 1.2,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.accent.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.play_arrow_rounded,
                        color: AppColors.accentLight,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        resumeFirstLearning != null
                            ? l10n.resumeFirstLearningTitle
                            : l10n.resumeReviewTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      key: const Key('home_resume_session_button'),
                      onPressed: () async {
                        final activeFirst = resumeFirstLearning;
                        if (activeFirst != null) {
                          final Set<String> validTargetIds;
                          if (activeFirst.kaynak == WordSource.sistem) {
                            final sys = await ref
                                .read(contentRepositoryProvider)
                                .getAllWords();
                            validTargetIds = {for (final w in sys) w.id};
                          } else {
                            final own = await ref
                                .read(userWordsRepositoryProvider)
                                .getAllActiveWords();
                            validTargetIds = {for (final w in own) w.id};
                          }
                          final cleaned = activeFirst
                              .pruneAvailableWords(validTargetIds);
                          if (cleaned.groupWordIds.isEmpty) {
                            await ref
                                .read(firstLearningRepositoryProvider)
                                .clearInProgress();
                            return;
                          }
                          final words = await _loadWordsForSource(
                            cleaned.kaynak,
                          );
                          if (!mounted) return;
                          await _pushClean<void>(
                            FirstLearningSessionScreen(
                              initialProgress: cleaned,
                              allWords: words,
                              kaynak: cleaned.kaynak,
                            ),
                          );
                        } else if (resumeReview != null) {
                          final words =
                              await _loadWordsForReviewState(resumeReview);
                          if (!mounted) return;
                          await _pushClean<void>(
                            ReviewSessionScreen(
                              initialState: resumeReview,
                              allWords: words,
                              wordSourcesByWordId:
                                  resumeReview.wordSourcesByWordId,
                              scoreOnlyWhenDue: resumeReview.scoreOnlyWhenDue,
                            ),
                          );
                        }
                      },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(98, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        textStyle: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      child: Text(l10n.sessionResumeButton),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],

          // YEDEKLEME HATIRLATMASI (yalnızca koşul sağlandığında)
          if (showBackupCard) ...[
            DecoratedBox(
              key: const Key('home_backup_card'),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppColors.accent.withValues(alpha: 0.45),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 13, 6, 13),
                child: Row(
                  children: [
                    Icon(
                      Icons.cloud_done_outlined,
                      size: 22,
                      color: AppColors.accentLight,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.backupCardTitle,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.backupCardBody,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12.5,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      key: const Key('home_backup_signup_button'),
                      onPressed: () => _pushClean<void>(
                        OnboardingFlowScreen(
                          initialMode: OnboardingEntryMode.createAccount,
                          skipPostAuthOnboarding: true,
                          onGoogleSignUp: () => ref
                              .read(accountSessionControllerProvider)
                              .signUpAndMerge(),
                          onGoogleSignIn: () => ref
                              .read(accountSessionControllerProvider)
                              .signInExistingAndLoad(),
                          onComplete: () => Navigator.of(context).pop(),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(88, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        textStyle: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(l10n.backupCardShortButton),
                    ),
                    IconButton(
                      key: const Key('home_backup_dismiss_button'),
                      visualDensity: VisualDensity.compact,
                      onPressed: () async {
                        await ref
                            .read(settingsRepositoryProvider)
                            .dismissBackupCard();
                      },
                      icon: Icon(
                        Icons.close,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],

          // 1. SİSTEM KELİMELERİ KARTI — Sade, Modern Ana Öğrenme Kartı
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(24),
              boxShadow: cardShadows,
              border: Border.all(
                color: AppColors.divider.withValues(alpha: 0.72),
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: const Key('home_system_words_card'),
                      onTap: () =>
                          _pushClean<void>(const SystemWordsListScreen()),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 18, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: AppColors.accent
                                        .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: Icon(
                                    Icons.auto_stories_rounded,
                                    size: 21,
                                    color: AppColors.accentLight,
                                  ),
                                ),
                                const SizedBox(width: 13),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        l10n.systemWordsTitle,
                                        style: const TextStyle(
                                          fontSize: 17.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.25,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        key: const Key('content_word_count'),
                                        wordCountAsync.when(
                                          data: (count) =>
                                              l10n.learnedProgressBadge(
                                            learnedSystem,
                                            count,
                                          ),
                                          loading: () => '—',
                                          error: (_, _) => '—',
                                        ),
                                        style: TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (totalSystemWords > 0) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.accent
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: Text(
                                      '%$systemPercent',
                                      style: TextStyle(
                                        color: AppColors.accentLight,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 22,
                                  color: AppColors.textSecondary,
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: systemRatio,
                                minHeight: 7,
                                backgroundColor:
                                    AppColors.divider.withValues(alpha: 0.45),
                                color: AppColors.accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: 52,
                          child: FilledButton.icon(
                            key: const Key('home_start_selection_button'),
                            onPressed: _handleSystemNewWordsTap,
                            style: FilledButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            icon: const Icon(
                              Icons.auto_awesome_rounded,
                              size: 19,
                            ),
                            label: Text(l10n.homeNewWordsBigButton),
                          ),
                        ),
                        const SizedBox(height: 10),
                        _SmartReviewButton(
                          buttonKey: const Key('home_review_system_button'),
                          label: dueSystem > 0
                              ? '${l10n.homeReviewBigButton} · $dueSystem'
                              : l10n.homeReviewBigButton,
                          dueCount: dueSystem,
                          height: 46,
                          onPressed: dueSystem > 0
                              ? () => _handleStartReview(WordSource.sistem)
                              : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Sistem kelimeleri ile Kendi kelimelerim arasında belirgin, ferah ticari boşluk
          const SizedBox(height: 26),

          // 2. KENDİ KELİMELERİM KARTI — Dengeli, Ferah Kişisel Çalışma Kartı
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(24),
              boxShadow: cardShadows,
              border: Border.all(
                color: AppColors.divider.withValues(alpha: 0.72),
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: const Key('home_own_words_card'),
                      onTap: _handleOwnWordsCardTap,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 18, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: AppColors.accent
                                        .withValues(alpha: 0.11),
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: Icon(
                                    Icons.bookmarks_rounded,
                                    size: 20,
                                    color: AppColors.accentLight,
                                  ),
                                ),
                                const SizedBox(width: 13),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        l10n.ownWordsSectionTitle,
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        pendingOwnNew > 0
                                            ? l10n.ownWordsPendingCount(
                                                pendingOwnNew,
                                              )
                                            : (totalOwn > 0
                                                ? l10n.learnedProgressBadge(
                                                    learnedOwn,
                                                    totalOwn,
                                                  )
                                                : l10n.noWordsYet),
                                        style: TextStyle(
                                          color: pendingOwnNew > 0
                                              ? AppColors.accentLight
                                              : AppColors.textSecondary,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 22,
                                  color: AppColors.textSecondary,
                                ),
                              ],
                            ),
                            if (totalOwn > 0) ...[
                              const SizedBox(height: 15),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value:
                                      (learnedOwn / totalOwn).clamp(0.0, 1.0),
                                  minHeight: 6,
                                  backgroundColor:
                                      AppColors.divider.withValues(alpha: 0.45),
                                  color: AppColors.accent,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 2, 20, 20),
                    child: Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: FilledButton.icon(
                              key: const Key('home_own_words_action_button'),
                              onPressed: () =>
                                  _handleOwnWordsActionTap(pendingOwnNew),
                              style: FilledButton.styleFrom(
                                backgroundColor: pendingOwnNew > 0
                                    ? AppColors.accent
                                    : AppColors.accent.withValues(alpha: 0.14),
                                foregroundColor: pendingOwnNew > 0
                                    ? AppColors.onAccent
                                    : AppColors.accentLight,
                                minimumSize: const Size(0, 46),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              icon: Icon(
                                pendingOwnNew > 0
                                    ? Icons.play_arrow_rounded
                                    : Icons.add_rounded,
                                size: 19,
                              ),
                              label: Text(
                                pendingOwnNew > 0
                                    ? l10n.actionStudy
                                    : l10n.addWordTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _SmartReviewButton(
                            buttonKey: const Key('home_review_own_button'),
                            label: dueOwn > 0
                                ? '${l10n.homeReviewBigButton} · $dueOwn'
                                : l10n.homeReviewBigButton,
                            dueCount: dueOwn,
                            height: 46,
                            compact: true,
                            onPressed: dueOwn > 0
                                ? () => _handleStartReview(WordSource.kendi)
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ZORLANILAN KELİMELER HIZLI ÇALIŞMA KARTI (işaretli/zor kelime varsa)
          if (difficultIds.isNotEmpty) ...[
            const SizedBox(height: 18),
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(20),
                boxShadow: cardShadows,
                border: Border.all(
                  color: AppColors.reviewAccent.withValues(alpha: 0.5),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const Key('home_difficult_words_card'),
                    onTap: () => _pushClean<void>(const DifficultWordsScreen()),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppColors.reviewAccent
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              Icons.bookmark_rounded,
                              size: 20,
                              color: AppColors.reviewAccent,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.difficultWordsTitle,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  l10n.difficultWordsSubtitle(
                                    difficultIds.length,
                                  ),
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: AppColors.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],

          // 3. DİZİ PAKETLERİ — Yalnızca ücretlendirme aktif sürümlerde gösterilir
          if (monetizationEnabled) ...[
            const SizedBox(height: 18),
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(20),
                boxShadow: cardShadows,
                border: Border.all(
                  color: AppColors.divider.withValues(alpha: 0.65),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: const Key('home_series_packs_card'),
                    onTap: _handleSeriesPacksTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: AppColors.accent.withValues(alpha: 0.13),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              Icons.movie_filter_outlined,
                              size: 19,
                              color: AppColors.accentLight,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.seriesPacksTitle,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  l10n.seriesPacksSubtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (!entitlements.seriesPacks)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.lock_outline_rounded,
                                    size: 13,
                                    color: AppColors.accentLight,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'PRO',
                                    style: TextStyle(
                                      color: AppColors.accentLight,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: AppColors.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 28),

          // 4. ÖĞRENİLEN KELİMELER — Segment Kontrollü Sade Özet
          Column(
            key: const Key('home_learned_words_section'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.homeLearnedWordsSectionTitle,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  if (filteredLearnedWords.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.divider.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Text(
                        '${filteredLearnedWords.length}',
                        style: TextStyle(
                          color: AppColors.accentLight,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),

              // Birleşik 4'lü Tarih Filtresi (Bugün | Dün | Son 7 gün | Tümü)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.divider.withValues(alpha: 0.65),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _SegmentedFilterTab(
                        key: const Key('home_learned_filter_today'),
                        label: l10n.homeLearnedFilterToday,
                        selected: _learnedPeriod == _LearnedWordsPeriod.today,
                        onTap: () => setState(() {
                          _learnedPeriod = _LearnedWordsPeriod.today;
                          _learnedExpanded = false;
                        }),
                      ),
                    ),
                    Expanded(
                      child: _SegmentedFilterTab(
                        key: const Key('home_learned_filter_yesterday'),
                        label: l10n.homeLearnedFilterYesterday,
                        selected:
                            _learnedPeriod == _LearnedWordsPeriod.yesterday,
                        onTap: () => setState(() {
                          _learnedPeriod = _LearnedWordsPeriod.yesterday;
                          _learnedExpanded = false;
                        }),
                      ),
                    ),
                    Expanded(
                      child: _SegmentedFilterTab(
                        key: const Key('home_learned_filter_last7'),
                        label: l10n.dateFilterLast7Days,
                        selected:
                            _learnedPeriod == _LearnedWordsPeriod.last7Days,
                        onTap: () => setState(() {
                          _learnedPeriod = _LearnedWordsPeriod.last7Days;
                          _learnedExpanded = false;
                        }),
                      ),
                    ),
                    Expanded(
                      child: _SegmentedFilterTab(
                        key: const Key('home_learned_filter_all'),
                        label: l10n.homeLearnedFilterAll,
                        selected: _learnedPeriod == _LearnedWordsPeriod.all,
                        onTap: () => setState(() {
                          _learnedPeriod = _LearnedWordsPeriod.all;
                          _learnedExpanded = false;
                        }),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppColors.divider.withValues(alpha: 0.6),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: filteredLearnedWords.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 18,
                          ),
                          child: Text(
                            l10n.homeNoLearnedWordsInFilter,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        )
                      : Column(
                          children: [
                            for (var i = 0; i < visibleLearnedCount; i++) ...[
                              if (i > 0)
                                Divider(
                                  height: 1,
                                  color:
                                      AppColors.divider.withValues(alpha: 0.45),
                                ),
                              _LearnedWordRow(
                                word: filteredLearnedWords[i],
                                noteText:
                                    wordNotesMap[filteredLearnedWords[i].id],
                                isDifficult: difficultIds.contains(
                                  filteredLearnedWords[i].id,
                                ),
                                soundEnabled: soundEnabled,
                                onSpeak: () => ref
                                    .read(pronunciationPlayerProvider)
                                    .playWord(filteredLearnedWords[i]),
                                onNote: () => showWordNoteSheet(
                                  context,
                                  ref,
                                  wordId: filteredLearnedWords[i].id,
                                  wordEn: filteredLearnedWords[i].en,
                                  wordTr: filteredLearnedWords[i].tr,
                                ),
                                onToggleDifficult: () =>
                                    toggleDifficultWordAction(
                                      context,
                                      ref,
                                      wordId: filteredLearnedWords[i].id,
                                      wordEn: filteredLearnedWords[i].en,
                                    ),
                                onDelete: () {
                                  final target = filteredLearnedWords[i];
                                  final ownRow = ownRowById[target.id];
                                  if (ownRow != null) {
                                    confirmAndDeleteUserWord(
                                      context,
                                      ref,
                                      ownRow,
                                    );
                                  } else {
                                    confirmAndDeleteLearnedSystemWord(
                                      context,
                                      ref,
                                      target,
                                    );
                                  }
                                },
                                onTap: () => _pushClean<void>(
                                  FlashcardScreen(
                                    word: filteredLearnedWords[i],
                                    words: filteredLearnedWords,
                                    initialIndex: i,
                                  ),
                                ),
                              ),
                            ],
                            if (filteredLearnedWords.length >
                                _kCollapsedLearnedLimit) ...[
                              Divider(
                                height: 1,
                                color:
                                    AppColors.divider.withValues(alpha: 0.45),
                              ),
                              Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  key: const Key('home_learned_toggle_more'),
                                  onTap: () => setState(
                                    () => _learnedExpanded = !_learnedExpanded,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 11,
                                    ),
                                    child: Center(
                                      child: Text(
                                        _learnedExpanded
                                            ? l10n.playShowFewerWords
                                            : l10n.playShowAllWords(
                                                filteredLearnedWords.length,
                                              ),
                                        style: TextStyle(
                                          color: AppColors.accentLight,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DailyQuotaPill extends StatelessWidget {
  const _DailyQuotaPill({
    required this.isUnlimited,
    required this.remaining,
    required this.label,
    this.onTap,
  });

  final bool isUnlimited;
  final int remaining;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final active = isUnlimited || remaining > 0;
    final fg = active ? AppColors.accentLight : AppColors.reviewAccent;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active
                ? AppColors.divider.withValues(alpha: 0.8)
                : AppColors.reviewAccent.withValues(alpha: 0.6),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isUnlimited
                  ? Icons.all_inclusive_rounded
                  : Icons.bolt_rounded,
              size: 16,
              color: fg,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              key: const Key('home_common_daily_counter_text'),
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SmartReviewButton extends StatelessWidget {
  const _SmartReviewButton({
    this.buttonKey,
    required this.label,
    required this.dueCount,
    required this.onPressed,
    this.height = 46,
    this.compact = false,
  });

  final Key? buttonKey;
  final String label;
  final int dueCount;
  final VoidCallback? onPressed;
  final double height;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && dueCount > 0;
    final accent = AppColors.reviewAccent;
    return SizedBox(
      height: height,
      child: OutlinedButton.icon(
        key: buttonKey,
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor:
              enabled ? AppColors.reviewSurface : Colors.transparent,
          minimumSize: Size(0, height),
          padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14),
          foregroundColor: enabled ? accent : AppColors.textSecondary,
          disabledForegroundColor:
              AppColors.textSecondary.withValues(alpha: 0.48),
          side: BorderSide(
            color: enabled
                ? accent.withValues(alpha: 0.85)
                : AppColors.divider.withValues(alpha: 0.6),
            width: enabled ? 1.4 : 1,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(compact ? 13 : 15),
          ),
        ),
        icon: Icon(Icons.replay_rounded, size: compact ? 17 : 18),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: compact ? 13.5 : 14.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _SegmentedFilterTab extends StatelessWidget {
  const _SegmentedFilterTab({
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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? AppColors.onAccent : AppColors.textSecondary,
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}

class _LearnedWordRow extends StatelessWidget {
  const _LearnedWordRow({
    required this.word,
    this.noteText,
    required this.isDifficult,
    required this.soundEnabled,
    required this.onSpeak,
    required this.onNote,
    required this.onToggleDifficult,
    required this.onDelete,
    required this.onTap,
  });

  final ContentWord word;
  final String? noteText;
  final bool isDifficult;
  final bool soundEnabled;
  final VoidCallback onSpeak;
  final VoidCallback onNote;
  final VoidCallback onToggleDifficult;
  final VoidCallback onDelete;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasNote = noteText != null && noteText!.trim().isNotEmpty;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('home_learned_word_${word.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            children: [
              if (soundEnabled)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onSpeak,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(2, 4, 10, 4),
                    child: Icon(
                      Icons.volume_up_outlined,
                      size: 18,
                      color: AppColors.accentLight,
                    ),
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: word.en,
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          TextSpan(
                            text: '  ·  ${word.tr}',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (hasNote)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          noteText!.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.accentLight,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              GestureDetector(
                key: Key('home_learned_note_${word.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: onNote,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    hasNote
                        ? Icons.sticky_note_2_rounded
                        : Icons.note_add_outlined,
                    size: 18,
                    color: hasNote
                        ? AppColors.accentLight
                        : AppColors.textSecondary,
                  ),
                ),
              ),
              GestureDetector(
                key: Key('home_learned_difficult_${word.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: onToggleDifficult,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    isDifficult
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    size: 18,
                    color: isDifficult
                        ? AppColors.reviewAccent
                        : AppColors.textSecondary,
                  ),
                ),
              ),
              GestureDetector(
                key: Key('home_learned_delete_${word.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: onDelete,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 6, 2, 6),
                  child: Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: AppColors.wrong.withValues(alpha: 0.82),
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

class _ProfileButton extends StatelessWidget {
  const _ProfileButton({required this.tooltip, required this.onPressed});

  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.card,
        shape: CircleBorder(
          side: BorderSide(color: AppColors.divider.withValues(alpha: 0.8)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('profile_button'),
          onTap: onPressed,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(
              Icons.person_outline_rounded,
              size: 21,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
