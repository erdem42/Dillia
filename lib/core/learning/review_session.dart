import 'dart:convert';

import '../config/app_config.dart';
import '../learning/exercise_selector.dart';
import '../learning/word_state.dart';
import '../repositories/review_repository.dart';

/// Tekrar oturumu kalıcı durumu (spec bölüm 3, 4, 5, 17, P11).
/// Sistem ve kendi kelimeleri ayrı oturumdur, karışmaz.
class ReviewSessionState {
  const ReviewSessionState({
    required this.kaynak,
    required this.queueWordIds,
    required this.completedWordIds,
    required this.endRetryWordIds,
    required this.matchingShown,
    required this.inEndRetryPhase,
    required this.totalOriginalCount,
  });

  factory ReviewSessionState.start({
    required WordSource kaynak,
    required List<String> wordIds,
  }) =>
      ReviewSessionState(
        kaynak: kaynak,
        queueWordIds: List<String>.unmodifiable(wordIds),
        completedWordIds: const [],
        endRetryWordIds: const [],
        matchingShown: false,
        inEndRetryPhase: false,
        totalOriginalCount: wordIds.length,
      );

  final WordSource kaynak;
  final List<String> queueWordIds;
  final List<String> completedWordIds;

  /// Yeni basamaktaki (sayaç 0) kelime yanlış cevaplanırsa oturumun sonunda
  /// bir kez daha sorulur (puansız, FSRS'e girmez — spec bölüm 4).
  final List<String> endRetryWordIds;
  final bool matchingShown;
  final bool inEndRetryPhase;
  final int totalOriginalCount;

  bool get isCompleted => queueWordIds.isEmpty && endRetryWordIds.isEmpty;

  String? get currentWordId {
    if (queueWordIds.isNotEmpty) return queueWordIds.first;
    if (endRetryWordIds.isNotEmpty) return endRetryWordIds.first;
    return null;
  }

  /// Oturumda 5+ kelime varsa ve ortasına gelindiyse bir kez puansız
  /// ara eşleştirme gösterilir (spec bölüm 5).
  bool shouldShowMidMatching(AppConfig config) {
    if (matchingShown) return false;
    if (totalOriginalCount < config.oturumMinKelime) return false;
    return completedWordIds.length >= (totalOriginalCount ~/ 2) &&
        queueWordIds.isNotEmpty;
  }

  ReviewSessionState markMatchingShown() => ReviewSessionState(
        kaynak: kaynak,
        queueWordIds: queueWordIds,
        completedWordIds: completedWordIds,
        endRetryWordIds: endRetryWordIds,
        matchingShown: true,
        inEndRetryPhase: inEndRetryPhase,
        totalOriginalCount: totalOriginalCount,
      );

  /// Puanlı sorudan sonra (veya oturum sonu puansız tekrardan sonra) ilerler.
  ReviewSessionState advance({
    required bool wasCorrect,
    required WordStage stageBeforeAnswer,
  }) {
    if (queueWordIds.isNotEmpty) {
      final current = queueWordIds.first;
      final nextQueue = queueWordIds.sublist(1);
      final nextCompleted = [...completedWordIds, current];
      final nextRetry = List<String>.from(endRetryWordIds);

      // Spec bölüm 4: Yeni basamaktaki kelime yanlış cevaplanırsa oturumun
      // sonunda bir kez daha sorulur (FSRS'e girmez).
      if (!wasCorrect &&
          stageBeforeAnswer == WordStage.yeni &&
          !nextRetry.contains(current)) {
        nextRetry.add(current);
      }

      return ReviewSessionState(
        kaynak: kaynak,
        queueWordIds: List<String>.unmodifiable(nextQueue),
        completedWordIds: List<String>.unmodifiable(nextCompleted),
        endRetryWordIds: List<String>.unmodifiable(nextRetry),
        matchingShown: matchingShown,
        inEndRetryPhase: nextQueue.isEmpty && nextRetry.isNotEmpty,
        totalOriginalCount: totalOriginalCount,
      );
    }

    if (endRetryWordIds.isNotEmpty) {
      final nextRetry = endRetryWordIds.sublist(1);
      return ReviewSessionState(
        kaynak: kaynak,
        queueWordIds: const [],
        completedWordIds: completedWordIds,
        endRetryWordIds: List<String>.unmodifiable(nextRetry),
        matchingShown: matchingShown,
        inEndRetryPhase: nextRetry.isNotEmpty,
        totalOriginalCount: totalOriginalCount,
      );
    }

    return this;
  }

  Map<String, dynamic> toJson() => {
        'kaynak': kaynak.value,
        'queueWordIds': queueWordIds,
        'completedWordIds': completedWordIds,
        'endRetryWordIds': endRetryWordIds,
        'matchingShown': matchingShown,
        'inEndRetryPhase': inEndRetryPhase,
        'totalOriginalCount': totalOriginalCount,
      };

  String toJsonString() => jsonEncode(toJson());

  factory ReviewSessionState.fromJson(Map<String, dynamic> json) =>
      ReviewSessionState(
        kaynak: json['kaynak'] == WordSource.kendi.value
            ? WordSource.kendi
            : WordSource.sistem,
        queueWordIds:
            List<String>.from(json['queueWordIds'] as List<dynamic>),
        completedWordIds:
            List<String>.from(json['completedWordIds'] as List<dynamic>),
        endRetryWordIds:
            List<String>.from(json['endRetryWordIds'] as List<dynamic>),
        matchingShown: json['matchingShown'] as bool? ?? false,
        inEndRetryPhase: json['inEndRetryPhase'] as bool? ?? false,
        totalOriginalCount: json['totalOriginalCount'] as int? ?? 0,
      );

  factory ReviewSessionState.fromJsonString(String raw) =>
      ReviewSessionState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

/// FSRS zamanı gelen kelimelerden tekrar oturumu kurar (spec bölüm 3, 5, 6).
class ReviewSessionBuilder {
  const ReviewSessionBuilder(this.config);

  final AppConfig config;

  /// Verilen aday ilerleme kayıtlarından oturum kelime listesini oluşturur:
  /// - Dinlenmedeki kelimeleri dışlar.
  /// - Oturum başına en fazla `oturumZorKelimeSiniri` (3) zor kelime alır.
  /// - Sistem kelimelerinde zamanı gelen < 5 ise öğrenilmiş diğer kelimelerle
  ///   en az 5'e tamamlar.
  List<String> buildSessionWordIds({
    required WordSource kaynak,
    required List<({String kelimeId, bool zor, int? siradakiTekrarMs, int? dinlenmeBitisMs})>
        learnedWords,
    required DateTime nowUtc,
  }) {
    final nowMs = nowUtc.millisecondsSinceEpoch;
    final active = learnedWords
        .where((w) => w.dinlenmeBitisMs == null || w.dinlenmeBitisMs! <= nowMs)
        .toList();

    final due = active
        .where((w) => w.siradakiTekrarMs != null && w.siradakiTekrarMs! <= nowMs)
        .toList()
      ..sort((a, b) => a.siradakiTekrarMs!.compareTo(b.siradakiTekrarMs!));

    final selected = <String>[];
    var hardCount = 0;

    for (final w in due) {
      if (w.zor && hardCount >= config.oturumZorKelimeSiniri) continue;
      selected.add(w.kelimeId);
      if (w.zor) hardCount++;
    }

    if (selected.isEmpty) return const [];

    // Sistem kelimelerinde oturum en az 5 kelime olur (spec bölüm 3).
    if (kaynak == WordSource.sistem && selected.length < config.oturumMinKelime) {
      final selectedSet = selected.toSet();
      final extras = active
          .where((w) => !selectedSet.contains(w.kelimeId))
          .toList()
        ..sort(
          (a, b) => (a.siradakiTekrarMs ?? 0).compareTo(b.siradakiTekrarMs ?? 0),
        );
      for (final w in extras) {
        if (selected.length >= config.oturumMinKelime) break;
        if (w.zor && hardCount >= config.oturumZorKelimeSiniri) continue;
        selected.add(w.kelimeId);
        if (w.zor) hardCount++;
      }
    }

    return selected;
  }

  /// Kelime için sonraki puanlı egzersizi seçer.
  ExerciseType pickExercise({
    required WordSource kaynak,
    required int dogruSayaci,
    required WordCapabilities capabilities,
    required bool soundEnabled,
    required bool isDifficult,
    String? lastExerciseName,
  }) {
    ExerciseType? last;
    if (lastExerciseName != null) {
      for (final t in ExerciseType.values) {
        if (t.name == lastExerciseName) {
          last = t;
          break;
        }
      }
    }
    return const ExerciseSelector().selectReviewExercise(
      kaynak: kaynak,
      dogruSayaci: dogruSayaci,
      word: capabilities,
      soundEnabled: soundEnabled,
      isDifficult: isDifficult,
      lastExercise: last,
    );
  }
}
