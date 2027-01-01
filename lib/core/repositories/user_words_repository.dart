import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../config/app_config.dart';
import '../database/content_database.dart';
import '../database/user_database.dart';
import '../learning/answer_normalizer.dart';
import '../learning/exercise_selector.dart';

enum WordValidationError {
  emptyWord,
  wordTooLong,
  sentenceTooLong,
  noteTooLong,
  emptyListName,
  duplicateWord,
}

class WordValidationException implements Exception {
  const WordValidationException(
    this.error, {
    this.duplicateWordText,
    this.existingListName,
  });

  final WordValidationError error;
  final String? duplicateWordText;
  final String? existingListName;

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

  static const int maxNoteLength = 300;
  static int _lastIssuedMs = 0;

  static int _resolveNowMs(DateTime? nowUtc) {
    if (nowUtc != null) return nowUtc.millisecondsSinceEpoch;
    final wallMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final nextMs = wallMs > _lastIssuedMs ? wallMs : _lastIssuedMs + 1;
    _lastIssuedMs = nextMs;
    return nextMs;
  }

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
    final nowMs = _resolveNowMs(nowUtc);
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
    final nowMs = _resolveNowMs(nowUtc);
    await (_db.update(_db.userLists)..where((t) => t.id.equals(listId))).write(
      UserListsCompanion(
        ad: Value(trimmed),
        guncellemeZamani: Value(nowMs),
      ),
    );
  }

  /// Listeyi ve içindeki kelimeleri tek transaction'da `silindi = true` olarak işaretler (spec bölüm 22).
  Future<void> softDeleteList(String listId, {DateTime? nowUtc}) async {
    final nowMs = _resolveNowMs(nowUtc);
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

  /// Kelime ve anlam eşleşmelerinde Türkçe büyük/küçük harf (`İ`/`i`, `I`/`ı`)
  /// ve fazla boşluk farklarını tekilleştirir.
  static String normalizeWordPart(String raw) {
    return raw
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .toLowerCase();
  }

  /// `(İngilizce, Türkçe)` çifti için tekil anahtar üretir.
  /// Aynı İngilizce kelimenin farklı Türkçe anlamları ayrı kayıt olarak eklenebilir.
  static String pairKey(String rawEnglish, String rawTurkish) =>
      '${normalizeWordPart(rawEnglish)}||${normalizeWordPart(rawTurkish)}';

  /// Verilen `(İngilizce, Türkçe)` kelime-anlam çifti aktif kullanıcı kelimelerinde
  /// zaten varsa mevcut kelime satırını ve bağlı liste adını döner.
  /// Aynı İngilizce kelimenin farklı bir Türkçe anlamı mükerrer sayılmaz.
  Future<({UserWordRow word, String? listName})?> findDuplicateActiveWord(
    String rawEnglish, {
    required String rawTurkish,
    String? excludeWordId,
  }) async {
    final normEn = normalizeWordPart(rawEnglish);
    final normTr = normalizeWordPart(rawTurkish);
    if (normEn.isEmpty || normTr.isEmpty) return null;

    final activeWords = await (_db.select(_db.userWords)
          ..where((t) => t.silindi.equals(false)))
        .get();
    UserWordRow? duplicate;
    for (final w in activeWords) {
      if (excludeWordId != null && w.id == excludeWordId) continue;
      if (normalizeWordPart(w.en) == normEn &&
          normalizeWordPart(w.tr) == normTr) {
        duplicate = w;
        break;
      }
    }
    if (duplicate == null) return null;

    String? listName;
    if (duplicate.listeId != null) {
      final listRow = await (_db.select(_db.userLists)
            ..where(
              (t) =>
                  t.id.equals(duplicate!.listeId!) & t.silindi.equals(false),
            ))
          .getSingleOrNull();
      listName = listRow?.ad;
    }
    return (word: duplicate, listName: listName);
  }

  Future<UserWordRow> addWord({
    String? listeId,
    required String en,
    required String tr,
    String? ornekEn,
    String? ornekTr,
    String? notMetni,
    String? gorselYolu,
    String? sesYolu,
    String? sesTuru,
    DateTime? nowUtc,
  }) async {
    final cleanEn = en.trim();
    final cleanTr = tr.trim();
    final cleanExEn = ornekEn?.trim();
    final cleanExTr = ornekTr?.trim();
    final cleanNote = notMetni?.trim();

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
    if (cleanNote != null && cleanNote.length > maxNoteLength) {
      throw const WordValidationException(WordValidationError.noteTooLong);
    }

    final existing = await findDuplicateActiveWord(
      cleanEn,
      rawTurkish: cleanTr,
    );
    if (existing != null) {
      throw WordValidationException(
        WordValidationError.duplicateWord,
        duplicateWordText: existing.word.en,
        existingListName: existing.listName,
      );
    }

    final id = _uuid.v4();
    final nowMs = _resolveNowMs(nowUtc);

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
            notMetni: Value(cleanNote != null && cleanNote.isNotEmpty
                ? cleanNote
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
    String? notMetni,
    bool updateNote = false,
    String? listeId,
    DateTime? nowUtc,
  }) async {
    final cleanEn = en.trim();
    final cleanTr = tr.trim();
    final cleanExEn = ornekEn?.trim();
    final cleanNote = notMetni?.trim();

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
    if (cleanNote != null && cleanNote.length > maxNoteLength) {
      throw const WordValidationException(WordValidationError.noteTooLong);
    }

    final existing = await findDuplicateActiveWord(
      cleanEn,
      rawTurkish: cleanTr,
      excludeWordId: wordId,
    );
    if (existing != null) {
      throw WordValidationException(
        WordValidationError.duplicateWord,
        duplicateWordText: existing.word.en,
        existingListName: existing.listName,
      );
    }

    final nowMs = _resolveNowMs(nowUtc);
    await (_db.update(_db.userWords)..where((t) => t.id.equals(wordId))).write(
      UserWordsCompanion(
        en: Value(cleanEn),
        tr: Value(cleanTr),
        ornekEn: Value(
          cleanExEn != null && cleanExEn.isNotEmpty ? cleanExEn : null,
        ),
        notMetni: (updateNote || notMetni != null)
            ? Value(cleanNote != null && cleanNote.isNotEmpty ? cleanNote : null)
            : const Value.absent(),
        listeId: listeId != null ? Value(listeId) : const Value.absent(),
        guncellemeZamani: Value(nowMs),
      ),
    );
    return (_db.select(_db.userWords)..where((t) => t.id.equals(wordId)))
        .getSingle();
  }

  Future<void> clearLocalImage(String wordId, {DateTime? nowUtc}) async {
    final nowMs = _resolveNowMs(nowUtc);
    await (_db.update(_db.userWords)..where((t) => t.id.equals(wordId))).write(
      UserWordsCompanion(
        gorselYolu: const Value(null),
        guncellemeZamani: Value(nowMs),
      ),
    );
  }

  Future<void> clearLocalAudio(String wordId, {DateTime? nowUtc}) async {
    final nowMs = _resolveNowMs(nowUtc);
    await (_db.update(_db.userWords)..where((t) => t.id.equals(wordId))).write(
      UserWordsCompanion(
        sesYolu: const Value(null),
        sesTuru: const Value(null),
        guncellemeZamani: Value(nowMs),
      ),
    );
  }

  Future<void> softDeleteWord(String wordId, {DateTime? nowUtc}) async {
    final nowMs = _resolveNowMs(nowUtc);
    await _db.transaction(() async {
      await (_db.update(_db.userWords)..where((t) => t.id.equals(wordId)))
          .write(
        UserWordsCompanion(
          silindi: const Value(true),
          guncellemeZamani: Value(nowMs),
        ),
      );
      await (_db.delete(_db.wordProgress)
            ..where((t) => t.kelimeId.equals(wordId)))
          .go();
    });
  }

  /// Yerel ses dosyasını kelimeye bağlar (sadece telefonda kalır).
  Future<void> attachLocalAudio({
    required String wordId,
    required String localPath,
    required String sesTuru, // 'kendi' veya 'tts'
    DateTime? nowUtc,
  }) async {
    final nowMs = _resolveNowMs(nowUtc);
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
    final nowMs = _resolveNowMs(nowUtc);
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
  static WordCapabilities capabilitiesFor(UserWordRow word) {
    final hasExample = word.ornekEn != null && word.ornekEn!.trim().isNotEmpty;
    return WordCapabilities(
      hasVisual: hasValidLocalFile(word.gorselYolu),
      hasAudio: hasValidLocalFile(word.sesYolu),
      hasExample: hasExample,
      exampleContainsExactTarget: hasExample &&
          sentenceContainsExactTargetWord(
            sentence: word.ornekEn,
            targetWord: word.en,
          ),
    );
  }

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
