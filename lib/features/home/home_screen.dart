import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../exercises/exercise_playground_screen.dart';
import '../profile/profile_screen.dart';
import '../word_selection/word_selection_screen.dart';

/// Ana sayfa. Ekran veritabanına doğrudan erişmez; Riverpod sağlayıcıları
/// üzerinden repository verilerini okur.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final wordCountAsync = ref.watch(contentWordCountProvider);
    final quotaAsync = ref.watch(dailyQuotaProvider);
    final config = ref.watch(appConfigProvider);

    final quotaText = quotaAsync.when(
      data: (q) => q.isPremium
          ? l10n.quotaUnlimited
          : l10n.quotaBadge(q.remaining, q.totalAllowance),
      loading: () => l10n.quotaBadge(
        config.gunlukYeniKelimeHakki,
        config.gunlukYeniKelimeHakki,
      ),
      error: (_, _) => l10n.quotaBadge(
        config.gunlukYeniKelimeHakki,
        config.gunlukYeniKelimeHakki,
      ),
    );

    return SafeArea(
      key: const Key('screen_home'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.systemWordsTitle,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    Text(
                      key: const Key('content_word_count'),
                      wordCountAsync.when(
                        data: (count) => l10n.systemWordsCount(count),
                        loading: () => '—',
                        error: (_, _) => '—',
                      ),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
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
                            l10n.newWordsSectionTitle,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          quotaText,
                          key: const Key('home_quota_badge'),
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.systemWordsRowTitle,
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        FilledButton(
                          key: const Key('home_start_selection_button'),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const WordSelectionScreen(),
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(112, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                          ),
                          child: Text(l10n.actionStart),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (kDebugMode) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                key: const Key('home_playground_button'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ExercisePlaygroundScreen(),
                  ),
                ),
                child: Text(l10n.exercisePlaygroundOpen),
              ),
            ],
          ],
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
        shape: const CircleBorder(
          side: BorderSide(color: AppColors.divider),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('profile_button'),
          onTap: onPressed,
          child: const SizedBox(
            width: 48,
            height: 48,
            child: Icon(Icons.person_outline, color: AppColors.textPrimary),
          ),
        ),
      ),
    );
  }
}
