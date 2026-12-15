import 'dart:io';

import 'src/content_builder.dart';

/// words.csv ve ses/gorsel klasorlerini kontrol edip content.db uretir.
///
/// Kullanim:
///   dart run tool/build_content_db.dart [kaynak_klasor] [cikti_db]
/// Varsayilan:
///   kaynak_klasor = content_src
///   cikti_db      = assets/content/content.db
void main(List<String> args) {
  final srcDir = Directory(args.isNotEmpty ? args[0] : 'content_src');
  final outputDb = File(
    args.length > 1 ? args[1] : 'assets/content/content.db',
  );

  final csvFile = File('${srcDir.path}${Platform.pathSeparator}words.csv');
  final sesDir = Directory('${srcDir.path}${Platform.pathSeparator}ses');
  final gorselDir = Directory('${srcDir.path}${Platform.pathSeparator}gorsel');

  try {
    final count = buildContentDatabase(
      csvFile: csvFile,
      sesDir: sesDir,
      gorselDir: gorselDir.existsSync() ? gorselDir : null,
      outputDbFile: outputDb,
    );
    stdout.writeln(
      'Tamam: $count kelime doğrulandı ve ${outputDb.path} üretildi.',
    );
  } on ContentBuildException catch (e) {
    stderr.writeln(e.toString());
    exitCode = 1;
  }
}
