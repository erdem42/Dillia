import 'dart:async';

import 'package:drift/drift.dart';

import '../config/app_config.dart';
import '../database/user_database.dart';
import '../entitlements/entitlements.dart';
import '../repositories/review_repository.dart';
import 'daily_quota_calculator.dart';
import 'local_day.dart';
import 'server_clock_tracker.dart';

/// Günlük hak durumunu `user.db` (`tekrar_olaylari` + `app_settings`)
/// üzerinden okur, sunucu zamanı farkını doğrular, gece yarısı geçişinde
/// otomatik yeniler ve `en_buyuk_yerel_gun` kaydını güncel tutar.
class QuotaRepository {
  QuotaRepository(
    this._db,
    AppConfig config, {
    this.serverClockTracker,
  }) : _calculator = DailyQuotaCalculator(config);

  static const String maxSeenDayKey = 'en_buyuk_yerel_gun';

  final UserDatabase _db;
  final DailyQuotaCalculator _calculator;
  final ServerClockTracker? serverClockTracker;

  Future<LocalDay?> getMaxSeenDay() async {
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.anahtar.equals(maxSeenDayKey)))
        .getSingleOrNull();
    if (row == null) return null;
    return LocalDay.parse(row.deger);
  }

  Future<void> _saveMaxSeenDay(LocalDay day, int nowMs) async {
    await _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            anahtar: maxSeenDayKey,
            deger: day.iso,
            guncellemeZamani: nowMs,
          ),
        );
  }

  /// Bugünün hak durumunu olaylardan hesaplar ve gördüğü en büyük günü saklar.
  /// [serverNowLocal] açıkça verilmemişse varsa monotonik doğrulanmış sunucu
  /// zamanını (`ServerClockTracker`) kullanır.
  Future<DailyQuotaStatus> loadTodayStatus({
    required DateTime nowLocal,
    DateTime? serverNowLocal,
    required Entitlements entitlements,
  }) async {
    final resolvedServerNow =
        serverNowLocal ?? serverClockTracker?.estimatedServerNowLocal();
    final deviceDay = LocalDay.fromDateTime(nowLocal);
    final serverDay = resolvedServerNow != null
        ? LocalDay.fromDateTime(resolvedServerNow)
        : null;
    final maxSeen = await getMaxSeenDay();

    final dayResolved = _calculator.resolveEffectiveDay(
      deviceLocalDay: deviceDay,
      maxSeenDay: maxSeen,
      serverLocalDay: serverDay,
    );

    if (maxSeen == null || dayResolved.updatedMaxSeenDay != maxSeen) {
      await _saveMaxSeenDay(
        dayResolved.updatedMaxSeenDay,
        nowLocal.toUtc().millisecondsSinceEpoch,
      );
    }

    final rows = await (_db.select(_db.tekrarOlaylari)
          ..where((t) => t.yerelGun.equals(dayResolved.effectiveDay.iso)))
        .get();

    final events = rows.map((r) {
      final tur = switch (r.tur) {
        'ilk_ogrenme_tamam' => ReviewEventType.ilkOgrenmeTamam,
        'reklam_odulu' => ReviewEventType.reklamOdulu,
        _ => ReviewEventType.tekrar,
      };
      return QuotaEvent(olayId: r.olayId, yerelGun: r.yerelGun, tur: tur);
    });

    return _calculator.calculate(
      deviceLocalDay: deviceDay,
      maxSeenDay: maxSeen,
      serverLocalDay: serverDay,
      events: events,
      entitlements: entitlements,
    );
  }

  /// Bugünün hak durumunu `tekrar_olaylari`, `app_settings` değişimlerini VE
  /// yerel gece yarısı (`00:00`) geçişini dinleyerek reaktif yayar (Y7 düzeltmesi).
  Stream<DailyQuotaStatus> watchTodayStatus({
    DateTime Function()? nowProvider,
    DateTime? serverNowLocal,
    required Entitlements entitlements,
  }) {
    late StreamController<DailyQuotaStatus> controller;
    StreamSubscription<Set<TableUpdate>>? sub;
    Timer? midnightTimer;
    var emitting = false;
    var needsAnother = false;

    DateTime currentNow() => nowProvider != null ? nowProvider() : DateTime.now();

    Future<void> emitLatest() async {
      if (emitting) {
        needsAnother = true;
        return;
      }
      emitting = true;
      try {
        do {
          needsAnother = false;
          final status = await loadTodayStatus(
            nowLocal: currentNow(),
            serverNowLocal: serverNowLocal,
            entitlements: entitlements,
          );
          if (!controller.isClosed) {
            controller.add(status);
          }
        } while (needsAnother && !controller.isClosed);
      } catch (e, st) {
        if (!controller.isClosed) {
          controller.addError(e, st);
        }
      } finally {
        emitting = false;
      }
    }

    void scheduleNextMidnightTick() {
      midnightTimer?.cancel();
      final now = currentNow();
      final nextMidnight = DateTime(now.year, now.month, now.day + 1);
      final wait = nextMidnight.difference(now) + const Duration(seconds: 1);
      midnightTimer = Timer(
        wait.isNegative ? const Duration(seconds: 5) : wait,
        () {
          if (controller.isClosed) return;
          emitLatest();
          scheduleNextMidnightTick();
        },
      );
    }

    controller = StreamController<DailyQuotaStatus>(
      onListen: () {
        sub = _db
            .tableUpdates(
              TableUpdateQuery.onAllTables([
                _db.tekrarOlaylari,
                _db.appSettings,
              ]),
            )
            .listen((_) => emitLatest());
        scheduleNextMidnightTick();
        emitLatest();
      },
      onCancel: () async {
        midnightTimer?.cancel();
        midnightTimer = null;
        await sub?.cancel();
      },
    );
    return controller.stream;
  }
}
