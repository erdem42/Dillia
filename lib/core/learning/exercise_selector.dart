import 'dart:math';

import '../database/content_database.dart';
import '../repositories/review_repository.dart';
import 'answer_normalizer.dart';

/// Uygulamadaki tüm egzersiz türleri (spec bölüm 5, 7, 13).
enum ExerciseType {
  /// Yeni Tur 1: görsel + Türkçe → İngilizce + ses (2 şık)
  secmeliGorselTrToEn,

  /// Yeni Tur 2: İngilizce + ses + görsel → Türkçe (3 şık)
  secmeliEnSesGorselToTr,

  /// Tekrar 1 / Kendi: İngilizce → Türkçe seçmeli (4 şık)
  secmeliEnToTr,

  /// Ses kapalı veya kendi kelimeleri: Türkçe → İngilizce seçmeli (4 şık)
  secmeliTrToEn,

  /// Tekrar 2: Ses + Türkçe → İngilizce seçmeli (4 şık)
  secmeliSesTrToEn,

  /// Tekrar 1: Cümlede boşluk (4 şık; ornek_form doluysa çıkmaz)
  cumledeBosluk,

  /// Tekrar 1 / Yeni kendi: Karışık harfleri sırala
  harfSirala,

  /// Tekrar 3: Görsel + Türkçe → İngilizce klavye ile yazma
  yazmaGorselli,

  /// Tekrar 4+ / soyut / kendi: Sadece Türkçe → İngilizce klavye ile yazma
  yazmaSade,

  /// Ara egzersiz / Tur 3: Eşleştirme (puansız)
  eslestirme,

  /// Tur 4: Söyle (puansız)
  soyle,

  /// Tekrar 2 ek: Cümle telaffuz (puansız)
  cumleTelaffuz,

  /// Tekrar 3+ ek: Cümle kur (puansız)
  cumleKur,
}

/// Her egzersizin zorunlu ve ipucu alanları (spec bölüm 13 tablosu).
class ExerciseSpec {
  const ExerciseSpec({
    required this.type,
    this.requiresVisual = false,
    this.requiresAudio = false,
    this.requiresExample = false,
    this.requiresExactTargetInExample = false,
    this.disallowsOrnekForm = false,
    this.requiresSpeech = false,
    this.usesVisualHint = false,
    this.usesAudioHint = false,
    this.isScored = true,
  });

  final ExerciseType type;
  final bool requiresVisual;
  final bool requiresAudio;
  final bool requiresExample;
  final bool requiresExactTargetInExample;
  final bool disallowsOrnekForm;
  final bool requiresSpeech;
  final bool usesVisualHint;
  final bool usesAudioHint;
  final bool isScored;
}

/// Bir kelimenin sahip olduğu medya/içerik alanları.
class WordCapabilities {
  const WordCapabilities({
    required this.hasVisual,
    required this.hasAudio,
    required this.hasExample,
    this.hasOrnekForm = false,
    this.exampleContainsExactTarget = true,
  });

  factory WordCapabilities.fromContentWord(ContentWord word) {
    final hasExample = word.ornekEn != null && word.ornekEn!.trim().isNotEmpty;
    return WordCapabilities(
      hasVisual: word.gorsel != null && word.gorsel!.isNotEmpty,
      hasAudio: word.sesKelime.isNotEmpty,
      hasExample: hasExample,
      hasOrnekForm:
          word.ornekForm != null && word.ornekForm!.trim().isNotEmpty,
      exampleContainsExactTarget: hasExample &&
          sentenceContainsExactTargetWord(
            sentence: word.ornekEn,
            targetWord: word.en,
          ),
    );
  }

  final bool hasVisual;
  final bool hasAudio;
  final bool hasExample;
  final bool hasOrnekForm;
  final bool exampleContainsExactTarget;
}

/// Tüm egzersizlerin bildirdiği zorunlu/ipucu kuralları (spec bölüm 13).
const Map<ExerciseType, ExerciseSpec> kExerciseSpecs = {
  ExerciseType.secmeliGorselTrToEn: ExerciseSpec(
    type: ExerciseType.secmeliGorselTrToEn,
    requiresVisual: true,
    usesAudioHint: true,
    isScored: false,
  ),
  ExerciseType.secmeliEnSesGorselToTr: ExerciseSpec(
    type: ExerciseType.secmeliEnSesGorselToTr,
    usesVisualHint: true,
    usesAudioHint: true,
    isScored: false,
  ),
  ExerciseType.secmeliEnToTr: ExerciseSpec(
    type: ExerciseType.secmeliEnToTr,
    usesVisualHint: true,
    usesAudioHint: true,
  ),
  ExerciseType.secmeliTrToEn: ExerciseSpec(
    type: ExerciseType.secmeliTrToEn,
    usesVisualHint: true,
    usesAudioHint: true,
  ),
  ExerciseType.secmeliSesTrToEn: ExerciseSpec(
    type: ExerciseType.secmeliSesTrToEn,
    requiresAudio: true,
  ),
  ExerciseType.cumledeBosluk: ExerciseSpec(
    type: ExerciseType.cumledeBosluk,
    requiresExample: true,
    requiresExactTargetInExample: true,
    disallowsOrnekForm: true,
    usesAudioHint: true,
  ),
  ExerciseType.harfSirala: ExerciseSpec(
    type: ExerciseType.harfSirala,
    usesAudioHint: true,
  ),
  ExerciseType.yazmaGorselli: ExerciseSpec(
    type: ExerciseType.yazmaGorselli,
    requiresVisual: true,
  ),
  ExerciseType.yazmaSade: ExerciseSpec(
    type: ExerciseType.yazmaSade,
    usesVisualHint: false,
  ),
  ExerciseType.eslestirme: ExerciseSpec(
    type: ExerciseType.eslestirme,
    usesAudioHint: true,
    isScored: false,
  ),
  ExerciseType.soyle: ExerciseSpec(
    type: ExerciseType.soyle,
    requiresSpeech: true,
    isScored: false,
  ),
  ExerciseType.cumleTelaffuz: ExerciseSpec(
    type: ExerciseType.cumleTelaffuz,
    requiresExample: true,
    requiresSpeech: true,
    isScored: false,
  ),
  ExerciseType.cumleKur: ExerciseSpec(
    type: ExerciseType.cumleKur,
    requiresExample: true,
    usesAudioHint: true,
    isScored: false,
  ),
};

/// Her kelime için basamak, medya alanları ve ses/konuşma durumuna göre
/// doğru egzersizi seçen saf Dart motor (spec bölüm 5, 6, 13).
class ExerciseSelector {
  const ExerciseSelector();

  bool isSupported(
    ExerciseType type, {
    required WordCapabilities word,
    required bool soundEnabled,
    required bool speechAvailable,
  }) {
    final spec = kExerciseSpecs[type]!;
    if (spec.requiresVisual && !word.hasVisual) return false;
    if (spec.requiresAudio && (!word.hasAudio || !soundEnabled)) return false;
    if (spec.requiresExample && !word.hasExample) return false;
    if (spec.requiresExactTargetInExample && !word.exampleContainsExactTarget) {
      return false;
    }
    if (spec.disallowsOrnekForm && word.hasOrnekForm) return false;
    if (spec.requiresSpeech && (!speechAvailable || !soundEnabled)) {
      return false;
    }
    return true;
  }

  /// Tekrar oturumunda kelime için puanlı egzersizi seçer.
  ExerciseType selectReviewExercise({
    required WordSource kaynak,
    required int dogruSayaci,
    required WordCapabilities word,
    required bool soundEnabled,
    bool isDifficult = false,
    ExerciseType? lastExercise,
    Random? random,
  }) {
    final rng = random ?? Random();

    // Zor kelime (spec bölüm 6): ağır ipucuyla gelir (görsel + ses + Türkçe),
    // ipucu azalmaz.
    if (isDifficult && kaynak == WordSource.sistem) {
      final hardPool = <ExerciseType>[
        ExerciseType.secmeliTrToEn,
        ExerciseType.secmeliEnToTr,
      ];
      return _pickFromPool(hardPool, lastExercise: lastExercise, rng: rng);
    }

    final rawPool = kaynak == WordSource.sistem
        ? _systemPool(dogruSayaci)
        : _ownWordPool(dogruSayaci, word: word, soundEnabled: soundEnabled);

    final eligible = <ExerciseType>[];
    for (final candidate in rawPool) {
      if (isSupported(
        candidate,
        word: word,
        soundEnabled: soundEnabled,
        speechAvailable: false,
      )) {
        eligible.add(candidate);
      } else {
        // Zorunlu alan eksikse yazılı karşılığa düş (bölüm 6, 13).
        final fallback = _fallbackFor(
          candidate,
          word: word,
          soundEnabled: soundEnabled,
        );
        if (fallback != null && !eligible.contains(fallback)) {
          eligible.add(fallback);
        }
      }
    }

    if (eligible.isEmpty) {
      eligible.add(ExerciseType.secmeliTrToEn);
    }

    return _pickFromPool(eligible, lastExercise: lastExercise, rng: rng);
  }

  /// Puansız ek egzersizler: Cümle kur (Tekrar 3+) ve Cümle telaffuz (Tekrar 2).
  List<ExerciseType> selectBonusExercises({
    required WordSource kaynak,
    required int dogruSayaci,
    required WordCapabilities word,
    required bool soundEnabled,
    required bool speechAvailable,
  }) {
    final bonuses = <ExerciseType>[];

    // Tekrar 2 (sayaç 1): Cümle telaffuz (sadece sistem kelimeleri, konuşma hazırsa).
    if (kaynak == WordSource.sistem &&
        dogruSayaci == 1 &&
        isSupported(
          ExerciseType.cumleTelaffuz,
          word: word,
          soundEnabled: soundEnabled,
          speechAvailable: speechAvailable,
        )) {
      bonuses.add(ExerciseType.cumleTelaffuz);
    }

    // Tekrar 3 ve sonrası (sayaç 2+): Cümle kur (örnek cümlesi varsa, puansız).
    if (dogruSayaci >= 2 &&
        isSupported(
          ExerciseType.cumleKur,
          word: word,
          soundEnabled: soundEnabled,
          speechAvailable: speechAvailable,
        )) {
      bonuses.add(ExerciseType.cumleKur);
    }

    return bonuses;
  }

  /// İlk öğrenme Tur 4 (Söyle) gösterilsin mi? Konuşma tanıma hazır değilse
  /// o oturumda hiç gösterilmez (spec bölüm 7, P8).
  bool shouldIncludeSpeakRound({
    required bool soundEnabled,
    required bool speechAvailable,
  }) =>
      soundEnabled && speechAvailable;

  List<ExerciseType> _systemPool(int dogruSayaci) {
    if (dogruSayaci <= 0) {
      // Tekrar 1 (sayaç 0, ilk öğrenme bitmiş)
      return const [
        ExerciseType.secmeliEnToTr,
        ExerciseType.harfSirala,
        ExerciseType.cumledeBosluk,
      ];
    }
    if (dogruSayaci == 1) {
      // Tekrar 2 (Pekişiyor, sayaç 1)
      return const [ExerciseType.secmeliSesTrToEn];
    }
    if (dogruSayaci == 2) {
      // Tekrar 3 (Pekişiyor, sayaç 2)
      return const [ExerciseType.yazmaGorselli];
    }
    // Tekrar 4 ve sonrası (Oturmuş, sayaç 3+)
    return const [ExerciseType.yazmaSade];
  }

  List<ExerciseType> _ownWordPool(
    int dogruSayaci, {
    required WordCapabilities word,
    required bool soundEnabled,
  }) {
    if (dogruSayaci <= 0) {
      // İlk tekrar (sayaç 0)
      return const [
        ExerciseType.secmeliTrToEn,
        ExerciseType.yazmaSade,
        ExerciseType.cumledeBosluk,
      ];
    }
    // Pekişiyor ve Oturmuş
    return [
      ExerciseType.secmeliEnToTr,
      if (dogruSayaci == 1 && word.hasAudio && soundEnabled)
        ExerciseType.secmeliSesTrToEn,
      if (dogruSayaci == 2 && word.hasVisual)
        ExerciseType.yazmaGorselli
      else
        ExerciseType.yazmaSade,
    ];
  }

  ExerciseType? _fallbackFor(
    ExerciseType unsupported, {
    required WordCapabilities word,
    required bool soundEnabled,
  }) {
    return switch (unsupported) {
      // Ses kapalı veya ses dosyası yok → Türkçe → İngilizce seçmeli
      ExerciseType.secmeliSesTrToEn => ExerciseType.secmeliTrToEn,
      // Soyut kelime (görsel yok) → sadece Türkçe görünen klavye ile yazma
      ExerciseType.yazmaGorselli => ExerciseType.yazmaSade,
      ExerciseType.secmeliGorselTrToEn => ExerciseType.secmeliTrToEn,
      _ => null,
    };
  }

  ExerciseType _pickFromPool(
    List<ExerciseType> pool, {
    required ExerciseType? lastExercise,
    required Random rng,
  }) {
    if (pool.length == 1) return pool.first;
    final filtered =
        lastExercise == null ? pool : pool.where((e) => e != lastExercise).toList();
    final effective = filtered.isEmpty ? pool : filtered;
    return effective[rng.nextInt(effective.length)];
  }
}
