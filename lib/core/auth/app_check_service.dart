import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

import '../config/app_environment.dart';

/// Firebase App Check etkinleştirme soyutlaması (testlerde sahte uygulama ile doğrulanır).
abstract interface class AppCheckGateway {
  Future<void> activate({
    required AndroidAppCheckProvider providerAndroid,
    required AppleAppCheckProvider providerApple,
  });

  Future<void> setTokenAutoRefreshEnabled(bool enabled);
}

class LiveAppCheckGateway implements AppCheckGateway {
  const LiveAppCheckGateway();

  @override
  Future<void> activate({
    required AndroidAppCheckProvider providerAndroid,
    required AppleAppCheckProvider providerApple,
  }) =>
      FirebaseAppCheck.instance.activate(
        providerAndroid: providerAndroid,
        providerApple: providerApple,
      );

  @override
  Future<void> setTokenAutoRefreshEnabled(bool enabled) =>
      FirebaseAppCheck.instance.setTokenAutoRefreshEnabled(enabled);
}

/// Android (Play Integrity / Debug) ve iOS (App Attest + DeviceCheck / Debug)
/// için Firebase App Check başlatıcısı.
///
/// - Yayın derlemelerinde (`isReleaseBuild == true`) ve `prod` ortamında
///   **daima** `AndroidPlayIntegrityProvider` seçilir; debug token tanınsa bile
///   yayın derlemesinde debug sağlayıcıya düşmez.
/// - Geliştirme (`debug`) derlemelerinde `AndroidDebugProvider` kullanılır;
///   `--dart-define=DILLIA_APP_CHECK_DEBUG_TOKEN=...` verildiyse konsola kayıtlı
///   sabit debug token ile, verilmediyse SDK'nın yerel ürettiği debug token ile çalışır.
/// - Çevrimdışı veya desteklenmeyen masaüstü platformlarda hata fırlatıp açılışı
///   engellemez (`false` döner).
class AppCheckService {
  const AppCheckService({
    this.gateway = const LiveAppCheckGateway(),
  });

  final AppCheckGateway gateway;

  /// Çalışma ortamına ve derleme moduna göre Android App Check sağlayıcısını seçer.
  static AndroidAppCheckProvider resolveAndroidProvider({
    required AppEnvironment environment,
    bool isReleaseBuild = kReleaseMode,
  }) {
    if (isReleaseBuild || environment.isProduction) {
      return const AndroidPlayIntegrityProvider();
    }
    final token = environment.appCheckDebugToken.trim();
    return AndroidDebugProvider(
      debugToken: token.isEmpty ? null : token,
    );
  }

  /// Çalışma ortamına ve derleme moduna göre Apple App Check sağlayıcısını seçer.
  static AppleAppCheckProvider resolveAppleProvider({
    required AppEnvironment environment,
    bool isReleaseBuild = kReleaseMode,
  }) {
    if (isReleaseBuild || environment.isProduction) {
      return const AppleAppAttestWithDeviceCheckFallbackProvider();
    }
    final token = environment.appCheckDebugToken.trim();
    return AppleDebugProvider(
      debugToken: token.isEmpty ? null : token,
    );
  }

  Future<bool> initialize({
    required AppEnvironment environment,
    bool isReleaseBuild = kReleaseMode,
  }) async {
    final androidProvider = resolveAndroidProvider(
      environment: environment,
      isReleaseBuild: isReleaseBuild,
    );
    final appleProvider = resolveAppleProvider(
      environment: environment,
      isReleaseBuild: isReleaseBuild,
    );
    try {
      await gateway.activate(
        providerAndroid: androidProvider,
        providerApple: appleProvider,
      );
      await gateway.setTokenAutoRefreshEnabled(true);
      return true;
    } catch (_) {
      // Çevrimdışı açılışta veya desteklenmeyen platformlarda uygulama akışı kesilmez.
      return false;
    }
  }
}
