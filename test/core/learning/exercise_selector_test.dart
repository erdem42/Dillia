import 'dart:math';

import 'package:dillia/core/learning/exercise_selector.dart';
import 'package:dillia/core/repositories/review_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const selector = ExerciseSelector();

  test('sadece kelime ve Turkcesi olan kelimede Tekrar 2de Turkce->Ingilizce secmeli gelir',
      () {
    const bareWord = WordCapabilities(
      hasVisual: false,
      hasAudio: false,
      hasExample: false,
    );

    final picked = selector.selectReviewExercise(
      kaynak: WordSource.sistem,
      dogruSayaci: 1, // Tekrar 2
      word: bareWord,
      soundEnabled: true,
      random: Random(1),
    );

    expect(picked, ExerciseType.secmeliTrToEn);
  });

  test('soyut kelimede gorselli egzersiz hic cikmaz', () {
    const abstractWord = WordCapabilities(
      hasVisual: false,
      hasAudio: true,
      hasExample: true,
    );
    final rng = Random(7);

    for (final sayac in [0, 1, 2, 3, 5]) {
      for (var i = 0; i < 30; i++) {
        final picked = selector.selectReviewExercise(
          kaynak: WordSource.sistem,
          dogruSayaci: sayac,
          word: abstractWord,
          soundEnabled: true,
          random: rng,
        );
        expect(
          kExerciseSpecs[picked]!.requiresVisual,
          isFalse,
          reason: 'sayac=$sayac icin gorselli egzersiz secildi: $picked',
        );
      }
    }
  });

  test('ornek_form dolu kelimede cumlede bosluk cikmaz', () {
    const formWord = WordCapabilities(
      hasVisual: true,
      hasAudio: true,
      hasExample: true,
      hasOrnekForm: true,
    );
    final rng = Random(11);

    for (var i = 0; i < 40; i++) {
      final picked = selector.selectReviewExercise(
        kaynak: WordSource.sistem,
        dogruSayaci: 0, // Tekrar 1 havuzunda cumledeBosluk normalde var
        word: formWord,
        soundEnabled: true,
        random: rng,
      );
      expect(picked, isNot(ExerciseType.cumledeBosluk));
    }
  });

  test('konusma tanima hazir degilse Soyle ve Cumle telaffuz verilmez (P8)',
      () {
    const fullWord = WordCapabilities(
      hasVisual: true,
      hasAudio: true,
      hasExample: true,
    );

    expect(
      selector.shouldIncludeSpeakRound(
        soundEnabled: true,
        speechAvailable: false,
      ),
      isFalse,
    );
    expect(
      selector.selectBonusExercises(
        kaynak: WordSource.sistem,
        dogruSayaci: 1,
        word: fullWord,
        soundEnabled: true,
        speechAvailable: false,
      ),
      isEmpty,
    );

    // Hazir olunca Tekrar 2'de cumleTelaffuz gelir.
    expect(
      selector.selectBonusExercises(
        kaynak: WordSource.sistem,
        dogruSayaci: 1,
        word: fullWord,
        soundEnabled: true,
        speechAvailable: true,
      ),
      contains(ExerciseType.cumleTelaffuz),
    );
  });

  test('bir onceki egzersiz tekrar cikmaz; tek aday kalirsa kural askiya alinir',
      () {
    const fullWord = WordCapabilities(
      hasVisual: true,
      hasAudio: true,
      hasExample: true,
    );
    final rng = Random(3);

    // Tekrar 1'de 3 aday var: onceki egzersiz ust uste gelmez.
    for (var i = 0; i < 30; i++) {
      final picked = selector.selectReviewExercise(
        kaynak: WordSource.sistem,
        dogruSayaci: 0,
        word: fullWord,
        soundEnabled: true,
        lastExercise: ExerciseType.secmeliEnToTr,
        random: rng,
      );
      expect(picked, isNot(ExerciseType.secmeliEnToTr));
    }

    // Tekrar 4'te tek aday (yazmaSade): kural askiya alinir.
    final single = selector.selectReviewExercise(
      kaynak: WordSource.sistem,
      dogruSayaci: 4,
      word: fullWord,
      soundEnabled: true,
      lastExercise: ExerciseType.yazmaSade,
      random: rng,
    );
    expect(single, ExerciseType.yazmaSade);
  });

  test('Cumle kur puansiz ek egzersiz olarak Tekrar 3+ icin verilir', () {
    const withExample = WordCapabilities(
      hasVisual: true,
      hasAudio: true,
      hasExample: true,
    );

    expect(kExerciseSpecs[ExerciseType.cumleKur]!.isScored, isFalse);
    expect(
      selector.selectBonusExercises(
        kaynak: WordSource.sistem,
        dogruSayaci: 2,
        word: withExample,
        soundEnabled: true,
        speechAvailable: false,
      ),
      contains(ExerciseType.cumleKur),
    );
  });
}
