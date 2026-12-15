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

/// Cümlede boşluk egzersizi için cümleyi `(before, after)` parçalarına böler.
({String before, String after}) splitSentenceForBlank({
  required String sentence,
  required String targetWord,
}) {
  final pattern = RegExp(
    r'(^|[^A-Za-z0-9_])(' + RegExp.escape(targetWord) + r')($|[^A-Za-z0-9_])',
    caseSensitive: false,
  );
  final match = pattern.firstMatch(sentence);
  if (match == null) {
    return (before: sentence, after: '');
  }
  final wordStart = match.start + (match.group(1)?.length ?? 0);
  final wordEnd = wordStart + (match.group(2)?.length ?? 0);
  return (
    before: sentence.substring(0, wordStart),
    after: sentence.substring(wordEnd),
  );
}
