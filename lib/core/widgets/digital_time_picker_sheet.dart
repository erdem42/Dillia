import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';

/// Analog kadran içermeyen, 24 saat döngülü çift tambur (`HH  mm`) dijital saat seçici.
Future<String?> showDigitalTimePickerSheet(
  BuildContext context, {
  required String initialHourString,
}) {
  final parts = initialHourString.split(':');
  final initH =
      (parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 20) : 20).clamp(0, 23);
  final initM =
      (parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0).clamp(0, 59);

  final isLight = AppColors.background.computeLuminance() > 0.45;
  final sheetBg = isLight ? AppColors.card : const Color(0xFF13222E);

  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: sheetBg,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _DigitalTimePickerSheet(
      initialHour: initH,
      initialMinute: initM,
      isLight: isLight,
    ),
  );
}

class _DigitalTimePickerSheet extends StatefulWidget {
  const _DigitalTimePickerSheet({
    required this.initialHour,
    required this.initialMinute,
    required this.isLight,
  });

  final int initialHour;
  final int initialMinute;
  final bool isLight;

  @override
  State<_DigitalTimePickerSheet> createState() =>
      _DigitalTimePickerSheetState();
}

class _DigitalTimePickerSheetState extends State<_DigitalTimePickerSheet> {
  static const int _kLoopCenterMultiplier = 200;
  static const double _kItemExtent = 38.0;
  static const double _kWheelHeight = 266.0;

  late int _hour;
  late int _minute;
  late FixedExtentScrollController _hourCtrl;
  late FixedExtentScrollController _minCtrl;

  @override
  void initState() {
    super.initState();
    _hour = widget.initialHour;
    _minute = widget.initialMinute;
    _hourCtrl = FixedExtentScrollController(
      initialItem: (24 * _kLoopCenterMultiplier) + _hour,
    );
    _minCtrl = FixedExtentScrollController(
      initialItem: (60 * _kLoopCenterMultiplier) + _minute,
    );
  }

  @override
  void dispose() {
    _hourCtrl.dispose();
    _minCtrl.dispose();
    super.dispose();
  }

  String get _formatted =>
      '${_hour.toString().padLeft(2, '0')}:${_minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selectionBarColor = widget.isLight
        ? AppColors.accent.withValues(alpha: 0.12)
        : Colors.white.withValues(alpha: 0.11);
    final actionColor = widget.isLight
        ? AppColors.accent
        : const Color(0xFF4DD0E1);

    return SafeArea(
      key: const Key('digital_time_picker_sheet'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Sağ üst aksiyon ("Tamam")
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  key: const Key('digital_time_save_button'),
                  onPressed: () => Navigator.of(context).pop(_formatted),
                  style: TextButton.styleFrom(
                    foregroundColor: actionColor,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: Text(l10n.digitalTimeDoneAction),
                ),
              ],
            ),
            const SizedBox(height: 4),

            // Ortada tek parça seçili satır vurgu çubuğu + yan yana döngüsel saat/dakika çarkları
            SizedBox(
              height: _kWheelHeight,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Ortadaki birleşik yuvarlatılmış seçim çubuğu
                  IgnorePointer(
                    child: Container(
                      height: 44,
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: selectionBarColor,
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                  ),
                  // Üst ve alt kenarları yumuşakça solduran maske + çift tambur
                  ShaderMask(
                    shaderCallback: (rect) => const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.white,
                        Colors.white,
                        Colors.transparent,
                      ],
                      stops: [0.0, 0.22, 0.78, 1.0],
                    ).createShader(rect),
                    blendMode: BlendMode.dstIn,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 72,
                          child: _LoopingNumberWheel(
                            wheelKey: const Key('digital_hour_wheel'),
                            modulo: 24,
                            selectedValue: _hour,
                            controller: _hourCtrl,
                            itemExtent: _kItemExtent,
                            isLight: widget.isLight,
                            onChanged: (v) => setState(() => _hour = v),
                          ),
                        ),
                        const SizedBox(width: 14),
                        SizedBox(
                          width: 72,
                          child: _LoopingNumberWheel(
                            wheelKey: const Key('digital_minute_wheel'),
                            modulo: 60,
                            selectedValue: _minute,
                            controller: _minCtrl,
                            itemExtent: _kItemExtent,
                            isLight: widget.isLight,
                            onChanged: (v) => setState(() => _minute = v),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoopingNumberWheel extends StatelessWidget {
  const _LoopingNumberWheel({
    required this.wheelKey,
    required this.modulo,
    required this.selectedValue,
    required this.controller,
    required this.itemExtent,
    required this.isLight,
    required this.onChanged,
  });

  final Key wheelKey;
  final int modulo;
  final int selectedValue;
  final FixedExtentScrollController controller;
  final double itemExtent;
  final bool isLight;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final selectedTextColor =
        isLight ? AppColors.textPrimary : Colors.white.withValues(alpha: 0.96);
    final unselectedTextColor = isLight
        ? AppColors.textSecondary.withValues(alpha: 0.68)
        : const Color(0xFF90A4B4);

    return ListWheelScrollView.useDelegate(
      key: wheelKey,
      controller: controller,
      itemExtent: itemExtent,
      diameterRatio: 1.35,
      perspective: 0.0036,
      squeeze: 1.06,
      physics: const FixedExtentScrollPhysics(),
      onSelectedItemChanged: (rawIndex) {
        final mod = ((rawIndex % modulo) + modulo) % modulo;
        if (mod != selectedValue) {
          onChanged(mod);
        }
      },
      childDelegate: ListWheelChildBuilderDelegate(
        builder: (context, rawIndex) {
          if (rawIndex < 0) return null;
          final value = rawIndex % modulo;
          final isSelected = value == selectedValue;
          return Center(
            child: Text(
              value.toString().padLeft(2, '0'),
              style: TextStyle(
                fontSize: isSelected ? 23.5 : 18.5,
                fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
                color: isSelected ? selectedTextColor : unselectedTextColor,
                letterSpacing: 0.4,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          );
        },
      ),
    );
  }
}
