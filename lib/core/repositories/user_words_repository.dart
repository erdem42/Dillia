import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../config/app_config.dart';
import '../database/content_database.dart';
import '../database/user_database.dart';
import '../learning/exercise_selector.dart';

enum WordValidationError {
  emptyWord,
  wordTooLong,
  sentenceTooLong,
  emptyListName,
}

class WordValidationException implements Exception {
  const WordValidationException(this.error);
  final WordValidationError error;

  @override
  String toString() => 'WordValidationException(${error.name})';
}

/// Liste özet bilgisi (Listeler ekranı için).
class UserListSummary {
  const UserListSummary({
    required this.list,
    required this.totalWords,
    required this.learnedWords,
    required this.canStudy,
    required this.missingForStudy,
  });

  final UserListRow list;
  final int totalWords;
  final int learnedWords;
  final bool canStudy;
  final int missingForStudy;
}

/// Kullanıcının kendi kelimeleri ve listeleri (spec bölüm 13, 20, 22, P12).
///
/// - Uzunluk sınırları `AppConfig`'den okunur (kelime 60, cümle 200).
/// - Silme gerçek silme değil `silindi = true` işaretidir (eşitlemede geri gelmez).
/// - Yerel ses/görsel dosyası sonradan silinmişse çökmez, dosyasız gibi davranır.
class UserWordsRepository {
  UserWordsRepository(this._db, this._config, {Uuid? uuid})
      : _uuid = uuid ?? const Uuid();

  final UserDatabase _db;
  final AppConfig _config;
  final Uuid _uuid;

  Future<UserListRow> createList(String name, {DateTime? nowUtc}) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const WordValidationException(WordValidationError.emptyListName);
    }
    if (trimmed.length > _config.kelimeMaxKarakter) {
      throw const WordValidationException(WordValidationError.wordTooLong);
    }

    final id = _uuid.v4();
    final nowMs = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    final companion = UserListsCompanion.insert(
      id: id,
      ad: trimmed,
      olusturmaZamani: nowMs,
      guncellemeZamani: nowMs,
    );
    await _db.into(_db.userLists).insert(companion);
    return (_db.select(_db.userLists)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Future<void> renameList(
    String listId,
    String newName, {
    DateTime? nowUtc,
  }) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) {
      throw const WordValidationException(WordValidationError.emptyListName);
    }
    if (trimmed.length > _config.kelimeMaxKarakter) {
      throw const WordValidationException(WordValidationError.wordTooLong);
    }
    final nowMs = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    await (_db.update(_db.userLists)..where((t) => t.id.equals(listId))).write(
      UserListsCompanion(
        ad: Value(trimmed),
        guncellemeZamani: Value(nowMs),
      ),
    );
  }

  /// Listeyi ve içindeki kelimeleri tek transaction'da `silindi = true` olarak işaretler (spec bölüm 22).
  Future<void> softDeleteList(String listId, {DateTime? nowUtc}) async {
    final nowMs = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    await _db.transaction(() async {
      await (_db.update(_db.userLists)..where((t) => t.id.equals(listId)))
          .write(
        UserListsCompanion(
          silindi: const Value(true),
          guncellemeZamani: Value(nowMs),
        ),
      );
      await (_db.update(_db.userWords)..where((t) => t.listeId.equals(listId)))
          .write(
        UserWordsCompanion(
          silindi: const Value(true),
          guncellemeZamani: Value(nowMs),
        ),
      );
    });
  }

  Future<UserWordRow> addWord({
    String? listeId,
    required String en,
    required String tr,
    String? ornekEn,
    String? ornekTr,
    String? gorselYolu,
    String? sesYolu,
    String? sesTuru,
    DateTime? nowUtc,
  }) async {
    final cleanEn = en.trim();
    final cleanTr = tr.trim();
    final cleanExEn = ornekEn?.trim();
    final cleanExTr = ornekTr?.trim();

    if (cleanEn.isEmpty || cleanTr.isEmpty) {
      throw const WordValidationException(WordValidationError.emptyWord);
    }
    if (cleanEn.length > _config.kelimeMaxKarakter ||
        cleanTr.length > _config.kelimeMaxKarakter) {
      throw const WordValidationException(WordValidationError.wordTooLong);
    }
    if ((cleanExEn != null && cleanExEn.length > _config.cumleMaxKarakter) ||
        (cleanExTr != null && cleanExTr.length > _config.cumleMaxKarakter)) {
      throw const WordValidationException(WordValidationError.sentenceTooLong);
    }

    final id = _uuid.v4();
    final nowMs = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;

    await _db.into(_db.userWords).insert(
          UserWordsCompanion.insert(
            id: id,
            listeId: Value(listeId),
            en: cleanEn,
            tr: cleanTr,
            ornekEn: Value(cleanExEn != null && cleanExEn.isNotEmpty
                ? cleanExEn
                : null),
            ornekTr: Value(cleanExTr != null && cleanExTr.isNotEmpty
                ? cleanExTr
                : null),
            gorselYolu: Value(gorselYolu),
            sesYolu: Value(sesYolu),
            sesTuru: Value(sesTuru),
            olusturmaZamani: nowMs,
            guncellemeZamani: nowMs,
          ),
        );
    return (_db.select(_db.userWords)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Future<UserWordRow> updateWord({
    required String wordId,
    required String en,
    required String tr,
    String? ornekEn,
    String? listeId,
    DateTime? nowUtc,
  }) async {
    final cleanEn = en.trim();
    final cleanTr = tr.trim();
    final cleanExEn = ornekEn?.trim();

    if (cleanEn.isEmpty || cleanTr.isEmpty) {
      throw const WordValidationException(WordValidationError.emptyWord);
    }
    if (cleanEn.length > _config.kelimeMaxKarakter ||
        cleanTr.length > _config.kelimeMaxKarakter) {
      throw const WordValidationException(WordValidationError.wordTooLong);
    }
    if (cleanExEn != null && cleanExEn.length > _config.cumleMaxKarakter) {
      throw const WordValidationException(WordValidationError.sentenceTooLong);
    }

    final nowMs = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    await (_db.update(_db.userWords)..where((t) => t.id.equals(wordId))).write(
      UserWordsCompanion(
        en: Value(cleanEn),
        tr: Value(cleanTr),
        ornekEn: Value(
          cleanExEn != null && cleanExEn.isNotEmpty ? cleanExEn : null,
        ),
        listeId: listeId != null ? Value(listeId) : const Value.absent(),
        guncellemeZamani: Value(nowMs),
      ),
    );
    return (_db.select(_db.userWords)..where((t) => t.id.equals(wordId)))
        .getSingle();
  }

  Future<void> clearLocalImage(String wordId, {DateTime? nowUtc}) async {
    final nowMs = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    await (_db.update(_db.userWords)..where((t) => t.id.equals(wordId))).write(
      UserWordsCompanion(
        gorselYolu: const Value(null),
        guncellemeZamani: Value(nowMs),
      ),
    );
  }

  Future<void> clearLocalAudio(String wordId, {DateTime? nowUtc}) async {
    final nowMs = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    await (_db.update(_db.userWords)..where((t) => t.id.equals(wordId))).write(
      UserWordsCompanion(
        sesYolu: const Value(null),
        sesTuru: const Value(null),
        guncellemeZamani: Value(nowMs),
      ),
    );
  }

  Future<void> softDeleteWord(String wordId, {DateTime? nowUtc}) async {
    final nowMs = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    await (_db.update(_db.userWords)..where((t) => t.id.equals(wordId))).write(
      UserWordsCompanion(
        silindi: const Value(true),
        guncellemeZamani: Value(nowMs),
      ),
    );
  }

  /// Yerel ses dosyasını kelimeye bağlar (sadece telefonda kalır).
  Future<void> attachLocalAudio({
    required String wordId,
    required String localPath,
    required String sesTuru, // 'kendi' veya 'tts'
    DateTime? nowUtc,
  }) async {
    final nowMs = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    await (_db.update(_db.userWords)..where((t) => t.id.equals(wordId))).write(
      UserWordsCompanion(
        sesYolu: Value(localPath),
        sesTuru: Value(sesTuru),
        guncellemeZamani: Value(nowMs),
      ),
    );
  }

  /// Yerel görsel dosyasını kelimeye bağlar (sadece telefonda kalır).
  Future<void> attachLocalImage({
    required String wordId,
    required String localPath,
    DateTime? nowUtc,
  }) async {
    final nowMs = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    await (_db.update(_db.userWords)..where((t) => t.id.equals(wordId))).write(
      UserWordsCompanion(
        gorselYolu: Value(localPath),
        guncellemeZamani: Value(nowMs),
      ),
    );
  }

  /// Dosya sonradan silindiyse çökmeden `false` döner (spec bölüm 13, 19).
  static bool hasValidLocalFile(String? path) {
    if (path == null || path.isEmpty) return false;
    try {
      final f = File(path);
      return f.existsSync() && f.lengthSync() > 0;
    } catch (_) {
      return false;
    }
  }

  /// Kelimenin mevcut yerel dosyalarına göre P9 egzersiz yeteneklerini üretir.
  static WordCapabilities capabilitiesFor(UserWordRow word) => WordCapabilities(
        hasVisual: hasValidLocalFile(word.gorselYolu),
        hasAudio: hasValidLocalFile(word.sesYolu),
        hasExample: word.ornekEn != null && word.ornekEn!.trim().isNotEmpty,
      );

  /// Kullanıcının kendi kelimesini tüm egzersiz ekranlarının kullandığı ortak
  /// [ContentWord] modeline dönüştürür. Sonradan silinmiş ses/görsel dosyası
  /// otomatik olarak yok sayılır (dosyasız gibi davranır, çökmez).
  static ContentWord toExerciseWord(UserWordRow word) {
    final hasImage = hasValidLocalFile(word.gorselYolu);
    final hasAudio = hasValidLocalFile(word.sesYolu);
    return ContentWord(
      id: word.id,
      en: word.en,
      tr: word.tr,
      pos: '',
      kategori: '',
      seviye: '',
      gorselTip: hasImage ? 'dosya' : null,
      gorsel: hasImage ? word.gorselYolu : null,
      sesKelime: hasAudio ? word.sesYolu! : '',
      ornekEn: word.ornekEn,
      ornekTr: word.ornekTr,
      ornekForm: null,
      sesOrnek: null,
      altSiralar: null,
    );
  }

  Future<List<UserListSummary>> getListSummaries({
    String defaultListName = 'Kelimelerim',
  }) async {
    var lists = await (_db.select(_db.userLists)
          ..where((t) => t.silindi.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.olusturmaZamani)]))
        .get();
    var words = await (_db.select(_db.userWords)
          ..where((t) => t.silindi.equals(false)))
        .get();

    // Liste oluşturulmadan eklenmiş sahipsiz kelimeler varsa varsayılan listeye bağla.
    final orphanWords = words.where((w) => w.listeId == null).toList();
    if (orphanWords.isNotEmpty) {
      final targetList =
          lists.isNotEmpty ? lists.first : await createList(defaultListName);
      final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
      await (_db.update(_db.userWords)..where((t) => t.listeId.isNull())).write(
        UserWordsCompanion(
          listeId: Value(targetList.id),
          guncellemeZamani: Value(nowMs),
        ),
      );
      lists = await (_db.select(_db.userLists)
            ..where((t) => t.silindi.equals(false))
            ..orderBy([(t) => OrderingTerm.desc(t.olusturmaZamani)]))
          .get();
      words = await (_db.select(_db.userWords)
            ..where((t) => t.silindi.equals(false)))
          .get();
    }

    final progress = await _db.select(_db.wordProgress).get();
    final learnedIds = {
      for (final p in progress)
        if (p.ilkOgrenmeBitti) p.kelimeId,
    };

    final minStudy = _config.setCalismaMinKelime;

    return lists.map((list) {
      final listWords = words.where((w) => w.listeId == list.id).toList();
      final total = listWords.length;
      final learned = listWords.where((w) => learnedIds.contains(w.id)).length;
      final missing = total < minStudy ? minStudy - total : 0;
      return UserListSummary(
        list: list,
        totalWords: total,
        learnedWords: learned,
        canStudy: total >= minStudy,
        missingForStudy: missing,
      );
    }).toList();
  }

  Future<List<UserWordRow>> getWordsInList(String listId) =>
      (_db.select(_db.userWords)
            ..where(
              (t) => t.listeId.equals(listId) & t.silindi.equals(false),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.olusturmaZamani)]))
          .get();

  Stream<List<UserWordRow>> watchWordsInList(String listId) =>
      (_db.select(_db.userWords)
            ..where(
              (t) => t.listeId.equals(listId) & t.silindi.equals(false),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.olusturmaZamani)]))
          .watch();

  Future<List<UserWordRow>> getAllActiveWords() =>
      (_db.select(_db.userWords)
            ..where((t) => t.silindi.equals(false))
            ..orderBy([(t) => OrderingTerm.desc(t.olusturmaZamani)]))
          .get();

  Stream<List<UserWordRow>> watchAllActiveWords() =>
      (_db.select(_db.userWords)
            ..where((t) => t.silindi.equals(false))
            ..orderBy([(t) => OrderingTerm.desc(t.olusturmaZamani)]))
          .watch();

  Future<UserWordRow?> getWordById(String id) =>
      (_db.select(_db.userWords)..where((t) => t.id.equals(id)))
          .getSingleOrNull();

  Stream<UserWordRow?> watchWordById(String id) => (_db.select(_db.userWords)
        ..where((t) => t.id.equals(id) & t.silindi.equals(false)))
      .watchSingleOrNull();

  /// Liste özetlerini `user_lists`, `user_words` ve `word_progress` tablolarını
  /// dinleyerek reaktif olarak yayar (0ms Timer kullanmaz, `testWidgets` uyumlu).
  Stream<List<UserListSummary>> watchListSummaries({
    String defaultListName = 'Kelimelerim',
  }) {
    late StreamController<List<UserListSummary>> controller;
    StreamSubscription<Set<TableUpdate>>? sub;
    var emitting = false;
    var needsAnother = false;

    Future<void> emitLatest() async {
      if (emitting) {
        needsAnother = true;
        return;
      }
      emitting = true;
      try {
        do {
          needsAnother = false;
          final summaries =
              await getListSummaries(defaultListName: defaultListName);
          if (!controller.isClosed) {
            controller.add(summaries);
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

    controller = StreamController<List<UserListSummary>>(
      onListen: () {
        sub = _db
            .tableUpdates(
              TableUpdateQuery.onAllTables([
                _db.userLists,
                _db.userWords,
                _db.wordProgress,
              ]),
            )
            .listen((_) => emitLatest());
        emitLatest();
      },
      onCancel: () async {
        await sub?.cancel();
      },
    );
    return controller.stream;
  }
}
