import '../config/app_config.dart';
import '../database/user_database.dart';
import '../repositories/review_repository.dart';
import 'daily_quota_calculator.dart';
import 'local_day.dart';

/// Günlük hak durumunu `user.db` (`tekrar_olaylari` + `app_settings`)
/// üzerinden okur ve `en_buyuk_yerel_gun` kaydını güncel tutar.
class QuotaRepository {
  QuotaRepository(this._db, AppConfig config)
      : _calculator = DailyQuotaCalculator(config);

  static const String maxSeenDayKey = 'en_buyuk_yerel_gun';

  final UserDatabase _db;
  final DailyQuotaCalculator _calculator;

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
  Future<DailyQuotaStatus> loadTodayStatus({
    required DateTime nowLocal,
    DateTime? serverNowLocal,
    required bool isPremium,
  }) async {
    final deviceDay = LocalDay.fromDateTime(nowLocal);
    final serverDay =
        serverNowLocal != null ? LocalDay.fromDateTime(serverNowLocal) : null;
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
      isPremium: isPremium,
    );
  }
}
