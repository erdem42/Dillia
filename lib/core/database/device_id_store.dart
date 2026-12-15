import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

/// İlk açılışta üretilen cihaz kimliği (spec bölüm 17).
/// Donanım kimliği değildir; rastgele UUID v4 olarak üretilip uygulama
/// klasöründe saklanır.
class DeviceIdStore {
  DeviceIdStore(this.baseDirectory, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final Directory baseDirectory;
  final Uuid _uuid;

  static const String _fileName = 'cihaz_id.txt';

  Future<String> getOrCreate() async {
    if (!baseDirectory.existsSync()) {
      baseDirectory.createSync(recursive: true);
    }
    final file = File(p.join(baseDirectory.path, _fileName));
    if (file.existsSync()) {
      final existing = (await file.readAsString()).trim();
      if (existing.isNotEmpty) return existing;
    }

    final generated = _uuid.v4();
    await file.writeAsString(generated, flush: true);
    return generated;
  }
}
