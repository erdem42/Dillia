import 'dart:math';

import '../database/content_database.dart';

/// Çeldirici şıkları seçer (spec bölüm 7, 13):
/// - Aynı kategoriden rastgele seçer; kategori yoksa veya yeterli kelime yoksa
///   diğer kelimelerden tamamlar.
/// - Hem İngilizce (`en`) hem Türkçe (`tr`) metinleri hedef kelimeyle ve diğer
///   seçilen şıklarla tekilleştirir; böylece çoktan seçmelide aynı anlamlı iki
///   şık aynı anda çıkmaz.
List<ContentWord> pickDistractors({
  required ContentWord target,
  required List<ContentWord> allWords,
  required int count,
  Random? random,
}) {
  final rng = random ?? Random();
  final sameCategory = <ContentWord>[];
  final others = <ContentWord>[];

  final targetEnNorm = target.en.trim().toLowerCase();
  final targetTrNorm = target.tr.trim().toLowerCase();

  for (final w in allWords) {
    if (w.id == target.id) continue;
    if (w.en.trim().toLowerCase() == targetEnNorm) continue;
    if (w.tr.trim().toLowerCase() == targetTrNorm) continue;
    if (target.kategori.isNotEmpty && w.kategori == target.kategori) {
      sameCategory.add(w);
    } else {
      others.add(w);
    }
  }

  sameCategory.shuffle(rng);
  others.shuffle(rng);

  final picked = <ContentWord>[];
  final usedEn = <String>{targetEnNorm};
  final usedTr = <String>{targetTrNorm};

  void tryPickFrom(List<ContentWord> pool) {
    for (final w in pool) {
      if (picked.length >= count) break;
      final enKey = w.en.trim().toLowerCase();
      final trKey = w.tr.trim().toLowerCase();
      if (usedEn.contains(enKey) || usedTr.contains(trKey)) continue;
      usedEn.add(enKey);
      usedTr.add(trKey);
      picked.add(w);
    }
  }

  tryPickFrom(sameCategory);
  tryPickFrom(others);
  return picked;
}
