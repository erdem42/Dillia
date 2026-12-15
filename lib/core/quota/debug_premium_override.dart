import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Sadece debug sürümde çalışan test amaçlı premium bayrağı (spec bölüm 16).
/// Yayın sürümüne (`!kDebugMode`) derlenmez; ayarlardan açılan bir anahtar yok.
/// P14'te gerçek durum yalnızca RevenueCat'ten gelecek.
class PremiumStatusController extends Notifier<bool> {
  @override
  bool build() => false;

  /// Yalnızca debug/test ortamında geçerlidir; yayın sürümünde etkisizdir.
  void setDebugPremium(bool enabled) {
    if (kDebugMode) {
      state = enabled;
    }
  }
}

final isPremiumProvider = NotifierProvider<PremiumStatusController, bool>(
  PremiumStatusController.new,
);
