import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../../tool/src/content_builder.dart';

void main() {
  late Directory tempDir;
  late Directory sesDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('dillia_content_builder_');
    sesDir = Directory(p.join(tempDir.path, 'ses'))..createSync();
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  void createAudio(String name) {
    File(p.join(sesDir.path, name)).writeAsBytesSync([0xFF, 0xFB, 0x90, 0x64]);
  }

  test('100 kelimelik deneme icerigi dogrulanir ve content.db uretilir', () {
    final outDb = File(p.join(tempDir.path, 'content.db'));
    final count = buildContentDatabase(
      csvFile: File('content_src/words.csv'),
      sesDir: Directory('content_src/ses'),
      outputDbFile: outDb,
    );

    expect(count, greaterThanOrEqualTo(100));
    expect(outDb.existsSync(), isTrue);

    final db = sqlite3.open(outDb.path, mode: OpenMode.readOnly);
    try {
      expect(db.select('SELECT COUNT(*) FROM words').first.columnAt(0), count);
      // Soyut kelime ornegi: gorsel bos.
      final abstractRow =
          db.select("SELECT gorsel_tip, gorsel FROM words WHERE id = 'w0076'");
      expect(abstractRow.single['gorsel_tip'], isNull);
      expect(abstractRow.single['gorsel'], isNull);
      // ornek_form ornegi: go -> went.
      final formRow =
          db.select("SELECT en, ornek_form FROM words WHERE id = 'w0056'");
      expect(formRow.single['en'], 'go');
      expect(formRow.single['ornek_form'], 'went');
    } finally {
      db.close();
    }
  });

  test('ornek_en icinde en veya ornek_form yoksa acik hata verir', () {
    createAudio('go.mp3');
    createAudio('go_ex.mp3');

    const badCsv =
        'id,en,tr,pos,gorsel_tip,gorsel,kategori,seviye,ornek_en,ornek_tr,ornek_form,alt_siralar,ses_kelime,ses_ornek\n'
        'w0001,go,gitmek,fiil,emoji,🚶,fiil,A1,He went home.,Eve gitti.,,,go.mp3,go_ex.mp3\n';

    expect(
      () => validateWordsCsv(csvContent: badCsv, sesDir: sesDir),
      throwsA(
        isA<ContentBuildException>().having(
          (e) => e.toString(),
          'message',
          allOf(contains('Satır 2 (w0001)'), contains('"go"'), contains('bulunamadı')),
        ),
      ),
    );
  });

  test('ses_kelime dosyasi eksikse acik hata verir', () {
    createAudio('coffee_ex.mp3');

    const badCsv =
        'id,en,tr,pos,gorsel_tip,gorsel,kategori,seviye,ornek_en,ornek_tr,ornek_form,alt_siralar,ses_kelime,ses_ornek\n'
        'w0001,coffee,kahve,isim,emoji,☕,içecek,A1,I drink coffee.,Kahve içerim.,,,coffee.mp3,coffee_ex.mp3\n';

    expect(
      () => validateWordsCsv(csvContent: badCsv, sesDir: sesDir),
      throwsA(
        isA<ContentBuildException>().having(
          (e) => e.toString(),
          'message',
          contains('ses_kelime dosyası bulunamadı'),
        ),
      ),
    );
  });

  test('ornek cumle varken ses_ornek dosyasi eksikse acik hata verir', () {
    createAudio('coffee.mp3');

    const badCsv =
        'id,en,tr,pos,gorsel_tip,gorsel,kategori,seviye,ornek_en,ornek_tr,ornek_form,alt_siralar,ses_kelime,ses_ornek\n'
        'w0001,coffee,kahve,isim,emoji,☕,içecek,A1,I drink coffee.,Kahve içerim.,,,coffee.mp3,coffee_ex.mp3\n';

    expect(
      () => validateWordsCsv(csvContent: badCsv, sesDir: sesDir),
      throwsA(
        isA<ContentBuildException>().having(
          (e) => e.toString(),
          'message',
          contains('ses_ornek dosyası bulunamadı'),
        ),
      ),
    );
  });

  test('yinelenen id veya gecersiz baslik acik hata verir', () {
    createAudio('a.mp3');
    createAudio('a_ex.mp3');

    const dupCsv =
        'id,en,tr,pos,gorsel_tip,gorsel,kategori,seviye,ornek_en,ornek_tr,ornek_form,alt_siralar,ses_kelime,ses_ornek\n'
        'w0001,tea,çay,isim,emoji,🍵,içecek,A1,Hot tea.,Sıcak çay.,,,a.mp3,a_ex.mp3\n'
        'w0001,tea,çay,isim,emoji,🍵,içecek,A1,Hot tea.,Sıcak çay.,,,a.mp3,a_ex.mp3\n';

    expect(
      () => validateWordsCsv(csvContent: dupCsv, sesDir: sesDir),
      throwsA(
        isA<ContentBuildException>().having(
          (e) => e.toString(),
          'message',
          contains('yinelenen id'),
        ),
      ),
    );

    const wrongHeaderCsv =
        'id,en,okunus,tr,pos,gorsel_tip,gorsel,kategori,seviye,ornek_en,ornek_tr,ornek_form,alt_siralar,ses_kelime,ses_ornek\n';

    expect(
      () => validateWordsCsv(csvContent: wrongHeaderCsv, sesDir: sesDir),
      throwsA(isA<ContentBuildException>()),
    );
  });
}
