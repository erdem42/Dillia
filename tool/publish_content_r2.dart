import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dillia/core/content_update/zip_extractor.dart';
import 'package:path/path.dart' as p;

import 'src/content_builder.dart';

/// Bilgisayarda çalışan içerik paketleme ve R2 manifest üretim betiği
/// (spec bölüm 18, 23, P16).
///
/// Yükleme sırası:
/// 1. Medya paketleri (standart deterministik `.zip`, içinde `ses/` ve `gorsel/`)
/// 2. content.db
/// 3. En son manifest.json
///
/// Gizli R2 anahtarları koda girmez; yalnızca ortam değişkenlerinden okunur.
void main(List<String> args) {
  final srcDir = Directory(args.isNotEmpty ? args[0] : 'content_src');
  final outDir = Directory(args.length > 1 ? args[1] : 'build/r2_release');
  final version = args.length > 2 ? int.parse(args[2]) : 1;

  final csvFile = File(p.join(srcDir.path, 'words.csv'));
  final sesDir = Directory(p.join(srcDir.path, 'ses'));
  final gorselDir = Directory(p.join(srcDir.path, 'gorsel'));

  outDir.createSync(recursive: true);
  final dbFileName = 'content_v$version.db';
  final dbFile = File(p.join(outDir.path, dbFileName));

  try {
    final rows = validateWordsCsv(
      csvContent: csvFile.readAsStringSync(),
      sesDir: sesDir,
      gorselDir: gorselDir.existsSync() ? gorselDir : null,
    );
    buildContentDatabase(
      csvFile: csvFile,
      sesDir: sesDir,
      gorselDir: gorselDir.existsSync() ? gorselDir : null,
      outputDbFile: dbFile,
    );

    final dbBytes = dbFile.readAsBytesSync();
    final dbSha = sha256.convert(dbBytes).toString();

    // ~100 kelimelik standart .zip medya paketleri (`ses/...`, `gorsel/...`)
    const chunkSize = 100;
    final packages = <Map<String, dynamic>>[];
    for (var i = 0; i < rows.length; i += chunkSize) {
      final chunk = rows.sublist(
        i,
        (i + chunkSize) > rows.length ? rows.length : i + chunkSize,
      );
      final pkgIndex = (i ~/ chunkSize) + 1;
      final pkgId = 'pkg_${pkgIndex.toString().padLeft(3, '0')}';

      final zipEntries = <String, Uint8List>{};
      for (final w in chunk) {
        zipEntries['ses/${w.sesKelime}'] =
            File(p.join(sesDir.path, w.sesKelime)).readAsBytesSync();
        if (w.sesOrnek != null) {
          final exFile = File(p.join(sesDir.path, w.sesOrnek!));
          if (exFile.existsSync()) {
            zipEntries['ses/${w.sesOrnek!}'] = exFile.readAsBytesSync();
          }
        }
        if (w.gorselTip == 'dosya' && w.gorsel != null && gorselDir.existsSync()) {
          final imgFile = File(p.join(gorselDir.path, w.gorsel!));
          if (imgFile.existsSync()) {
            zipEntries['gorsel/${w.gorsel!}'] = imgFile.readAsBytesSync();
          }
        }
      }

      final pkgBytes = ZipExtractor.buildDeterministicZip(zipEntries);
      final pkgSha = sha256.convert(pkgBytes).toString();
      final pkgName = '${pkgId}_${pkgSha.substring(0, 12)}.zip';
      final pkgFile = File(p.join(outDir.path, pkgName));
      pkgFile.writeAsBytesSync(pkgBytes);

      packages.add({
        'id': pkgId,
        'fromWordId': chunk.first.id,
        'toWordId': chunk.last.id,
        'name': pkgName,
        'size': pkgBytes.length,
        'sha256': pkgSha,
      });
    }

    final manifest = {
      'version': version,
      'wordCount': rows.length,
      'contentDb': {
        'name': dbFileName,
        'size': dbBytes.length,
        'sha256': dbSha,
      },
      'packages': packages,
    };

    final manifestFile = File(p.join(outDir.path, 'manifest.json'));
    manifestFile.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(manifest),
    );

    stdout.writeln(
      'Hazır (v$version): ${rows.length} kelime, ${packages.length} ZIP paket → ${outDir.path}',
    );
    stdout.writeln(
      'R2 yükleme sırası: 1) *.zip paketleri  2) $dbFileName  3) manifest.json',
    );
  } on ContentBuildException catch (e) {
    stderr.writeln(e.toString());
    exitCode = 1;
  }
}
