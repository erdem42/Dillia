import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/quota/debug_premium_override.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../monetization/premium_screen.dart';
import '../onboarding/onboarding_flow_screen.dart';

/// Profil ve ayarlar (P15, çizim: sayfa 16 & 46).
/// Kural: Ayarlardan açılan bir premium test anahtarı yoktur (bölüm 16).
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _soundEnabled = true;
  bool _reminderEnabled = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isPremium = ref.watch(isPremiumProvider);

    return Scaffold(
      key: const Key('screen_profile'),
      appBar: AppBar(
        title: Text(
          l10n.profileTitle,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Hesap yok',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'İlerlemen sadece bu telefonda. Hesap açarsan yedeklenir.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => OnboardingFlowScreen(
                              onComplete: () => Navigator.of(context).pop(),
                            ),
                          ),
                        ),
                        child: const Text('Hesap oluştur'),
                      ),
                      const SizedBox(width: 12),
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => OnboardingFlowScreen(
                              onComplete: () => Navigator.of(context).pop(),
                            ),
                          ),
                        ),
                        child: const Text(
                          'Zaten hesabım var',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Premium',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          isPremium ? 'Premium' : 'Ücretsiz plan',
                          style: const TextStyle(
                            color: Color(0xFFEAB308),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Sınırsız yeni kelime, kendi kelimelerinde sınır yok.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PremiumScreen(
                          onPurchase: ({required annual}) async {},
                          onRestore: () async {},
                        ),
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(150, 44),
                    ),
                    child: const Text("Premium'a geç"),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Ses'),
                  value: _soundEnabled,
                  onChanged: (v) => setState(() => _soundEnabled = v),
                ),
                const Divider(height: 1, color: AppColors.divider),
                SwitchListTile(
                  title: const Text('Günlük hatırlatma'),
                  value: _reminderEnabled,
                  onChanged: (v) => setState(() => _reminderEnabled = v),
                ),
                const Divider(height: 1, color: AppColors.divider),
                const SwitchListTile(
                  title: Text('Koyu tema'),
                  value: true,
                  onChanged: null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
