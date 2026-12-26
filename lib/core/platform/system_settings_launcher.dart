import 'package:flutter/services.dart';

/// Platform sistem kanalı (`com.dillia.dillia/system`):
/// - Uygulama izin ayarları sayfasını açma (`openAppSettings`)
/// - Dış web/e-posta bağlantısı açma (`openUrl`)
/// - Yerel paket sürüm bilgisini okuma (`getAppVersion`)
/// Masaüstü veya test ortamında çökmeden güvenli varsayılana düşer.
abstract final class SystemSettingsLauncher {
  static const MethodChannel channel = MethodChannel('com.dillia.dillia/system');

  static const String fallbackVersion = '0.1.0+1';

  static Future<bool> openAppSettings() async {
    try {
      final opened = await channel.invokeMethod<bool>('openAppSettings');
      return opened ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openExternalUrl(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return false;
    try {
      final opened = await channel.invokeMethod<bool>(
        'openUrl',
        <String, Object?>{'url': trimmed},
      );
      return opened ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String> getAppVersion() async {
    try {
      final version = await channel.invokeMethod<String>('getAppVersion');
      if (version != null && version.trim().isNotEmpty) {
        return version.trim();
      }
    } catch (_) {
      // Test veya masaüstü ortamında fallback sürümü döner.
    }
    return fallbackVersion;
  }
}
