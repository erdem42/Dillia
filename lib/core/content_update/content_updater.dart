import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

import '../config/app_environment.dart';
import '../database/database_providers.dart';
import '../database/user_database.dart';
import '../network/network_checker.dart';
import 'content_manifest.dart';
import 'zip_extractor.dart';

/// Uzak R2 indirme soyutlaması (gerçek HTTP veya test sahtesi).
abstract interface class ContentRemoteClient {
  Future<String> fetchManifestJson();
  Future<Uint8List> downloadArtifact(String fileName);
}

/// R2 adresi henüz yapılandırılmamışken çevrimdışı davranan, UTF-8 ve
/// zaman aşımı korumalı HTTP istemcisi.
class HttpContentRemoteClient implements ContentRemoteClient {
  HttpContentRemoteClient({
    this.baseUrl,
    this.connectionTimeout = const Duration(seconds: 15),
    this.transferTimeout = const Duration(seconds: 45),
  });

  static const int maxManifestBytes = 5 * 1024 * 1024; // 5 MB
  static const int maxArtifactBytes = 120 * 1024 * 1024; // 120 MB

  final String? baseUrl;
  final Duration connectionTimeout;
  final Duration transferTimeout;

  String _normalizedBase() {
    final base = baseUrl?.trim();
    if (base == null || base.isEmpty) {
      throw const SocketException('R2 adresi tanımlı değil');
    }
    return base.endsWith('/') ? base.substring(0, base.length - 1) : base;
  }

  @override
  Future<String> fetchManifestJson() async {
    final bytes = await _getBytes(
      '${_normalizedBase()}/manifest.json',
      maxBytes: maxManifestBytes,
    );
    return utf8.decode(bytes);
  }

  @override
  Future<Uint8List> downloadArtifact(String fileName) async {
    if (fileName.contains('..') || fileName.startsWith('/')) {
      throw ArgumentError.value(fileName, 'fileName', 'Geçersiz paket dosya adı');
    }
    return _getBytes(
      '${_normalizedBase()}/$fileName',
      maxBytes: maxArtifactBytes,
    );
  }

  Future<Uint8List> _getBytes(String url, {required int maxBytes}) async {
    final client = HttpClient()..connectionTimeout = connectionTimeout;
    try {
      final req = await client.getUrl(Uri.parse(url)).timeout(connectionTimeout);
      final res = await req.close().timeout(connectionTimeout);
      if (res.statusCode != 200) {
        throw HttpException('HTTP ${res.statusCode}: $url');
      }
      if (res.contentLength > maxBytes) {
        throw HttpException('İçerik boyutu sınırı aşıldı: ${res.contentLength}');
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in res.timeout(transferTimeout)) {
        if (builder.length + chunk.length > maxBytes) {
          throw const HttpException('İndirilen veri boyut sınırını aştı');
        }
        builder.add(chunk);
      }
      return builder.takeBytes();
    } finally {
      client.close(force: true);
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

/// Atomik içerik güncelleyici ve medya çözümleyici (spec bölüm 18, 23, P16).
///
/// - İndirmeler geçici klasöre yapılır, boyut ve SHA-256 doğrulanır.
/// - ZIP arşivleri (`ses/*`, `gorsel/*`) güvenli `ZipExtractor` ile
///   `v{version}/media/` klasörüne çıkarılır.
/// - Aktif sürüm geçişi atomiktir: tüm zorunlu dosyalar doğrulanınca
///   `aktif_surum.txt` tek yazımla yeni sürüme çevrilir.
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

  /// Aktif R2 sürümünün sağlıklı `content.db` dosyasını döner; yoksa veya
  /// bozuksa `null` döner (uygulama gömülü `content.db`'ye düşer).
  File? getActiveContentDbFile() {
    final v = getActiveVersion();
    if (v == null) return null;
    final f = File(p.join(contentRootDir.path, 'v$v', 'content.db'));
    if (!f.existsSync() || !isHealthyContentDb(f)) return null;
    return f;
  }

  static bool isHealthyContentDb(File file) {
    if (!file.existsSync() || file.lengthSync() == 0) return false;
    sqlite.Database? raw;
    try {
      raw = sqlite.sqlite3.open(file.path, mode: sqlite.OpenMode.readOnly);
      final check = raw.select('PRAGMA quick_check;');
      if (check.isEmpty || check.first.columnAt(0) != 'ok') return false;
      final tables = raw.select(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'words';",
      );
      return tables.isNotEmpty;
    } catch (_) {
      return false;
    } finally {
      raw?.close();
    }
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

  /// Sistem kelimesinin ses dosyasını (`coffee.mp3`) veya kendi kelimesinin
  /// tam dosya yolunu çözümler.
  File? resolveAudioFile(String? pathOrName) {
    if (pathOrName == null || pathOrName.trim().isEmpty) return null;
    final trimmed = pathOrName.trim();
    if (p.isAbsolute(trimmed)) {
      final f = File(trimmed);
      return (f.existsSync() && f.lengthSync() > 0) ? f : null;
    }

    final safeName = p.basename(trimmed);
    if (safeName != trimmed || safeName.contains('..')) return null;

    final v = getActiveVersion();
    if (v != null) {
      final extracted = File(
        p.join(contentRootDir.path, 'v$v', 'media', 'ses', safeName),
      );
      if (extracted.existsSync() && extracted.lengthSync() > 0) {
        return extracted;
      }
    }
    return null;
  }

  /// Sistem kelimesinin `dosya` tipli görselini (`coffee.webp`) veya kendi
  /// kelimesinin tam görsel yolunu çözümler.
  File? resolveVisualFile(String? pathOrName) {
    if (pathOrName == null || pathOrName.trim().isEmpty) return null;
    final trimmed = pathOrName.trim();
    if (p.isAbsolute(trimmed)) {
      final f = File(trimmed);
      return (f.existsSync() && f.lengthSync() > 0) ? f : null;
    }

    final safeName = p.basename(trimmed);
    if (safeName != trimmed || safeName.contains('..')) return null;

    final v = getActiveVersion();
    if (v != null) {
      final extracted = File(
        p.join(contentRootDir.path, 'v$v', 'media', 'gorsel', safeName),
      );
      if (extracted.existsSync() && extracted.lengthSync() > 0) {
        return extracted;
      }
    }
    return null;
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
  /// ilgili paketi tek başına indirip SHA-256 doğrulamasıyla kaydeder ve açar (P16).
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

  /// Aktif sürümün eksik tüm medya paketlerini sırayla indirip doğrular ve açar (P16).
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

  /// Verilen kelime kimliklerinin ihtiyaç duyduğu eksik medya paketlerini
  /// sırayla indirir; ağ hatasında çökmeden veya uyarı göstermeden durur.
  /// Başarıyla indirilen paket sayısını döner.
  Future<int> downloadMissingPackagesForWords(Iterable<String> wordIds) async {
    final version = getActiveVersion();
    final manifest = getActiveManifest();
    if (version == null || manifest == null) return 0;

    final seenPackageIds = <String>{};
    final missingPackages = <MediaPackageEntry>[];
    for (final wordId in wordIds) {
      final pkg = findPackageForWord(manifest, wordId);
      if (pkg == null) continue;
      if (!seenPackageIds.add(pkg.id)) continue;
      if (!isPackageDownloaded(version, pkg.id)) {
        missingPackages.add(pkg);
      }
    }

    if (missingPackages.isEmpty) return 0;

    var downloaded = 0;
    for (final pkg in missingPackages) {
      final ok = await _downloadSinglePackage(version: version, pkg: pkg);
      if (!ok) break;
      downloaded++;
    }
    return downloaded;
  }

  /// Kullanıcının öğrenmiş olduğu sistem kelimeleri için eksik kalan medya
  /// paketlerini internet bağlantısı varsa arka planda sessizce tamamlar.
  Future<int> downloadMissingLearnedWordPackages({
    required UserDatabase userDb,
    NetworkChecker? networkChecker,
  }) async {
    final version = getActiveVersion();
    final manifest = getActiveManifest();
    if (version == null || manifest == null) return 0;

    final progressRows = await (userDb.select(userDb.wordProgress)
          ..where((t) => t.kaynak.equals('sistem')))
        .get();
    final learnedIds = <String>{
      for (final r in progressRows)
        if (r.ilkOgrenmeBitti) r.kelimeId,
    };

    final eventRows = await (userDb.select(userDb.tekrarOlaylari)
          ..where((t) => t.kaynak.equals('sistem')))
        .get();
    for (final e in eventRows) {
      final wid = e.kelimeId;
      if (wid != null && wid.isNotEmpty) {
        learnedIds.add(wid);
      }
    }

    final missingWordIds = [
      for (final wid in learnedIds)
        if (!isWordMediaReady(wid)) wid,
    ];
    if (missingWordIds.isEmpty) return 0;

    if (networkChecker != null) {
      final online = await networkChecker.hasInternetAccess();
      if (!online) return 0;
    }

    return downloadMissingPackagesForWords(missingWordIds);
  }

  Future<bool> _downloadSinglePackage({
    required int version,
    required MediaPackageEntry pkg,
  }) async {
    try {
      final bytes = await remote.downloadArtifact(pkg.name);
      if (!_verify(bytes, pkg.size, pkg.sha256)) return false;

      final versionDir = Directory(p.join(contentRootDir.path, 'v$version'));
      _extractPackageIfZip(bytes, Directory(p.join(versionDir.path, 'media')));

      final pkgDir = Directory(p.join(versionDir.path, 'packages'));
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
  /// doğrulayıp ZIP'leri açarak atomik olarak yeni sürüme geçer.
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
      // 1. content.db indir, boyut + sha256 + SQLite sağlığını doğrula.
      final dbBytes = await remote.downloadArtifact(manifest.contentDb.name);
      if (!_verify(
        dbBytes,
        manifest.contentDb.size,
        manifest.contentDb.sha256,
      )) {
        if (stagingDir.existsSync()) stagingDir.deleteSync(recursive: true);
        return ContentUpdateStatus.verificationFailed;
      }
      final stagedDb = File(p.join(stagingDir.path, 'content.db'));
      await stagedDb.writeAsBytes(dbBytes, flush: true);
      if (!isHealthyContentDb(stagedDb)) {
        if (stagingDir.existsSync()) stagingDir.deleteSync(recursive: true);
        return ContentUpdateStatus.verificationFailed;
      }
      await File(p.join(stagingDir.path, 'manifest.json'))
          .writeAsString(manifestRaw, flush: true);

      // 2. İlk paket(ler)i indir, doğrula ve gerçek ZIP ise media/ içine aç.
      final pkgDir = Directory(p.join(stagingDir.path, 'packages'))
        ..createSync(recursive: true);
      final mediaDir = Directory(p.join(stagingDir.path, 'media'))
        ..createSync(recursive: true);

      final toDownload = manifest.packages.take(initialPackageCount);
      for (final pkg in toDownload) {
        final bytes = await remote.downloadArtifact(pkg.name);
        if (!_verify(bytes, pkg.size, pkg.sha256)) {
          if (stagingDir.existsSync()) stagingDir.deleteSync(recursive: true);
          return ContentUpdateStatus.verificationFailed;
        }
        try {
          _extractPackageIfZip(bytes, mediaDir);
        } on ZipFormatException {
          if (stagingDir.existsSync()) stagingDir.deleteSync(recursive: true);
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

  static void _extractPackageIfZip(Uint8List bytes, Directory mediaDir) {
    if (ZipExtractor.isZipBytes(bytes)) {
      ZipExtractor.extractToDirectory(bytes, mediaDir);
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
          try {
            entity.deleteSync(recursive: true);
          } catch (_) {}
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
    baseUrl: ref.watch(appEnvironmentProvider).r2BaseUrl,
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
