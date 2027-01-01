import 'dart:convert';

import '../config/app_config.dart';
import '../database/user_database.dart';
import '../theme/app_colors.dart';

/// Kullanıcının biriken tekrarlar için oluşturduğu özel klasör modeli.
class CustomReviewFolder {
  const CustomReviewFolder({
    required this.id,
    required this.name,
    required this.kaynak,
    required this.wordIds,
    required this.createdAtMs,
  });

  final String id;
  final String name;
  final String kaynak; // 'sistem' veya 'kendi'
  final List<String> wordIds;
  final int createdAtMs;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'kaynak': kaynak,
        'wordIds': wordIds,
        'createdAtMs': createdAtMs,
      };

  factory CustomReviewFolder.fromJson(Map<String, dynamic> json) =>
      CustomReviewFolder(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        kaynak: (json['kaynak'] as String?) ?? 'sistem',
        wordIds: (json['wordIds'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toList(),
        createdAtMs: (json['createdAtMs'] as int?) ?? 0,
      );
}

/// Kullanıcı tercihleri ve yerel uygulama durumu (`user.db` `app_settings` tablosu).
/// Ekranlar veritabanına doğrudan erişmez; bu repository'yi kullanır.
class SettingsRepository {
  SettingsRepository(this._db, this._config);

  final UserDatabase _db;
  final AppConfig _config;
  static int _lastIssuedMs = 0;

  static int _resolveNowMs(DateTime? nowUtc) {
    if (nowUtc != null) return nowUtc.millisecondsSinceEpoch;
    final wallMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final nextMs = wallMs > _lastIssuedMs ? wallMs : _lastIssuedMs + 1;
    _lastIssuedMs = nextMs;
    return nextMs;
  }

  static const String keySoundEnabled = 'ses_acik';
  static const String keyReminderEnabled = 'hatirlatma_acik';
  static const String keyReminderHour = 'hatirlatma_saati';
  static const String keyThemePreset = 'tema_secimi';
  static const String keyPreferredLevel = 'tercih_seviye';
  static const String keyAppLanguage = 'uygulama_dili';
  static const String keyOnboardingDone = 'onboarding_v2_tamam';
  static const String keyKnownSystemWords = 'bilinen_sistem_kelimeleri';
  static const String keyMarkedDifficultWords = 'isaretli_zor_kelimeler';
  static const String keyUnmarkedAutoDifficultWords =
      'cikarilan_oto_zor_kelimeler';
  static const String keyDeletedLearnedSystemWords =
      'silinen_sistem_kelimeleri';
  static const String keySystemWordNotes = 'sistem_kelime_notlari';
  static const String keyCustomReviewFolders = 'ozel_tekrar_klasorleri';
  static const String keyFeedbackHistory = 'iyilestirme_onerileri_gecmisi';
  static const String keyPendingFeedbackQueue = 'bekleyen_geribildirim_kuyrugu';
  static const String keyZiplaLevel = 'zipla_seviye';
  static const String keyZiplaBestLevel = 'zipla_en_iyi_seviye';
  static const String keyZiplaBestScore = 'zipla_en_iyi_skor';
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
    keyKnownSystemWords,
    keyMarkedDifficultWords,
    keyUnmarkedAutoDifficultWords,
    keyDeletedLearnedSystemWords,
    keySystemWordNotes,
    keyCustomReviewFolders,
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
      .map((row) => row?.deger)
      .distinct();

  Future<void> setString(String key, String value, {DateTime? nowUtc}) async {
    final ms = _resolveNowMs(nowUtc);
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

  /// Kullanıcının elle "Zorlanılan" olarak işaretlediği kelime kimlikleri.
  Future<Set<String>> getMarkedDifficultWordIds() async =>
      _parseKnownSystemWordIds(await getString(keyMarkedDifficultWords));

  Stream<Set<String>> watchMarkedDifficultWordIds() =>
      watchString(keyMarkedDifficultWords).map(_parseKnownSystemWordIds);

  Future<Set<String>> getUnmarkedAutoDifficultWordIds() async =>
      _parseKnownSystemWordIds(await getString(keyUnmarkedAutoDifficultWords));

  Stream<Set<String>> watchUnmarkedAutoDifficultWordIds() =>
      watchString(keyUnmarkedAutoDifficultWords).map(_parseKnownSystemWordIds);

  Future<void> setWordDifficultMarked(
    String wordId, {
    required bool marked,
  }) async {
    final markedSet = await getMarkedDifficultWordIds();
    final unmarkedAutoSet = await getUnmarkedAutoDifficultWordIds();
    if (marked) {
      markedSet.add(wordId);
      unmarkedAutoSet.remove(wordId);
    } else {
      markedSet.remove(wordId);
      unmarkedAutoSet.add(wordId);
    }
    await setString(keyMarkedDifficultWords, jsonEncode(markedSet.toList()));
    await setString(
      keyUnmarkedAutoDifficultWords,
      jsonEncode(unmarkedAutoSet.toList()),
    );
  }

  /// Kelime 7 gün dinlenmeye alındığında hem elle işaretli hem de otomatik
  /// çıkarılan zor kelime kayıtlarını temizler.
  Future<void> clearWordDifficultOverrides(String wordId) async {
    final markedSet = await getMarkedDifficultWordIds();
    final unmarkedAutoSet = await getUnmarkedAutoDifficultWordIds();
    if (markedSet.remove(wordId)) {
      await setString(keyMarkedDifficultWords, jsonEncode(markedSet.toList()));
    }
    if (unmarkedAutoSet.remove(wordId)) {
      await setString(
        keyUnmarkedAutoDifficultWords,
        jsonEncode(unmarkedAutoSet.toList()),
      );
    }
  }

  /// Kullanıcı daha önce otomatik zor listesinden çıkardığı bir kelimeyi yeni
  /// bir tekrarda tekrar yanlış yaptığında çıkarma istisnasını kaldırır.
  Future<void> clearUnmarkedAutoDifficult(String wordId) async {
    final unmarkedAutoSet = await getUnmarkedAutoDifficultWordIds();
    if (unmarkedAutoSet.remove(wordId)) {
      await setString(
        keyUnmarkedAutoDifficultWords,
        jsonEncode(unmarkedAutoSet.toList()),
      );
    }
  }

  /// Kullanıcının öğrenilen listesinden sildiği sistem kelimeleri (`wordId -> deletedAtMs`).
  Future<Map<String, int>> getDeletedLearnedSystemWords() async =>
      _parseDeletedMap(await getString(keyDeletedLearnedSystemWords));

  Stream<Map<String, int>> watchDeletedLearnedSystemWords() =>
      watchString(keyDeletedLearnedSystemWords).map(_parseDeletedMap);

  static Map<String, int> _parseDeletedMap(String? raw) {
    if (raw == null || raw.isEmpty) return <String, int>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return {
          for (final entry in decoded.entries)
            if (entry.key is String && entry.value is int)
              entry.key as String: entry.value as int,
        };
      }
    } catch (_) {}
    return <String, int>{};
  }

  Future<void> recordDeletedLearnedSystemWord(
    String wordId, {
    DateTime? nowUtc,
  }) async {
    final ms = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    final current = await getDeletedLearnedSystemWords();
    current[wordId] = ms;
    await setString(keyDeletedLearnedSystemWords, jsonEncode(current));
  }

  Future<void> clearDeletedLearnedSystemWord(String wordId) async {
    final current = await getDeletedLearnedSystemWords();
    if (current.remove(wordId) != null) {
      await setString(keyDeletedLearnedSystemWords, jsonEncode(current));
    }
  }

  /// Öğrenilen sistem kelimelerine eklenen kullanıcı notları (`wordId -> note`).
  Future<Map<String, String>> getSystemWordNotes() async =>
      _parseStringMap(await getString(keySystemWordNotes));

  Stream<Map<String, String>> watchSystemWordNotes() =>
      watchString(keySystemWordNotes).map(_parseStringMap);

  static Map<String, String> _parseStringMap(String? raw) {
    if (raw == null || raw.isEmpty) return <String, String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return {
          for (final entry in decoded.entries)
            if (entry.key is String &&
                entry.value is String &&
                (entry.value as String).trim().isNotEmpty)
              entry.key as String: (entry.value as String).trim(),
        };
      }
    } catch (_) {}
    return <String, String>{};
  }

  Future<void> setSystemWordNote(String wordId, String? note) async {
    final current = Map<String, String>.from(await getSystemWordNotes());
    final clean = note?.trim() ?? '';
    if (clean.isEmpty) {
      current.remove(wordId);
    } else {
      final clipped = clean.length > 300 ? clean.substring(0, 300) : clean;
      current[wordId] = clipped;
    }
    await setString(keySystemWordNotes, jsonEncode(current));
  }

  /// Biriken tekrarlar için özel kullanıcı klasörleri.
  Future<List<CustomReviewFolder>> getCustomReviewFolders() async =>
      _parseCustomFolders(await getString(keyCustomReviewFolders));

  Stream<List<CustomReviewFolder>> watchCustomReviewFolders() =>
      watchString(keyCustomReviewFolders).map(_parseCustomFolders);

  static List<CustomReviewFolder> _parseCustomFolders(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(CustomReviewFolder.fromJson)
          .where((f) => f.id.isNotEmpty && f.name.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveCustomReviewFolder(CustomReviewFolder folder) async {
    final current = List<CustomReviewFolder>.from(
      await getCustomReviewFolders(),
    );
    final idx = current.indexWhere((f) => f.id == folder.id);
    if (idx >= 0) {
      current[idx] = folder;
    } else {
      current.insert(0, folder);
    }
    await setString(
      keyCustomReviewFolders,
      jsonEncode([for (final f in current) f.toJson()]),
    );
  }

  Future<void> deleteCustomReviewFolder(String folderId) async {
    final current = (await getCustomReviewFolders())
        .where((f) => f.id != folderId)
        .toList();
    await setString(
      keyCustomReviewFolders,
      jsonEncode([for (final f in current) f.toJson()]),
    );
  }

  /// İyileştirme önerisi kaydını yerel geçmişe ekler ve son öneriyi günceller.
  Future<void> appendFeedbackRecord(Map<String, Object?> record) async {
    final message = (record['mesaj'] as String?) ?? '';
    if (message.isNotEmpty) {
      await setString('son_iyilestirme_onerisi', message);
    }
    final raw = await getString(keyFeedbackHistory);
    final history = <Map<String, Object?>>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            history.add(Map<String, Object?>.from(item));
          }
        }
      } catch (_) {}
    }
    history.insert(0, record);
    if (history.length > 30) {
      history.removeRange(30, history.length);
    }
    await setString(keyFeedbackHistory, jsonEncode(history));
  }

  /// Çevrimdışıyken gönderilemeyen geri bildirimlerin yerel kuyruğunu döner.
  Future<List<Map<String, Object?>>> getPendingFeedbackQueue() async {
    final raw = await getString(keyPendingFeedbackQueue);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return [
        for (final item in decoded)
          if (item is Map<String, dynamic> &&
              (item['id'] as String?)?.isNotEmpty == true)
            Map<String, Object?>.from(item),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Gönderilemeyen geri bildirimi yerel kuyruğa ekler (aynı `id` varsa tekilleştirir).
  Future<void> enqueuePendingFeedback(Map<String, Object?> record) async {
    final id = record['id'] as String?;
    if (id == null || id.isEmpty) return;
    final current = List<Map<String, Object?>>.from(
      await getPendingFeedbackQueue(),
    );
    current.removeWhere((item) => item['id'] == id);
    current.add(Map<String, Object?>.from(record));
    if (current.length > 50) {
      current.removeRange(0, current.length - 50);
    }
    await setString(keyPendingFeedbackQueue, jsonEncode(current));
  }

  /// Başarıyla gönderilen geri bildirimi yerel kuyruktan çıkarır.
  Future<void> removePendingFeedback(String id) async {
    final current = List<Map<String, Object?>>.from(
      await getPendingFeedbackQueue(),
    );
    final before = current.length;
    current.removeWhere((item) => item['id'] == id);
    if (current.length != before) {
      await setString(keyPendingFeedbackQueue, jsonEncode(current));
    }
  }

  /// Zıpla oyununun yerelde kayıtlı seviye ve rekor bilgisini okur.
  Future<({int level, int bestLevel, int bestScore})> getZiplaProgress() async {
    final lvl = int.tryParse((await getString(keyZiplaLevel)) ?? '') ?? 1;
    final bestLvl =
        int.tryParse((await getString(keyZiplaBestLevel)) ?? '') ?? 1;
    final bestScore =
        int.tryParse((await getString(keyZiplaBestScore)) ?? '') ?? 0;
    final safeLevel = lvl < 1 ? 1 : lvl;
    final safeBestLevel = bestLvl < safeLevel ? safeLevel : bestLvl;
    final safeBestScore = bestScore < 0 ? 0 : bestScore;
    return (
      level: safeLevel,
      bestLevel: safeBestLevel,
      bestScore: safeBestScore,
    );
  }

  /// Zıpla oyununun seviye ve rekorunu yerelde kaydeder.
  Future<void> saveZiplaProgress({
    required int level,
    required int bestLevel,
    int? bestScore,
  }) async {
    final safeLevel = level < 1 ? 1 : level;
    final safeBest = bestLevel < safeLevel ? safeLevel : bestLevel;
    await setString(keyZiplaLevel, '$safeLevel');
    await setString(keyZiplaBestLevel, '$safeBest');
    if (bestScore != null) {
      final prev =
          int.tryParse((await getString(keyZiplaBestScore)) ?? '') ?? 0;
      if (bestScore > prev) {
        await setString(keyZiplaBestScore, '$bestScore');
      }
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
