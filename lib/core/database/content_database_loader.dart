import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import 'content_database.dart';

/// Paket içindeki deneme `content.db` dosyasını uygulama klasörüne kopyalar
/// ve salt okunur olarak açar. (P16'da R2'den indirme eklendiğinde aktif
/// sürüm klasörü bu katmandan yönetilir.)
class ContentDatabaseLoader {
  static const String bundledAssetPath = 'assets/content/content.db';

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

    // Dosya yoksa veya boyutu değişmişse geçici dosyadan atomik yaz.
    if (!target.existsSync() || target.lengthSync() != bytes.length) {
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
