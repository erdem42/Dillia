import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

/// Spec bölüm 9: words.csv sütunları (okunuş sütunu yoktur).
const List<String> kWordsCsvHeaders = [
  'id',
  'en',
  'tr',
  'pos',
  'gorsel_tip',
  'gorsel',
  'kategori',
  'seviye',
  'ornek_en',
  'ornek_tr',
  'ornek_form',
  'alt_siralar',
  'ses_kelime',
  'ses_ornek',
];

const Set<String> kValidGorselTipleri = {'emoji', 'renk', 'yazi', 'dosya'};

final RegExp _hexColorRegex = RegExp(r'^#[0-9A-Fa-f]{6}$');

class ContentBuildException implements Exception {
  const ContentBuildException(this.errors);

  final List<String> errors;

  @override
  String toString() =>
      'İçerik doğrulama hatası (${errors.length} sorun):\n'
      '${errors.map((e) => '  - $e').join('\n')}';
}

class WordCsvRow {
  const WordCsvRow({
    required this.id,
    required this.en,
    required this.tr,
    required this.pos,
    required this.gorselTip,
    required this.gorsel,
    required this.kategori,
    required this.seviye,
    required this.ornekEn,
    required this.ornekTr,
    required this.ornekForm,
    required this.altSiralar,
    required this.sesKelime,
    required this.sesOrnek,
  });

  final String id;
  final String en;
  final String tr;
  final String pos;
  final String? gorselTip;
  final String? gorsel;
  final String kategori;
  final String seviye;
  final String? ornekEn;
  final String? ornekTr;
  final String? ornekForm;
  final String? altSiralar;
  final String sesKelime;
  final String? sesOrnek;
}

/// RFC-4180 uyumlu yalın CSV ayrıştırıcı (UTF-8 BOM temizler).
List<List<String>> parseCsv(String raw) {
  final text = raw.startsWith('\uFEFF') ? raw.substring(1) : raw;
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;

  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cell.write(ch);
      }
    } else {
      if (ch == '"') {
        inQuotes = true;
      } else if (ch == ',') {
        row.add(cell.toString());
        cell.clear();
      } else if (ch == '\r') {
        row.add(cell.toString());
        cell.clear();
        rows.add(row);
        row = <String>[];
        if (i + 1 < text.length && text[i + 1] == '\n') i++;
      } else if (ch == '\n') {
        row.add(cell.toString());
        cell.clear();
        rows.add(row);
        row = <String>[];
      } else {
        cell.write(ch);
      }
    }
  }

  if (inQuotes) {
    throw const ContentBuildException(['CSV içinde kapanmamış tırnak var.']);
  }

  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString());
    rows.add(row);
  }

  // Sondaki tamamen boş satırları atla.
  while (rows.isNotEmpty && rows.last.every((c) => c.trim().isEmpty)) {
    rows.removeLast();
  }
  return rows;
}

bool _containsTargetWord(String sentence, String target) {
  final pattern = RegExp(
    r'(^|[^A-Za-z0-9_])' + RegExp.escape(target) + r'($|[^A-Za-z0-9_])',
    caseSensitive: false,
  );
  return pattern.hasMatch(sentence);
}

bool _isValidMediaFile(Directory dir, String fileName) {
  if (fileName.contains('..') ||
      fileName.contains('/') ||
      fileName.contains(r'\')) {
    return false;
  }
  final file = File('${dir.path}${Platform.pathSeparator}$fileName');
  return file.existsSync() && file.lengthSync() > 0;
}

/// CSV içeriğini ve ses/görsel klasörlerini spec bölüm 9 kurallarına göre
/// doğrular. Hata varsa [ContentBuildException] fırlatır.
List<WordCsvRow> validateWordsCsv({
  required String csvContent,
  required Directory sesDir,
  Directory? gorselDir,
}) {
  final rows = parseCsv(csvContent);
  if (rows.isEmpty) {
    throw const ContentBuildException(['CSV dosyası boş.']);
  }

  final header = rows.first.map((h) => h.trim()).toList();
  final hasAktifColumn =
      header.length == kWordsCsvHeaders.length + 1 && header.last == 'aktif';
  if (header.length != kWordsCsvHeaders.length && !hasAktifColumn) {
    throw ContentBuildException([
      'Başlık sütun sayısı ${kWordsCsvHeaders.length} (veya +aktif ile ${kWordsCsvHeaders.length + 1}) olmalı, '
          'bulunan: ${header.length} (${header.join(', ')}).',
    ]);
  }
  for (var i = 0; i < kWordsCsvHeaders.length; i++) {
    if (header[i] != kWordsCsvHeaders[i]) {
      throw ContentBuildException([
        'Başlık ${i + 1}. sütun "${kWordsCsvHeaders[i]}" olmalı, '
            'bulunan: "${header[i]}".',
      ]);
    }
  }

  if (!sesDir.existsSync()) {
    throw ContentBuildException(['Ses klasörü bulunamadı: ${sesDir.path}']);
  }

  final errors = <String>[];
  final seenIds = <String>{};
  final result = <WordCsvRow>[];
  final expectedColCount =
      hasAktifColumn ? kWordsCsvHeaders.length + 1 : kWordsCsvHeaders.length;

  for (var r = 1; r < rows.length; r++) {
    final lineNo = r + 1;
    final cols = rows[r];
    if (cols.length != expectedColCount) {
      errors.add(
        'Satır $lineNo: $expectedColCount sütun bekleniyor, '
        '${cols.length} bulundu.',
      );
      continue;
    }

    String getCol(int i) => cols[i].trim();
    String? getNullable(int i) {
      final v = cols[i].trim();
      return v.isEmpty ? null : v;
    }

    if (hasAktifColumn && getCol(14) == '0') {
      final passiveId = getCol(0);
      if (passiveId.isNotEmpty) seenIds.add(passiveId);
      continue;
    }

    final id = getCol(0);
    final en = getCol(1);
    final tr = getCol(2);
    final pos = getCol(3);
    final gorselTip = getNullable(4);
    final gorsel = getNullable(5);
    final kategori = getCol(6);
    final seviye = getCol(7);
    final ornekEn = getNullable(8);
    final ornekTr = getNullable(9);
    final ornekForm = getNullable(10);
    final altSiralar = getNullable(11);
    final sesKelime = getCol(12);
    final sesOrnek = getNullable(13);

    final label = id.isEmpty ? 'Satır $lineNo' : 'Satır $lineNo ($id)';

    if (id.isEmpty) errors.add('$label: id boş olamaz.');
    if (id.isNotEmpty && !seenIds.add(id)) {
      errors.add('$label: yinelenen id "$id".');
    }
    if (en.isEmpty) errors.add('$label: en boş olamaz.');
    if (tr.isEmpty) errors.add('$label: tr boş olamaz.');
    if (pos.isEmpty) errors.add('$label: pos boş olamaz.');
    if (kategori.isEmpty) errors.add('$label: kategori boş olamaz.');
    if (seviye.isEmpty) errors.add('$label: seviye boş olamaz.');

    // Görsel kuralları (soyut kelimede ikisi de boş bırakılır).
    if (gorselTip == null && gorsel != null) {
      errors.add('$label: gorsel dolu ama gorsel_tip boş.');
    } else if (gorselTip != null) {
      if (!kValidGorselTipleri.contains(gorselTip)) {
        errors.add(
          '$label: geçersiz gorsel_tip "$gorselTip" '
          '(emoji, renk veya yazi olmalı).',
        );
      }
      if (gorsel == null) {
        errors.add('$label: gorsel_tip="$gorselTip" ama gorsel boş.');
      } else if (gorselTip == 'renk' && !_hexColorRegex.hasMatch(gorsel)) {
        errors.add('$label: renk görseli #RRGGBB biçiminde olmalı ("$gorsel").');
      }
    }

    // Sistem kelimelerinde kelime sesi zorunludur.
    if (sesKelime.isEmpty) {
      errors.add('$label: ses_kelime zorunludur.');
    } else if (!_isValidMediaFile(sesDir, sesKelime)) {
      errors.add('$label: ses_kelime dosyası bulunamadı veya boş: $sesKelime');
    }

    // Örnek cümle kontrol kuralı (bölüm 9).
    if (ornekEn != null) {
      if (ornekTr == null) {
        errors.add('$label: ornek_en var ama ornek_tr boş.');
      }
      final target = ornekForm ?? en;
      if (target.isNotEmpty && !_containsTargetWord(ornekEn, target)) {
        errors.add(
          '$label: "$target" kelimesi ornek_en içinde bulunamadı '
          '("$ornekEn").',
        );
      }
      if (sesOrnek == null) {
        errors.add('$label: örnek cümle var ama ses_ornek boş.');
      } else if (!_isValidMediaFile(sesDir, sesOrnek)) {
        errors.add('$label: ses_ornek dosyası bulunamadı veya boş: $sesOrnek');
      }
    } else {
      if (ornekForm != null) {
        errors.add('$label: ornek_en boş ama ornek_form dolu.');
      }
      if (sesOrnek != null && !_isValidMediaFile(sesDir, sesOrnek)) {
        errors.add('$label: ses_ornek dosyası bulunamadı veya boş: $sesOrnek');
      }
    }

    result.add(
      WordCsvRow(
        id: id,
        en: en,
        tr: tr,
        pos: pos,
        gorselTip: gorselTip,
        gorsel: gorsel,
        kategori: kategori,
        seviye: seviye,
        ornekEn: ornekEn,
        ornekTr: ornekTr,
        ornekForm: ornekForm,
        altSiralar: altSiralar,
        sesKelime: sesKelime,
        sesOrnek: sesOrnek,
      ),
    );
  }

  if (errors.isNotEmpty) {
    throw ContentBuildException(errors);
  }
  return result;
}

/// CSV'yi doğrular ve atomik olarak `content.db` üretir.
int buildContentDatabase({
  required File csvFile,
  required Directory sesDir,
  Directory? gorselDir,
  required File outputDbFile,
}) {
  if (!csvFile.existsSync()) {
    throw ContentBuildException(['CSV dosyası bulunamadı: ${csvFile.path}']);
  }

  final words = validateWordsCsv(
    csvContent: csvFile.readAsStringSync(),
    sesDir: sesDir,
    gorselDir: gorselDir,
  );

  outputDbFile.parent.createSync(recursive: true);
  final tmpFile = File('${outputDbFile.path}.tmp');
  if (tmpFile.existsSync()) tmpFile.deleteSync();

  final db = sqlite3.open(tmpFile.path);
  try {
    db.execute('PRAGMA user_version = 1;');
    db.execute('''
      CREATE TABLE words (
        id TEXT NOT NULL PRIMARY KEY,
        en TEXT NOT NULL,
        tr TEXT NOT NULL,
        pos TEXT NOT NULL,
        gorsel_tip TEXT,
        gorsel TEXT,
        kategori TEXT NOT NULL,
        seviye TEXT NOT NULL,
        ornek_en TEXT,
        ornek_tr TEXT,
        ornek_form TEXT,
        alt_siralar TEXT,
        ses_kelime TEXT NOT NULL,
        ses_ornek TEXT
      );
    ''');
    db.execute('CREATE INDEX idx_words_kategori ON words (kategori);');
    db.execute('CREATE INDEX idx_words_seviye ON words (seviye);');

    final stmt = db.prepare('''
      INSERT INTO words (
        id, en, tr, pos, gorsel_tip, gorsel, kategori, seviye,
        ornek_en, ornek_tr, ornek_form, alt_siralar, ses_kelime, ses_ornek
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
    ''');

    db.execute('BEGIN TRANSACTION;');
    try {
      for (final w in words) {
        stmt.execute([
          w.id,
          w.en,
          w.tr,
          w.pos,
          w.gorselTip,
          w.gorsel,
          w.kategori,
          w.seviye,
          w.ornekEn,
          w.ornekTr,
          w.ornekForm,
          w.altSiralar,
          w.sesKelime,
          w.sesOrnek,
        ]);
      }
      db.execute('COMMIT;');
    } catch (_) {
      db.execute('ROLLBACK;');
      rethrow;
    } finally {
      stmt.close();
    }
  } finally {
    db.close();
  }

  if (outputDbFile.existsSync()) outputDbFile.deleteSync();
  tmpFile.renameSync(outputDbFile.path);
  return words.length;
}
