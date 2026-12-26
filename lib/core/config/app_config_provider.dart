import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_config.dart';

/// Ayarlar `main` içinde yüklenir ve bu sağlayıcı override edilir.
final appConfigProvider = Provider<AppConfig>(
  (ref) => throw StateError('appConfigProvider main içinde override edilmeli'),
);

/// Premium, günlük yeni kelime sınırı ve ödüllü reklam sisteminin aktif olup olmadığı.
///
/// İlk sürümde (`app_config.json` -> `"monetizationAktif": false`) kapalıdır:
/// tüm özellikler sınırsız ve reklamsız olarak serbest çalışır, ekranlarda
/// Premium/reklam gösterilmez. Sonraki sürümlerde tek bayrakla açılır.
final monetizationEnabledProvider = Provider<bool>((ref) {
  try {
    return ref.watch(appConfigProvider).monetizationEnabled;
  } catch (_) {
    return false;
  }
});
