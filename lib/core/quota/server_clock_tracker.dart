import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Sunucudan doğrulanan son UTC zamanını işletim sisteminin değiştirilemez
/// monotonik saatiyle (`Stopwatch`) eşleştirerek saklar (Y6 düzeltmesi).
///
/// Global statik tekil nesne (singleton) yerine Riverpod `ProviderContainer`
/// başına izole örnek olarak yönetilir.
class ServerClockTracker {
  ServerClockTracker();

  final Stopwatch _monotonic = Stopwatch()..start();
  int? _anchorServerUtcMs;
  int? _anchorMonotonicMs;

  void recordVerifiedServerUtcMs(int serverUtcMs) {
    if (serverUtcMs <= 0) return;
    _anchorServerUtcMs = serverUtcMs;
    _anchorMonotonicMs = _monotonic.elapsedMilliseconds;
  }

  DateTime? estimatedServerNowLocal() {
    final baseUtc = _anchorServerUtcMs;
    final baseMono = _anchorMonotonicMs;
    if (baseUtc == null || baseMono == null) return null;
    final deltaMs = _monotonic.elapsedMilliseconds - baseMono;
    if (deltaMs < 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(
      baseUtc + deltaMs,
      isUtc: true,
    ).toLocal();
  }
}

final serverClockTrackerProvider = Provider<ServerClockTracker>(
  (ref) => ServerClockTracker(),
);
