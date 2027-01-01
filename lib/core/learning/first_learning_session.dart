import 'dart:convert';

import '../config/app_config.dart';
import '../entitlements/entitlements.dart';
import '../repositories/review_repository.dart';

/// İlk öğrenme sabit tur sırası (spec bölüm 5 + flash kart açılış turu).
enum FirstLearningRound {
  /// Başlangıç: Seçilen kelimelerin flash kartlarla tanıtımı (kaldığı yerden devam eder)
  tur0Flashcards,

  /// Tur 1: görsel + Türkçe → İngilizce + ses, 2 şık
  tur1Choice2,

  /// Tur 2: İngilizce + ses + görsel → Türkçe, 3 şık
  tur2Choice3,

  /// Tur 3: Eşleştirme (en çok 5 çift)
  tur3Matching,

  /// Tur 4: Söyle (isteğe bağlı; konuşma tanıma hazır değilse atlanır)
  tur4Speak,

  /// Son: Örnek cümlelerin tekrarı (sesle ve Türkçesiyle)
  finalExamples,

  /// Oturum tamamlandı
  completed,
}

/// Kelime listesini `Entitlements.dailyNewWords` ve grup kurallarına göre böler.
List<List<T>> splitIntoLearningGroups<T>(
  List<T> words, {
  required Entitlements entitlements,
  int? freeQuotaOverride,
  required AppConfig config,
}) {
  if (words.isEmpty) return const [];

  final dailyLimit = entitlements.dailyNewWords;
  if (dailyLimit != null) {
    final effectiveCap = freeQuotaOverride ?? dailyLimit;
    final limit = effectiveCap.clamp(0, words.length);
    if (limit == 0) return const [];
    return [words.sublist(0, limit)];
  }

  final minSize = config.premiumGrupMin;
  final maxSize = config.premiumGrupMax;

  if (words.length <= maxSize) {
    return [List<T>.from(words)];
  }

  final groups = <List<T>>[];
  var index = 0;
  while (index < words.length) {
    final remaining = words.length - index;
    if (remaining <= maxSize) {
      groups.add(words.sublist(index));
      break;
    }
    final afterChunk = remaining - minSize;
    if (afterChunk < minSize) {
      groups.add(words.sublist(index));
      break;
    }
    groups.add(words.sublist(index, index + minSize));
    index += minSize;
  }
  return groups;
}

/// İlk öğrenme oturumunun kalıcı/devam ettirilebilir durumu (spec bölüm 5, P10).
/// Yarıda bırakılınca (`Sonra devam` veya uygulama kapanınca) kaldığı flash kart
/// veya egzersiz adımından devam eder; bitene kadar olay yazılmaz.
class FirstLearningProgress {
  const FirstLearningProgress({
    required this.groupWordIds,
    required this.round,
    required this.roundQueue,
    required this.retriedInRound,
    required this.speechAvailable,
    required this.exampleWordIds,
    this.speakWordIds,
    this.kaynak = WordSource.sistem,
  });

  factory FirstLearningProgress.start({
    required List<String> groupWordIds,
    required bool speechAvailable,
    required List<String> exampleWordIds,
    List<String>? speakWordIds,
    WordSource kaynak = WordSource.sistem,
    bool includeFlashcards = false,
  }) {
    if (groupWordIds.isEmpty) {
      return FirstLearningProgress(
        groupWordIds: const [],
        round: FirstLearningRound.completed,
        roundQueue: const [],
        retriedInRound: const {},
        speechAvailable: speechAvailable,
        exampleWordIds: const [],
        speakWordIds: const [],
        kaynak: kaynak,
      );
    }
    return FirstLearningProgress(
      groupWordIds: List<String>.unmodifiable(groupWordIds),
      round: includeFlashcards
          ? FirstLearningRound.tur0Flashcards
          : FirstLearningRound.tur1Choice2,
      roundQueue: List<String>.unmodifiable(groupWordIds),
      retriedInRound: const {},
      speechAvailable: speechAvailable,
      exampleWordIds: List<String>.unmodifiable(exampleWordIds),
      speakWordIds:
          speakWordIds != null ? List<String>.unmodifiable(speakWordIds) : null,
      kaynak: kaynak,
    );
  }

  final List<String> groupWordIds;
  final FirstLearningRound round;
  final List<String> roundQueue;
  final Set<String> retriedInRound;
  final bool speechAvailable;
  final List<String> exampleWordIds;
  final List<String>? speakWordIds;
  final WordSource kaynak;

  List<String> get effectiveSpeakWordIds => speakWordIds ?? groupWordIds;

  bool get isCompleted => round == FirstLearningRound.completed;

  /// Devam eden oturumdan artık mevcut olmayan (silinmiş veya içerikten kalkmış)
  /// kelime kimliklerini çıkarır.
  /// - Hiç kelime kalmazsa `groupWordIds` boş ve `round == completed` döner
  ///   (çağıran katman oturum kaydını siler).
  /// - Aktif turun kuyruğundaki tüm kelimeler çıkarıldıysa otomatik olarak
  ///   kalan geçerli kelimelerle bir sonraki tura ilerler.
  FirstLearningProgress pruneAvailableWords(Set<String> availableWordIds) {
    final validGroup =
        groupWordIds.where(availableWordIds.contains).toList(growable: false);
    if (validGroup.isEmpty) {
      return FirstLearningProgress(
        groupWordIds: const [],
        round: FirstLearningRound.completed,
        roundQueue: const [],
        retriedInRound: const {},
        speechAvailable: speechAvailable,
        exampleWordIds: const [],
        speakWordIds: const [],
        kaynak: kaynak,
      );
    }

    final validGroupSet = validGroup.toSet();
    final validQueue =
        roundQueue.where(validGroupSet.contains).toList(growable: false);
    final validRetried =
        retriedInRound.where(validGroupSet.contains).toSet();
    final validExamples =
        exampleWordIds.where(validGroupSet.contains).toList(growable: false);
    final validSpeak = speakWordIds
        ?.where(validGroupSet.contains)
        .toList(growable: false);

    final unchanged = validGroup.length == groupWordIds.length &&
        validQueue.length == roundQueue.length &&
        validRetried.length == retriedInRound.length &&
        validExamples.length == exampleWordIds.length &&
        (speakWordIds == null || validSpeak!.length == speakWordIds!.length);
    if (unchanged) return this;

    if (round == FirstLearningRound.tur0Flashcards) {
      return FirstLearningProgress(
        groupWordIds: List<String>.unmodifiable(validGroup),
        round: FirstLearningRound.tur0Flashcards,
        roundQueue: List<String>.unmodifiable(
          validQueue.isNotEmpty ? validQueue : validGroup,
        ),
        retriedInRound: const {},
        speechAvailable: speechAvailable,
        exampleWordIds: List<String>.unmodifiable(validExamples),
        speakWordIds:
            validSpeak != null ? List<String>.unmodifiable(validSpeak) : null,
        kaynak: kaynak,
      );
    }

    final candidate = FirstLearningProgress(
      groupWordIds: List<String>.unmodifiable(validGroup),
      round: round,
      roundQueue: List<String>.unmodifiable(validQueue),
      retriedInRound: Set<String>.unmodifiable(validRetried),
      speechAvailable: speechAvailable,
      exampleWordIds: List<String>.unmodifiable(validExamples),
      speakWordIds:
          validSpeak != null ? List<String>.unmodifiable(validSpeak) : null,
      kaynak: kaynak,
    );

    if (round == FirstLearningRound.finalExamples && validExamples.isEmpty) {
      return candidate._advanceToNextRound(FirstLearningRound.finalExamples);
    }
    if (!candidate.isCompleted && candidate.roundQueue.isEmpty) {
      return candidate._advanceToNextRound(candidate.round);
    }
    return candidate;
  }

  String? get currentWordId => roundQueue.isEmpty ? null : roundQueue.first;

  int get currentStepIndex =>
      (totalStepsInRound - roundQueue.length + 1).clamp(1, totalStepsInRound);

  int get totalStepsInRound => switch (round) {
        FirstLearningRound.tur0Flashcards => groupWordIds.length,
      FirstLearningRound.tur1Choice2 || FirstLearningRound.tur2Choice3 =>
        groupWordIds.length + retriedInRound.length,
      FirstLearningRound.tur4Speak =>
        effectiveSpeakWordIds.length + retriedInRound.length,
        FirstLearningRound.tur3Matching => 1,
        FirstLearningRound.finalExamples => exampleWordIds.length,
        FirstLearningRound.completed => 0,
      };

  /// Mevcut adım tamamlandığında bir sonraki adıma veya tura geçer.
  /// Tur 1 ve Tur 2'de yanlış cevaplanan kelime turun sonunda bir kez daha sorulur.
  FirstLearningProgress advance({required bool wasCorrect}) {
    if (isCompleted) return this;

    if (round == FirstLearningRound.tur3Matching) {
      return _advanceToNextRound(FirstLearningRound.tur3Matching);
    }

    if (roundQueue.isEmpty) {
      return _advanceToNextRound(round);
    }

    final current = roundQueue.first;
    final nextQueue = List<String>.from(roundQueue.sublist(1));
    final nextRetried = Set<String>.from(retriedInRound);

    final supportsRetry = round == FirstLearningRound.tur1Choice2 ||
        round == FirstLearningRound.tur2Choice3;
    if (supportsRetry && !wasCorrect && !nextRetried.contains(current)) {
      nextQueue.add(current);
      nextRetried.add(current);
    }

    if (nextQueue.isEmpty) {
      return _advanceToNextRound(round);
    }

    return FirstLearningProgress(
      groupWordIds: groupWordIds,
      round: round,
      roundQueue: List<String>.unmodifiable(nextQueue),
      retriedInRound: Set<String>.unmodifiable(nextRetried),
      speechAvailable: speechAvailable,
      exampleWordIds: exampleWordIds,
      speakWordIds: speakWordIds,
      kaynak: kaynak,
    );
  }

  FirstLearningProgress _advanceToNextRound(FirstLearningRound finished) {
    switch (finished) {
      case FirstLearningRound.tur0Flashcards:
        return FirstLearningProgress(
          groupWordIds: groupWordIds,
          round: FirstLearningRound.tur1Choice2,
          roundQueue: groupWordIds,
          retriedInRound: const {},
          speechAvailable: speechAvailable,
          exampleWordIds: exampleWordIds,
          speakWordIds: speakWordIds,
          kaynak: kaynak,
        );
      case FirstLearningRound.tur1Choice2:
        return FirstLearningProgress(
          groupWordIds: groupWordIds,
          round: FirstLearningRound.tur2Choice3,
          roundQueue: groupWordIds,
          retriedInRound: const {},
          speechAvailable: speechAvailable,
          exampleWordIds: exampleWordIds,
          speakWordIds: speakWordIds,
          kaynak: kaynak,
        );
      case FirstLearningRound.tur2Choice3:
      case FirstLearningRound.tur3Matching:
        final speakTargets = effectiveSpeakWordIds;
        if (speechAvailable && speakTargets.isNotEmpty) {
          return FirstLearningProgress(
            groupWordIds: groupWordIds,
            round: FirstLearningRound.tur4Speak,
            roundQueue: speakTargets,
            retriedInRound: const {},
            speechAvailable: speechAvailable,
            exampleWordIds: exampleWordIds,
            speakWordIds: speakWordIds,
            kaynak: kaynak,
          );
        }
        return _enterExamplesOrComplete();
      case FirstLearningRound.tur4Speak:
        return _enterExamplesOrComplete();
      case FirstLearningRound.finalExamples:
      case FirstLearningRound.completed:
        return FirstLearningProgress(
          groupWordIds: groupWordIds,
          round: FirstLearningRound.completed,
          roundQueue: const [],
          retriedInRound: const {},
          speechAvailable: speechAvailable,
          exampleWordIds: exampleWordIds,
          speakWordIds: speakWordIds,
          kaynak: kaynak,
        );
    }
  }

  FirstLearningProgress _enterExamplesOrComplete() {
    if (exampleWordIds.isNotEmpty) {
      return FirstLearningProgress(
        groupWordIds: groupWordIds,
        round: FirstLearningRound.finalExamples,
        roundQueue: exampleWordIds,
        retriedInRound: const {},
        speechAvailable: speechAvailable,
        exampleWordIds: exampleWordIds,
        speakWordIds: speakWordIds,
        kaynak: kaynak,
      );
    }
    return FirstLearningProgress(
      groupWordIds: groupWordIds,
      round: FirstLearningRound.completed,
      roundQueue: const [],
      retriedInRound: const {},
      speechAvailable: speechAvailable,
      exampleWordIds: exampleWordIds,
      speakWordIds: speakWordIds,
      kaynak: kaynak,
    );
  }

  Map<String, dynamic> toJson() => {
        'groupWordIds': groupWordIds,
        'round': round.name,
        'roundQueue': roundQueue,
        'retriedInRound': retriedInRound.toList(),
        'speechAvailable': speechAvailable,
        'exampleWordIds': exampleWordIds,
        if (speakWordIds != null) 'speakWordIds': speakWordIds,
        'kaynak': kaynak.value,
      };

  String toJsonString() => jsonEncode(toJson());

  factory FirstLearningProgress.fromJson(Map<String, dynamic> json) {
    final roundName = json['round'] as String;
    final parsedRound = FirstLearningRound.values.firstWhere(
      (r) => r.name == roundName,
      orElse: () => FirstLearningRound.tur1Choice2,
    );
    final kaynakRaw = json['kaynak'] as String?;
    final rawSpeakIds = json['speakWordIds'];
    final groupIds =
        List<String>.from(json['groupWordIds'] as List<dynamic>);
    final speechOk = json['speechAvailable'] as bool? ?? false;
    final exampleIds =
        List<String>.from(json['exampleWordIds'] as List<dynamic>);
    final speakIds = rawSpeakIds is List<dynamic>
        ? List<String>.from(rawSpeakIds)
        : null;
    final progress = FirstLearningProgress(
      groupWordIds: groupIds,
      round: parsedRound,
      roundQueue: List<String>.from(json['roundQueue'] as List<dynamic>),
      retriedInRound:
          Set<String>.from(json['retriedInRound'] as List<dynamic>),
      speechAvailable: speechOk,
      exampleWordIds: exampleIds,
      speakWordIds: speakIds,
      kaynak: kaynakRaw == WordSource.kendi.value
          ? WordSource.kendi
          : WordSource.sistem,
    );
    if (progress.round == FirstLearningRound.tur3Matching) {
      return progress.advance(wasCorrect: true);
    }
    return progress;
  }

  factory FirstLearningProgress.fromJsonString(String raw) =>
      FirstLearningProgress.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
