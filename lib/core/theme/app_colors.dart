import 'package:flutter/widgets.dart';

/// Uygulamada seçilebilen 7 tema: Sistem, Koyu, Gece, Bordo, Bej, Krem, Açık.
enum AppThemePreset {
  sistem('sistem', isDark: true),
  koyu('koyu', isDark: true),
  gece('gece', isDark: true),
  bordo('bordo', isDark: true),
  bej('bej', isDark: false),
  krem('krem', isDark: false),
  acik('acik', isDark: false);

  const AppThemePreset(this.id, {required this.isDark});

  final String id;
  final bool isDark;

  AppThemePreset resolveForBrightness(Brightness platformBrightness) {
    if (this != AppThemePreset.sistem) return this;
    return platformBrightness == Brightness.dark
        ? AppThemePreset.koyu
        : AppThemePreset.acik;
  }

  static AppThemePreset fromId(String? raw) {
    if (raw == 'orman') return AppThemePreset.bordo;
    for (final preset in AppThemePreset.values) {
      if (preset.id == raw) return preset;
    }
    return AppThemePreset.koyu;
  }
}

/// Bir temanın tüm renk paleti.
class AppPalette {
  const AppPalette({
    required this.background,
    required this.card,
    required this.accent,
    required this.accentLight,
    required this.textSecondary,
    required this.textPrimary,
    required this.onAccent,
    required this.divider,
    required this.correct,
    required this.wrong,
    required this.reviewAccent,
    required this.reviewSurface,
    required this.newWordsSurface,
  });

  final Color background;
  final Color card;
  final Color accent;
  final Color accentLight;
  final Color textSecondary;
  final Color textPrimary;
  final Color onAccent;
  final Color divider;
  final Color correct;
  final Color wrong;

  /// Ana sayfadaki Tekrar kartını Yeni kelimeler kartından ayıran vurgu rengi.
  final Color reviewAccent;
  final Color reviewSurface;
  final Color newWordsSurface;

  /// Varsayılan Koyu tema (spec renkleri).
  static const AppPalette koyu = AppPalette(
    background: Color(0xFF2B3436),
    card: Color(0xFF364143),
    accent: Color(0xFF2DD4BF),
    accentLight: Color(0xFF5EEAD4),
    textSecondary: Color(0xFFAEBDBA),
    textPrimary: Color(0xFFF1F5F4),
    onAccent: Color(0xFF12302C),
    divider: Color(0xFF4A5759),
    correct: Color(0xFF86EFAC),
    wrong: Color(0xFFF87171),
    reviewAccent: Color(0xFFFBBF24),
    reviewSurface: Color(0xFF3D3930),
    newWordsSurface: Color(0xFF2F4040),
  );

  /// Derin lacivert Gece teması.
  static const AppPalette gece = AppPalette(
    background: Color(0xFF111827),
    card: Color(0xFF1E293B),
    accent: Color(0xFF38BDF8),
    accentLight: Color(0xFF7DD3FC),
    textSecondary: Color(0xFF94A3B8),
    textPrimary: Color(0xFFF8FAFC),
    onAccent: Color(0xFF082F49),
    divider: Color(0xFF334155),
    correct: Color(0xFF4ADE80),
    wrong: Color(0xFFFB7185),
    reviewAccent: Color(0xFFFBBF24),
    reviewSurface: Color(0xFF292524),
    newWordsSurface: Color(0xFF17283C),
  );

  /// Zengin koyu Bordo teması.
  static const AppPalette bordo = AppPalette(
    background: Color(0xFF231217),
    card: Color(0xFF331B22),
    accent: Color(0xFFF43F5E),
    accentLight: Color(0xFFFB7185),
    textSecondary: Color(0xFFCFAAB3),
    textPrimary: Color(0xFFFFF1F2),
    onAccent: Color(0xFF28060D),
    divider: Color(0xFF4C2933),
    correct: Color(0xFF86EFAC),
    wrong: Color(0xFFFCA5A5),
    reviewAccent: Color(0xFFFBBF24),
    reviewSurface: Color(0xFF382722),
    newWordsSurface: Color(0xFF3B1D27),
  );

  /// Ferah Açık tema.
  static const AppPalette acik = AppPalette(
    background: Color(0xFFF2F6F6),
    card: Color(0xFFFFFFFF),
    accent: Color(0xFF0D9488),
    accentLight: Color(0xFF0F766E),
    textSecondary: Color(0xFF536866),
    textPrimary: Color(0xFF122322),
    onAccent: Color(0xFFFFFFFF),
    divider: Color(0xFFD5E1DF),
    correct: Color(0xFF16A34A),
    wrong: Color(0xFFDC2626),
    reviewAccent: Color(0xFFD97706),
    reviewSurface: Color(0xFFFFFBEB),
    newWordsSurface: Color(0xFFF0FDFA),
  );

  /// Sıcak göz yormayan Krem (açık) tema.
  static const AppPalette krem = AppPalette(
    background: Color(0xFFF7F2E7),
    card: Color(0xFFFFFDF8),
    accent: Color(0xFF0F766E),
    accentLight: Color(0xFF115E59),
    textSecondary: Color(0xFF6B6255),
    textPrimary: Color(0xFF24201A),
    onAccent: Color(0xFFFFFFFF),
    divider: Color(0xFFE3DBC8),
    correct: Color(0xFF15803D),
    wrong: Color(0xFFDC2626),
    reviewAccent: Color(0xFFC2410C),
    reviewSurface: Color(0xFFFFF7ED),
    newWordsSurface: Color(0xFFECFDF5),
  );

  /// Doğal ve yumuşak Bej tema.
  static const AppPalette bej = AppPalette(
    background: Color(0xFFEFE6D5),
    card: Color(0xFFFBF6EC),
    accent: Color(0xFF9A5B25),
    accentLight: Color(0xFF7C4619),
    textSecondary: Color(0xFF6E5D4F),
    textPrimary: Color(0xFF2B2118),
    onAccent: Color(0xFFFFFFFF),
    divider: Color(0xFFDCCDB4),
    correct: Color(0xFF15803D),
    wrong: Color(0xFFDC2626),
    reviewAccent: Color(0xFFB45309),
    reviewSurface: Color(0xFFFDF3E1),
    newWordsSurface: Color(0xFFF5EBDC),
  );

  static AppPalette forPreset(
    AppThemePreset preset, {
    Brightness platformBrightness = Brightness.dark,
  }) =>
      switch (preset.resolveForBrightness(platformBrightness)) {
        AppThemePreset.sistem || AppThemePreset.koyu => koyu,
        AppThemePreset.gece => gece,
        AppThemePreset.bordo => bordo,
        AppThemePreset.bej => bej,
        AppThemePreset.krem => krem,
        AppThemePreset.acik => acik,
      };
}

/// Aktif temanın renklerini tüm ekranlara sunar.
abstract final class AppColors {
  static AppThemePreset _preset = AppThemePreset.koyu;
  static AppPalette _palette = AppPalette.koyu;

  static AppThemePreset get currentPreset => _preset;
  static AppPalette get palette => _palette;

  static void applyPreset(
    AppThemePreset preset, {
    Brightness? platformBrightness,
  }) {
    _preset = preset;
    final brightness = platformBrightness ??
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    _palette = AppPalette.forPreset(
      preset,
      platformBrightness: brightness,
    );
  }

  /// Zemin
  static Color get background => _palette.background;

  /// Kart
  static Color get card => _palette.card;

  /// Vurgu (dolu düğme, ilerleme çubuğu)
  static Color get accent => _palette.accent;

  /// Açık vurgu / vurgu metni (seçili sekme, başlık, çerçeveli düğme yazısı)
  static Color get accentLight => _palette.accentLight;

  /// İkincil yazı
  static Color get textSecondary => _palette.textSecondary;

  /// Ana yazı
  static Color get textPrimary => _palette.textPrimary;

  /// Dolu vurgu düğmesinin üstündeki yazı
  static Color get onAccent => _palette.onAccent;

  /// İnce çizgi ve kart çerçevesi
  static Color get divider => _palette.divider;

  /// Egzersiz geri bildirimi (bölüm 3)
  static Color get correct => _palette.correct;
  static Color get wrong => _palette.wrong;

  /// Ana sayfa Yeni kelimeler / Tekrar ayrımı renkleri
  static Color get reviewAccent => _palette.reviewAccent;
  static Color get reviewSurface => _palette.reviewSurface;
  static Color get newWordsSurface => _palette.newWordsSurface;
}
