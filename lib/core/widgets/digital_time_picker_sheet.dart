import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';

/// Analog kadran içermeyen, tamamen 24 saat dijital (`HH:mm`) saat seçici alt sayfası.
Future<String?> showDigitalTimePickerSheet(
  BuildContext context, {
  required String initialHourString,
}) {
  final parts = initialHourString.split(':');
  final initH =
      (parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 20) : 20).clamp(0, 23);
  final initM =
      (parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0).clamp(0, 59);

  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: AppColors.card,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _DigitalTimePickerSheet(
      initialHour: initH,
      initialMinute: initM,
    ),
  );
}

class _DigitalTimePickerSheet extends StatefulWidget {
  const _DigitalTimePickerSheet({
    required this.initialHour,
    required this.initialMinute,
  });

  final int initialHour;
  final int initialMinute;

  @override
  State<_DigitalTimePickerSheet> createState() =>
      _DigitalTimePickerSheetState();
}

class _DigitalTimePickerSheetState extends State<_DigitalTimePickerSheet> {
  late int _hour;
  late int _minute;
  late FixedExtentScrollController _hourCtrl;
  late FixedExtentScrollController _minCtrl;

  @override
  void initState() {
    super.initState();
    _hour = widget.initialHour;
    _minute = widget.initialMinute;
    _hourCtrl = FixedExtentScrollController(initialItem: _hour);
    _minCtrl = FixedExtentScrollController(initialItem: _minute);
  }

  @override
  void dispose() {
    _hourCtrl.dispose();
    _minCtrl.dispose();
    super.dispose();
  }

  String get _formatted =>
      '${_hour.toString().padLeft(2, '0')}:${_minute.toString().padLeft(2, '0')}';

  void _stepHour(int delta) {
    final next = (_hour + delta) % 24;
    final wrapped = next < 0 ? next + 24 : next;
    setState(() => _hour = wrapped);
    if (_hourCtrl.hasClients) {
      _hourCtrl.jumpToItem(wrapped);
    }
  }

  void _stepMinute(int delta) {
    final next = (_minute + delta) % 60;
    final wrapped = next < 0 ? next + 60 : next;
    setState(() => _minute = wrapped);
    if (_minCtrl.hasClients) {
      _minCtrl.jumpToItem(wrapped);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return SafeArea(
      key: const Key('digital_time_picker_sheet'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.digitalTimePickerTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            // Büyük dijital 24 saat göstergesi
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.accent.withValues(alpha: 0.45),
                  width: 1.4,
                ),
              ),
              child: Text(
                _formatted,
                key: const Key('digital_time_preview_text'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 3,
                  color: AppColors.accentLight,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Dijital tambur + hızlı artırma/azaltma düğmeleri (analog saat yok)
            Row(
              children: [
                Expanded(
                  child: _DigitalColumnPicker(
                    label: l10n.digitalTimeHourLabel,
                    itemCount: 24,
                    selectedValue: _hour,
                    controller: _hourCtrl,
                    minusKey: const Key('digital_hour_minus'),
                    plusKey: const Key('digital_hour_plus'),
                    onChanged: (v) => setState(() => _hour = v),
                    onMinus: () => _stepHour(-1),
                    onPlus: () => _stepHour(1),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    ':',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                Expanded(
                  child: _DigitalColumnPicker(
                    label: l10n.digitalTimeMinuteLabel,
                    itemCount: 60,
                    selectedValue: _minute,
                    controller: _minCtrl,
                    minusKey: const Key('digital_minute_minus'),
                    plusKey: const Key('digital_minute_plus'),
                    onChanged: (v) => setState(() => _minute = v),
                    onMinus: () => _stepMinute(-5),
                    onPlus: () => _stepMinute(5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: OutlinedButton(
                      key: const Key('digital_time_cancel_button'),
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(l10n.actionCancel),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: FilledButton(
                      key: const Key('digital_time_save_button'),
                      onPressed: () => Navigator.of(context).pop(_formatted),
                      child: Text(l10n.actionSave),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DigitalColumnPicker extends StatelessWidget {
  const _DigitalColumnPicker({
    required this.label,
    required this.itemCount,
    required this.selectedValue,
    required this.controller,
    required this.minusKey,
    required this.plusKey,
    required this.onChanged,
    required this.onMinus,
    required this.onPlus,
  });

  final String label;
  final int itemCount;
  final int selectedValue;
  final FixedExtentScrollController controller;
  final Key minusKey;
  final Key plusKey;
  final ValueChanged<int> onChanged;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                key: minusKey,
                visualDensity: VisualDensity.compact,
                onPressed: onMinus,
                icon: Icon(Icons.remove, size: 18, color: AppColors.textSecondary),
              ),
              Expanded(
                child: SizedBox(
                  height: 112,
                  child: ListWheelScrollView.useDelegate(
                    controller: controller,
                    itemExtent: 38,
                    physics: const FixedExtentScrollPhysics(),
                    onSelectedItemChanged: onChanged,
                    childDelegate: ListWheelChildBuilderDelegate(
                      childCount: itemCount,
                      builder: (context, index) {
                        final isSelected = index == selectedValue;
                        return Center(
                          child: Text(
                            index.toString().padLeft(2, '0'),
                            style: TextStyle(
                              fontSize: isSelected ? 22 : 16,
                              fontWeight: isSelected
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: isSelected
                                  ? AppColors.accentLight
                                  : AppColors.textSecondary.withValues(alpha: 0.6),
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              IconButton(
                key: plusKey,
                visualDensity: VisualDensity.compact,
                onPressed: onPlus,
                icon: Icon(Icons.add, size: 18, color: AppColors.textSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
