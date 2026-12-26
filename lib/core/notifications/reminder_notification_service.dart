import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/system_settings_launcher.dart';
import '../repositories/settings_repository.dart';

enum ReminderSyncOutcome {
  scheduled,
  cancelled,
  permissionDenied,
}

/// Yerel günlük hatırlatma bildirim servisi.
///
/// `com.dillia.dillia/system` kanalı üzerinden:
/// - Android'de monokrom `ic_stat_dillia` ikonu, `IMPORTANCE_HIGH` kanalı ve
///   `setExactAndAllowWhileIdle` tam zamanlı alarmı ile,
/// - iOS'ta ön plan `UNUserNotificationCenterDelegate` + günlük takvim
///   tetikleyicisi ile çalışır.
/// - İzin kapalıysa sahte şekilde "açık" kalmaz; [ReminderSyncOutcome.permissionDenied]
///   döndürerek kullanıcıyı uygulama bildirim ayarlarına yönlendirir.
abstract interface class ReminderNotificationService {
  Future<bool> areNotificationsEnabled();

  Future<bool> requestPermission();

  Future<bool> scheduleDaily({
    required String hourMinute,
    String title,
    String body,
  });

  Future<bool> showTestNotification({
    String title,
    String body,
  });

  Future<bool> cancelDaily();

  Future<ReminderSyncOutcome> syncWithSettings(
    SettingsRepository settings, {
    bool requestPermissionIfNeeded = false,
    String title = 'Dillia',
    String body = 'Bugünkü kelimelerin ve tekrarların seni bekliyor.',
  });
}

class PlatformReminderNotificationService
    implements ReminderNotificationService {
  const PlatformReminderNotificationService();

  static (int, int) parseHourMinute(String raw) {
    final parts = raw.trim().split(':');
    final h = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 20) : 20;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return (h.clamp(0, 23), m.clamp(0, 59));
  }

  @override
  Future<bool> areNotificationsEnabled() async {
    try {
      final enabled = await SystemSettingsLauncher.channel
          .invokeMethod<bool>('areNotificationsEnabled');
      return enabled ?? true;
    } on MissingPluginException {
      // Masaüstü ve widget test ortamında eklenti yokken engelleme yapma.
      return true;
    } catch (_) {
      return true;
    }
  }

  @override
  Future<bool> requestPermission() async {
    try {
      final granted = await SystemSettingsLauncher.channel
          .invokeMethod<bool>('requestNotificationPermission');
      return granted ?? true;
    } on MissingPluginException {
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> scheduleDaily({
    required String hourMinute,
    String title = 'Dillia',
    String body = 'Bugünkü kelimelerin ve tekrarların seni bekliyor.',
  }) async {
    final (hour, minute) = parseHourMinute(hourMinute);
    try {
      final ok = await SystemSettingsLauncher.channel.invokeMethod<bool>(
        'scheduleDailyReminder',
        <String, Object?>{
          'hour': hour,
          'minute': minute,
          'title': title,
          'body': body,
        },
      );
      return ok ?? true;
    } on MissingPluginException {
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> showTestNotification({
    String title = 'Dillia',
    String body = 'Bildirimler aktif! Günlük hatırlatman zamanında gelecek.',
  }) async {
    try {
      final granted = await requestPermission();
      if (!granted) return false;
      final ok = await SystemSettingsLauncher.channel.invokeMethod<bool>(
        'showTestNotification',
        <String, Object?>{
          'title': title,
          'body': body,
        },
      );
      return ok ?? false;
    } on MissingPluginException {
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> cancelDaily() async {
    try {
      final ok = await SystemSettingsLauncher.channel
          .invokeMethod<bool>('cancelDailyReminder');
      return ok ?? true;
    } on MissingPluginException {
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<ReminderSyncOutcome> syncWithSettings(
    SettingsRepository settings, {
    bool requestPermissionIfNeeded = false,
    String title = 'Dillia',
    String body = 'Bugünkü kelimelerin ve tekrarların seni bekliyor.',
  }) async {
    final enabled = await settings.isReminderEnabled();
    if (!enabled) {
      await cancelDaily();
      return ReminderSyncOutcome.cancelled;
    }

    var permitted = true;
    if (requestPermissionIfNeeded) {
      permitted = await requestPermission();
    } else {
      permitted = await areNotificationsEnabled();
    }

    if (!permitted) {
      await settings.setReminderEnabled(false);
      await cancelDaily();
      return ReminderSyncOutcome.permissionDenied;
    }

    final hourMinute = await settings.getReminderHour();
    final scheduled = await scheduleDaily(
      hourMinute: hourMinute,
      title: title,
      body: body,
    );
    if (!scheduled) {
      await settings.setReminderEnabled(false);
      return ReminderSyncOutcome.permissionDenied;
    }
    return ReminderSyncOutcome.scheduled;
  }
}

final reminderNotificationServiceProvider =
    Provider<ReminderNotificationService>(
  (ref) => const PlatformReminderNotificationService(),
);
