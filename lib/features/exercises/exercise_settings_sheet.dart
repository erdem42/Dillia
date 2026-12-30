import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../profile/profile_screen.dart';
import '../profile/profile_widgets.dart';

/// Egzersiz ve kart ekranlarının üst çubuğunda gösterilen ortak Ayarlar ikonu.
class ExerciseSettingsIconButton extends StatelessWidget {
  const ExerciseSettingsIconButton({
    super.key = const Key('exercise_settings_button'),
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return IconButton(
      tooltip: l10n.exerciseSettingsTooltip,
      onPressed: () => showExerciseSettingsSheet(context),
      icon: Icon(
        Icons.settings_outlined,
        size: 21,
        color: AppColors.textSecondary,
      ),
    );
  }
}

/// Aktif egzersizi veya oturum durumunu kaybetmeden ses, tema ve oturum tercihlerini
/// değiştirmeye ya da tüm ayarlar ekranına (`ProfileScreen`) geçmeye izin veren alt sayfa.
Future<void> showExerciseSettingsSheet(BuildContext context) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => const _ExerciseSettingsSheet(),
  );
}

class _ExerciseSettingsSheet extends ConsumerWidget {
  const _ExerciseSettingsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final config = ref.watch(appConfigProvider);
    final soundEnabled =
        ref.watch(soundEnabledProvider).asData?.value ?? true;
    final currentPreset =
        ref.watch(themePresetProvider).asData?.value ?? AppColors.currentPreset;
    final preferredNewWords =
        ref.watch(preferredNewWordsCountProvider).asData?.value ??
            config.kelimeSecimOnerilen;
    final preferredReviewWords =
        ref.watch(preferredReviewWordsCountProvider).asData?.value ?? 10;

    return SafeArea(
      key: const Key('exercise_settings_sheet'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.tune_rounded,
                  size: 21,
                  color: AppColors.accentLight,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.exerciseSettingsTitle,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('exercise_settings_close_button'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.close_rounded,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Material(
              color: AppColors.background,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: AppColors.divider),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    key: const Key('exercise_settings_sound_switch'),
                    title: Text(
                      l10n.profileSettingSound,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    activeTrackColor: AppColors.accent,
                    activeThumbColor: AppColors.onAccent,
                    value: soundEnabled,
                    onChanged: (v) async {
                      await ref
                          .read(settingsRepositoryProvider)
                          .setSoundEnabled(v);
                    },
                  ),
                  Divider(height: 1, color: AppColors.divider),
                  CounterPreferenceRow(
                    rowKey: const Key('exercise_pref_new_words_row'),
                    title: l10n.profilePreferredNewWordsTitle,
                    value: preferredNewWords,
                    min: config.kelimeSecimMin,
                    max: config.kelimeSecimMax,
                    step: 1,
                    minusKey: const Key('exercise_new_words_minus'),
                    plusKey: const Key('exercise_new_words_plus'),
                    onChanged: (v) => ref
                        .read(settingsRepositoryProvider)
                        .setPreferredNewWordsCount(v),
                  ),
                  Divider(height: 1, color: AppColors.divider),
                  CounterPreferenceRow(
                    rowKey: const Key('exercise_pref_review_words_row'),
                    title: l10n.profilePreferredReviewWordsTitle,
                    value: preferredReviewWords,
                    min: 5,
                    max: 50,
                    step: 5,
                    minusKey: const Key('exercise_review_words_minus'),
                    plusKey: const Key('exercise_review_words_plus'),
                    onChanged: (v) => ref
                        .read(settingsRepositoryProvider)
                        .setPreferredReviewWordsCount(v),
                  ),
                  Divider(height: 1, color: AppColors.divider),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.profileSettingTheme,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 14,
                          runSpacing: 10,
                          children: [
                            for (final (preset, label) in [
                              (AppThemePreset.sistem, l10n.themeSystemName),
                              (AppThemePreset.koyu, l10n.themeDarkName),
                              (AppThemePreset.gece, l10n.themeMidnightName),
                              (AppThemePreset.bej, l10n.themeBeigeName),
                              (AppThemePreset.acik, l10n.themeLightName),
                            ])
                              ThemeCircleOption(
                                key: Key('exercise_theme_chip_${preset.id}'),
                                preset: preset,
                                label: label,
                                selected: currentPreset == preset,
                                onTap: () async {
                                  AppColors.applyPreset(preset);
                                  await ref
                                      .read(settingsRepositoryProvider)
                                      .setThemePreset(preset);
                                },
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              key: const Key('exercise_open_full_settings_button'),
              onPressed: () {
                final nav = Navigator.of(context);
                nav.pop();
                nav.push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProfileScreen(),
                  ),
                );
              },
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: Text(l10n.exerciseOpenFullSettings),
            ),
          ],
        ),
      ),
    );
  }
}
