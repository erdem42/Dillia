import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/user_database.dart';
import '../../core/learning/word_state.dart';
import '../../core/theme/app_colors.dart';
import '../word_selection/pronunciation_player.dart';

/// Kelime detayı ekranı (çizim: ekran çizimleri MVP, sayfa 27).
/// - Üst kart: İngilizce, Türkçe, basamak hapı.
/// - Görsel kartı: kesikli/ince çerçeveli "Görsel ekle".
/// - Ses kartı: yan yana "Kendi sesim (Kısa kayıt)" ve "Telefon sesi (Cihaza göre)".
/// - Altında bilgilendirme satırı.
class WordDetailScreen extends ConsumerWidget {
  const WordDetailScreen({
    super.key,
    required this.word,
    required this.stage,
  });

  final UserWordRow word;
  final WordStage stage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stageLabel = switch (stage) {
      WordStage.yeni => 'Yeni',
      WordStage.pekisiyor => 'Pekişiyor',
      WordStage.oturmus => 'Oturmuş',
    };

    return Scaffold(
      key: const Key('screen_word_detail'),
      appBar: AppBar(
        title: const Text(
          'Kelime',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          // Üst kelime kartı
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
              child: Column(
                children: [
                  Text(
                    word.en,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    word.tr,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      stageLabel,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Görsel kartı
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Görsel',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  Material(
                    color: AppColors.background,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: AppColors.accentLight.withValues(alpha: 0.65),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: const Key('word_detail_add_image'),
                      onTap: () {},
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.photo_camera_outlined,
                              color: AppColors.accentLight,
                              size: 20,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Görsel ekle',
                              style: TextStyle(
                                color: AppColors.accentLight,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Ses kartı (yan yana 2 kutu: Kendi sesim & Telefon sesi)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Ses',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _AudioOptionBox(
                          key: const Key('word_detail_record_audio'),
                          icon: Icons.mic_none,
                          title: 'Kendi sesim',
                          subtitle: 'Kısa kayıt',
                          onTap: () {},
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _AudioOptionBox(
                          key: const Key('word_detail_tts_audio'),
                          icon: Icons.volume_up_outlined,
                          title: 'Telefon sesi',
                          subtitle: 'Cihaza göre',
                          onTap: () => ref
                              .read(pronunciationPlayerProvider)
                              .speakEnglish(word.en),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Görsel ve ses eklersen daha çok egzersiz açılır.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _AudioOptionBox extends StatelessWidget {
  const _AudioOptionBox({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
          child: Column(
            children: [
              Icon(icon, color: AppColors.accentLight, size: 24),
              const SizedBox(height: 10),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
