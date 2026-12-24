import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/entitlements/entitlements.dart';

/// Kelime seçme ekranındaki kullanıcı seçimi.
enum WordChoice { known, learn }

class SelectionAction {
  const SelectionAction({
    required this.wordId,
    required this.previousChoice,
  });

  final String wordId;
  final WordChoice? previousChoice;
}

class WordSelectionState {
  const WordSelectionState({
    this.choices = const {},
    this.history = const [],
  });

  final Map<String, WordChoice> choices;
  final List<SelectionAction> history;

  /// Seçilen kelimeler ("Öğren" işaretlenenler).
  List<String> get queuedWordIds => [
        for (final entry in choices.entries)
          if (entry.value == WordChoice.learn) entry.key,
      ];

  /// "Biliyorum" işaretlenen kelimeler.
  List<String> get knownWordIds => [
        for (final entry in choices.entries)
          if (entry.value == WordChoice.known) entry.key,
      ];

  int get queuedCount => queuedWordIds.length;

  int get knownCount => knownWordIds.length;

  bool get canUndo => history.isNotEmpty;

  WordChoice? choiceFor(String wordId) => choices[wordId];

  int remainingAfterQueue(
    int baseRemainingQuota, {
    required Entitlements entitlements,
  }) {
    if (entitlements.hasUnlimitedDailyNewWords) return baseRemainingQuota;
    return math.max(0, baseRemainingQuota - queuedCount);
  }
}

/// Kelime seçme ekranı durum yöneticisi:
/// - "Öğren": flaş kart açmaz; kelimeyi "Öğren" olarak işaretler (tekrar basılırsa kaldırır).
///   "Biliyorum" aktifse iptal edip "Öğren" yapar. En çok `maxWords` (10) kelime seçilebilir.
/// - "Biliyorum": "Öğren" aktifse iptal edip "Biliyorum" yapar; zaten "Biliyorum"
///   aktifse tekrar basılınca pasif (işaretsiz) olur.
/// - "Otomatik seç": verilen aday kelimelerden istenen hedef sayıda (2–10, önerilen 5)
///   kelimeyi otomatik işaretler.
class WordSelectionController extends Notifier<WordSelectionState> {
  @override
  WordSelectionState build() => const WordSelectionState();

  /// "Biliyorum" düğmesi:
  /// - Zaten `known` ise pasif (işaretsiz) yapar.
  /// - `learn` veya boş ise `known` yapar (`learn` iptal olur).
  void toggleKnown(String wordId) {
    final prev = state.choices[wordId];
    final nextChoices = Map<String, WordChoice>.from(state.choices);
    if (prev == WordChoice.known) {
      nextChoices.remove(wordId);
    } else {
      nextChoices[wordId] = WordChoice.known;
    }

    state = WordSelectionState(
      choices: nextChoices,
      history: [
        ...state.history,
        SelectionAction(wordId: wordId, previousChoice: prev),
      ],
    );
  }

  /// "Öğren" düğmesi:
  /// - Zaten `learn` ise işareti kaldırır (`true` döner).
  /// - Değilse ve `queuedCount < maxWords` ise `learn` yapar (`known` varsa iptal eder) ve `true` döner.
  /// - `maxWords` sınırına ulaşılmışsa yeni kelime eklemez (`false` döner).
  bool toggleLearn(
    String wordId, {
    required int maxWords,
  }) {
    final prev = state.choices[wordId];
    final nextChoices = Map<String, WordChoice>.from(state.choices);

    if (prev == WordChoice.learn) {
      nextChoices.remove(wordId);
      state = WordSelectionState(
        choices: nextChoices,
        history: [
          ...state.history,
          SelectionAction(wordId: wordId, previousChoice: prev),
        ],
      );
      return true;
    }

    if (state.queuedCount >= maxWords) {
      return false;
    }

    nextChoices[wordId] = WordChoice.learn;
    state = WordSelectionState(
      choices: nextChoices,
      history: [
        ...state.history,
        SelectionAction(wordId: wordId, previousChoice: prev),
      ],
    );
    return true;
  }

  /// Verilen aday havuzundan `targetCount` kadar kelimeyi otomatik `learn` seçer.
  /// Önceden `known` işaretlenen kelimelere dokunmaz.
  void autoSelect(
    List<String> candidateWordIds, {
    required int targetCount,
    required int maxWords,
  }) {
    final clampedTarget = targetCount.clamp(1, maxWords);
    final nextChoices = <String, WordChoice>{
      for (final entry in state.choices.entries)
        if (entry.value == WordChoice.known) entry.key: WordChoice.known,
    };

    var added = 0;
    // Varsa mevcut seçili kelimeleri hedef sayıya kadar koru.
    for (final id in state.queuedWordIds) {
      if (added >= clampedTarget) break;
      nextChoices[id] = WordChoice.learn;
      added++;
    }
    // Eksik kalanları sıradaki adaylardan tamamla.
    for (final id in candidateWordIds) {
      if (added >= clampedTarget) break;
      if (nextChoices.containsKey(id)) continue;
      nextChoices[id] = WordChoice.learn;
      added++;
    }

    state = WordSelectionState(
      choices: nextChoices,
      history: state.history,
    );
  }

  void markKnown(String wordId) => toggleKnown(wordId);

  bool markLearn(
    String wordId, {
    required int baseRemainingQuota,
    required Entitlements entitlements,
  }) =>
      toggleLearn(
        wordId,
        maxWords: entitlements.hasUnlimitedDailyNewWords
            ? 10
            : math.max(1, baseRemainingQuota),
      );

  /// "Geri" düğmesi: son seçimi geri alır.
  void undoLast() {
    if (state.history.isEmpty) return;

    final nextHistory = List<SelectionAction>.from(state.history);
    final last = nextHistory.removeLast();
    final nextChoices = Map<String, WordChoice>.from(state.choices);

    if (last.previousChoice == null) {
      nextChoices.remove(last.wordId);
    } else {
      nextChoices[last.wordId] = last.previousChoice!;
    }

    state = WordSelectionState(choices: nextChoices, history: nextHistory);
  }

  void clear() => state = const WordSelectionState();
}

final wordSelectionProvider =
    NotifierProvider<WordSelectionController, WordSelectionState>(
  WordSelectionController.new,
);
