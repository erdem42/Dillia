import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Kelime seçme ekranındaki kullanıcı seçimi (spec bölüm 3).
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

  /// Günün kuyruğuna giren kelimeler (Öğren basılanlar).
  List<String> get queuedWordIds => [
        for (final entry in choices.entries)
          if (entry.value == WordChoice.learn) entry.key,
      ];

  int get queuedCount => queuedWordIds.length;

  int get knownCount =>
      choices.values.where((c) => c == WordChoice.known).length;

  bool get canUndo => history.isNotEmpty;

  WordChoice? choiceFor(String wordId) => choices[wordId];

  /// Spec bölüm 3: ekrandaki sayaç "kalan hak − kuyruktaki kelime" gösterir.
  int remainingAfterQueue(int baseRemainingQuota, {required bool isPremium}) {
    if (isPremium) return baseRemainingQuota;
    return math.max(0, baseRemainingQuota - queuedCount);
  }
}

/// Kelime seçme ekranı durum yöneticisi.
/// Hak burada harcanmaz; sadece kuyruk sayacı kalan haktan düşülerek gösterilir.
class WordSelectionController extends Notifier<WordSelectionState> {
  @override
  WordSelectionState build() => const WordSelectionState();

  /// "Biliyorum" düğmesi: kelimeyi atlar, flash kart açmaz.
  void markKnown(String wordId) {
    final prev = state.choices[wordId];
    if (prev == WordChoice.known) return;

    state = WordSelectionState(
      choices: {...state.choices, wordId: WordChoice.known},
      history: [
        ...state.history,
        SelectionAction(wordId: wordId, previousChoice: prev),
      ],
    );
  }

  /// "Öğren" düğmesi: hak varsa kelimeyi kuyruğa alır ve `true` döner.
  /// Hak dolmuşsa ve kelime zaten kuyrukta değilse `false` döner.
  bool markLearn(
    String wordId, {
    required int baseRemainingQuota,
    required bool isPremium,
  }) {
    final prev = state.choices[wordId];
    if (prev == WordChoice.learn) return true;

    if (!isPremium &&
        state.remainingAfterQueue(baseRemainingQuota, isPremium: false) <= 0) {
      return false;
    }

    state = WordSelectionState(
      choices: {...state.choices, wordId: WordChoice.learn},
      history: [
        ...state.history,
        SelectionAction(wordId: wordId, previousChoice: prev),
      ],
    );
    return true;
  }

  /// "Geri" düğmesi: son seçimi geri alır (spec bölüm 3).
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
