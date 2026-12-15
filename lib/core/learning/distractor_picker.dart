import 'dart:math';

import '../database/content_database.dart';

/// Çeldirici şıkları seçer (spec bölüm 7, 13):
/// Aynı kategoriden rastgele seçer; kategori yoksa veya yeterli kelime yoksa
/// diğer kelimelerden tamamlar.
List<ContentWord> pickDistractors({
  required ContentWord target,
  required List<ContentWord> allWords,
  required int count,
  Random? random,
}) {
  final rng = random ?? Random();
  final sameCategory = <ContentWord>[];
  final others = <ContentWord>[];

  for (final w in allWords) {
    if (w.id == target.id) continue;
    if (w.en.toLowerCase() == target.en.toLowerCase()) continue;
    if (target.kategori.isNotEmpty && w.kategori == target.kategori) {
      sameCategory.add(w);
    } else {
      others.add(w);
    }
  }

  sameCategory.shuffle(rng);
  others.shuffle(rng);

  final picked = <ContentWord>[];
  for (final w in sameCategory) {
    if (picked.length >= count) break;
    picked.add(w);
  }
  for (final w in others) {
    if (picked.length >= count) break;
    picked.add(w);
  }
  return picked;
}
