import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/quota/debug_premium_override.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../first_learning/first_learning_session_screen.dart';
import 'flashcard_screen.dart';
import 'word_selection_controller.dart';

/// Kelime seçme ekranı (spec bölüm 3, çizim: Kelime seçme + hak bitti).
///
/// - Arama yok.
/// - Kayan liste; her kelime kendi dikdörtgeninde solda Biliyorum, sağda Öğren.
/// - Düğme sadece basınca renklenir (Öğren turkuaz, Biliyorum yeşil).
/// - Öğren basılınca flash kart açılır, Biliyorum atlar.
/// - Sayaç: "kalan hak − kuyruktaki kelime"; hak bitince Öğren pasif olur.
class WordSelectionScreen extends ConsumerWidget {
  const WordSelectionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final wordsAsync = ref.watch(contentWordsProvider);
    final quotaAsync = ref.watch(dailyQuotaProvider);
    final config = ref.watch(appConfigProvider);
    final isPremium = ref.watch(isPremiumProvider);
    final selection = ref.watch(wordSelectionProvider);

    final baseRemaining =
        quotaAsync.asData?.value.remaining ?? config.gunlukYeniKelimeHakki;
    final remaining = selection.remainingAfterQueue(
      baseRemaining,
      isPremium: isPremium,
    );
    final quotaExhausted = !isPremium && remaining <= 0;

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
                        ? () =>
                            ref.read(wordSelectionProvider.notifier).undoLast()
                        : null,
                    icon: const Icon(Icons.undo, size: 20),
                    label: Text(l10n.wordSelectionUndo),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textPrimary,
                      disabledForegroundColor:
                          AppColors.textSecondary.withValues(alpha: 0.4),
                    ),
                  ),
                  const Spacer(),
                  OutlinedButton(
                    key: const Key('word_selection_done_button'),
                    onPressed: () async {
                      final words = wordsAsync.asData?.value;
                      if (selection.queuedCount > 0 && words != null) {
                        await launchFirstLearningSession(
                          context: context,
                          ref: ref,
                          groupWordIds: selection.queuedWordIds,
                          allWords: words,
                        );
                        if (context.mounted) Navigator.of(context).pop();
                      } else {
                        Navigator.of(context).pop();
                      }
                    },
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
                child: wordsAsync.when(
                  data: (words) => ListView.separated(
                    key: const Key('word_selection_list'),
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: words.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final word = words[index];
                      final choice = selection.choiceFor(word.id);
                      final canLearn =
                          choice == WordChoice.learn || !quotaExhausted;

                      return _WordSelectionTile(
                        word: word,
                        choice: choice,
                        learnEnabled: canLearn,
                        knowLabel: l10n.wordSelectionKnow,
                        learnLabel: l10n.wordSelectionLearn,
                        onKnow: () => ref
                            .read(wordSelectionProvider.notifier)
                            .markKnown(word.id),
                        onLearn: canLearn
                            ? () {
                                final ok = ref
                                    .read(wordSelectionProvider.notifier)
                                    .markLearn(
                                      word.id,
                                      baseRemainingQuota: baseRemaining,
                                      isPremium: isPremium,
                                    );
                                if (ok) {
                                  Navigator.of(context).push(
                                    PageRouteBuilder<void>(
                                      transitionDuration: ref
                                          .read(appConfigProvider)
                                          .soruGecis,
                                      reverseTransitionDuration: ref
                                          .read(appConfigProvider)
                                          .soruGecis,
                                      pageBuilder: (_, _, _) => FlashcardScreen(
                                        word: word,
                                        words: words,
                                        initialIndex: index,
                                      ),
                                      transitionsBuilder:
                                          (_, anim, _, child) => SlideTransition(
                                        position: Tween<Offset>(
                                          begin: const Offset(1, 0),
                                          end: Offset.zero,
                                        ).animate(
                                          CurvedAnimation(
                                            parent: anim,
                                            curve: Curves.easeOutCubic,
                                          ),
                                        ),
                                        child: child,
                                      ),
                                    ),
                                  );
                                }
                              }
                            : null,
                      );
                    },
                  ),
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => const SizedBox.shrink(),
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
    required this.knowLabel,
    required this.learnLabel,
    required this.onKnow,
    required this.onLearn,
  });

  final ContentWord word;
  final WordChoice? choice;
  final bool learnEnabled;
  final String knowLabel;
  final String learnLabel;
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

    return DecoratedBox(
      key: Key('word_tile_${word.id}'),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                word.en,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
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
