import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dillia/core/content_update/content_updater.dart';
import 'package:dillia/core/database/content_database.dart';
import 'package:dillia/core/repositories/content_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

class _FakeRemote implements ContentRemoteClient {
  String manifestJson = '';
  Map<String, Uint8List> files = {};
  bool failDownload = false;

  @override
  Future<String> fetchManifestJson() async => manifestJson;

  @override
  Future<Uint8List> downloadArtifact(String fileName) async {
    if (failDownload) throw StateError('network dropped');
    final bytes = files[fileName];
    if (bytes == null) throw StateError('404 $fileName');
    return bytes;
  }
}

String _makeManifest({
  required int version,
  required Uint8List dbBytes,
  required Uint8List pkgBytes,
  String? overridePkgSha,
}) =>
    jsonEncode({
      'version': version,
      'contentDb': {
        'name': 'content_v$version.db',
        'size': dbBytes.length,
        'sha256': sha256.convert(dbBytes).toString(),
      },
      'packages': [
        {
          'id': 'pkg_001',
          'fromWordId': 'w0001',
          'toWordId': 'w0100',
          'name': 'pkg_001_v$version.zip',
          'size': pkgBytes.length,
          'sha256': overridePkgSha ?? sha256.convert(pkgBytes).toString(),
        },
      ],
    });

void main() {
  late Directory tempDir;
  late _FakeRemote remote;
  late ContentUpdater updater;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('dillia_p16_');
    remote = _FakeRemote();
    updater = ContentUpdater(contentRootDir: tempDir, remote: remote);
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test(
      'atomik guncelleme, bozuk sha256 reddi, bozuk manifest yok sayma ve yarida kesilme',
      () async {
    final dbV1 = File('assets/content/content.db').readAsBytesSync();
    final pkgV1 = Uint8List.fromList([1, 2, 3, 4, 5]);

    remote.files = {
      'content_v1.db': dbV1,
      'pkg_001_v1.zip': pkgV1,
    };
    remote.manifestJson =
        _makeManifest(version: 1, dbBytes: dbV1, pkgBytes: pkgV1);

    // 1. Ilk surum (v1) temiz iner.
    expect(await updater.checkAndUpdate(), ContentUpdateStatus.updated);
    expect(updater.getActiveVersion(), 1);
    expect(updater.isPackageDownloaded(1, 'pkg_001'), isTrue);
    expect(updater.isPackageDownloaded(1, 'pkg_002'), isFalse);

    // 2. Bozuk manifest yok sayilir, v1 calismaya devam eder.
    remote.manifestJson = '{bozuk-json';
    expect(
      await updater.checkAndUpdate(),
      ContentUpdateStatus.corruptManifestIgnored,
    );
    expect(updater.getActiveVersion(), 1);

    // 3. Bozuk sha256'li v2 paketi aktif surume gecmez.
    final pkgV2 = Uint8List.fromList([9, 8, 7, 6]);
    remote.files['content_v2.db'] = dbV1;
    remote.files['pkg_001_v2.zip'] = pkgV2;
    remote.manifestJson = _makeManifest(
      version: 2,
      dbBytes: dbV1,
      pkgBytes: pkgV2,
      overridePkgSha: '0' * 64,
    );
    expect(
      await updater.checkAndUpdate(),
      ContentUpdateStatus.verificationFailed,
    );
    expect(updater.getActiveVersion(), 1);

    // 4. Guncelleme ortasinda zorla kapatma (aktif_surum yazilmadan once) -> v1 durur.
    remote.manifestJson =
        _makeManifest(version: 2, dbBytes: dbV1, pkgBytes: pkgV2);
    expect(
      await updater.checkAndUpdate(
        onBeforeSwitchActiveVersion: () => throw StateError('app killed'),
      ),
      ContentUpdateStatus.networkFailed,
    );
    expect(updater.getActiveVersion(), 1);

    // 5. Yeniden deneme basarili -> v2 atomik aktif olur.
    expect(await updater.checkAndUpdate(), ContentUpdateStatus.updated);
    expect(updater.getActiveVersion(), 2);
  });

  test('10.000 satirlik content.db hizli okunur ve sayilir', () async {
    final bigFile = File(p.join(tempDir.path, 'content_10k.db'));
    final raw = sqlite.sqlite3.open(bigFile.path);
    try {
      raw.execute('PRAGMA user_version = 1;');
      raw.execute('''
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
      final stmt = raw.prepare(
        'INSERT INTO words VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);',
      );
      raw.execute('BEGIN TRANSACTION;');
      for (var i = 1; i <= 10000; i++) {
        final id = 'w${i.toString().padLeft(5, '0')}';
        stmt.execute([
          id,
          'word$i',
          'kelime$i',
          'isim',
          'emoji',
          '☕',
          'genel',
          'A1',
          null,
          null,
          null,
          null,
          '$id.mp3',
          null,
        ]);
      }
      raw.execute('COMMIT;');
      stmt.close();
    } finally {
      raw.close();
    }

    final db = ContentDatabase.readOnlyFile(bigFile);
    addTearDown(db.close);
    final repo = ContentRepository(db);
    expect(await repo.countWords(), 10000);
    expect((await repo.getWordById('w09999'))?.en, 'word9999');
  });
}
