/// Sınırsız günlük yeni kelime hakkını temsil eder (`null` = sınırsız).
const int? kUnlimitedDailyNewWords = null;

typedef _PlanValues<T> = ({T free, T premium});

/// Ücretsiz ve premium hak tablosu.
/// Bir özelliğin ücretsiz veya premium değerini değiştirmek için yalnızca
/// ilgili satırı düzenlemek yeterlidir.
abstract final class _EntitlementConfig {
  // Özellik                          Ücretsiz        Premium
  static const _PlanValues<int?> dailyNewWords = (free: 5, premium: kUnlimitedDailyNewWords);
  static const _PlanValues<bool> photoExtraction = (free: false, premium: true);
  static const _PlanValues<bool> seriesPacks = (free: false, premium: true);
  static const _PlanValues<bool> adsRemoved = (free: false, premium: true);
}

/// Dillia hak (entitlement) modeli.
///
/// Uygulamanın hiçbir yerinde doğrudan plan adı kontrol edilmez; tüm ekranlar
/// ve servisler yalnızca `entitlements.xxx` alanlarına bakar.
class Entitlements {
  const Entitlements({
    required this.dailyNewWords,
    required this.photoExtraction,
    required this.seriesPacks,
    required this.adsRemoved,
  });

  /// Günlük yeni kelime hakkı (`null` ise sınırsız).
  /// Sistem kelimeleri ve kendi kelimelerim için ortak tek sayaç sınırıdır.
  final int? dailyNewWords;

  /// Fotoğraftan kelime çıkarma izni.
  final bool photoExtraction;

  /// Dizi paketlerine erişim izni.
  final bool seriesPacks;

  /// Reklamların kaldırılıp kaldırılmadığı.
  final bool adsRemoved;

  /// Günlük yeni kelime hakkının sınırsız olup olmadığı.
  bool get hasUnlimitedDailyNewWords => dailyNewWords == null;

  static final Entitlements free = Entitlements(
    dailyNewWords: _EntitlementConfig.dailyNewWords.free,
    photoExtraction: _EntitlementConfig.photoExtraction.free,
    seriesPacks: _EntitlementConfig.seriesPacks.free,
    adsRemoved: _EntitlementConfig.adsRemoved.free,
  );

  static final Entitlements premium = Entitlements(
    dailyNewWords: _EntitlementConfig.dailyNewWords.premium,
    photoExtraction: _EntitlementConfig.photoExtraction.premium,
    seriesPacks: _EntitlementConfig.seriesPacks.premium,
    adsRemoved: _EntitlementConfig.adsRemoved.premium,
  );

  factory Entitlements.fromSubscriptionActive(bool active) =>
      active ? premium : free;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Entitlements &&
          other.dailyNewWords == dailyNewWords &&
          other.photoExtraction == photoExtraction &&
          other.seriesPacks == seriesPacks &&
          other.adsRemoved == adsRemoved;

  @override
  int get hashCode => Object.hash(
        dailyNewWords,
        photoExtraction,
        seriesPacks,
        adsRemoved,
      );
}
