import 'package:dillia/core/database/user_database.dart';
import 'package:dillia/core/error/app_failure.dart';
import 'package:dillia/core/monetization/premium_service.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRevenueCat implements RevenueCatGateway {
  bool shouldThrowOnFetch = false;
  bool active = false;
  PurchaseOutcome nextPurchaseOutcome = PurchaseOutcome.purchased;
  String? loggedInUid;

  @override
  Future<bool> fetchHasActiveEntitlement() async {
    if (shouldThrowOnFetch) throw StateError('offline');
    return active;
  }

  @override
  Future<PurchaseOutcome> purchasePlan({required bool annual}) async {
    if (nextPurchaseOutcome == PurchaseOutcome.purchased) active = true;
    return nextPurchaseOutcome;
  }

  @override
  Future<bool> restorePurchases() async => active;

  @override
  Future<void> logIn(String firebaseUid) async => loggedInUid = firebaseUid;

  @override
  Future<void> logOut() async => loggedInUid = null;
}

void main() {
  late UserDatabase db;
  late _FakeRevenueCat gateway;
  late PremiumService service;

  setUp(() {
    db = UserDatabase(NativeDatabase.memory());
    gateway = _FakeRevenueCat();
    service = PremiumService(userDb: db, gateway: gateway);
  });

  tearDown(() async => db.close());

  test('premium bilgisi internet yokken son bilinen durumla calisir', () async {
    gateway.active = true;
    expect(await service.refreshStatus(), isTrue);

    // Internet kesildi -> son bilinen durum (true) doner.
    gateway.shouldThrowOnFetch = true;
    expect(await service.refreshStatus(), isTrue);
  });

  test('satin alma iptalinde mesaj/hata yok, hatada AppFailure(purchaseFailed)',
      () async {
    gateway.nextPurchaseOutcome = PurchaseOutcome.cancelled;
    expect(await service.purchase(annual: true), isFalse);
    expect(await service.getLastKnownPremium(), isFalse);

    gateway.nextPurchaseOutcome = PurchaseOutcome.failed;
    await expectLater(
      () => service.purchase(annual: true),
      throwsA(
        isA<AppFailure>()
            .having((e) => e.kind, 'kind', AppErrorKind.purchaseFailed),
      ),
    );
    expect(await service.getLastKnownPremium(), isFalse);
  });
}
