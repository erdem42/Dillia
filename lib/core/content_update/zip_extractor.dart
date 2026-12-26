import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

class ZipFormatException implements Exception {
  const ZipFormatException(this.message);
  final String message;

  @override
  String toString() => 'ZipFormatException($message)';
}

/// Dış paket bağımlılığı gerektirmeyen, `dart:io` `ZLibDecoder` / `ZLibEncoder`
/// tabanlı güvenli ZIP okuyucu ve deterministik ZIP üretici.
///
/// Güvenlik kontrolleri:
/// - Yol geçişi (`..`, mutlak yol, sürücü harfi) engellenir.
/// - Maksimum girdi sayısı ve açılmış toplam bayt sınırı (zip-bomb koruması).
/// - Her dosyanın CRC-32 bütünlük doğrulaması yapılır.
abstract final class ZipExtractor {
  static const int maxEntries = 5000;
  static const int maxTotalUncompressedBytes = 250 * 1024 * 1024; // 250 MB

  static bool isZipBytes(Uint8List bytes) {
    if (bytes.length < 22) return false;
    // PK\x03\x04 (dolu arşiv) veya PK\x05\x06 (boş arşiv)
    return bytes[0] == 0x50 &&
        bytes[1] == 0x4B &&
        ((bytes[2] == 0x03 && bytes[3] == 0x04) ||
            (bytes[2] == 0x05 && bytes[3] == 0x06));
  }

  /// ZIP arşivini [destinationDir] içine atomik olarak çıkarır.
  /// Bozuk arşiv, CRC hatası veya güvenli olmayan dosya yolunda [ZipFormatException] fırlatır.
  static void extractToDirectory(
    Uint8List zipBytes,
    Directory destinationDir, {
    int maxAllowedEntries = maxEntries,
    int maxAllowedUncompressedBytes = maxTotalUncompressedBytes,
  }) {
    if (!isZipBytes(zipBytes)) {
      throw const ZipFormatException('Geçerli bir ZIP başlığı bulunamadı.');
    }

    final eocdOffset = _findEndOfCentralDirectory(zipBytes);
    if (eocdOffset < 0) {
      throw const ZipFormatException('ZIP merkezi dizin sonu (EOCD) bulunamadı.');
    }

    final data = ByteData.sublistView(zipBytes);
    final totalEntries = data.getUint16(eocdOffset + 10, Endian.little);
    if (totalEntries > maxAllowedEntries) {
      throw ZipFormatException(
        'ZIP girdi sayısı sınırı aşıldı: $totalEntries > $maxAllowedEntries',
      );
    }

    final cdSize = data.getUint32(eocdOffset + 12, Endian.little);
    final cdOffset = data.getUint32(eocdOffset + 16, Endian.little);
    if (cdOffset + cdSize > zipBytes.length) {
      throw const ZipFormatException('ZIP merkezi dizin sınırları bozuk.');
    }

    if (!destinationDir.existsSync()) {
      destinationDir.createSync(recursive: true);
    }
    final canonicalDest = p.normalize(destinationDir.absolute.path);

    var cursor = cdOffset;
    var cumulativeUncompressed = 0;

    for (var i = 0; i < totalEntries; i++) {
      if (cursor + 46 > zipBytes.length) {
        throw const ZipFormatException('ZIP merkezi dizin kaydı eksik.');
      }
      final sig = data.getUint32(cursor, Endian.little);
      if (sig != 0x02014B50) {
        throw const ZipFormatException('Geçersiz merkezi dizin imzası.');
      }

      final compressionMethod = data.getUint16(cursor + 10, Endian.little);
      final expectedCrc32 = data.getUint32(cursor + 16, Endian.little);
      final compressedSize = data.getUint32(cursor + 20, Endian.little);
      final uncompressedSize = data.getUint32(cursor + 24, Endian.little);
      final fileNameLen = data.getUint16(cursor + 28, Endian.little);
      final extraLen = data.getUint16(cursor + 30, Endian.little);
      final commentLen = data.getUint16(cursor + 32, Endian.little);
      final localHeaderOffset = data.getUint32(cursor + 42, Endian.little);

      final nameStart = cursor + 46;
      final nameEnd = nameStart + fileNameLen;
      if (nameEnd > zipBytes.length) {
        throw const ZipFormatException('ZIP dosya adı alanı taşmış.');
      }

      final rawName =
          utf8.decode(zipBytes.sublist(nameStart, nameEnd), allowMalformed: false);
      cursor = nameEnd + extraLen + commentLen;

      if (rawName.endsWith('/')) {
        // Klasör girdisi
        _validateSafeRelativePath(rawName.substring(0, rawName.length - 1));
        continue;
      }

      final cleanRelPath = _validateSafeRelativePath(rawName);
      cumulativeUncompressed += uncompressedSize;
      if (cumulativeUncompressed > maxAllowedUncompressedBytes) {
        throw const ZipFormatException('ZIP açılmış boyut sınırı aşıldı.');
      }

      // Yerel dosya başlığını oku
      if (localHeaderOffset + 30 > zipBytes.length) {
        throw const ZipFormatException('ZIP yerel dosya başlığı taşmış.');
      }
      final localSig = data.getUint32(localHeaderOffset, Endian.little);
      if (localSig != 0x04034B50) {
        throw const ZipFormatException('Geçersiz yerel dosya imzası.');
      }
      final localNameLen =
          data.getUint16(localHeaderOffset + 26, Endian.little);
      final localExtraLen =
          data.getUint16(localHeaderOffset + 28, Endian.little);
      final payloadStart = localHeaderOffset + 30 + localNameLen + localExtraLen;
      final payloadEnd = payloadStart + compressedSize;
      if (payloadEnd > zipBytes.length) {
        throw const ZipFormatException('ZIP sıkıştırılmış veri alanı taşmış.');
      }

      final compressedSlice =
          Uint8List.sublistView(zipBytes, payloadStart, payloadEnd);
      final Uint8List contentBytes;
      if (compressionMethod == 0) {
        contentBytes = Uint8List.fromList(compressedSlice);
      } else if (compressionMethod == 8) {
        try {
          final decoded = ZLibDecoder(raw: true).convert(compressedSlice);
          contentBytes = Uint8List.fromList(decoded);
        } catch (e) {
          throw ZipFormatException('Deflate açma hatası ($cleanRelPath): $e');
        }
      } else {
        throw ZipFormatException(
          'Desteklenmeyen ZIP sıkıştırma yöntemi: $compressionMethod',
        );
      }

      if (contentBytes.length != uncompressedSize) {
        throw ZipFormatException(
          'Açılan dosya boyutu uyuşmuyor ($cleanRelPath): '
          '${contentBytes.length} != $uncompressedSize',
        );
      }

      final actualCrc = crc32(contentBytes);
      if (actualCrc != expectedCrc32) {
        throw ZipFormatException('CRC-32 doğrulaması başarısız ($cleanRelPath).');
      }

      final outPath = p.normalize(p.join(canonicalDest, cleanRelPath));
      if (!p.isWithin(canonicalDest, outPath)) {
        throw ZipFormatException('Güvenli olmayan ZIP hedef yolu: $rawName');
      }

      final outFile = File(outPath);
      outFile.parent.createSync(recursive: true);
      final tmpFile = File('${outFile.path}.tmp');
      tmpFile.writeAsBytesSync(contentBytes, flush: true);
      if (outFile.existsSync()) outFile.deleteSync();
      tmpFile.renameSync(outFile.path);
    }
  }

  /// Verilen göreli yol -> bayt haritasından deterministik (tekrar üretilebilir)
  /// standart `.zip` arşivi üretir (`tool/publish_content_r2.dart` ve testler için).
  static Uint8List buildDeterministicZip(Map<String, Uint8List> entries) {
    final sortedKeys = entries.keys.toList()..sort();
    final localStream = BytesBuilder(copy: false);
    final centralStream = BytesBuilder(copy: false);

    // Sabit DOS tarihi: 2026-01-01 00:00:00 -> date=((2026-1980)<<9)|(1<<5)|1 = 0x5C21, time=0
    const dosTime = 0;
    const dosDate = ((2026 - 1980) << 9) | (1 << 5) | 1;

    for (final rawKey in sortedKeys) {
      final normalizedKey = rawKey.replaceAll(r'\', '/');
      _validateSafeRelativePath(normalizedKey);
      final nameBytes = Uint8List.fromList(utf8.encode(normalizedKey));
      final rawData = entries[rawKey]!;
      final crc = crc32(rawData);
      final compressed =
          Uint8List.fromList(ZLibEncoder(raw: true, level: 6).convert(rawData));

      final localOffset = localStream.length;

      // Local File Header (30 bayt + ad + sıkıştırılmış veri)
      final lfh = ByteData(30)
        ..setUint32(0, 0x04034B50, Endian.little)
        ..setUint16(4, 20, Endian.little) // version needed 2.0
        ..setUint16(6, 0x0800, Endian.little) // UTF-8 bit
        ..setUint16(8, 8, Endian.little) // deflate
        ..setUint16(10, dosTime, Endian.little)
        ..setUint16(12, dosDate, Endian.little)
        ..setUint32(14, crc, Endian.little)
        ..setUint32(18, compressed.length, Endian.little)
        ..setUint32(22, rawData.length, Endian.little)
        ..setUint16(26, nameBytes.length, Endian.little)
        ..setUint16(28, 0, Endian.little);

      localStream
        ..add(lfh.buffer.asUint8List())
        ..add(nameBytes)
        ..add(compressed);

      // Central Directory Header (46 bayt + ad)
      final cdh = ByteData(46)
        ..setUint32(0, 0x02014B50, Endian.little)
        ..setUint16(4, 20, Endian.little)
        ..setUint16(6, 20, Endian.little)
        ..setUint16(8, 0x0800, Endian.little)
        ..setUint16(10, 8, Endian.little)
        ..setUint16(12, dosTime, Endian.little)
        ..setUint16(14, dosDate, Endian.little)
        ..setUint32(16, crc, Endian.little)
        ..setUint32(20, compressed.length, Endian.little)
        ..setUint32(24, rawData.length, Endian.little)
        ..setUint16(28, nameBytes.length, Endian.little)
        ..setUint16(30, 0, Endian.little)
        ..setUint16(32, 0, Endian.little)
        ..setUint16(34, 0, Endian.little)
        ..setUint16(36, 0, Endian.little)
        ..setUint32(38, 0, Endian.little)
        ..setUint32(42, localOffset, Endian.little);

      centralStream
        ..add(cdh.buffer.asUint8List())
        ..add(nameBytes);
    }

    final cdOffset = localStream.length;
    final cdBytes = centralStream.toBytes();

    final eocd = ByteData(22)
      ..setUint32(0, 0x06054B50, Endian.little)
      ..setUint16(4, 0, Endian.little)
      ..setUint16(6, 0, Endian.little)
      ..setUint16(8, sortedKeys.length, Endian.little)
      ..setUint16(10, sortedKeys.length, Endian.little)
      ..setUint32(12, cdBytes.length, Endian.little)
      ..setUint32(16, cdOffset, Endian.little)
      ..setUint16(20, 0, Endian.little);

    localStream
      ..add(cdBytes)
      ..add(eocd.buffer.asUint8List());

    return localStream.toBytes();
  }

  static String _validateSafeRelativePath(String raw) {
    if (raw.isEmpty) {
      throw const ZipFormatException('Boş ZIP girdi adı.');
    }
    if (raw.contains(r'\') ||
        raw.startsWith('/') ||
        raw.contains(':') ||
        raw.contains('\u0000')) {
      throw ZipFormatException('Güvenli olmayan ZIP dosya yolu: $raw');
    }
    final segments = raw.split('/');
    for (final seg in segments) {
      if (seg.isEmpty || seg == '.' || seg == '..') {
        throw ZipFormatException('ZIP yol geçişi (path traversal) engellendi: $raw');
      }
    }
    return segments.join(Platform.pathSeparator);
  }

  static int _findEndOfCentralDirectory(Uint8List bytes) {
    // EOCD en az 22 bayt, yorum en çok 65535 bayt.
    final minOffset =
        (bytes.length - 65557) > 0 ? (bytes.length - 65557) : 0;
    for (var i = bytes.length - 22; i >= minOffset; i--) {
      if (bytes[i] == 0x50 &&
          bytes[i + 1] == 0x4B &&
          bytes[i + 2] == 0x05 &&
          bytes[i + 3] == 0x06) {
        return i;
      }
    }
    return -1;
  }

  static final Uint32List _crcTable = _buildCrc32Table();

  static Uint32List _buildCrc32Table() {
    final table = Uint32List(256);
    for (var n = 0; n < 256; n++) {
      var c = n;
      for (var k = 0; k < 8; k++) {
        if ((c & 1) != 0) {
          c = 0xEDB88320 ^ (c >>> 1);
        } else {
          c = c >>> 1;
        }
      }
      table[n] = c;
    }
    return table;
  }

  static int crc32(Uint8List bytes) {
    var crc = 0xFFFFFFFF;
    for (var i = 0; i < bytes.length; i++) {
      crc = _crcTable[(crc ^ bytes[i]) & 0xFF] ^ (crc >>> 8);
    }
    return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }
}
