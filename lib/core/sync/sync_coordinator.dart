import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/database_providers.dart';
import '../database/user_database.dart';
import 'sync_service.dart';

/// Giriş yapılmış hesaplar için otomatik arka plan eşitleme orkestratörü
/// (spec bölüm 18, 22).
///
/// Tetikleyiciler:
/// 1. Hesap oturumu açıldığında / uygulama başladığında
/// 2. `sync_queue`, `user_words`, `user_lists` veya `app_settings` değiştiğinde (2 sn debounce)
/// 3. Uygulama arka plandan öne geldiğinde (`onAppResumed`)
/// 4. Ağ hatasında `syncBackoffForAttempt` (30 sn, 2 dk, 10 dk, en çok 1 saat) zamanlayıcısıyla
class SyncCoordinator {
  SyncCoordinator({
    required this.syncService,
    this.debounceDuration = const Duration(seconds: 2),
  });

  final SyncService syncService;
  final Duration debounceDuration;

  StreamSubscription<Set<TableUpdate>>? _dbSub;
  Timer? _debounceTimer;
  Timer? _backoffTimer;
  Future<bool>? _inFlight;

  String? _boundUid;
  UserDatabase? _boundDb;
  int _consecutiveFailures = 0;
  bool _disposed = false;
  bool _syncingOwnWrites = false;
  bool _paused = false;

  int get consecutiveFailures => _consecutiveFailures;

  void bind({required String? uid, required UserDatabase db}) {
    if (_disposed) return;
    if (_boundUid == uid && identical(_boundDb, db)) return;

    _cancelTimersAndSubscriptions();
    _boundUid = uid;
    _boundDb = db;
    _consecutiveFailures = 0;

    if (uid == null || uid.isEmpty) return;

    _dbSub = db
        .tableUpdates(
          TableUpdateQuery.onAllTables([
            db.syncQueue,
            db.userWords,
            db.userLists,
            db.appSettings,
          ]),
        )
        .listen((_) {
      if (_syncingOwnWrites || _paused || _disposed) return;
      _scheduleDebouncedSync();
    });

    // Başlangıç eşitlemesini mikro görevde tetikle.
    scheduleMicrotask(() {
      if (!_disposed && _boundUid == uid) {
        unawaited(triggerNow());
      }
    });
  }

  void onAppResumed() {
    if (_disposed || _paused || _boundUid == null) return;
    unawaited(triggerNow());
  }

  /// Hesap silme gibi kritik bulut işlemleri sırasında eşzamanlı arka plan
  /// yazımlarını duraklatır; işlem hata alıp yarıda kesilirse kilidi kaldırır.
  Future<T> runPaused<T>(Future<T> Function() action) async {
    _paused = true;
    _debounceTimer?.cancel();
    _backoffTimer?.cancel();
    final inflight = _inFlight;
    if (inflight != null) {
      try {
        await inflight;
      } catch (_) {}
    }
    try {
      return await action();
    } finally {
      _paused = false;
    }
  }

  void _scheduleDebouncedSync() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounceDuration, () {
      if (!_disposed) {
        unawaited(triggerNow());
      }
    });
  }

  Future<bool> triggerNow() async {
    final uid = _boundUid;
    final db = _boundDb;
    if (_disposed || _paused || uid == null || db == null) return false;

    final existing = _inFlight;
    if (existing != null) return existing;

    _debounceTimer?.cancel();
    _backoffTimer?.cancel();

    final future = _runSync(uid: uid, db: db);
    _inFlight = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlight, future)) {
        _inFlight = null;
      }
    }
  }

  Future<bool> _runSync({
    required String uid,
    required UserDatabase db,
  }) async {
    _syncingOwnWrites = true;
    try {
      final ok = await syncService.syncAccount(uid: uid, db: db);
      if (_disposed || _boundUid != uid) return ok;

      if (ok) {
        _consecutiveFailures = 0;
      } else {
        _consecutiveFailures++;
        final delay = syncBackoffForAttempt(_consecutiveFailures);
        _backoffTimer?.cancel();
        _backoffTimer = Timer(delay, () {
          if (!_disposed && _boundUid == uid) {
            unawaited(triggerNow());
          }
        });
      }
      return ok;
    } catch (_) {
      if (!_disposed && _boundUid == uid) {
        _consecutiveFailures++;
        final delay = syncBackoffForAttempt(_consecutiveFailures);
        _backoffTimer?.cancel();
        _backoffTimer = Timer(delay, () {
          if (!_disposed && _boundUid == uid) {
            unawaited(triggerNow());
          }
        });
      }
      return false;
    } finally {
      _syncingOwnWrites = false;
    }
  }

  void _cancelTimersAndSubscriptions() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _backoffTimer?.cancel();
    _backoffTimer = null;
    final sub = _dbSub;
    _dbSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
  }

  void dispose() {
    _disposed = true;
    _cancelTimersAndSubscriptions();
  }
}

final syncCoordinatorProvider = Provider<SyncCoordinator>((ref) {
  final coordinator = SyncCoordinator(
    syncService: ref.watch(syncServiceProvider),
  );
  ref.onDispose(coordinator.dispose);

  final uid = ref.watch(activeAccountUidProvider);
  final db = ref.watch(userDatabaseProvider);
  coordinator.bind(uid: uid, db: db);

  return coordinator;
});
