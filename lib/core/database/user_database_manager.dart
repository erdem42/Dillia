import 'dart:io';

import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

import 'user_database.dart';

class UserDatabaseOpenResult {
  const UserDatabaseOpenResult({
    required this.database,
    required this.file,
    required this.recoveredFromCorruption,
    this.corruptBackupFile,
  });

  final UserDatabase database;
  final File file;
  final bool recoveredFromCorruption;
  final File? corruptBackupFile;
}

/// Hesap başına ayrı `user.db` dosyasını yönetir (spec bölüm 17, 19, 22):
/// - Hesapsızken: `user_local.db`
/// - Girişliyken: `user_{uid}.db`
///
/// Bozuk dosya tespit edilirse `.bozuk` uzantısıyla saklanır ve yeni boş
/// `user.db` açılır.
class UserDatabaseManager {
  UserDatabaseManager(this.baseDirectory);

  final Directory baseDirectory;

  static final RegExp _safeUidPattern = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

  /// Hesap kimliğine göre dosya adını döner.
  static String fileNameForUid(String? uid) {
    if (uid == null || uid.isEmpty) return 'user_local.db';
    if (!_safeUidPattern.hasMatch(uid)) {
      throw ArgumentError.value(uid, 'uid', 'Geçersiz hesap kimliği');
    }
    return 'user_$uid.db';
  }

  File fileForUid(String? uid) =>
      File(p.join(baseDirectory.path, fileNameForUid(uid)));

  /// Veritabanı dosyasının sağlıklı olduğunu doğrular; bozuksa `.bozuk` olarak
  /// yedekler ve temiz dosya yolunu döner.
  File prepareHealthyFileForUid(String? uid) {
    if (!baseDirectory.existsSync()) {
      baseDirectory.createSync(recursive: true);
    }
    final dbFile = fileForUid(uid);
    if (dbFile.existsSync() && !_isHealthySqliteFile(dbFile)) {
      _quarantineCorruptFile(dbFile);
    }
    return dbFile;
  }

  /// Veritabanını açar. Dosya bozuksa `.bozuk` olarak yedekler ve boş açar.
  Future<UserDatabaseOpenResult> openForUid(String? uid) async {
    if (!baseDirectory.existsSync()) {
      baseDirectory.createSync(recursive: true);
    }

    final dbFile = fileForUid(uid);
    var recovered = false;
    File? backupFile;

    if (dbFile.existsSync() && !_isHealthySqliteFile(dbFile)) {
      backupFile = _quarantineCorruptFile(dbFile);
      recovered = true;
    }

    final db = UserDatabase(NativeDatabase(dbFile));
    // Şema / migration hemen çalışsın ve bağlantının sağlam olduğu doğrulansın.
    await db.customSelect('SELECT 1', readsFrom: const {}).get();

    return UserDatabaseOpenResult(
      database: db,
      file: dbFile,
      recoveredFromCorruption: recovered,
      corruptBackupFile: backupFile,
    );
  }

  bool _isHealthySqliteFile(File file) {
    if (file.lengthSync() == 0) return false;
    sqlite.Database? raw;
    try {
      raw = sqlite.sqlite3.open(file.path, mode: sqlite.OpenMode.readOnly);
      final result = raw.select('PRAGMA quick_check;');
      if (result.isEmpty) return false;
      return result.first.columnAt(0) == 'ok';
    } catch (_) {
      return false;
    } finally {
      raw?.close();
    }
  }

  File _quarantineCorruptFile(File dbFile) {
    final backup = File('${dbFile.path}.bozuk');
    if (backup.existsSync()) {
      backup.deleteSync();
    }
    dbFile.renameSync(backup.path);

    // Eski WAL / SHM yan dosyaları varsa temizle.
    for (final suffix in const ['-wal', '-shm']) {
      final sidecar = File('${dbFile.path}$suffix');
      if (sidecar.existsSync()) sidecar.deleteSync();
    }
    return backup;
  }
}
