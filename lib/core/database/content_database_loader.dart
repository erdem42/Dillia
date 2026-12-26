import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../content_update/content_updater.dart';
import 'content_database.dart';

/// Paket içindeki `content.db` dosyasını doğrudan disk üzerindeki SHA-256
/// özetiyle doğrulayarak uygulama klasörüne kopyalar ve varsa R2'den
/// indirilmiş aktif sürümü önceliklendirir (spec bölüm 17, 18, 23).
class ContentDatabaseLoader {
  static const String bundledAssetPath = 'assets/content/content.db';

  static Future<File> resolveStartupFile({
    required Directory baseDirectory,
    required AssetBundle bundle,
    ContentUpdater? updater,
  }) async {
    final activeR2Db = updater?.getActiveContentDbFile();
    if (activeR2Db != null) {
      updater?.cleanupOldVersions();
      return activeR2Db;
    }
    return ensureBundledFile(baseDirectory: baseDirectory, bundle: bundle);
  }

  static Future<File> ensureBundledFile({
    required Directory baseDirectory,
    required AssetBundle bundle,
  }) async {
    if (!baseDirectory.existsSync()) {
      baseDirectory.createSync(recursive: true);
    }

    final target = File(p.join(baseDirectory.path, 'content.db'));
    final data = await bundle.load(bundledAssetPath);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final bundledSha = sha256.convert(bytes).toString();

    var needsWrite = true;
    if (target.existsSync() && target.lengthSync() == bytes.length) {
      final diskSha = sha256.convert(target.readAsBytesSync()).toString();
      if (diskSha == bundledSha && ContentUpdater.isHealthyContentDb(target)) {
        needsWrite = false;
      }
    }

    if (needsWrite) {
      final tmp = File('${target.path}.tmp');
      await tmp.writeAsBytes(bytes, flush: true);
      if (target.existsSync()) target.deleteSync();
      tmp.renameSync(target.path);
    }

    return target;
  }

  static Future<ContentDatabase> openBundled({
    required Directory baseDirectory,
    required AssetBundle bundle,
  }) async {
    final target = await ensureBundledFile(
      baseDirectory: baseDirectory,
      bundle: bundle,
    );
    return ContentDatabase.readOnlyFile(target);
  }
}
