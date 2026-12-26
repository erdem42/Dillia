import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';

export '../../core/widgets/dillia_logo.dart'
    show DilliaBrandColors, DilliaBrandLogo, DilliaLogoMark;

class CounterPreferenceRow extends StatelessWidget {
  const CounterPreferenceRow({
    super.key,
    required this.rowKey,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.minusKey,
    required this.plusKey,
    required this.onChanged,
  });

  final Key rowKey;
  final String title;
  final int value;
  final int min;
  final int max;
  final int step;
  final Key minusKey;
  final Key plusKey;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final canDec = value - step >= min;
    final canInc = value + step <= max;

    return Padding(
      key: rowKey,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  button: true,
                  enabled: canDec,
                  label: '$title azalt',
                  child: GestureDetector(
                    key: minusKey,
                    behavior: HitTestBehavior.opaque,
                    onTap: canDec ? () => onChanged(value - step) : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Icon(
                        Icons.remove,
                        size: 16,
                        color: canDec
                            ? AppColors.textPrimary
                            : AppColors.textSecondary.withValues(alpha: 0.35),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 32,
                  child: Text(
                    '$value',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                      color: AppColors.accentLight,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  enabled: canInc,
                  label: '$title artır',
                  child: GestureDetector(
                    key: plusKey,
                    behavior: HitTestBehavior.opaque,
                    onTap: canInc ? () => onChanged(value + step) : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Icon(
                        Icons.add,
                        size: 16,
                        color: canInc
                            ? AppColors.textPrimary
                            : AppColors.textSecondary.withValues(alpha: 0.35),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Daire şeklinde ve tema rengi dolgulu tema seçeneği.
class ThemeCircleOption extends StatelessWidget {
  const ThemeCircleOption({
    super.key,
    required this.preset,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final AppThemePreset preset;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isSystem = preset == AppThemePreset.sistem;
    final palette = AppPalette.forPreset(
      preset,
      platformBrightness: MediaQuery.platformBrightnessOf(context),
    );
    final fillColor = switch (preset) {
      AppThemePreset.koyu => AppPalette.koyu.background,
      AppThemePreset.gece => AppPalette.gece.background,
      AppThemePreset.bordo => AppPalette.bordo.accent,
      AppThemePreset.bej => AppPalette.bej.background,
      AppThemePreset.krem => AppPalette.krem.background,
      AppThemePreset.acik => AppPalette.acik.background,
      AppThemePreset.sistem => palette.accent,
    };
    final checkColor =
        preset.isDark || preset == AppThemePreset.bordo
            ? Colors.white
            : Colors.black87;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? AppColors.accent : AppColors.divider,
                  width: selected ? 2.4 : 1.2,
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSystem ? null : fillColor,
                  gradient: isSystem
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            AppPalette.koyu.background,
                            AppPalette.acik.background,
                          ],
                          stops: const [0.5, 0.5],
                        )
                      : null,
                ),
                child: selected
                    ? Icon(
                        Icons.check_rounded,
                        size: 20,
                        color: isSystem ? AppColors.accent : checkColor,
                      )
                    : (isSystem
                        ? Icon(
                            Icons.brightness_auto_rounded,
                            size: 17,
                            color: AppColors.accent,
                          )
                        : null),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              style: TextStyle(
                color:
                    selected ? AppColors.accentLight : AppColors.textSecondary,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OptionPill extends StatelessWidget {
  const OptionPill({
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
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.accent.withValues(alpha: 0.16)
                : AppColors.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.accent : AppColors.divider,
              width: selected ? 1.7 : 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.accentLight : AppColors.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
          ),
        ),
      ),
    );
  }
}

class FullScreenConfirmPage extends StatelessWidget {
  const FullScreenConfirmPage({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.body,
    required this.primaryKey,
    required this.primaryLabel,
    required this.primaryColor,
    required this.cancelLabel,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String body;
  final Key primaryKey;
  final String primaryLabel;
  final Color primaryColor;
  final String cancelLabel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Center(
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 38, color: iconColor),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 12),
              Text(
                body,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 16,
                  height: 1.45,
                ),
              ),
              const Spacer(),
              FilledButton(
                key: primaryKey,
                style: FilledButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: AppColors.onAccent,
                  overlayColor: Colors.transparent,
                  splashFactory: NoSplash.splashFactory,
                ),
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(primaryLabel),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    overlayColor: Colors.transparent,
                    splashFactory: NoSplash.splashFactory,
                    side: BorderSide(color: AppColors.divider),
                  ),
                  child: Text(cancelLabel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum UnsyncedAction { retry, forceSignOut, cancel }

class UnsyncedSignOutPage extends StatelessWidget {
  const UnsyncedSignOutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Center(
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.warning_amber_rounded,
                    size: 40,
                    color: AppColors.reviewAccent,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                l10n.profileUnsyncedWarningTitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.profileUnsyncedWarningBody,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 16,
                  height: 1.45,
                ),
              ),
              const Spacer(),
              FilledButton(
                key: const Key('retry_unsynced_sign_out_button'),
                onPressed: () =>
                    Navigator.of(context).pop(UnsyncedAction.retry),
                child: Text(l10n.actionRetry),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                child: OutlinedButton(
                  key: const Key('force_unsynced_sign_out_button'),
                  onPressed: () =>
                      Navigator.of(context).pop(UnsyncedAction.forceSignOut),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.wrong,
                    overlayColor: Colors.transparent,
                    splashFactory: NoSplash.splashFactory,
                    side: BorderSide(color: AppColors.wrong),
                  ),
                  child: Text(l10n.profileForceSignOutButton),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                child: OutlinedButton(
                  key: const Key('cancel_unsynced_sign_out_button'),
                  onPressed: () =>
                      Navigator.of(context).pop(UnsyncedAction.cancel),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    overlayColor: Colors.transparent,
                    splashFactory: NoSplash.splashFactory,
                    side: BorderSide(color: AppColors.divider),
                  ),
                  child: Text(l10n.actionCancel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
