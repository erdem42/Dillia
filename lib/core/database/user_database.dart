import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

part 'user_database.g.dart';

/// Kullanıcı verisi (bölüm 17): kendi kelimeleri, listeler, ilerleme,
/// tekrar olayları, eşitleme kuyruğu, ayarlar. Her hesap için ayrı dosya.
///
/// P1: sadece kurulum. Tablolar veri modeliyle birlikte (sonraki adım)
/// eklenecek. Şema değişikliği sadece migration ile yapılır.
@DriftDatabase(tables: [])
class UserDatabase extends _$UserDatabase {
  /// Testlerde bellek içi veritabanı vermek için.
  UserDatabase(super.executor);

  /// Hesapsız kullanıcının dosyası: user_local.db (bölüm 17).
  factory UserDatabase.local() => UserDatabase(_open('user_local.db'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
      );

  static QueryExecutor _open(String fileName) => driftDatabase(
        name: fileName,
        native: DriftNativeOptions(
          databasePath: () async =>
              '${(await getApplicationSupportDirectory()).path}/$fileName',
        ),
      );
}
