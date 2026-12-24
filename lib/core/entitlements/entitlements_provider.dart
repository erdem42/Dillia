import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/database_providers.dart';
import 'entitlement_status_source.dart';
import 'entitlements.dart';

/// Abonelik durumunun okunduğu tek kaynak (`EntitlementStatusSource`).
/// RevenueCat entegrasyonunda yalnızca bu provider gerçek implementasyona bağlanır.
final entitlementStatusSourceProvider = Provider<EntitlementStatusSource>(
  (ref) => MockEntitlementStatusSource(ref.watch(userDatabaseProvider)),
);

/// Abonelik durumunu Drift `watch()` üzerinden canlı izleyen stream provider.
final subscriptionActiveStreamProvider = StreamProvider<bool>(
  (ref) => ref.watch(entitlementStatusSourceProvider).watchSubscriptionActive(),
);

/// Uygulama genelinde kullanılan tek [Entitlements] sağlayıcısı.
/// Durum değiştiğinde bu provider'ı izleyen tüm ekranlar otomatik güncellenir.
final entitlementsProvider = Provider<Entitlements>((ref) {
  final active =
      ref.watch(subscriptionActiveStreamProvider).asData?.value ?? false;
  return Entitlements.fromSubscriptionActive(active);
});
