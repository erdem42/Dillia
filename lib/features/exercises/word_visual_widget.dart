import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../core/content_update/content_updater.dart';
import '../../core/database/content_database.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// Egzersiz ekranlarında ortak kelime görseli kutusu (emoji, renk, sayı,
/// R2'den çıkarılmış sistem görseli veya kendi kelimelerinde yerel görsel dosyası).
/// Soyut kelimede (`gorsel == null`) veya silinmiş yerel dosyada hiçbir şey çizmez.
class WordVisualCard extends ConsumerWidget {
  const WordVisualCard({
    super.key,
    required this.word,
    this.height = 240,
  });

  final ContentWord word;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tip = word.gorselTip;
    final gorsel = word.gorsel;
    if (tip == null || gorsel == null) return const SizedBox.shrink();

    if (tip == 'dosya') {
      final File? file;
      if (p.isAbsolute(gorsel)) {
        file = File(gorsel);
      } else {
        file =
            ref.watch(contentUpdaterProvider)?.resolveVisualFile(gorsel) ??
                File(gorsel);
      }
      if (!file.existsSync() || file.lengthSync() == 0) {
        return const SizedBox.shrink();
      }
      return Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: AppColors.divider.withValues(alpha: 0.55),
          ),
        ),
        padding: const EdgeInsets.all(10),
        alignment: Alignment.center,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.file(
            file,
            width: double.infinity,
            height: double.infinity,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
      );
    }

    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppColors.divider.withValues(alpha: 0.55),
        ),
      ),
      alignment: Alignment.center,
      child: switch (tip) {
        'renk' => Container(
            width: height * 0.56,
            height: height * 0.56,
            decoration: BoxDecoration(
              color: _parseHex(gorsel),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.divider, width: 2),
            ),
          ),
        'yazi' => Text(
            gorsel,
            style: Theme.of(context).textTheme.displayLarge?.copyWith(
                  color: AppColors.accentLight,
                  fontWeight: FontWeight.w800,
                ),
          ),
        _ => Text(
            gorsel,
            style: TextStyle(
              fontSize: height * 0.48,
              fontFamily: AppTheme.emojiFontFamily,
              fontFamilyFallback: AppTheme.emojiFontFallback,
            ),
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
