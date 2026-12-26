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
  static const String keyOnboardingDone = 'onboarding_v2_tamam';
  static const String keyKnownSystemWords = 'bilinen_sistem_kelimeleri';
  static const String keyBackupCardDismissedMs = 'yedekle_karti_kapatildi_ms';
  static const String keyLocalMediaNoticeShown =
      'yerel_medya_uyarisi_gosterildi';
  static const String keyDailyWordGoal = 'gunluk_kelime_hedefi';
  static const String keyPreferredNewWordsCount = 'tercih_yeni_kelime_sayisi';
  static const String keyPreferredReviewWordsCount =
      'tercih_tekrar_kelime_sayisi';

  /// Buluta yedeklenebilir kullanıcı tercihleri (P15).
  static const Set<String> syncableSettingKeys = {
    keySoundEnabled,
    keyReminderEnabled,
    keyReminderHour,
    keyThemePreset,
    keyPreferredLevel,
    keyAppLanguage,
    keyDailyWordGoal,
    keyPreferredNewWordsCount,
    keyPreferredReviewWordsCount,
  };

  Future<String?> getString(String key) async {
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.anahtar.equals(key)))
        .getSingleOrNull();
    return row?.deger;
  }

  Stream<String?> watchString(String key) => (_db.select(_db.appSettings)
        ..where((t) => t.anahtar.equals(key)))
      .watchSingleOrNull()
      .map((row) => row?.deger);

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

  Stream<bool> watchSoundEnabled() =>
      watchString(keySoundEnabled).map((val) => val != '0');

  Future<void> setSoundEnabled(bool enabled) =>
      setString(keySoundEnabled, enabled ? '1' : '0');

  Future<bool> isReminderEnabled() async {
    final val = await getString(keyReminderEnabled);
    return val == '1';
  }

  Stream<bool> watchReminderEnabled() =>
      watchString(keyReminderEnabled).map((val) => val == '1');

  Future<void> setReminderEnabled(bool enabled) =>
      setString(keyReminderEnabled, enabled ? '1' : '0');

  Future<String> getReminderHour() async =>
      (await getString(keyReminderHour)) ?? '20:00';

  Stream<String> watchReminderHour() =>
      watchString(keyReminderHour).map((val) => val ?? '20:00');

  Future<void> setReminderHour(String hour) =>
      setString(keyReminderHour, hour);

  Future<AppThemePreset> getThemePreset() async =>
      AppThemePreset.fromId(await getString(keyThemePreset));

  Stream<AppThemePreset> watchThemePreset() =>
      watchString(keyThemePreset).map(AppThemePreset.fromId);

  Future<void> setThemePreset(AppThemePreset preset) =>
      setString(keyThemePreset, preset.id);

  /// Kullanıcının tercih ettiği kelime seviyesi (`null` veya boş = Tümü).
  Future<String?> getPreferredLevel() async {
    final raw = await getString(keyPreferredLevel);
    if (raw == null || raw.trim().isEmpty) return null;
    return raw.trim();
  }

  Stream<String?> watchPreferredLevel() =>
      watchString(keyPreferredLevel).map((raw) {
        if (raw == null || raw.trim().isEmpty) return null;
        return raw.trim();
      });

  Future<void> setPreferredLevel(String? level) =>
      setString(keyPreferredLevel, level?.trim() ?? '');

  /// Uygulama / açıklama dili (varsayılan `tr`).
  Future<String> getAppLanguage() async =>
      (await getString(keyAppLanguage)) ?? 'tr';

  Stream<String> watchAppLanguage() =>
      watchString(keyAppLanguage).map((val) => val ?? 'tr');

  Future<void> setAppLanguage(String langCode) =>
      setString(keyAppLanguage, langCode);

  Future<bool> isOnboardingCompleted() async =>
      (await getString(keyOnboardingDone)) == '1';

  Stream<bool> watchOnboardingCompleted() =>
      watchString(keyOnboardingDone).map((val) => val == '1');

  Future<void> setOnboardingCompleted(bool completed) =>
      setString(keyOnboardingDone, completed ? '1' : '0');

  Future<bool> isLocalMediaNoticeShown() async =>
      (await getString(keyLocalMediaNoticeShown)) == '1';

  Future<void> markLocalMediaNoticeShown() =>
      setString(keyLocalMediaNoticeShown, '1');

  /// Günlük hedef kelime sayısı (varsayılan 10).
  Future<int> getDailyWordGoal() async =>
      int.tryParse((await getString(keyDailyWordGoal)) ?? '') ?? 10;

  Stream<int> watchDailyWordGoal() => watchString(keyDailyWordGoal)
      .map((raw) => int.tryParse(raw ?? '') ?? 10);

  Future<void> setDailyWordGoal(int count) =>
      setString(keyDailyWordGoal, '${count.clamp(1, 100)}');

  /// Bir yeni kelime oturumunda tercih edilen kelime sayısı (varsayılan 5).
  Future<int> getPreferredNewWordsCount() async =>
      int.tryParse((await getString(keyPreferredNewWordsCount)) ?? '') ??
      _config.kelimeSecimOnerilen;

  Stream<int> watchPreferredNewWordsCount() =>
      watchString(keyPreferredNewWordsCount).map(
        (raw) => int.tryParse(raw ?? '') ?? _config.kelimeSecimOnerilen,
      );

  Future<void> setPreferredNewWordsCount(int count) => setString(
        keyPreferredNewWordsCount,
        '${count.clamp(_config.kelimeSecimMin, _config.kelimeSecimMax)}',
      );

  /// Bir tekrar oturumunda tercih edilen kelime sayısı (varsayılan 10).
  Future<int> getPreferredReviewWordsCount() async =>
      int.tryParse((await getString(keyPreferredReviewWordsCount)) ?? '') ?? 10;

  Stream<int> watchPreferredReviewWordsCount() =>
      watchString(keyPreferredReviewWordsCount)
          .map((raw) => int.tryParse(raw ?? '') ?? 10);

  Future<void> setPreferredReviewWordsCount(int count) =>
      setString(keyPreferredReviewWordsCount, '${count.clamp(5, 50)}');

  /// Kelime seçme ekranında "Biliyorum" denerek atlanan sistem kelimeleri.
  Future<Set<String>> getKnownSystemWordIds() async {
    final raw = await getString(keyKnownSystemWords);
    return _parseKnownSystemWordIds(raw);
  }

  Stream<Set<String>> watchKnownSystemWordIds() =>
      watchString(keyKnownSystemWords).map(_parseKnownSystemWordIds);

  static Set<String> _parseKnownSystemWordIds(String? raw) {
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
    final raw = await getString(keyBackupCardDismissedMs);
    return evaluateBackupCardVisibility(
      isSignedIn: isSignedIn,
      totalLearnedWords: totalLearnedWords,
      dismissedMsRaw: raw,
      nowUtc: nowUtc,
    );
  }

  Stream<bool> watchShouldShowBackupCard({
    required bool isSignedIn,
    required int totalLearnedWords,
    DateTime? nowUtc,
  }) =>
      watchString(keyBackupCardDismissedMs).map(
        (raw) => evaluateBackupCardVisibility(
          isSignedIn: isSignedIn,
          totalLearnedWords: totalLearnedWords,
          dismissedMsRaw: raw,
          nowUtc: nowUtc,
        ),
      );

  bool evaluateBackupCardVisibility({
    required bool isSignedIn,
    required int totalLearnedWords,
    required String? dismissedMsRaw,
    DateTime? nowUtc,
  }) {
    if (isSignedIn) return false;
    if (totalLearnedWords < _config.yedekleKartiIlkKelime) return false;

    if (dismissedMsRaw == null) return true;
    final dismissedMs = int.tryParse(dismissedMsRaw);
    if (dismissedMs == null) return true;

    final nowMs = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    final cooldownMs =
        Duration(days: _config.yedekleKartiTekrarGun).inMilliseconds;
    return (nowMs - dismissedMs) >= cooldownMs;
  }
}
