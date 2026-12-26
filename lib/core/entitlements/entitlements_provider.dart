import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config_provider.dart';
import '../config/app_environment.dart';
import '../database/database_providers.dart';
import 'entitlement_status_source.dart';
import 'entitlements.dart';

/// Abonelik durumunun okunduğu tek kaynak (`EntitlementStatusSource`).
final entitlementStatusSourceProvider = Provider<EntitlementStatusSource>((ref) {
  final env = ref.watch(appEnvironmentProvider);
  if (kReleaseMode || env.isProduction || env.hasRevenueCatKey) {
    return RevenueCatEntitlementStatusSource(ref.watch(premiumServiceProvider));
  }
  return MockEntitlementStatusSource(ref.watch(userDatabaseProvider));
});

/// Abonelik durumunu Drift `watch()` üzerinden canlı izleyen stream provider.
final subscriptionActiveStreamProvider = StreamProvider<bool>(
  (ref) => ref.watch(entitlementStatusSourceProvider).watchSubscriptionActive(),
);

/// Uygulama genelinde kullanılan tek [Entitlements] sağlayıcısı.
///
/// - `monetizationEnabled == false` iken (v1 serbest mod) tüm özellikler
///   sınırsız ve reklamsız olarak açıktır ([Entitlements.premium]).
/// - İleriki sürümlerde `monetizationAktif: true` yapıldığında abonelik
///   kaynağından canlı hesaplanır.
final entitlementsProvider = Provider<Entitlements>((ref) {
  final monetizationEnabled = ref.watch(monetizationEnabledProvider);
  if (!monetizationEnabled) {
    return Entitlements.premium;
  }
  final active =
      ref.watch(subscriptionActiveStreamProvider).asData?.value ?? false;
  return Entitlements.fromSubscriptionActive(active);
});
