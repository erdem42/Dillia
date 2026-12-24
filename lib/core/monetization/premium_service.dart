import 'package:purchases_flutter/purchases_flutter.dart';

import '../database/user_database.dart';
import '../error/app_failure.dart';

enum PurchaseOutcome { purchased, cancelled, failed }

/// RevenueCat soyutlaması (spec bölüm 16, 19, 20, 22, P14).
///
/// - Premium durumu yalnızca RevenueCat'ten gelir; Firestore'a ASLA yazılmaz.
/// - Giriş yapılana kadar RevenueCat anonim kimliğiyle çalışır; girişte
///   `logIn(firebaseUid)` ile eşlenir (P15).
/// - Çevrimdışı kalınırsa son bilinen yerel durum (`app_settings`) kullanılır.
abstract interface class RevenueCatGateway {
  Future<bool> fetchHasActiveEntitlement();
  Future<PurchaseOutcome> purchasePlan({required bool annual});
  Future<bool> restorePurchases();
  Future<void> logIn(String firebaseUid);
  Future<void> logOut();
}

class LiveRevenueCatGateway implements RevenueCatGateway {
  const LiveRevenueCatGateway({this.entitlementId = 'premium'});

  final String entitlementId;

  @override
  Future<bool> fetchHasActiveEntitlement() async {
    final info = await Purchases.getCustomerInfo();
    return info.entitlements.active.containsKey(entitlementId);
  }

  @override
  Future<PurchaseOutcome> purchasePlan({required bool annual}) async {
    try {
      final offerings = await Purchases.getOfferings();
      final pkg = annual
          ? offerings.current?.annual
          : offerings.current?.monthly;
      if (pkg == null) return PurchaseOutcome.failed;

      final result = await Purchases.purchase(PurchaseParams.package(pkg));
      final active =
          result.customerInfo.entitlements.active.containsKey(entitlementId);
      return active ? PurchaseOutcome.purchased : PurchaseOutcome.failed;
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('cancel')) return PurchaseOutcome.cancelled;
      return PurchaseOutcome.failed;
    }
  }

  @override
  Future<bool> restorePurchases() async {
    final info = await Purchases.restorePurchases();
    return info.entitlements.active.containsKey(entitlementId);
  }

  @override
  Future<void> logIn(String firebaseUid) async {
    await Purchases.logIn(firebaseUid);
  }

  @override
  Future<void> logOut() async {
    await Purchases.logOut();
  }
}

/// Çevrimdışı önbellekli Premium servisi (P14).
class PremiumService {
  PremiumService({
    required UserDatabase userDb,
    required RevenueCatGateway gateway,
  })  : _db = userDb,
        _rcGateway = gateway;

  static const String lastKnownPremiumKey = 'son_bilinen_premium';

  final UserDatabase _db;
  final RevenueCatGateway _rcGateway;

  Future<bool> getLastKnownPremium() async {
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.anahtar.equals(lastKnownPremiumKey)))
        .getSingleOrNull();
    return row?.deger == '1';
  }

  Stream<bool> watchLastKnownPremium() => (_db.select(_db.appSettings)
        ..where((t) => t.anahtar.equals(lastKnownPremiumKey)))
      .watchSingleOrNull()
      .map((row) => row?.deger == '1');

  Future<void> _saveLastKnownPremium(bool active) async {
    await _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            anahtar: lastKnownPremiumKey,
            deger: active ? '1' : '0',
            guncellemeZamani: DateTime.now().toUtc().millisecondsSinceEpoch,
          ),
        );
  }

  /// RevenueCat'ten güncel durumu alır; internet yoksa son bilinen durumu döner
  /// (spec bölüm 19: "Premium durumu alınamıyor → Son bilinen durum kullanılır").
  Future<bool> refreshStatus() async {
    try {
      final active = await _rcGateway.fetchHasActiveEntitlement();
      await _saveLastKnownPremium(active);
      return active;
    } catch (_) {
      return getLastKnownPremium();
    }
  }

  /// Satın alma: iptalde sessiz (`false`), hatada `AppFailure(purchaseFailed)`.
  Future<bool> purchase({required bool annual}) async {
    final outcome = await _rcGateway.purchasePlan(annual: annual);
    switch (outcome) {
      case PurchaseOutcome.purchased:
        await _saveLastKnownPremium(true);
        return true;
      case PurchaseOutcome.cancelled:
        return false;
      case PurchaseOutcome.failed:
        throw const AppFailure(AppErrorKind.purchaseFailed);
    }
  }

  Future<bool> restore() async {
    try {
      final active = await _rcGateway.restorePurchases();
      await _saveLastKnownPremium(active);
      return active;
    } catch (e, st) {
      throw AppFailure(AppErrorKind.purchaseFailed, cause: e, stackTrace: st);
    }
  }

  Future<void> bindFirebaseUser(String uid) => _rcGateway.logIn(uid);
}
