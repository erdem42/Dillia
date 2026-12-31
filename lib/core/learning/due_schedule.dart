import 'dart:convert';

import '../database/user_database.dart';
import '../quota/local_day.dart';

/// Tekrar ve dinlenme vadelerinin ne zaman açılacağını hesaplayan ortak yardımcı:
/// - **1 gün ve üzeri vadeler** (`>= 1 gün`) saate göre değil, **yerel takvim
///   gününe göre** (o günün yerel `00:00:00.000` başlangıcında) açılır.
/// - **1 günden kısa vadeler** (ör. 1 dakikalık öğrenme adımı) saate göre açılır.
class DueSchedule {
  const DueSchedule._();

  /// Yaz saati geçişlerini de kapsayan 1 günlük vade eşiği (23 saat).
  static const int oneDayIntervalThresholdMs = 23 * 60 * 60 * 1000;

  /// `fsrs_durumu` JSON metninden `lastReview` UTC milisaniyesini okur.
  static int? extractLastReviewUtcMs(String? fsrsDurumuJson) {
    if (fsrsDurumuJson == null || fsrsDurumuJson.isEmpty) return null;
    try {
      final decoded = jsonDecode(fsrsDurumuJson);
      if (decoded is Map<String, dynamic>) {
        final raw = decoded['lastReview'];
        if (raw is String && raw.isNotEmpty) {
          return DateTime.parse(raw).toUtc().millisecondsSinceEpoch;
        }
      }
    } catch (_) {}
    return null;
  }

  /// Verilen hedef UTC zamanını; başlangıç zamanına göre vadesi `>= 1 gün` ise
  /// hedef günün **yerel `00:00:00.000`** anına (UTC ms olarak) çeker, `< 1 gün`
  /// ise kendi saatinde bırakır.
  static int? effectiveOpenUtcMs({
    required int? targetUtcMs,
    int? referenceStartUtcMs,
  }) {
    if (targetUtcMs == null) return null;
    if (referenceStartUtcMs != null &&
        (targetUtcMs - referenceStartUtcMs) >= oneDayIntervalThresholdMs) {
      final localDt =
          DateTime.fromMillisecondsSinceEpoch(targetUtcMs, isUtc: true)
              .toLocal();
      return DateTime(localDt.year, localDt.month, localDt.day)
          .toUtc()
          .millisecondsSinceEpoch;
    }
    return targetUtcMs;
  }

  /// Bir `word_progress` satırının gerçek tekrar açılış zamanı (`siradakiTekrar`).
  static int? effectiveDueUtcMsForRow(WordProgressRow row) {
    final startMs =
        extractLastReviewUtcMs(row.fsrsDurumu) ?? row.guncellemeZamani;
    return effectiveOpenUtcMs(
      targetUtcMs: row.siradakiTekrar,
      referenceStartUtcMs: startMs,
    );
  }

  /// Bir `word_progress` satırının gerçek dinlenme bitiş zamanı (`dinlenmeBitis`).
  static int? effectiveRestUntilUtcMsForRow(WordProgressRow row) {
    return effectiveOpenUtcMs(
      targetUtcMs: row.dinlenmeBitis,
      referenceStartUtcMs: row.guncellemeZamani,
    );
  }

  /// Satır şu anda dinlenmede mi?
  static bool isRowResting(WordProgressRow row, {required int nowUtcMs}) {
    final effRest = effectiveRestUntilUtcMsForRow(row);
    return effRest != null && effRest > nowUtcMs;
  }

  /// Satırın tekrar vakti şu an itibarıyla geldi mi?
  static bool isRowDue(WordProgressRow row, {required int nowUtcMs}) {
    if (!row.ilkOgrenmeBitti) return false;
    if (isRowResting(row, nowUtcMs: nowUtcMs)) return false;
    final effDue = effectiveDueUtcMsForRow(row);
    return effDue != null && effDue <= nowUtcMs;
  }

  /// Satırın tekrar vakti yarınki yerel takvim gününde mi açılacak?
  static bool isRowDueTomorrow(
    WordProgressRow row, {
    required DateTime nowLocal,
  }) {
    if (!row.ilkOgrenmeBitti) return false;
    final nowUtcMs = nowLocal.toUtc().millisecondsSinceEpoch;
    if (isRowResting(row, nowUtcMs: nowUtcMs)) return false;
    final effDue = effectiveDueUtcMsForRow(row);
    if (effDue == null || effDue <= nowUtcMs) return false;
    final dueLocal =
        DateTime.fromMillisecondsSinceEpoch(effDue, isUtc: true).toLocal();
    final tomorrowDay = LocalDay.fromDateTime(nowLocal).addDays(1);
    return LocalDay.fromDateTime(dueLocal) == tomorrowDay;
  }
}
