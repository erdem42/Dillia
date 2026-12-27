import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_environment.dart';
import '../../core/platform/system_settings_launcher.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';

enum LegalDocumentType {
  privacyPolicy,
  termsOfUse,
  kvkkNotice,
}

/// Çevrimdışı da her zaman okunabilen, aynı zamanda canlı web sürümüne
/// dış bağlantı sunan Gizlilik Politikası, Kullanım Koşulları ve KVKK ekranı.
class LegalDocumentScreen extends ConsumerWidget {
  const LegalDocumentScreen({
    super.key,
    required this.type,
  });

  final LegalDocumentType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final env = ref.watch(appEnvironmentProvider);

    final (title, webUrl, sections) = switch (type) {
      LegalDocumentType.privacyPolicy => (
          l10n.legalPrivacyPolicyTitle,
          env.privacyPolicyUrl,
          _privacySections(env),
        ),
      LegalDocumentType.termsOfUse => (
          l10n.legalTermsOfUseTitle,
          env.termsOfUseUrl,
          _termsSections(env),
        ),
      LegalDocumentType.kvkkNotice => (
          l10n.legalKvkkTitle,
          env.privacyPolicyUrl,
          _kvkkSections(env),
        ),
    };

    return Scaffold(
      key: Key('screen_legal_${type.name}'),
      appBar: AppBar(
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            key: const Key('legal_open_web_button'),
            tooltip: l10n.legalOpenWebVersion,
            onPressed: () => SystemSettingsLauncher.openExternalUrl(webUrl),
            icon: const Icon(Icons.open_in_new_rounded, size: 20),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          itemCount: sections.length,
          separatorBuilder: (_, _) => const SizedBox(height: 16),
          itemBuilder: (context, index) {
            final section = sections[index];
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      section.$1,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      section.$2,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  static List<(String, String)> _privacySections(AppEnvironment env) => [
        (
          '1. Çevrimdışı Öncelikli Veri İşleme',
          'Dillia çevrimdışı öncelikli (offline-first) çalışır. Hesap oluşturmadan kullandığında öğrenme ilerlemen, kendi eklediğin kelimeler, ses kayıtların ve görsellerin yalnızca telefonunun yerel depolama alanında saklanır.',
        ),
        (
          '2. Hesap ve Bulut Yedeği',
          'İsteğe bağlı olarak Google hesabınla giriş yaptığında hesap kimliğin (Firebase UID), kelime tekrar olayların, kendi kelime metinlerin ve uygulama tercihlerin cihaz değişiminde kaybolmaması için Google Firebase Firestore üzerinde kendi hesabına özel alanda saklanır. Kendi çektiğin fotoğraflar ve kendi ses kayıtların buluta yüklenmez.',
        ),
        (
          '3. Mikrofon ve Konuşma Tanıma',
          'Mikrofon yalnızca sen "Söyle" telaffuz alıştırmasını başlattığında veya kendi kelimene kısa ses kaydı eklediğinde kullanılır. Telaffuz tanıma, işletim sisteminin konuşma tanıma servisini kullanır.',
        ),
        (
          '4. Abonelik ve Ödüllü Reklamlar',
          'Abonelik doğrulaması RevenueCat ve ilgili uygulama mağazası (Google Play / App Store) üzerinden yürütülür; ödeme kartı bilgilerin Dillia tarafından görülmez veya saklanmaz. Ücretsiz planda ödüllü reklam gösterimi için Google AdMob ve Google UMP onay yönetimi kullanılır.',
        ),
        (
          '5. Hata İzleme ve Anonim Analitik',
          'Uygulama kararlılığını ve öğrenme deneyimini iyileştirmek amacıyla beklenmeyen teknik hatalar Firebase Crashlytics, anonim kullanım istatistikleri ise Firebase Analytics üzerinden kullanıcı kimliği eşlenmeden izlenir; kendi kelime metinlerin ve e-posta adresin hata veya analitik kayıtlarına dahil edilmez.',
        ),
        (
          '6. Hesap ve Veri Silme Hakkı',
          'Profil > Hesabı sil adımıyla buluttaki tüm verilerini, Firebase hesabını ve cihazdaki veritabanını kalıcı olarak silebilirsin. Uygulamaya erişimin yoksa ${env.accountDeletionWebUrl} adresinden veya ${env.supportEmail} üzerinden silme talebinde bulunabilirsin.',
        ),
      ];

  static List<(String, String)> _termsSections(AppEnvironment env) => [
        (
          '1. Hizmetin Kapsamı',
          'Dillia, aralıklı tekrar (FSRS) ve etkileşimli alıştırmalarla kişisel İngilizce kelime öğrenimi sunan bir eğitim uygulamasıdır.',
        ),
        (
          '2. Ücretsiz Plan ve Dillia Premium',
          'Ücretsiz planda günlük belirli sayıda yeni kelime öğrenme hakkı ve tekrar erişimi sunulur. Dillia Premium aboneliği aylık veya yıllık dönemlerle sunulur; cari dönem bitiminden en az 24 saat önce mağaza abonelik ayarlarından iptal edilmediği sürece otomatik olarak yenilenir.',
        ),
        (
          '3. İptal ve Geri Ödeme',
          'Abonelik yönetimi, iptal ve iade talepleri satın alımın yapıldığı mağaza (Google Play veya Apple App Store) kurallarına tabidir. Uygulama hesabını silmek mağaza aboneliğini otomatik iptal etmez; aboneliğini mağaza hesabından ayrıca iptal etmen gerekir.',
        ),
        (
          '4. Kullanıcı İçeriği ve Fikri Mülkiyet',
          'Kendi eklediğin kelime listeleri yalnızca senin kişisel kullanımın içindir ve diğer kullanıcılarla paylaşılmaz. Uygulamanın yazılımı, tasarımı ve sistem kelime içerikleri telif haklarıyla korunmaktadır.',
        ),
        (
          '5. İletişim',
          'Destek ve soruların için ${env.supportEmail} adresinden bize ulaşabilirsin.',
        ),
      ];

  static List<(String, String)> _kvkkSections(AppEnvironment env) => [
        (
          '1. Veri Sorumlusu ve Amaç',
          '6698 sayılı Kişisel Verilerin Korunması Kanunu (KVKK) kapsamında kişisel verilerin; öğrenme ilerlemenin cihazlar arasında eşitlenmesi, abonelik haklarının doğrulanması ve uygulama güvenliğinin sağlanması amaçlarıyla sınırlı olarak işlenir.',
        ),
        (
          '2. İşlenen Veri Kategorileri',
          '• Kimlik / İletişim (yalnızca Google ile giriş yapılırsa): Firebase kullanıcı kimliği, Google profil adı ve e-posta (yalnızca profil ekranında gösterim için).\n'
              '• Kullanım Verisi: Kelime tekrar olayları, kendi kelime listesi metinleri ve uygulama tercihleri.\n'
              '• Cihaz / Hata ve Kullanım Özeti: Cihaz üzerinde üretilen rastgele eşitleme kimliği (UUID), anonim ekran/oturum istatistikleri ve anonim çökme kayıtları.',
        ),
        (
          '3. Hukuki Sebep ve Aktarım',
          'Verilerin, sözleşmenin kurulması ve ifası (KVKK m.5/2-c) ile açık rızana (bulut yedekleme ve kişiselleştirilmiş reklam onayı) dayanarak Google Firebase, RevenueCat ve Google AdMob altyapı sağlayıcılarıyla güvenlik önlemleri altında işlenir.',
        ),
        (
          '4. KVKK Madde 11 Kapsamındaki Hakların',
          'Verilerinin işlenip işlenmediğini öğrenme, düzeltilmesini veya silinmesini isteme haklarına sahipsin. Uygulama içinden "İlerlemeyi sil" veya "Hesabı sil" seçeneklerini kullanabilir ya da ${env.supportEmail} adresine başvurabilirsin.',
        ),
      ];
}

Future<void> openLegalDocument(
  BuildContext context,
  LegalDocumentType type,
) async {
  await Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => LegalDocumentScreen(type: type),
    ),
  );
}
