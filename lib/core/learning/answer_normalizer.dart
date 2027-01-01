/// Yazma ve cümle kurma egzersizleri için normalizasyon kuralları (spec bölüm 7).
///
/// Yazma normalizasyonu (şart):
/// - baştaki ve sondaki boşluk kırpılır,
/// - `İ` ve `ı` harfleri `i` yapılır,
/// - küçük harfe çevrilir,
/// - `’` / `‘` işaretleri `'` yapılır.
/// v1'de yazım hatası toleransı yoktur; tam eşleşme aranır.
String normalizeEnglishAnswer(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';

  final buf = StringBuffer();
  for (final rune in trimmed.runes) {
    final ch = String.fromCharCode(rune);
    switch (ch) {
      case '\u0130': // İ
      case '\u0131': // ı
      case 'I':
        buf.write('i');
      case '\u2019': // ’
      case '\u2018': // ‘
        buf.write("'");
      default:
        buf.write(ch.toLowerCase());
    }
  }
  return buf.toString();
}

/// Yazma egzersizi tam eşleşme kontrolü.
bool isExactTypingMatch({required String input, required String expected}) =>
    normalizeEnglishAnswer(input) == normalizeEnglishAnswer(expected);

/// Türkçe metin karşılaştırmaları (Eşleştirme ve Zıpla tekillik kontrolleri) için
/// Türkçe büyük/küçük harf (`İ -> i`, `I -> ı`) duyarlı normalizasyon.
String normalizeTurkishText(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';

  final buf = StringBuffer();
  for (final rune in trimmed.runes) {
    if (rune == 0x0307) continue; // Combining dot above
    final ch = String.fromCharCode(rune);
    switch (ch) {
      case '\u0130': // İ
        buf.write('i');
      case 'I':
        buf.write('\u0131'); // ı
      case '\u2019':
      case '\u2018':
        buf.write("'");
      default:
        buf.write(ch.toLowerCase());
    }
  }
  return buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Konuşma tanıma ("Söyle") metnini kelime listesine ayırır.
List<String> tokenizeSpokenWords(String raw) {
  final normalized = normalizeEnglishAnswer(raw)
      .replaceAll(RegExp(r"[^a-z0-9'\s]+"), ' ')
      .trim();
  if (normalized.isEmpty) return const [];
  return normalized
      .split(RegExp(r'\s+'))
      .map((w) => w.replaceAll(RegExp(r"^'+|'+$"), ''))
      .where((w) => w.isNotEmpty)
      .toList();
}

/// "Söyle" egzersizi eşleşme kuralı:
/// - Parça / alt-dize eşleşmesi yoktur (`"coff"` veya `"pineapple"` kabul edilmez).
/// - Karşılaştırma kelime kelime yapılır.
/// - Hedefin tamamı (tüm kelimeleri sırasıyla) söylenmiş olmalıdır; fazladan
///   söylenen kelimeler kabul edilir.
bool isSpokenTargetMatched({
  required String heard,
  required String target,
}) {
  final targetWords = tokenizeSpokenWords(target);
  final heardWords = tokenizeSpokenWords(heard);
  if (targetWords.isEmpty || heardWords.isEmpty) return false;
  if (heardWords.length < targetWords.length) return false;

  var targetIndex = 0;
  for (final word in heardWords) {
    if (word == targetWords[targetIndex]) {
      targetIndex++;
      if (targetIndex == targetWords.length) {
        return true;
      }
    }
  }
  return false;
}

/// Cümleyi kelime parçalarına böler (Cümle kur egzersizi için).
List<String> tokenizeSentence(String sentence) =>
    sentence.trim().split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();

String _normalizeSentenceForCompare(String sentence) {
  final normalized = normalizeEnglishAnswer(sentence)
      .replaceAll(RegExp(r'[.?!,;]+'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return normalized;
}

/// Cümle kur egzersizi kontrolü: ana cümle ve `alt_siralar` içindeki
/// `|` ile ayrılmış alternatif sıralamalar kabul edilir (spec bölüm 7).
bool isSentenceOrderAccepted({
  required List<String> userTokens,
  required String primarySentence,
  String? altSiralar,
}) {
  final userNorm = _normalizeSentenceForCompare(userTokens.join(' '));
  if (userNorm.isEmpty) return false;

  if (userNorm == _normalizeSentenceForCompare(primarySentence)) {
    return true;
  }

  if (altSiralar != null && altSiralar.trim().isNotEmpty) {
    for (final alt in altSiralar.split('|')) {
      if (alt.trim().isEmpty) continue;
      if (userNorm == _normalizeSentenceForCompare(alt)) {
        return true;
      }
    }
  }
  return false;
}

String _normalizeApostrophesKeepLength(String input) =>
    input.replaceAll('\u2019', "'").replaceAll('\u2018', "'");

RegExpMatch? _findExactTargetWordMatch({
  required String sentence,
  required String targetWord,
}) {
  final cleanTarget = _normalizeApostrophesKeepLength(targetWord.trim());
  final cleanSentence = _normalizeApostrophesKeepLength(sentence);
  if (cleanTarget.isEmpty || cleanSentence.trim().isEmpty) return null;

  // Tam kelime sınırı: çekimli ekleri ("apples"), kısaltmaları ("can't" içinde "can")
  // ve tireli birleşik kelimeleri ("well-known" içinde "well") reddeder.
  final pattern = RegExp(
    r"(?<![A-Za-z0-9_])(?<![A-Za-z0-9]['-])(" +
        RegExp.escape(cleanTarget) +
        r")(?![A-Za-z0-9_])(?!['-][A-Za-z0-9])",
    caseSensitive: false,
  );
  return pattern.firstMatch(cleanSentence);
}

/// Hedef kelimenin örnek cümlede ek almamış tam kelime olarak aynen geçip
/// geçmediğini döner (`cumledeBosluk` uygunluk kontrolü).
bool sentenceContainsExactTargetWord({
  required String? sentence,
  required String targetWord,
}) {
  if (sentence == null || sentence.trim().isEmpty) return false;
  return _findExactTargetWordMatch(
        sentence: sentence,
        targetWord: targetWord,
      ) !=
      null;
}

/// Cümlede boşluk egzersizi için cümleyi `(before, after)` parçalarına böler.
({String before, String after}) splitSentenceForBlank({
  required String sentence,
  required String targetWord,
}) {
  final match = _findExactTargetWordMatch(
    sentence: sentence,
    targetWord: targetWord,
  );
  if (match == null) {
    return (before: sentence, after: '');
  }
  return (
    before: sentence.substring(0, match.start),
    after: sentence.substring(match.end),
  );
}
