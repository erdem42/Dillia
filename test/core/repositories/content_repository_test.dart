import 'dart:io';

import 'package:dillia/core/database/content_database.dart';
import 'package:dillia/core/repositories/content_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  test('ContentRepository content.db icinden 100 kelimeyi salt okunur okur',
      () async {
    final db = ContentDatabase.readOnlyFile(File('assets/content/content.db'));
    addTearDown(db.close);

    final repo = ContentRepository(db);
    expect(await repo.countWords(), 100);

    final coffee = await repo.getWordById('w0001');
    expect(coffee, isNotNull);
    expect(coffee!.en, 'coffee');
    expect(coffee.tr, 'kahve');
    expect(coffee.sesKelime, 'coffee.mp3');

    final abstractWord = await repo.getWordById('w0076');
    expect(abstractWord?.en, 'time');
    expect(abstractWord?.gorsel, isNull);

    // Salt okunur korumasi: yazma denemesi reddedilmeli.
    await expectLater(
      () => db.customStatement("DELETE FROM words WHERE id = 'w0001'"),
      throwsA(isA<sqlite.SqliteException>()),
    );
  });
}
