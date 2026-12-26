import 'dart:convert';

/// R2 içerik manifest modeli (spec bölüm 18, 23, P16).
/// Tek tek dosya listesi yerine `content.db` ve ~100 kelimelik zip medya
/// paketlerinin listesini tutar.
class ContentManifest {
  const ContentManifest({
    required this.version,
    required this.contentDb,
    required this.packages,
  });

  static final RegExp _prefixedWordIdPattern = RegExp(r'^([A-Za-z]+)(\d+)$');

  final int version;
  final ManifestArtifact contentDb;
  final List<MediaPackageEntry> packages;

  /// Verilen `kelimeId` (`w0001`, `w10000` gibi) hangi medya paketinde yer alıyor?
  ///
  /// Aynı harf önekine sahip sayısal kimliklerde (`w0099` vs `w10000`) sözlük
  /// sırası yerine tam sayı karşılaştırması yapar; böylece 5+ haneli kimliklerde
  /// yanlış aralık seçilmez (Y11 düzeltmesi).
  MediaPackageEntry? packageForWordId(String kelimeId) {
    final targetParsed = _parseWordId(kelimeId);
    for (final pkg in packages) {
      final fromParsed = _parseWordId(pkg.fromWordId);
      final toParsed = _parseWordId(pkg.toWordId);

      if (targetParsed != null &&
          fromParsed != null &&
          toParsed != null &&
          targetParsed.$1 == fromParsed.$1 &&
          targetParsed.$1 == toParsed.$1) {
        if (targetParsed.$2 >= fromParsed.$2 &&
            targetParsed.$2 <= toParsed.$2) {
          return pkg;
        }
      } else if (kelimeId.compareTo(pkg.fromWordId) >= 0 &&
          kelimeId.compareTo(pkg.toWordId) <= 0) {
        return pkg;
      }
    }
    return null;
  }

  static (String, int)? _parseWordId(String raw) {
    final match = _prefixedWordIdPattern.firstMatch(raw.trim());
    if (match == null) return null;
    final numPart = int.tryParse(match.group(2)!);
    if (numPart == null) return null;
    return (match.group(1)!, numPart);
  }

  Map<String, dynamic> toJson() => {
        'version': version,
        'contentDb': contentDb.toJson(),
        'packages': packages.map((p) => p.toJson()).toList(),
      };

  factory ContentManifest.fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    if (version is! int || version < 1) {
      throw const FormatException('Geçersiz manifest sürümü');
    }
    final dbMap = json['contentDb'];
    if (dbMap is! Map<String, dynamic>) {
      throw const FormatException('contentDb eksik');
    }
    final rawPkgs = json['packages'];
    if (rawPkgs is! List<dynamic>) {
      throw const FormatException('packages eksik');
    }
    return ContentManifest(
      version: version,
      contentDb: ManifestArtifact.fromJson(dbMap),
      packages: rawPkgs
          .map((e) => MediaPackageEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  factory ContentManifest.parseJsonString(String raw) =>
      ContentManifest.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

class ManifestArtifact {
  const ManifestArtifact({
    required this.name,
    required this.size,
    required this.sha256,
  });

  final String name;
  final int size;
  final String sha256;

  Map<String, dynamic> toJson() => {
        'name': name,
        'size': size,
        'sha256': sha256,
      };

  factory ManifestArtifact.fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    final size = json['size'];
    final hash = json['sha256'];
    if (name is! String ||
        name.isEmpty ||
        size is! int ||
        size <= 0 ||
        hash is! String ||
        hash.length != 64) {
      throw const FormatException('Geçersiz artifact alanı');
    }
    return ManifestArtifact(name: name, size: size, sha256: hash.toLowerCase());
  }
}

class MediaPackageEntry {
  const MediaPackageEntry({
    required this.id,
    required this.fromWordId,
    required this.toWordId,
    required this.name,
    required this.size,
    required this.sha256,
  });

  final String id;
  final String fromWordId;
  final String toWordId;
  final String name;
  final int size;
  final String sha256;

  Map<String, dynamic> toJson() => {
        'id': id,
        'fromWordId': fromWordId,
        'toWordId': toWordId,
        'name': name,
        'size': size,
        'sha256': sha256,
      };

  factory MediaPackageEntry.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final from = json['fromWordId'];
    final to = json['toWordId'];
    final name = json['name'];
    final size = json['size'];
    final hash = json['sha256'];
    if (id is! String ||
        from is! String ||
        to is! String ||
        name is! String ||
        size is! int ||
        size <= 0 ||
        hash is! String ||
        hash.length != 64) {
      throw const FormatException('Geçersiz medya paketi girişi');
    }
    return MediaPackageEntry(
      id: id,
      fromWordId: from,
      toWordId: to,
      name: name,
      size: size,
      sha256: hash.toLowerCase(),
    );
  }
}
