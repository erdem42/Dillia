import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/learning/word_state.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../monetization/monetization_navigation.dart';
import '../word_selection/flashcard_screen.dart';
import '../word_selection/word_selection_screen.dart';

/// Listeler → "Sistem kelimeleri" veya Ana sayfa → "Sistem kelimeleri"
/// kartına tıklandığında açılan sistem kelimeleri inceleme ekranı.
class SystemWordsListScreen extends ConsumerStatefulWidget {
  const SystemWordsListScreen({super.key});

  @override
  ConsumerState<SystemWordsListScreen> createState() =>
      _SystemWordsListScreenState();
}

class _SystemWordsListScreenState extends ConsumerState<SystemWordsListScreen> {
  static const int _pageSize = 60;
  final List<ContentWord> _words = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;

  @override
  void initState() {
    super.initState();
    _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore) return;
    _loadingMore = true;
    try {
      final page = await ref.read(contentRepositoryProvider).getWordsPage(
            limit: _pageSize,
            offset: _words.length,
          );
      if (!mounted) return;
      setState(() {
        _words.addAll(page);
        if (page.length < _pageSize) _hasMore = false;
        _loading = false;
      });
    } finally {
      _loadingMore = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final total = ref.watch(contentWordCountProvider).asData?.value ?? 0;
    final stats = ref.watch(homeDashboardStatsProvider).asData?.value;
    final learned = stats?.learnedSystemCount ?? 0;
    final progressMap =
        ref.watch(allWordProgressMapProvider).asData?.value ?? const {};
    final quota = ref.watch(dailyQuotaProvider).asData?.value;

    final ratio = total > 0 ? (learned / total).clamp(0.0, 1.0) : 0.0;

    return Scaffold(
      key: const Key('screen_system_words_list'),
      appBar: AppBar(
        title: Text(
          l10n.systemWordsTitle,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.systemWordsCount(total),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            l10n.learnedProgressBadge(learned, total),
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: ratio,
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
              const SizedBox(height: 14),
              FilledButton(
                key: const Key('system_words_select_new_button'),
                onPressed: () async {
                  final isPremium = quota?.isPremium ?? false;
                  final remaining = quota?.remaining ?? 1;
                  if (!isPremium && remaining <= 0) {
                    await openQuotaExhaustedFlow(context, ref);
                    return;
                  }
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const WordSelectionScreen(),
                    ),
                  );
                  ref
                    ..invalidate(allWordProgressMapProvider)
                    ..invalidate(homeDashboardStatsProvider);
                },
                child: Text(l10n.systemWordsSelectNewButton),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : Card(
                        clipBehavior: Clip.antiAlias,
                        child: ListView.separated(
                          itemCount: _words.length,
                          separatorBuilder: (_, _) => const Divider(
                            height: 1,
                            color: AppColors.divider,
                          ),
                          itemBuilder: (context, index) {
                            if (index >= _words.length - 12 &&
                                _hasMore &&
                                !_loadingMore) {
                              WidgetsBinding.instance
                                  .addPostFrameCallback((_) => _loadMore());
                            }
                            final w = _words[index];
                            final row = progressMap[w.id];
                            final stage = WordStage.fromDogruSayaci(
                              row?.dogruSayaci ?? 0,
                            );
                            final isDifficult = row?.zor ?? false;
                            final (label, bg, fg) = switch (stage) {
                              WordStage.oturmus => (
                                  l10n.sessionStageMastered,
                                  AppColors.correct.withValues(alpha: 0.16),
                                  AppColors.correct,
                                ),
                              WordStage.pekisiyor => (
                                  l10n.sessionStageReinforcing,
                                  AppColors.accent.withValues(alpha: 0.18),
                                  AppColors.accentLight,
                                ),
                              WordStage.yeni => (
                                  l10n.sessionStageNew,
                                  AppColors.background,
                                  AppColors.textSecondary,
                                ),
                            };

                            return InkWell(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => FlashcardScreen(word: w),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            w.en,
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            w.tr,
                                            style: const TextStyle(
                                              color: AppColors.textSecondary,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (isDifficult) ...[
                                      Container(
                                        margin: const EdgeInsets.only(right: 8),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.wrong
                                              .withValues(alpha: 0.15),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          l10n.difficultBadge,
                                          style: const TextStyle(
                                            color: AppColors.wrong,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: bg,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        label,
                                        style: TextStyle(
                                          color: fg,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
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
