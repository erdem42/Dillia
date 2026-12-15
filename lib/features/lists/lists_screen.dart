import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/database_providers.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/screen_title.dart';
import '../../l10n/app_localizations.dart';

/// Listeler sekmesi (P12, çizim: sayfa 4 & 29).
class ListsScreen extends ConsumerWidget {
  const ListsScreen({super.key});

  Future<void> _showCreateListDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final ctrl = TextEditingController();
    final created = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        title: const Text('Yeni liste'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('new_list_name_input'),
              controller: ctrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Liste adı'),
            ),
            const SizedBox(height: 10),
            const Text(
              'Çalış düğmesi listede en az 5 kelime olunca açılır.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            key: const Key('new_list_create_button'),
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );

    if (created != null && created.trim().isNotEmpty) {
      await ref.read(userWordsRepositoryProvider).createList(created);
      ref.invalidate(userListSummariesProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final listsAsync = ref.watch(userListSummariesProvider);
    final stats = ref.watch(homeDashboardStatsProvider).asData?.value;
    final totalSystem = ref.watch(contentWordCountProvider).asData?.value ?? 100;

    return SafeArea(
      key: const Key('screen_lists'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ScreenTitle(
              l10n.listsTitle,
              trailing: OutlinedButton(
                key: const Key('new_list_button'),
                onPressed: () => _showCreateListDialog(context, ref),
                style: OutlinedButton.styleFrom(
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                ),
                child: const Text('+ Yeni liste'),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: listsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => const SizedBox.shrink(),
                data: (lists) => ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    Card(
                      child: ListTile(
                        title: const Text(
                          'Sistem kelimeleri',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${stats?.learnedSystemCount ?? 0} / $totalSystem öğrenildi',
                          style: const TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (lists.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.format_list_bulleted,
                                size: 42,
                                color: AppColors.accentLight,
                              ),
                              const SizedBox(height: 14),
                              const Text(
                                'Henüz listen yok',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Kendi kelimelerinle liste yap. 5 kelimeden sonra çalışabilirsin.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.textSecondary),
                              ),
                              const SizedBox(height: 18),
                              FilledButton(
                                onPressed: () =>
                                    _showCreateListDialog(context, ref),
                                child: const Text('İlk listeni oluştur'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      for (final summary in lists) ...[
                        _UserListCard(summary: summary),
                        const SizedBox(height: 10),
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
  const _UserListCard({required this.summary});

  final UserListSummary summary;

  @override
  Widget build(BuildContext context) {
    final subtitle = summary.canStudy
        ? '${summary.learnedWords} / ${summary.totalWords} öğrenildi'
        : '${summary.totalWords} / 5 · çalışmak için ${summary.missingForStudy} kelime daha ekle';

    return Card(
      child: ListTile(
        title: Text(
          summary.list.ad,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        trailing: const Icon(
          Icons.chevron_right,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}
