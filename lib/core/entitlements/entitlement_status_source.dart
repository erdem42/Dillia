import 'package:flutter/foundation.dart';

import '../database/user_database.dart';
import '../monetization/premium_service.dart';

/// Abonelik durumunun geldiği tek arayüz (interface).
abstract interface class EntitlementStatusSource {
  /// Abonelik durumunu canlı akış olarak yayınlar (`true` = abonelik aktif).
  Stream<bool> watchSubscriptionActive();

  /// Mevcut abonelik durumunu tek seferlik okur.
  Future<bool> getSubscriptionActive();

  /// Yalnızca debug/test modunda çalışan sahte abonelik anahtarı.
  /// Canlı/yayın kaynağında `UnsupportedError` fırlatır.
  Future<void> setSubscriptionActive(bool active);

  /// Satın alımları geri yükler ve güncel abonelik durumunu döner.
  Future<bool> restorePurchases();
}

/// Üretimde kullanılan gerçek RevenueCat + çevrimdışı `son_bilinen_premium`
/// önbellekli abonelik kaynağı (spec bölüm 16, 19, 20, P14).
class RevenueCatEntitlementStatusSource implements EntitlementStatusSource {
  RevenueCatEntitlementStatusSource(this._premiumService);

  final PremiumService _premiumService;

  @override
  Stream<bool> watchSubscriptionActive() =>
      _premiumService.watchLastKnownPremium();

  @override
  Future<bool> getSubscriptionActive() => _premiumService.refreshStatus();

  @override
  Future<void> setSubscriptionActive(bool active) async {
    throw UnsupportedError(
      'Canlı abonelik kaynağında sahte (mock) abonelik değiştirilemez.',
    );
  }

  @override
  Future<bool> restorePurchases() => _premiumService.restore();
}

/// Yalnızca geliştirme (`kDebugMode` ve RevenueCat anahtarı yokken) ve birim/widget
/// testlerinde kullanılan sahte abonelik kaynağı. Yayın sürümünde devre dışıdır.
class MockEntitlementStatusSource implements EntitlementStatusSource {
  MockEntitlementStatusSource(this._db);

  static const String settingKey = 'mock_abonelik_aktif';

  final UserDatabase _db;

  @override
  Stream<bool> watchSubscriptionActive() {
    if (kReleaseMode) return Stream<bool>.value(false);
    return (_db.select(_db.appSettings)
          ..where((t) => t.anahtar.equals(settingKey)))
        .watchSingleOrNull()
        .map((row) => row?.deger == '1');
  }

  @override
  Future<bool> getSubscriptionActive() async {
    if (kReleaseMode) return false;
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.anahtar.equals(settingKey)))
        .getSingleOrNull();
    return row?.deger == '1';
  }

  @override
  Future<void> setSubscriptionActive(bool active) async {
    if (kReleaseMode) {
      throw UnsupportedError('Yayın sürümünde sahte abonelik açılamaz.');
    }
    await _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            anahtar: settingKey,
            deger: active ? '1' : '0',
            guncellemeZamani: DateTime.now().toUtc().millisecondsSinceEpoch,
          ),
        );
  }

  @override
  Future<bool> restorePurchases() => getSubscriptionActive();
}
