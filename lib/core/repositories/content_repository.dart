import 'package:drift/drift.dart';

import '../database/content_database.dart';

/// Sistem kelimelerini salt okunur `content.db` üzerinden okur.
/// Ekranlar veritabanına doğrudan erişmez; bu repository üzerinden okur.
class ContentRepository {
  const ContentRepository(this._db);

  final ContentDatabase _db;

  Future<int> countWords() async {
    final countExp = _db.words.id.count();
    final query = _db.selectOnly(_db.words)..addColumns([countExp]);
    final row = await query.getSingle();
    return row.read(countExp) ?? 0;
  }

  Stream<int> watchCountWords() {
    final countExp = _db.words.id.count();
    final query = _db.selectOnly(_db.words)..addColumns([countExp]);
    return query.watchSingle().map((row) => row.read(countExp) ?? 0);
  }

  Future<List<ContentWord>> getAllWords() =>
      (_db.select(_db.words)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();

  Stream<List<ContentWord>> watchAllWords() =>
      (_db.select(_db.words)..orderBy([(t) => OrderingTerm.asc(t.id)])).watch();

  Future<ContentWord?> getWordById(String id) =>
      (_db.select(_db.words)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<List<ContentWord>> getWordsByIds(Iterable<String> ids) {
    final list = ids.toSet().toList();
    if (list.isEmpty) return Future.value(const []);
    return (_db.select(_db.words)
          ..where((t) => t.id.isIn(list))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
  }

  Stream<List<ContentWord>> watchWordsByIds(Iterable<String> ids) {
    final list = ids.toSet().toList();
    if (list.isEmpty) return Stream.value(const []);
    return (_db.select(_db.words)
          ..where((t) => t.id.isIn(list))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .watch();
  }

  Future<List<ContentWord>> getWordsByCategory(String kategori) =>
      (_db.select(_db.words)
            ..where((t) => t.kategori.equals(kategori))
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .get();

  /// `content.db` içindeki mevcut CEFR seviyelerini sıralı döner (spec bölüm 23).
  Future<List<String>> getAvailableLevels() async {
    final rows = await _db.customSelect(
      '''
      SELECT DISTINCT seviye FROM words
      WHERE seviye IS NOT NULL AND TRIM(seviye) != ''
      ORDER BY CASE seviye
        WHEN 'A1' THEN 1
        WHEN 'A2' THEN 2
        WHEN 'B1' THEN 3
        WHEN 'B2' THEN 4
        WHEN 'C1' THEN 5
        WHEN 'C2' THEN 6
        ELSE 99
      END ASC, seviye ASC
      ''',
      readsFrom: {_db.words},
    ).get();
    return rows
        .map((r) => r.read<String>('seviye'))
        .where((s) => s.isNotEmpty)
        .toList();
  }

  Stream<List<String>> watchAvailableLevels() {
    return _db
        .customSelect(
          '''
      SELECT DISTINCT seviye FROM words
      WHERE seviye IS NOT NULL AND TRIM(seviye) != ''
      ORDER BY CASE seviye
        WHEN 'A1' THEN 1
        WHEN 'A2' THEN 2
        WHEN 'B1' THEN 3
        WHEN 'B2' THEN 4
        WHEN 'C1' THEN 5
        WHEN 'C2' THEN 6
        ELSE 99
      END ASC, seviye ASC
      ''',
          readsFrom: {_db.words},
        )
        .watch()
        .map(
          (rows) => rows
              .map((r) => r.read<String>('seviye'))
              .where((s) => s.isNotEmpty)
              .toList(),
        );
  }

  /// 10.000 kelimelik içerikte tembel yükleme (sayfalama) ve seviye filtresi
  /// için seviye + sıklık (`id`) sırasıyla kelime sayfası döner (spec bölüm 23, P16).
  Future<List<ContentWord>> getWordsPage({
    String? seviye,
    required int limit,
    required int offset,
  }) async {
    final variables = <Variable<Object>>[];
    final whereBuffer = StringBuffer();
    if (seviye != null && seviye.isNotEmpty) {
      whereBuffer.write('WHERE seviye = ? ');
      variables.add(Variable.withString(seviye));
    }
    variables
      ..add(Variable.withInt(limit))
      ..add(Variable.withInt(offset));

    final rows = await _db.customSelect(
      '''
      SELECT * FROM words
      ${whereBuffer.toString()}
      ORDER BY CASE seviye
        WHEN 'A1' THEN 1
        WHEN 'A2' THEN 2
        WHEN 'B1' THEN 3
        WHEN 'B2' THEN 4
        WHEN 'C1' THEN 5
        WHEN 'C2' THEN 6
        ELSE 99
      END ASC, id ASC
      LIMIT ? OFFSET ?
      ''',
      variables: variables,
      readsFrom: {_db.words},
    ).get();

    return rows.map((r) => _db.words.map(r.data)).toList();
  }

  /// Kelime ekleme ekranında yazılan metne göre `content.db` üzerinden hızlı
  /// otomatik tamamlama önerileri döner (önce tam eşleşme, sonra önek, sonra içerme).
  Future<List<ContentWord>> searchSuggestions(
    String rawQuery, {
    bool preferEnglish = true,
    int limit = 5,
  }) async {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return const [];

    final escaped = q
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    final prefixPattern = '$escaped%';
    final containsPattern = '%$escaped%';
    final primaryCol = preferEnglish ? 'en' : 'tr';
    final secondaryCol = preferEnglish ? 'tr' : 'en';

    final rows = await _db.customSelect(
      '''
      SELECT * FROM words
      WHERE LOWER($primaryCol) LIKE ? ESCAPE '\\'
         OR LOWER($secondaryCol) LIKE ? ESCAPE '\\'
      ORDER BY
        CASE
          WHEN LOWER($primaryCol) = ? THEN 0
          WHEN LOWER($primaryCol) LIKE ? ESCAPE '\\' THEN 1
          WHEN LOWER($secondaryCol) = ? THEN 2
          WHEN LOWER($secondaryCol) LIKE ? ESCAPE '\\' THEN 3
          ELSE 4
        END ASC,
        CASE seviye
          WHEN 'A1' THEN 1
          WHEN 'A2' THEN 2
          WHEN 'B1' THEN 3
          WHEN 'B2' THEN 4
          WHEN 'C1' THEN 5
          WHEN 'C2' THEN 6
          ELSE 99
        END ASC,
        LENGTH($primaryCol) ASC,
        id ASC
      LIMIT ?
      ''',
      variables: [
        Variable.withString(containsPattern),
        Variable.withString(containsPattern),
        Variable.withString(q),
        Variable.withString(prefixPattern),
        Variable.withString(q),
        Variable.withString(prefixPattern),
        Variable.withInt(limit),
      ],
      readsFrom: {_db.words},
    ).get();

    return rows.map((r) => _db.words.map(r.data)).toList();
  }
}
