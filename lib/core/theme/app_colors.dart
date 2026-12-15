import 'package:flutter/widgets.dart';

/// Çizimdeki renkler. Ekranlar renkleri sadece buradan ve temadan alır.
abstract final class AppColors {
  /// Zemin
  static const Color background = Color(0xFF2B3436);

  /// Kart
  static const Color card = Color(0xFF364143);

  /// Vurgu (dolu düğme, ilerleme çubuğu)
  static const Color accent = Color(0xFF2DD4BF);

  /// Açık vurgu (seçili sekme, başlık, çerçeveli düğme yazısı)
  static const Color accentLight = Color(0xFF5EEAD4);

  /// İkincil yazı
  static const Color textSecondary = Color(0xFFAEBDBA);

  /// Ana yazı (çizimdeki kırık beyaz)
  static const Color textPrimary = Color(0xFFF1F5F4);

  /// Dolu vurgu düğmesinin üstündeki koyu yazı
  static const Color onAccent = Color(0xFF12302C);

  /// İnce çizgi ve kart çerçevesi
  static const Color divider = Color(0xFF4A5759);

  /// Egzersiz geri bildirimi (bölüm 3)
  static const Color correct = Color(0xFF86EFAC);
  static const Color wrong = Color(0xFFF87171);
}
