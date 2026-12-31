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
    this.wordSourcesByWordId,
    this.scoreOnlyWhenDue = false,
  });

  factory ReviewSessionState.start({
    required WordSource kaynak,
    required List<String> wordIds,
    Map<String, WordSource>? wordSourcesByWordId,
    bool scoreOnlyWhenDue = false,
  }) =>
      ReviewSessionState(
        kaynak: kaynak,
        queueWordIds: List<String>.unmodifiable(wordIds),
        completedWordIds: const [],
        endRetryWordIds: const [],
        matchingShown: false,
        inEndRetryPhase: false,
        totalOriginalCount: wordIds.length,
        wordSourcesByWordId: wordSourcesByWordId != null
            ? Map<String, WordSource>.unmodifiable(wordSourcesByWordId)
            : null,
        scoreOnlyWhenDue: scoreOnlyWhenDue,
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

  /// Karma oturumlarda (ör. Zorlanılan kelimeler) kelime bazlı gerçek kaynak.
  final Map<String, WordSource>? wordSourcesByWordId;

  /// Yalnızca tekrar vakti gelmiş kelimelerin FSRS puanlamasına girmesi bayrağı.
  final bool scoreOnlyWhenDue;

  bool get isCompleted => queueWordIds.isEmpty && endRetryWordIds.isEmpty;

  String? get currentWordId {
    if (queueWordIds.isNotEmpty) return queueWordIds.first;
    if (endRetryWordIds.isNotEmpty) return endRetryWordIds.first;
    return null;
  }

  /// Eşleştirme egzersizi tekrar oturumlarından kaldırıldı.
  bool shouldShowMidMatching(AppConfig config) => false;

  ReviewSessionState markMatchingShown() => ReviewSessionState(
        kaynak: kaynak,
        queueWordIds: queueWordIds,
        completedWordIds: completedWordIds,
        endRetryWordIds: endRetryWordIds,
        matchingShown: true,
        inEndRetryPhase: inEndRetryPhase,
        totalOriginalCount: totalOriginalCount,
        wordSourcesByWordId: wordSourcesByWordId,
        scoreOnlyWhenDue: scoreOnlyWhenDue,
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
        wordSourcesByWordId: wordSourcesByWordId,
        scoreOnlyWhenDue: scoreOnlyWhenDue,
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
        wordSourcesByWordId: wordSourcesByWordId,
        scoreOnlyWhenDue: scoreOnlyWhenDue,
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
        if (wordSourcesByWordId != null)
          'wordSourcesByWordId': {
            for (final e in wordSourcesByWordId!.entries) e.key: e.value.value,
          },
        if (scoreOnlyWhenDue) 'scoreOnlyWhenDue': true,
      };

  String toJsonString() => jsonEncode(toJson());

  factory ReviewSessionState.fromJson(Map<String, dynamic> json) {
    Map<String, WordSource>? parsedSources;
    final rawSources = json['wordSourcesByWordId'];
    if (rawSources is Map) {
      parsedSources = {
        for (final entry in rawSources.entries)
          if (entry.key is String && entry.value is String)
            entry.key as String: entry.value == WordSource.kendi.value
                ? WordSource.kendi
                : WordSource.sistem,
      };
    }
    return ReviewSessionState(
      kaynak: json['kaynak'] == WordSource.kendi.value
          ? WordSource.kendi
          : WordSource.sistem,
      queueWordIds: List<String>.from(json['queueWordIds'] as List<dynamic>),
      completedWordIds:
          List<String>.from(json['completedWordIds'] as List<dynamic>),
      endRetryWordIds:
          List<String>.from(json['endRetryWordIds'] as List<dynamic>),
      matchingShown: json['matchingShown'] as bool? ?? false,
      inEndRetryPhase: json['inEndRetryPhase'] as bool? ?? false,
      totalOriginalCount: json['totalOriginalCount'] as int? ?? 0,
      wordSourcesByWordId: parsedSources,
      scoreOnlyWhenDue: json['scoreOnlyWhenDue'] as bool? ?? false,
    );
  }

  factory ReviewSessionState.fromJsonString(String raw) =>
      ReviewSessionState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

/// FSRS zamanı gelen kelimelerden tekrar oturumu kurar (spec bölüm 3, 5, 6).
class ReviewSessionBuilder {
  const ReviewSessionBuilder(this.config);

  final AppConfig config;

  /// Verilen aday ilerleme kayıtlarından oturum kelime listesini oluşturur:
  /// - Dinlenmedeki kelimeleri dışlar.
  /// - YALNIZCA tekrar zamanı gelmiş (`siradakiTekrarMs <= nowMs`) kelimeleri
  ///   alır; sırası gelmeyen hiçbir kelime oturuma dahil edilmez.
  /// - Normal vadesi gelen kelimeler varken tek oturuma en fazla
  ///   `oturumZorKelimeSiniri` (3) zor kelime alır; ancak oturumu dolduracak
  ///   başka normal vadesi gelen kelime yoksa kalan vadesi gelmiş zor
  ///   kelimeleri dışarıda bırakmaz.
  List<String> buildSessionWordIds({
    required WordSource kaynak,
    required List<({String kelimeId, bool zor, int? siradakiTekrarMs, int? dinlenmeBitisMs})>
        learnedWords,
    required DateTime nowUtc,
    int? maxWordsLimit,
  }) {
    final nowMs = nowUtc.millisecondsSinceEpoch;
    final active = learnedWords
        .where((w) => w.dinlenmeBitisMs == null || w.dinlenmeBitisMs! <= nowMs)
        .toList();

    final due = active
        .where((w) => w.siradakiTekrarMs != null && w.siradakiTekrarMs! <= nowMs)
        .toList()
      ..sort((a, b) => a.siradakiTekrarMs!.compareTo(b.siradakiTekrarMs!));

    if (due.isEmpty) return const [];

    final cap = (maxWordsLimit != null && maxWordsLimit > 0)
        ? maxWordsLimit
        : due.length;

    final selected = <String>[];
    final deferredHardDue = <String>[];
    var hardCount = 0;

    for (final w in due) {
      if (selected.length >= cap) break;
      if (w.zor && hardCount >= config.oturumZorKelimeSiniri) {
        deferredHardDue.add(w.kelimeId);
        continue;
      }
      selected.add(w.kelimeId);
      if (w.zor) hardCount++;
    }

    // Normal vadesi gelen kelime kalmadıysa ve oturum üst sınırına henüz
    // ulaşılmadıysa, vakti gelmiş diğer zor kelimeleri dışarıda bırakma.
    for (final wid in deferredHardDue) {
      if (selected.length >= cap) break;
      selected.add(wid);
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
