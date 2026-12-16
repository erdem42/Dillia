import 'package:flutter/services.dart';

/// "Ayarlara git" düğmesine basıldığında işletim sisteminin uygulama izin
/// ayarları sayfasını açar. Masaüstü veya test ortamında çökmeden sessiz kalır.
abstract final class SystemSettingsLauncher {
  static const MethodChannel _channel =
      MethodChannel('com.dillia.dillia/system');

  static Future<bool> openAppSettings() async {
    try {
      final opened = await _channel.invokeMethod<bool>('openAppSettings');
      return opened ?? false;
    } catch (_) {
      return false;
    }
  }
}
