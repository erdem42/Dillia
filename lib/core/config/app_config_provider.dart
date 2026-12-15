import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_config.dart';

/// Ayarlar `main` içinde yüklenir ve bu sağlayıcı override edilir.
final appConfigProvider = Provider<AppConfig>(
  (ref) => throw StateError('appConfigProvider main içinde override edilmeli'),
);
