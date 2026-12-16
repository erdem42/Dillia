import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/account_session_controller.dart';
import '../../core/config/app_config_provider.dart';
import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/learning/first_learning_session.dart';
import '../../core/learning/review_session.dart';
import '../../core/navigation/navigation_providers.dart';
import '../../core/repositories/review_repository.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../first_learning/first_learning_session_screen.dart';
import '../lists/list_detail_screen.dart';
import '../lists/system_words_list_screen.dart';
import '../monetization/monetization_navigation.dart';
import '../onboarding/onboarding_flow_screen.dart';
import '../profile/profile_screen.dart';
import '../review/review_session_screen.dart';
import '../word_selection/word_selection_screen.dart';

final _inProgressFirstLearningProvider =
    FutureProvider<FirstLearningProgress?>(
  (ref) => ref.watch(firstLearningRepositoryProvider).loadInProgress(),
);

final _inProgressReviewProvider = FutureProvider<ReviewSessionState?>(
  (ref) => ref.watch(reviewSessionRepositoryProvider).loadInProgress(),
);

final _showBackupCardProvider = FutureProvider<bool>((ref) async {
  final uid = ref.watch(activeAccountUidProvider);
  final stats = await ref.watch(homeDashboardStatsProvider.future);
  return ref.watch(settingsRepositoryProvider).shouldShowBackupCard(
        isSignedIn: uid != null,
        totalLearnedWords: stats.totalLearnedWords,
      );
});

/// Ana sayfa (çizim: ekran çizimleri MVP, sayfa 1, 30 & 47).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<List<ContentWord>> _loadWordsForSource(
    WidgetRef ref,
    WordSource kaynak,
  ) async {
    if (kaynak == WordSource.sistem) {
      return ref.read(contentRepositoryProvider).getAllWords();
    }
    final userWords =
        await ref.read(userWordsRepositoryProvider).getAllActiveWords();
    return userWords.map(UserWordsRepository.toExerciseWord).toList();
  }

  Future<void> _handleOwnWordsStart(
    BuildContext context,
    WidgetRef ref,
    int pendingOwnNew,
  ) async {
    if (pendingOwnNew <= 0) {
      ref.read(selectedTabProvider.notifier).select(AppTab.addWord);
      return;
    }
    final lists = await ref.read(userListSummariesProvider.future);
    if (!context.mounted) return;
    if (lists.length == 1) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ListDetailScreen(summary: lists.first),
        ),
      );
      ref
        ..invalidate(userListSummariesProvider)
        ..invalidate(homeDashboardStatsProvider);
    } else {
      ref.read(selectedTabProvider.notifier).select(AppTab.lists);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final wordCountAsync = ref.watch(contentWordCountProvider);
    final quotaAsync = ref.watch(dailyQuotaProvider);
    final statsAsync = ref.watch(homeDashboardStatsProvider);
    final config = ref.watch(appConfigProvider);

    final resumeFirstLearning =
        ref.watch(_inProgressFirstLearningProvider).asData?.value;
    final resumeReview = ref.watch(_inProgressReviewProvider).asData?.value;
    final showBackupCard =
        ref.watch(_showBackupCardProvider).asData?.value ?? false;

    final totalSystemWords = wordCountAsync.asData?.value ?? 0;
    final stats = statsAsync.asData?.value;
    final learnedSystem = stats?.learnedSystemCount ?? 0;
    final dueSystem = stats?.dueSystemCount ?? 0;
    final dueOwn = stats?.dueOwnCount ?? 0;
    final pendingOwnNew = stats?.pendingOwnNewCount ?? 0;

    final quota = quotaAsync.asData?.value;
    final remainingQuota = quota?.remaining ?? config.gunlukYeniKelimeHakki;
    final totalQuota = quota?.totalAllowance ?? config.gunlukYeniKelimeHakki;
    final isPremium = quota?.isPremium ?? false;
    final maxDots = config.gunlukYeniKelimeHakki + config.reklamBonusKelime;

    final quotaText = isPremium
        ? l10n.quotaUnlimited
        : l10n.quotaBadge(remainingQuota, totalQuota);

    return SafeArea(
      key: const Key('screen_home'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.appTitle,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: AppColors.accentLight,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              _ProfileButton(
                tooltip: l10n.profileButtonTooltip,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProfileScreen(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Yarıda kalan oturumu kaldığı yerden devam ettirme kartı (P10 & P11)
          if (resumeFirstLearning != null || resumeReview != null) ...[
            Card(
              key: const Key('home_resume_session_card'),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      Icons.play_circle_outline,
                      color: AppColors.accentLight,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        resumeFirstLearning != null
                            ? l10n.resumeFirstLearningTitle
                            : l10n.resumeReviewTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    FilledButton(
                      key: const Key('home_resume_session_button'),
                      onPressed: () async {
                        if (resumeFirstLearning != null) {
                          final words = await _loadWordsForSource(
                            ref,
                            resumeFirstLearning.kaynak,
                          );
                          if (!context.mounted) return;
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => FirstLearningSessionScreen(
                                initialProgress: resumeFirstLearning,
                                allWords: words,
                                kaynak: resumeFirstLearning.kaynak,
                              ),
                            ),
                          );
                        } else if (resumeReview != null) {
                          final words = await _loadWordsForSource(
                            ref,
                            resumeReview.kaynak,
                          );
                          if (!context.mounted) return;
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ReviewSessionScreen(
                                initialState: resumeReview,
                                allWords: words,
                              ),
                            ),
                          );
                        }
                        ref
                          ..invalidate(_inProgressFirstLearningProvider)
                          ..invalidate(_inProgressReviewProvider)
                          ..invalidate(homeDashboardStatsProvider);
                      },
                      style: FilledButton.styleFrom(
                        overlayColor: Colors.transparent,
                        splashFactory: NoSplash.splashFactory,
                        minimumSize: const Size(104, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      child: Text(l10n.sessionResumeButton),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],

          // "İlerlemeni yedekle" kartı (çizim sayfa 47: turkuaz çerçeve, yatay satır)
          if (showBackupCard) ...[
            DecoratedBox(
              key: const Key('home_backup_card'),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.accent, width: 1.4),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 8, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.backupCardTitle,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.backupCardBody,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      key: const Key('home_backup_signup_button'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (ctx) => OnboardingFlowScreen(
                            initialMode: OnboardingEntryMode.createAccount,
                            skipPostAuthOnboarding: true,
                            onGoogleSignUp: () => ref
                                .read(accountSessionControllerProvider)
                                .signUpAndMerge(),
                            onGoogleSignIn: () => ref
                                .read(accountSessionControllerProvider)
                                .signInExistingAndLoad(),
                            onComplete: () => Navigator.of(ctx).pop(),
                          ),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        overlayColor: Colors.transparent,
                        splashFactory: NoSplash.splashFactory,
                        minimumSize: const Size(98, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(l10n.backupCardShortButton),
                    ),
                    IconButton(
                      key: const Key('home_backup_dismiss_button'),
                      onPressed: () async {
                        await ref
                            .read(settingsRepositoryProvider)
                            .dismissBackupCard();
                        ref.invalidate(_showBackupCardProvider);
                      },
                      icon: Icon(
                        Icons.close,
                        size: 20,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],

          // 1. Sistem kelimeleri kartı (çizim sayfa 1 & 30: "0 / 100 öğrenildi" + tıklanabilir)
          Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const Key('home_system_words_card'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SystemWordsListScreen(),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.systemWordsTitle,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          key: const Key('content_word_count'),
                          wordCountAsync.when(
                            data: (count) =>
                                l10n.learnedProgressBadge(learnedSystem, count),
                            loading: () => '—',
                            error: (_, _) => '—',
                          ),
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: totalSystemWords > 0
                            ? (learnedSystem / totalSystemWords).clamp(0.0, 1.0)
                            : 0,
                        minHeight: 7,
                        backgroundColor:
                            AppColors.divider.withValues(alpha: 0.5),
                        color: AppColors.accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 2. Yeni kelimeler kartı — Turkuaz ton ve ikon rozetiyle ayrışır
          Card(
            key: const Key('home_new_words_card'),
            color: AppColors.newWordsSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: AppColors.accent.withValues(alpha: 0.45),
                width: 1.3,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.accent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.auto_awesome_outlined,
                          size: 18,
                          color: AppColors.accentLight,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.newWordsSectionTitle,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.accentLight,
                          ),
                        ),
                      ),
                      if (!isPremium) ...[
                        Row(
                          children: [
                            for (var i = 0;
                                i < totalQuota.clamp(0, maxDots);
                                i++)
                              Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.only(right: 5),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: i < remainingQuota
                                      ? AppColors.accent
                                      : AppColors.divider,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        quotaText,
                        key: const Key('home_quota_badge'),
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Divider(height: 1, color: AppColors.divider),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.systemWordsRowTitle,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.todayGroupCount(remainingQuota),
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      FilledButton(
                        key: const Key('home_start_selection_button'),
                        onPressed: () async {
                          if (!isPremium && remainingQuota <= 0) {
                            await openQuotaExhaustedFlow(context, ref);
                            return;
                          }
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const WordSelectionScreen(),
                            ),
                          );
                          ref
                            ..invalidate(_inProgressFirstLearningProvider)
                            ..invalidate(homeDashboardStatsProvider);
                        },
                        style: FilledButton.styleFrom(
                          overlayColor: Colors.transparent,
                          splashFactory: NoSplash.splashFactory,
                          minimumSize: const Size(98, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(l10n.actionStart),
                      ),
                    ],
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Divider(height: 1, color: AppColors.divider),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.ownWordsSectionTitle,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              pendingOwnNew > 0
                                  ? l10n.ownWordsPendingCount(pendingOwnNew)
                                  : l10n.noWordsYet,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton(
                        key: const Key('home_own_words_action_button'),
                        onPressed: () =>
                            _handleOwnWordsStart(context, ref, pendingOwnNew),
                        style: OutlinedButton.styleFrom(
                          overlayColor: Colors.transparent,
                          splashFactory: NoSplash.splashFactory,
                          minimumSize: const Size(98, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          pendingOwnNew > 0 ? l10n.actionStart : l10n.actionAdd,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 3. Tekrar kartı — Kehribar/altın ton, çerçeve ve ikon rozetiyle Yeni kelimelerden net ayrışır
          Card(
            key: const Key('home_review_card'),
            color: AppColors.reviewSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: AppColors.reviewAccent.withValues(alpha: 0.45),
                width: 1.3,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.reviewAccent.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.replay_rounded,
                          size: 19,
                          color: AppColors.reviewAccent,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.reviewSectionTitle,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.reviewAccent,
                          ),
                        ),
                      ),
                      if (dueSystem + dueOwn > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color:
                                AppColors.reviewAccent.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            l10n.dueWordsCount(dueSystem + dueOwn),
                            style: TextStyle(
                              color: AppColors.reviewAccent,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Divider(
                      height: 1,
                      color: AppColors.reviewAccent.withValues(alpha: 0.24),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.systemWordsRowTitle,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              dueSystem > 0
                                  ? l10n.dueWordsCount(dueSystem)
                                  : (learnedSystem > 0
                                      ? l10n.noDueWordsNow
                                      : l10n.learnFewWordsFirst),
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _PassiveAwareOutlinedButton(
                        buttonKey: const Key('home_review_system_button'),
                        label: l10n.actionReview,
                        activeColor: AppColors.reviewAccent,
                        onPressed: dueSystem > 0
                            ? () async {
                                final words = await _loadWordsForSource(
                                  ref,
                                  WordSource.sistem,
                                );
                                final dueIds = await ref
                                    .read(reviewSessionRepositoryProvider)
                                    .buildDueSessionWordIds(
                                      kaynak: WordSource.sistem,
                                      nowUtc: DateTime.now().toUtc(),
                                    );
                                if (!context.mounted || dueIds.isEmpty) return;
                                await Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => ReviewSessionScreen(
                                      initialState: ReviewSessionState.start(
                                        kaynak: WordSource.sistem,
                                        wordIds: dueIds,
                                      ),
                                      allWords: words,
                                    ),
                                  ),
                                );
                                ref
                                  ..invalidate(_inProgressReviewProvider)
                                  ..invalidate(homeDashboardStatsProvider);
                              }
                            : null,
                      ),
                    ],
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Divider(
                      height: 1,
                      color: AppColors.reviewAccent.withValues(alpha: 0.24),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.ownWordsSectionTitle,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              dueOwn > 0
                                  ? l10n.dueWordsCount(dueOwn)
                                  : l10n.noWordsYet,
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _PassiveAwareOutlinedButton(
                        buttonKey: const Key('home_review_own_button'),
                        label: l10n.actionReview,
                        activeColor: AppColors.reviewAccent,
                        onPressed: dueOwn > 0
                            ? () async {
                                final words = await _loadWordsForSource(
                                  ref,
                                  WordSource.kendi,
                                );
                                final dueIds = await ref
                                    .read(reviewSessionRepositoryProvider)
                                    .buildDueSessionWordIds(
                                      kaynak: WordSource.kendi,
                                      nowUtc: DateTime.now().toUtc(),
                                    );
                                if (!context.mounted || dueIds.isEmpty) return;
                                await Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => ReviewSessionScreen(
                                      initialState: ReviewSessionState.start(
                                        kaynak: WordSource.kendi,
                                        wordIds: dueIds,
                                      ),
                                      allWords: words,
                                    ),
                                  ),
                                );
                                ref
                                  ..invalidate(_inProgressReviewProvider)
                                  ..invalidate(homeDashboardStatsProvider);
                              }
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PassiveAwareOutlinedButton extends StatelessWidget {
  const _PassiveAwareOutlinedButton({
    this.buttonKey,
    required this.label,
    required this.onPressed,
    this.activeColor,
  });

  final Key? buttonKey;
  final String label;
  final VoidCallback? onPressed;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final accent = activeColor ?? AppColors.accentLight;
    return OutlinedButton(
      key: buttonKey,
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        overlayColor: Colors.transparent,
        splashFactory: NoSplash.splashFactory,
        minimumSize: const Size(104, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        foregroundColor: enabled ? accent : AppColors.textSecondary,
        disabledForegroundColor: AppColors.textSecondary.withValues(alpha: 0.5),
        side: BorderSide(
          color: enabled ? accent : AppColors.divider.withValues(alpha: 0.7),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      child: Text(label),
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
          side: BorderSide(color: AppColors.divider),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('profile_button'),
          onTap: onPressed,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(Icons.person_outline, color: AppColors.textPrimary),
          ),
        ),
      ),
    );
  }
}
