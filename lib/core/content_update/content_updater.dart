import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../database/database_providers.dart';
import 'content_manifest.dart';

/// Uzak R2 indirme soyutlaması (gerçek HTTP veya test sahtesi).
abstract interface class ContentRemoteClient {
  Future<String> fetchManifestJson();
  Future<Uint8List> downloadArtifact(String fileName);
}

/// R2 adresi henüz yapılandırılmamışken çevrimdışı davranan istemci.
class HttpContentRemoteClient implements ContentRemoteClient {
  HttpContentRemoteClient({this.baseUrl});

  final String? baseUrl;

  @override
  Future<String> fetchManifestJson() async {
    final base = baseUrl;
    if (base == null || base.isEmpty) {
      throw const SocketException('R2 adresi tanımlı değil');
    }
    final client = HttpClient();
    try {
      final req = await client.getUrl(Uri.parse('$base/manifest.json'));
      final res = await req.close();
      if (res.statusCode != 200) {
        throw HttpException('Manifest HTTP ${res.statusCode}');
      }
      final bytes = await consolidateHttpClientResponseBytes(res);
      return String.fromCharCodes(bytes);
    } finally {
      client.close();
    }
  }

  @override
  Future<Uint8List> downloadArtifact(String fileName) async {
    final base = baseUrl;
    if (base == null || base.isEmpty) {
      throw const SocketException('R2 adresi tanımlı değil');
    }
    final client = HttpClient();
    try {
      final req = await client.getUrl(Uri.parse('$base/$fileName'));
      final res = await req.close();
      if (res.statusCode != 200) {
        throw HttpException('Paket HTTP ${res.statusCode}');
      }
      return await consolidateHttpClientResponseBytes(res);
    } finally {
      client.close();
    }
  }
}

enum ContentUpdateStatus {
  updated,
  alreadyUpToDate,
  corruptManifestIgnored,
  verificationFailed,
  networkFailed,
}

/// Atomik içerik güncelleyici (spec bölüm 18, 23, P16).
///
/// - İndirmeler geçici klasöre yapılır, boyut ve SHA-256 doğrulanır.
/// - Aktif sürüm geçişi atomiktir: tüm zorunlu dosyalar doğrulanınca
///   `aktif_surum` tek yazımla yeni sürüme çevrilir.
/// - Bozuk manifest veya bozuk SHA-256 mevcut sürümü hiç etkilemez.
/// - `user.db`'ye kesinlikle dokunmaz.
class ContentUpdater {
  ContentUpdater({
    required this.contentRootDir,
    required this.remote,
  });

  final Directory contentRootDir;
  final ContentRemoteClient remote;

  static const String _activeFileName = 'aktif_surum.txt';

  int? getActiveVersion() {
    final f = File(p.join(contentRootDir.path, _activeFileName));
    if (!f.existsSync()) return null;
    return int.tryParse(f.readAsStringSync().trim());
  }

  File? getActiveContentDbFile() {
    final v = getActiveVersion();
    if (v == null) return null;
    final f = File(p.join(contentRootDir.path, 'v$v', 'content.db'));
    return f.existsSync() ? f : null;
  }

  ContentManifest? getActiveManifest() {
    final v = getActiveVersion();
    if (v == null) return null;
    final f = File(p.join(contentRootDir.path, 'v$v', 'manifest.json'));
    if (!f.existsSync()) return null;
    try {
      return ContentManifest.parseJsonString(f.readAsStringSync());
    } catch (_) {
      return null;
    }
  }

  /// Verilen kelimenin medya paketi cihazda inmiş mi?
  /// İnmemişse internet yokken Öğren pasif yapılır, çökme olmaz (bölüm 23).
  bool isPackageDownloaded(int version, String packageId) {
    final f = File(
      p.join(contentRootDir.path, 'v$version', 'packages', '$packageId.zip'),
    );
    return f.existsSync() && f.lengthSync() > 0;
  }

  /// Kelime kimliğini kapsayan medya paketini bulur.
  MediaPackageEntry? findPackageForWord(
    ContentManifest manifest,
    String wordId,
  ) =>
      manifest.packageForWordId(wordId);

  /// Kelimenin medya paketi şu an cihazda hazır mı?
  /// R2 sürümü henüz yoksa (uygulama içi gömülü 100 kelime paketi) `true` döner.
  bool isWordMediaReady(String wordId) {
    final version = getActiveVersion();
    final manifest = getActiveManifest();
    if (version == null || manifest == null) return true;
    final pkg = findPackageForWord(manifest, wordId);
    if (pkg == null) return true;
    return isPackageDownloaded(version, pkg.id);
  }

  /// Eksik veya bozuk medya tespit edildiğinde veya kullanıcı Öğren dediğinde
  /// ilgili paketi tek başına indirip SHA-256 doğrulamasıyla kaydeder (P16).
  Future<bool> ensureWordPackageDownloaded(
    String wordId, {
    bool forceRedownload = false,
  }) async {
    final version = getActiveVersion();
    final manifest = getActiveManifest();
    if (version == null || manifest == null) return true;

    final pkg = findPackageForWord(manifest, wordId);
    if (pkg == null) return true;

    if (!forceRedownload && isPackageDownloaded(version, pkg.id)) {
      return true;
    }

    return _downloadSinglePackage(version: version, pkg: pkg);
  }

  /// Ayarlardaki "Tüm içeriği indir" seçeneği ve arka plan Wi-Fi indirmesi:
  /// aktif sürümün eksik tüm medya paketlerini sırayla indirip doğrular (P16).
  Future<bool> downloadAllRemainingPackages() async {
    var version = getActiveVersion();
    var manifest = getActiveManifest();
    if (version == null || manifest == null) {
      final status = await checkAndUpdate(initialPackageCount: 1);
      if (status != ContentUpdateStatus.updated &&
          status != ContentUpdateStatus.alreadyUpToDate) {
        return getActiveVersion() == null;
      }
      version = getActiveVersion();
      manifest = getActiveManifest();
      if (version == null || manifest == null) return true;
    }

    for (final pkg in manifest.packages) {
      if (isPackageDownloaded(version, pkg.id)) continue;
      final ok = await _downloadSinglePackage(version: version, pkg: pkg);
      if (!ok) return false;
    }
    return true;
  }

  Future<bool> _downloadSinglePackage({
    required int version,
    required MediaPackageEntry pkg,
  }) async {
    try {
      final bytes = await remote.downloadArtifact(pkg.name);
      if (!_verify(bytes, pkg.size, pkg.sha256)) return false;

      final pkgDir = Directory(
        p.join(contentRootDir.path, 'v$version', 'packages'),
      );
      if (!pkgDir.existsSync()) pkgDir.createSync(recursive: true);

      final tmp = File(p.join(pkgDir.path, '${pkg.id}.zip.tmp'));
      await tmp.writeAsBytes(bytes, flush: true);
      final target = File(p.join(pkgDir.path, '${pkg.id}.zip'));
      if (target.existsSync()) target.deleteSync();
      tmp.renameSync(target.path);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Manifesti indirir, `content.db` ve ilk `initialPackageCount` paketi
  /// doğrulayarak atomik olarak yeni sürüme geçer.
  Future<ContentUpdateStatus> checkAndUpdate({
    int initialPackageCount = 1,
    @visibleForTesting void Function()? onBeforeSwitchActiveVersion,
  }) async {
    if (!contentRootDir.existsSync()) {
      contentRootDir.createSync(recursive: true);
    }

    final String manifestRaw;
    try {
      manifestRaw = await remote.fetchManifestJson();
    } catch (_) {
      return ContentUpdateStatus.networkFailed;
    }

    final ContentManifest manifest;
    try {
      manifest = ContentManifest.parseJsonString(manifestRaw);
    } catch (_) {
      // Bozuk manifest yok sayılır, mevcut sürüm sürer (bölüm 18).
      return ContentUpdateStatus.corruptManifestIgnored;
    }

    final currentVersion = getActiveVersion();
    if (currentVersion != null && manifest.version <= currentVersion) {
      return ContentUpdateStatus.alreadyUpToDate;
    }

    final stagingDir =
        Directory(p.join(contentRootDir.path, 'tmp_v${manifest.version}'));
    if (stagingDir.existsSync()) stagingDir.deleteSync(recursive: true);
    stagingDir.createSync(recursive: true);

    try {
      // 1. content.db indir ve boyut + sha256 doğrula.
      final dbBytes = await remote.downloadArtifact(manifest.contentDb.name);
      if (!_verify(
        dbBytes,
        manifest.contentDb.size,
        manifest.contentDb.sha256,
      )) {
        return ContentUpdateStatus.verificationFailed;
      }
      final stagedDb = File(p.join(stagingDir.path, 'content.db'));
      await stagedDb.writeAsBytes(dbBytes, flush: true);
      await File(p.join(stagingDir.path, 'manifest.json'))
          .writeAsString(manifestRaw, flush: true);

      // 2. İlk paket(ler)i indir ve doğrula (bölüm 23).
      final pkgDir = Directory(p.join(stagingDir.path, 'packages'))
        ..createSync(recursive: true);
      final toDownload = manifest.packages.take(initialPackageCount);
      for (final pkg in toDownload) {
        final bytes = await remote.downloadArtifact(pkg.name);
        if (!_verify(bytes, pkg.size, pkg.sha256)) {
          return ContentUpdateStatus.verificationFailed;
        }
        await File(p.join(pkgDir.path, '${pkg.id}.zip'))
            .writeAsBytes(bytes, flush: true);
      }

      // 3. Staging klasörünü kalıcı sürüm klasörüne taşı.
      final finalDir =
          Directory(p.join(contentRootDir.path, 'v${manifest.version}'));
      if (finalDir.existsSync()) finalDir.deleteSync(recursive: true);
      stagingDir.renameSync(finalDir.path);

      onBeforeSwitchActiveVersion?.call();

      // 4. Atomik aktif_surum geçişi (tek geçici dosya + rename).
      final activeTmp =
          File(p.join(contentRootDir.path, '$_activeFileName.tmp'));
      await activeTmp.writeAsString('${manifest.version}', flush: true);
      final activeFile = File(p.join(contentRootDir.path, _activeFileName));
      if (activeFile.existsSync()) activeFile.deleteSync();
      activeTmp.renameSync(activeFile.path);

      return ContentUpdateStatus.updated;
    } catch (_) {
      if (stagingDir.existsSync()) stagingDir.deleteSync(recursive: true);
      return ContentUpdateStatus.networkFailed;
    }
  }

  /// Yeni sürüm bir açılış boyunca sorunsuz çalıştıktan sonra eski sürümleri
  /// temizler (geri dönüş payı — spec bölüm 18).
  void cleanupOldVersions() {
    final active = getActiveVersion();
    if (active == null || !contentRootDir.existsSync()) return;
    for (final entity in contentRootDir.listSync()) {
      if (entity is Directory) {
        final name = p.basename(entity.path);
        if (name.startsWith('v') && name != 'v$active') {
          entity.deleteSync(recursive: true);
        }
      }
    }
  }

  static bool _verify(Uint8List bytes, int expectedSize, String expectedSha) {
    if (bytes.length != expectedSize) return false;
    final actualSha = sha256.convert(bytes).toString().toLowerCase();
    return actualSha == expectedSha.toLowerCase();
  }
}

final contentRemoteClientProvider = Provider<ContentRemoteClient>(
  (ref) => HttpContentRemoteClient(
    baseUrl: const String.fromEnvironment('DILLIA_R2_BASE_URL'),
  ),
);

final contentUpdaterProvider = Provider<ContentUpdater?>((ref) {
  final supportDir = ref.watch(appSupportDirectoryProvider);
  if (supportDir == null) return null;
  return ContentUpdater(
    contentRootDir: Directory(p.join(supportDir.path, 'content_versions')),
    remote: ref.watch(contentRemoteClientProvider),
  );
});
