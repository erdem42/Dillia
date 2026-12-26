import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../database/user_database.dart';
import '../error/app_failure.dart';

enum PurchaseOutcome { purchased, cancelled, failed }

/// Mağazadan (RevenueCat Offerings) çekilen yerel para birimli plan fiyatları.
class PremiumOfferingsPricing {
  const PremiumOfferingsPricing({
    this.monthlyPrice,
    this.annualPrice,
  });

  final String? monthlyPrice;
  final String? annualPrice;

  bool get hasAnyPrice =>
      (monthlyPrice != null && monthlyPrice!.isNotEmpty) ||
      (annualPrice != null && annualPrice!.isNotEmpty);
}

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

/// SDK başlatma, canlı fiyat okuma ve abonelik değişim dinleyicisi destekleyen
/// genişletilmiş RevenueCat arayüzü.
abstract interface class ConfigurableRevenueCatGateway
    implements RevenueCatGateway {
  bool get isConfigured;
  Future<void> configure({required String apiKey, String? appUserId});
  Future<PremiumOfferingsPricing?> fetchOfferingsPricing();
  void addEntitlementUpdateListener(void Function(bool active) listener);
}

class LiveRevenueCatGateway implements ConfigurableRevenueCatGateway {
  LiveRevenueCatGateway({this.entitlementId = 'premium'});

  final String entitlementId;
  bool _configured = false;
  bool _listenerAttached = false;
  final List<void Function(bool active)> _listeners = [];

  @override
  bool get isConfigured => _configured;

  @override
  Future<void> configure({required String apiKey, String? appUserId}) async {
    if (_configured || apiKey.trim().isEmpty) return;
    final config = PurchasesConfiguration(apiKey.trim());
    if (appUserId != null && appUserId.trim().isNotEmpty) {
      config.appUserID = appUserId.trim();
    }
    await Purchases.configure(config);
    _configured = true;

    if (!_listenerAttached) {
      _listenerAttached = true;
      Purchases.addCustomerInfoUpdateListener((customerInfo) {
        final active =
            customerInfo.entitlements.active.containsKey(entitlementId);
        for (final listener in List.of(_listeners)) {
          listener(active);
        }
      });
    }
  }

  @override
  void addEntitlementUpdateListener(void Function(bool active) listener) {
    if (!_listeners.contains(listener)) {
      _listeners.add(listener);
    }
  }

  @override
  Future<PremiumOfferingsPricing?> fetchOfferingsPricing() async {
    if (!_configured) return null;
    try {
      final offerings = await Purchases.getOfferings();
      final current = offerings.current;
      if (current == null) return null;
      return PremiumOfferingsPricing(
        monthlyPrice: current.monthly?.storeProduct.priceString,
        annualPrice: current.annual?.storeProduct.priceString,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> fetchHasActiveEntitlement() async {
    if (!_configured) {
      throw StateError('RevenueCat SDK henüz yapılandırılmadı');
    }
    final info = await Purchases.getCustomerInfo();
    return info.entitlements.active.containsKey(entitlementId);
  }

  @override
  Future<PurchaseOutcome> purchasePlan({required bool annual}) async {
    if (!_configured) return PurchaseOutcome.failed;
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
    } on PlatformException catch (e) {
      final errorCode = PurchasesErrorHelper.getErrorCode(e);
      if (errorCode == PurchasesErrorCode.purchaseCancelledError) {
        return PurchaseOutcome.cancelled;
      }
      return PurchaseOutcome.failed;
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('cancel')) return PurchaseOutcome.cancelled;
      return PurchaseOutcome.failed;
    }
  }

  @override
  Future<bool> restorePurchases() async {
    if (!_configured) {
      throw StateError('RevenueCat SDK henüz yapılandırılmadı');
    }
    final info = await Purchases.restorePurchases();
    return info.entitlements.active.containsKey(entitlementId);
  }

  @override
  Future<void> logIn(String firebaseUid) async {
    if (!_configured) return;
    await Purchases.logIn(firebaseUid);
  }

  @override
  Future<void> logOut() async {
    if (!_configured) return;
    await Purchases.logOut();
  }
}

/// Çevrimdışı önbellekli Premium servisi (P14).
class PremiumService {
  PremiumService({
    required UserDatabase userDb,
    required RevenueCatGateway gateway,
  })  : _db = userDb,
        _rcGateway = gateway {
    final gw = _rcGateway;
    if (gw is ConfigurableRevenueCatGateway) {
      gw.addEntitlementUpdateListener((active) {
        _saveLastKnownPremium(active).ignore();
      });
    }
  }

  static const String lastKnownPremiumKey = 'son_bilinen_premium';

  final UserDatabase _db;
  final RevenueCatGateway _rcGateway;

  bool get isLiveSdkConfigured {
    final gw = _rcGateway;
    return gw is ConfigurableRevenueCatGateway && gw.isConfigured;
  }

  Future<void> configureSdkIfAvailable({
    required String apiKey,
    String? appUserId,
  }) async {
    if (apiKey.trim().isEmpty) return;
    final gw = _rcGateway;
    if (gw is ConfigurableRevenueCatGateway) {
      await gw.configure(apiKey: apiKey, appUserId: appUserId);
      await refreshStatus();
    }
  }

  Future<PremiumOfferingsPricing?> fetchOfferingsPricing() async {
    final gw = _rcGateway;
    if (gw is ConfigurableRevenueCatGateway) {
      return gw.fetchOfferingsPricing();
    }
    return null;
  }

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

  Future<void> bindFirebaseUser(String uid) async {
    await _rcGateway.logIn(uid);
    await refreshStatus();
  }

  Future<void> unbindUser() async {
    await _rcGateway.logOut();
    await refreshStatus();
  }
}
