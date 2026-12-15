import 'package:material_ui/material_ui.dart';

import '../../core/database/content_database.dart';
import '../../core/theme/app_colors.dart';

/// Egzersiz ekranlarında ortak kelime görseli kutusu (emoji, renk veya sayı).
/// Soyut kelimede (`gorsel == null`) hiçbir şey çizmez.
class WordVisualCard extends StatelessWidget {
  const WordVisualCard({
    super.key,
    required this.word,
    this.height = 160,
  });

  final ContentWord word;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tip = word.gorselTip;
    final gorsel = word.gorsel;
    if (tip == null || gorsel == null) return const SizedBox.shrink();

    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
      ),
      alignment: Alignment.center,
      child: switch (tip) {
        'renk' => Container(
            width: height * 0.56,
            height: height * 0.56,
            decoration: BoxDecoration(
              color: _parseHex(gorsel),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.divider, width: 2),
            ),
          ),
        'yazi' => Text(
            gorsel,
            style: Theme.of(context).textTheme.displayMedium?.copyWith(
                  color: AppColors.accentLight,
                  fontWeight: FontWeight.w800,
                ),
          ),
        _ => Text(
            gorsel,
            style: TextStyle(fontSize: height * 0.45),
          ),
      },
    );
  }

  static Color _parseHex(String hex) {
    final cleaned = hex.replaceFirst('#', '');
    final value = int.tryParse('FF$cleaned', radix: 16);
    return value != null ? Color(value) : AppColors.accent;
  }
}
