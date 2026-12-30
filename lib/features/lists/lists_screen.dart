import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/screen_title.dart';
import '../../l10n/app_localizations.dart';
import '../review/review_folders_screen.dart';
import '../../core/repositories/review_repository.dart';
import 'create_list_screen.dart';
import 'difficult_words_screen.dart';
import 'list_detail_screen.dart';
import 'list_word_manage_sheets.dart';
import 'system_words_list_screen.dart';

/// Listeler sekmesi:
/// - "+ Yeni liste" ve "İlk listeni oluştur" tam ekran yeni liste sayfasını açar.
/// - "Sistem kelimeleri" kartı tıklanınca sistem kelimeleri listesini açar.
/// - Kullanıcının oluşturduğu kelime listelerini gösterir.
class ListsScreen extends ConsumerWidget {
  const ListsScreen({super.key});

  Future<void> _openCreateListPage(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const CreateListScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final config = ref.watch(appConfigProvider);
    final minStudyWords = config.setCalismaMinKelime;
    final listsAsync = ref.watch(userListSummariesProvider);
    final stats = ref.watch(homeDashboardStatsProvider).asData?.value;
    final learnedSystem = stats?.learnedSystemCount ?? 0;
    final dueSystem = stats?.dueSystemCount ?? 0;
    final dueOwn = stats?.dueOwnCount ?? 0;
    final totalDue = dueSystem + dueOwn;
    final difficultCount = ref.watch(effectiveDifficultWordIdsProvider).length;

    return SafeArea(
      key: const Key('screen_lists'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            listsAsync.maybeWhen(
              data: (lists) => ScreenTitle(
                l10n.listsTitle,
                trailing: lists.isEmpty
                    ? null
                    : OutlinedButton(
                        key: const Key('new_list_button'),
                        onPressed: () => _openCreateListPage(context),
                        style: OutlinedButton.styleFrom(
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                        ),
                        child: Text(l10n.newListPlusButton),
                      ),
              ),
              orElse: () => ScreenTitle(l10n.listsTitle),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: listsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => const SizedBox.shrink(),
                data: (lists) => ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    // Sistem kelimeleri kartı (çizim sayfa 4 & 29 — tıklanabilir)
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const Key('lists_system_words_card'),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SystemWordsListScreen(),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.systemWordsTitle,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      l10n.learnedWordsOnlyBadge(learnedSystem),
                                      style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                color: AppColors.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Zorlanılan kelimeler akıllı klasör kartı
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const Key('lists_difficult_words_card'),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const DifficultWordsScreen(),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(18),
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
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      l10n.difficultWordsSubtitle(
                                        difficultCount,
                                      ),
                                      style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                color: AppColors.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Biriken tekrarlar klasörü kartı
                    if (totalDue > 0) ...[
                      const SizedBox(height: 12),
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: const Key('lists_review_folders_card'),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ReviewFoldersScreen(
                                initialSource: dueSystem > 0
                                    ? WordSource.sistem
                                    : WordSource.kendi,
                              ),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: AppColors.accent
                                        .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: Icon(
                                    Icons.folder_copy_outlined,
                                    size: 20,
                                    color: AppColors.accentLight,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        l10n.reviewFoldersTitle,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        l10n.reviewFoldersHeroSubtitle(
                                          totalDue,
                                        ),
                                        style: TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right,
                                  color: AppColors.textSecondary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    if (lists.isEmpty)
                      // Boş durum kartı (çizim sayfa 29)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 32,
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 68,
                                height: 68,
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.format_list_bulleted,
                                  size: 32,
                                  color: AppColors.accentLight,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                l10n.noListsEmptyTitle,
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l10n.noListsEmptyBody(minStudyWords),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 22),
                              FilledButton(
                                key: const Key('create_first_list_button'),
                                onPressed: () => _openCreateListPage(context),
                                child: Text(l10n.createFirstListButton),
                              ),
                            ],
                          ),
                        ),
                      )
                    else ...[
                      for (final summary in lists) ...[
                        _UserListCard(
                          summary: summary,
                          minStudyWords: minStudyWords,
                          onMenuTap: () =>
                              showListActionsSheet(context, ref, summary),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  ListDetailScreen(summary: summary),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UserListCard extends StatelessWidget {
  const _UserListCard({
    required this.summary,
    required this.minStudyWords,
    required this.onTap,
    required this.onMenuTap,
  });

  final UserListSummary summary;
  final int minStudyWords;
  final VoidCallback onTap;
  final VoidCallback onMenuTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final subtitle = summary.canStudy
        ? l10n.learnedProgressBadge(summary.learnedWords, summary.totalWords)
        : l10n.listMissingWordsHint(
            summary.totalWords,
            minStudyWords,
            summary.missingForStudy,
          );
    final ratio = summary.canStudy
        ? (summary.totalWords > 0
            ? summary.learnedWords / summary.totalWords
            : 0.0)
        : (minStudyWords > 0 ? summary.totalWords / minStudyWords : 0.0);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('user_list_card_${summary.list.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          summary.list.ad,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: Key('user_list_menu_${summary.list.id}'),
                    onPressed: onMenuTap,
                    visualDensity: VisualDensity.compact,
                    tooltip: l10n.actionEdit,
                    icon: Icon(
                      Icons.more_vert,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ratio.clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: AppColors.divider.withValues(alpha: 0.5),
                  color: summary.canStudy
                      ? AppColors.accent
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
