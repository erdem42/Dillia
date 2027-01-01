import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config_provider.dart';
import '../content_update/content_updater.dart';
import '../database/database_providers.dart';
import '../database/user_database.dart';
import '../network/network_checker.dart';
import '../repositories/settings_repository.dart';
import 'sync_service.dart';

/// Çevrimdışı bekleyen geri bildirim kuyruğu için hızlı yeniden deneme aralıkları.
/// Uçak modundan çıkıldığında kullanıcı uygulamayı kapatmasa bile kısa sürede
/// kuyruktaki geri bildirimi buluta iletir; kuyruk boşaldığında zamanlayıcı durur.
const List<Duration> kFeedbackRetrySchedule = [
  Duration(seconds: 5),
  Duration(seconds: 10),
  Duration(seconds: 15),
  Duration(seconds: 30),
  Duration(seconds: 60),
];

Duration feedbackRetryDelayForAttempt(int attempt) {
  if (attempt <= 0) return kFeedbackRetrySchedule.first;
  final idx = (attempt - 1).clamp(0, kFeedbackRetrySchedule.length - 1);
  return kFeedbackRetrySchedule[idx];
}

/// Giriş yapılmış hesaplar için otomatik arka plan eşitleme + çevrimdışı geri
/// bildirim kuyruğu ve öğrenilmiş kelime medya paketi tamamlama orkestratörü
/// (spec bölüm 18, 22).
///
/// Tetikleyiciler:
/// 1. Hesap oturumu açıldığında / uygulama başladığında
/// 2. `sync_queue`, `user_words`, `user_lists` veya `app_settings` değiştiğinde (2 sn debounce)
/// 3. Uygulama arka plandan öne geldiğinde (`onAppResumed`)
/// 4. Ağ hatasında `syncBackoffForAttempt` (30 sn, 2 dk, 10 dk, en çok 1 saat) zamanlayıcısıyla
/// 5. Bekleyen geri bildirim varken kuyruk boşalana kadar `kFeedbackRetrySchedule` ile
class SyncCoordinator {
  SyncCoordinator({
    required this.syncService,
    this.contentUpdater,
    this.networkChecker,
    this.enableBackgroundTimers = true,
    this.debounceDuration = const Duration(seconds: 2),
    this.feedbackRetryScheduleOverride,
  });

  final SyncService syncService;
  final ContentUpdater? contentUpdater;
  final NetworkChecker? networkChecker;
  final bool enableBackgroundTimers;
  final Duration debounceDuration;
  final List<Duration>? feedbackRetryScheduleOverride;

  StreamSubscription<Set<TableUpdate>>? _dbSub;
  Timer? _debounceTimer;
  Timer? _backoffTimer;
  Timer? _feedbackRetryTimer;
  Future<bool>? _inFlight;

  String? _boundUid;
  UserDatabase? _boundDb;
  int _consecutiveFailures = 0;
  int _feedbackRetryAttempts = 0;
  bool _disposed = false;
  bool _syncingOwnWrites = false;
  bool _paused = false;

  int get consecutiveFailures => _consecutiveFailures;

  Duration _feedbackDelayForAttempt(int attempt) {
    final schedule = feedbackRetryScheduleOverride ?? kFeedbackRetrySchedule;
    if (schedule.isEmpty) return const Duration(seconds: 5);
    if (attempt <= 0) return schedule.first;
    final idx = (attempt - 1).clamp(0, schedule.length - 1);
    return schedule[idx];
  }

  void bind({required String? uid, required UserDatabase db}) {
    if (_disposed) return;
    if (_boundUid == uid && identical(_boundDb, db)) return;

    _cancelTimersAndSubscriptions();
    _boundUid = uid;
    _boundDb = db;
    _consecutiveFailures = 0;
    _feedbackRetryAttempts = 0;

    if (uid == null || uid.isEmpty) {
      // Misafir oturumunda da önceden kalmış geri bildirim kuyruğunu kontrol et.
      scheduleMicrotask(() {
        if (!_disposed && _boundUid == uid && identical(_boundDb, db)) {
          unawaited(flushAuxiliaryQueues());
        }
      });
      return;
    }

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

  /// Uygulama öne geldiğinde veya bağlantı kontrolünde hem hesap eşitlemesini
  /// hem de (misafir kullanıcılar dahil) bekleyen geri bildirim kuyruğunu ve
  /// öğrenilmiş kelimelerin eksik medya paketlerini arka planda tamamlar.
  void onAppResumed() {
    if (_disposed || _paused) return;
    _feedbackRetryAttempts = 0;
    if (_boundUid != null && _boundUid!.isNotEmpty) {
      unawaited(triggerNow());
      unawaited(flushAuxiliaryQueues());
    } else {
      unawaited(flushAuxiliaryQueues());
    }
  }

  /// Bekleyen geri bildirim kuyruğunu ve öğrenilmiş kelimelerin eksik medya
  /// paketlerini arka planda tamamlar. Kuyrukta hâlâ gönderilememiş geri
  /// bildirim varsa internet gelene kadar otomatik yeniden deneme planlar.
  Future<void> flushAuxiliaryQueues() async {
    final db = _boundDb;
    if (_disposed || _paused || db == null) return;
    try {
      await syncService.flushPendingFeedback(
        db: db,
        networkChecker: networkChecker,
      );
      if (!_disposed && identical(_boundDb, db)) {
        final hasRemaining = await _hasPendingFeedback(db);
        if (hasRemaining) {
          _feedbackRetryAttempts++;
          _armFeedbackRetryTimer();
        } else {
          _feedbackRetryAttempts = 0;
          _feedbackRetryTimer?.cancel();
          _feedbackRetryTimer = null;
        }
      }
    } catch (_) {
      if (!_disposed && identical(_boundDb, db)) {
        _feedbackRetryAttempts++;
        _armFeedbackRetryTimer();
      }
    }

    final updater = contentUpdater;
    if (updater != null && !_disposed) {
      try {
        await updater.downloadMissingLearnedWordPackages(
          userDb: db,
          networkChecker: networkChecker,
        );
      } catch (_) {}
    }
  }

  Future<bool> _hasPendingFeedback(UserDatabase db) async {
    final row = await (db.select(db.appSettings)
          ..where(
            (t) => t.anahtar.equals(SettingsRepository.keyPendingFeedbackQueue),
          ))
        .getSingleOrNull();
    final raw = row?.deger.trim();
    return raw != null && raw.isNotEmpty && raw != '[]';
  }

  void _armFeedbackRetryTimer() {
    if (_disposed || _paused || !enableBackgroundTimers) return;
    _feedbackRetryTimer?.cancel();
    final delay = _feedbackDelayForAttempt(
      _feedbackRetryAttempts <= 0 ? 1 : _feedbackRetryAttempts,
    );
    _feedbackRetryTimer = Timer(delay, () async {
      if (_disposed || _paused) return;
      await flushAuxiliaryQueues();
    });
  }

  /// Yeni bir geri bildirim çevrimdışı kuyruğa alındığında arka plan yeniden
  /// deneme döngüsünü başlatır (kuyruk boşalana dek düzenli aralıklarla dener).
  void scheduleFeedbackRetry() {
    if (_disposed || _paused || !enableBackgroundTimers) return;
    _feedbackRetryAttempts = 1;
    _armFeedbackRetryTimer();
  }

  /// Hesap silme veya çıkış gibi kritik işlemler sırasında eşzamanlı arka plan
  /// yazımlarını duraklatır; işlem hata alıp yarıda kesilirse kilidi kaldırır.
  Future<T> runPaused<T>(Future<T> Function() action) async {
    _paused = true;
    _debounceTimer?.cancel();
    _backoffTimer?.cancel();
    _feedbackRetryTimer?.cancel();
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
    if (_disposed || _paused || db == null) return false;
    if (uid == null || uid.isEmpty) {
      await flushAuxiliaryQueues();
      return false;
    }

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

      if (await _hasPendingFeedback(db)) {
        _feedbackRetryAttempts++;
        _armFeedbackRetryTimer();
      } else {
        _feedbackRetryAttempts = 0;
        _feedbackRetryTimer?.cancel();
        _feedbackRetryTimer = null;
      }

      if (ok) {
        _consecutiveFailures = 0;
        final updater = contentUpdater;
        if (updater != null) {
          unawaited(
            updater.downloadMissingLearnedWordPackages(
              userDb: db,
              networkChecker: networkChecker,
            ),
          );
        }
      } else {
        _consecutiveFailures++;
        if (enableBackgroundTimers) {
          final delay = syncBackoffForAttempt(_consecutiveFailures);
          _backoffTimer?.cancel();
          _backoffTimer = Timer(delay, () {
            if (!_disposed && _boundUid == uid) {
              unawaited(triggerNow());
            }
          });
        }
      }
      return ok;
    } catch (_) {
      if (!_disposed && _boundUid == uid) {
        _consecutiveFailures++;
        if (enableBackgroundTimers) {
          final delay = syncBackoffForAttempt(_consecutiveFailures);
          _backoffTimer?.cancel();
          _backoffTimer = Timer(delay, () {
            if (!_disposed && _boundUid == uid) {
              unawaited(triggerNow());
            }
          });
        }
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
    _feedbackRetryTimer?.cancel();
    _feedbackRetryTimer = null;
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
  // AppConfig bağımlılığını izle.
  ref.watch(appConfigProvider);
  final coordinator = SyncCoordinator(
    syncService: ref.watch(syncServiceProvider),
    contentUpdater: ref.watch(contentUpdaterProvider),
    networkChecker: ref.watch(networkCheckerProvider),
    enableBackgroundTimers: ref.watch(enableLiveDueTimerProvider),
  );
  ref.onDispose(coordinator.dispose);

  final uid = ref.watch(activeAccountUidProvider);
  final db = ref.watch(userDatabaseProvider);
  coordinator.bind(uid: uid, db: db);

  return coordinator;
});
