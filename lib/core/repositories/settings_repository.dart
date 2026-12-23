import 'dart:convert';

import '../config/app_config.dart';
import '../database/user_database.dart';
import '../theme/app_colors.dart';

/// Kullanıcı tercihleri ve yerel uygulama durumu (`user.db` `app_settings` tablosu).
/// Ekranlar veritabanına doğrudan erişmez; bu repository'yi kullanır.
class SettingsRepository {
  SettingsRepository(this._db, this._config);

  final UserDatabase _db;
  final AppConfig _config;

  static const String keySoundEnabled = 'ses_acik';
  static const String keyReminderEnabled = 'hatirlatma_acik';
  static const String keyReminderHour = 'hatirlatma_saati';
  static const String keyThemePreset = 'tema_secimi';
  static const String keyPreferredLevel = 'tercih_seviye';
  static const String keyAppLanguage = 'uygulama_dili';
  static const String keyOnboardingDone = 'onboarding_tamam';
  static const String keyKnownSystemWords = 'bilinen_sistem_kelimeleri';
  static const String keyBackupCardDismissedMs = 'yedekle_karti_kapatildi_ms';
  static const String keyLocalMediaNoticeShown =
      'yerel_medya_uyarisi_gosterildi';

  /// Buluta yedeklenebilir kullanıcı tercihleri (P15).
  static const Set<String> syncableSettingKeys = {
    keySoundEnabled,
    keyReminderEnabled,
    keyReminderHour,
    keyThemePreset,
    keyPreferredLevel,
    keyAppLanguage,
  };

  Future<String?> getString(String key) async {
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.anahtar.equals(key)))
        .getSingleOrNull();
    return row?.deger;
  }

  Future<void> setString(String key, String value, {DateTime? nowUtc}) async {
    final ms = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    await _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            anahtar: key,
            deger: value,
            guncellemeZamani: ms,
          ),
        );
  }

  Future<bool> isSoundEnabled() async {
    final val = await getString(keySoundEnabled);
    return val != '0';
  }

  Future<void> setSoundEnabled(bool enabled) =>
      setString(keySoundEnabled, enabled ? '1' : '0');

  Future<bool> isReminderEnabled() async {
    final val = await getString(keyReminderEnabled);
    return val == '1';
  }

  Future<void> setReminderEnabled(bool enabled) =>
      setString(keyReminderEnabled, enabled ? '1' : '0');

  Future<String> getReminderHour() async =>
      (await getString(keyReminderHour)) ?? '20:00';

  Future<void> setReminderHour(String hour) =>
      setString(keyReminderHour, hour);

  Future<AppThemePreset> getThemePreset() async =>
      AppThemePreset.fromId(await getString(keyThemePreset));

  Future<void> setThemePreset(AppThemePreset preset) =>
      setString(keyThemePreset, preset.id);

  /// Kullanıcının tercih ettiği kelime seviyesi (`null` veya boş = Tümü).
  Future<String?> getPreferredLevel() async {
    final raw = await getString(keyPreferredLevel);
    if (raw == null || raw.trim().isEmpty) return null;
    return raw.trim();
  }

  Future<void> setPreferredLevel(String? level) =>
      setString(keyPreferredLevel, level?.trim() ?? '');

  /// Uygulama / açıklama dili (varsayılan `tr`).
  Future<String> getAppLanguage() async =>
      (await getString(keyAppLanguage)) ?? 'tr';

  Future<void> setAppLanguage(String langCode) =>
      setString(keyAppLanguage, langCode);

  Future<bool> isOnboardingCompleted() async =>
      (await getString(keyOnboardingDone)) == '1';

  Future<void> setOnboardingCompleted(bool completed) =>
      setString(keyOnboardingDone, completed ? '1' : '0');

  Future<bool> isLocalMediaNoticeShown() async =>
      (await getString(keyLocalMediaNoticeShown)) == '1';

  Future<void> markLocalMediaNoticeShown() =>
      setString(keyLocalMediaNoticeShown, '1');

  /// Kelime seçme ekranında "Biliyorum" denerek atlanan sistem kelimeleri.
  Future<Set<String>> getKnownSystemWordIds() async {
    final raw = await getString(keyKnownSystemWords);
    if (raw == null || raw.isEmpty) return <String>{};
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.whereType<String>().toSet();
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> addKnownSystemWordId(String wordId) async {
    final current = await getKnownSystemWordIds();
    if (current.add(wordId)) {
      await setString(keyKnownSystemWords, jsonEncode(current.toList()));
    }
  }

  Future<void> removeKnownSystemWordId(String wordId) async {
    final current = await getKnownSystemWordIds();
    if (current.remove(wordId)) {
      await setString(keyKnownSystemWords, jsonEncode(current.toList()));
    }
  }

  /// "İlerlemeni yedekle" kartı kapatılınca zamanını kaydeder (spec bölüm 21, P15).
  Future<void> dismissBackupCard({DateTime? nowUtc}) async {
    final ms = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    await setString(keyBackupCardDismissedMs, '$ms');
  }

  /// Hesapsız kullanıcıya "İlerlemeni yedekle" kartı gösterilmeli mi?
  /// Kural (spec bölüm 21, P15):
  /// - Giriş yapılmışsa gösterilmez.
  /// - İlk `yedekleKartiIlkKelime` (20) öğrenilen kelimeden önce gösterilmez.
  /// - Kapatıldıysa `yedekleKartiTekrarGun` (7) gün sonra tekrar gösterilir.
  Future<bool> shouldShowBackupCard({
    required bool isSignedIn,
    required int totalLearnedWords,
    DateTime? nowUtc,
  }) async {
    if (isSignedIn) return false;
    if (totalLearnedWords < _config.yedekleKartiIlkKelime) return false;

    final raw = await getString(keyBackupCardDismissedMs);
    if (raw == null) return true;
    final dismissedMs = int.tryParse(raw);
    if (dismissedMs == null) return true;

    final nowMs = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    final cooldownMs =
        Duration(days: _config.yedekleKartiTekrarGun).inMilliseconds;
    return (nowMs - dismissedMs) >= cooldownMs;
  }
}
