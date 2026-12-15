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

  Future<List<ContentWord>> getAllWords() =>
      (_db.select(_db.words)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();

  Future<ContentWord?> getWordById(String id) =>
      (_db.select(_db.words)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<List<ContentWord>> getWordsByCategory(String kategori) =>
      (_db.select(_db.words)
            ..where((t) => t.kategori.equals(kategori))
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .get();
}
