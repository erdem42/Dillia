import '../database/user_database.dart';

/// Abonelik durumunun geldiği tek arayüz (interface).
///
/// İleride RevenueCat bağlandığında yalnızca bu arayüzü gerçekleyen bir sınıf
/// provider'a verilir; uygulamanın geri kalanında hiçbir dosya değişmez.
abstract interface class EntitlementStatusSource {
  /// Abonelik durumunu canlı akış olarak yayınlar (`true` = abonelik aktif).
  Stream<bool> watchSubscriptionActive();

  /// Mevcut abonelik durumunu tek seferlik okur.
  Future<bool> getSubscriptionActive();

  /// Geçici sahte (mock) abonelik anahtarını değiştirir.
  Future<void> setSubscriptionActive(bool active);

  /// Satın alımları geri yükler ve güncel abonelik durumunu döner.
  Future<bool> restorePurchases();
}

/// RevenueCat bağlanana kadar kullanılan, Drift `app_settings` üzerinde
/// reaktif çalışan sahte (mock) abonelik kaynağı.
class MockEntitlementStatusSource implements EntitlementStatusSource {
  MockEntitlementStatusSource(this._db);

  static const String settingKey = 'mock_abonelik_aktif';

  final UserDatabase _db;

  @override
  Stream<bool> watchSubscriptionActive() {
    return (_db.select(_db.appSettings)
          ..where((t) => t.anahtar.equals(settingKey)))
        .watchSingleOrNull()
        .map((row) => row?.deger == '1');
  }

  @override
  Future<bool> getSubscriptionActive() async {
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.anahtar.equals(settingKey)))
        .getSingleOrNull();
    return row?.deger == '1';
  }

  @override
  Future<void> setSubscriptionActive(bool active) async {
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
