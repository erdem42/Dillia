import 'package:dillia/core/learning/answer_normalizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Yazma normalizasyonu (P7)', () {
    test('Coffee , coffee ve COFFEE ayni sayilir; Turkce I/i ve tirnak normalize edilir',
        () {
      expect(isExactTypingMatch(input: 'Coffee ', expected: 'coffee'), isTrue);
      expect(isExactTypingMatch(input: 'coffee', expected: 'coffee'), isTrue);
      expect(isExactTypingMatch(input: 'COFFEE', expected: 'coffee'), isTrue);
      expect(isExactTypingMatch(input: '  İdea  ', expected: 'idea'), isTrue);
      expect(isExactTypingMatch(input: 'tımE', expected: 'time'), isTrue);
      expect(isExactTypingMatch(input: 'don’t', expected: "don't"), isTrue);
    });

    test('yazim hatasi toleransi yoktur', () {
      expect(isExactTypingMatch(input: 'cofee', expected: 'coffee'), isFalse);
      expect(isExactTypingMatch(input: 'coffees', expected: 'coffee'), isFalse);
    });
  });

  group('Cumle kur alternatif siralar (P7)', () {
    test('ana cumle ve alt_siralar kabul edilir, yanlis sira reddedilir', () {
      expect(
        isSentenceOrderAccepted(
          userTokens: ['I', 'drink', 'coffee', 'every', 'morning.'],
          primarySentence: 'I drink coffee every morning.',
          altSiralar: 'Every morning I drink coffee.',
        ),
        isTrue,
      );

      expect(
        isSentenceOrderAccepted(
          userTokens: ['Every', 'morning', 'I', 'drink', 'coffee'],
          primarySentence: 'I drink coffee every morning.',
          altSiralar: 'Every morning I drink coffee.',
        ),
        isTrue,
      );

      expect(
        isSentenceOrderAccepted(
          userTokens: ['coffee', 'drink', 'I', 'morning', 'every'],
          primarySentence: 'I drink coffee every morning.',
          altSiralar: 'Every morning I drink coffee.',
        ),
        isFalse,
      );
    });
  });

  test('splitSentenceForBlank hedef kelimeyi bosluga cevirir', () {
    final parts = splitSentenceForBlank(
      sentence: 'I drink coffee every morning.',
      targetWord: 'coffee',
    );
    expect(parts.before, 'I drink ');
    expect(parts.after, ' every morning.');
  });
}
