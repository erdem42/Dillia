import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ağ / internet erişilebilirliği kontrol soyutlaması.
/// Sürekli duran bir "internet yok" bandı göstermek yerine, yalnızca internet
/// gerektiren işlemlerden (örn. Google giriş penceresi açmadan önce, arka plan
/// kuyruk gönderimi ve eksik medya paketi indirmesi) hemen önce kullanılır.
abstract interface class NetworkChecker {
  Future<bool> hasInternetAccess();
}

class DefaultNetworkChecker implements NetworkChecker {
  const DefaultNetworkChecker({
    this.timeout = const Duration(milliseconds: 2500),
    this.probeHosts = const [
      'firebase.google.com',
      'clients3.google.com',
      'one.one.one.one',
    ],
  });

  final Duration timeout;
  final List<String> probeHosts;

  @override
  Future<bool> hasInternetAccess() async {
    for (final host in probeHosts) {
      try {
        final addrs = await InternetAddress.lookup(host).timeout(timeout);
        if (addrs.isNotEmpty && addrs.first.rawAddress.isNotEmpty) {
          return true;
        }
      } catch (_) {
        // Sıradaki kontrol adresini dene.
      }
    }
    return false;
  }
}

final networkCheckerProvider = Provider<NetworkChecker>(
  (ref) => const DefaultNetworkChecker(),
);
