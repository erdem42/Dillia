import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/database_providers.dart';
import '../../core/learning/distractor_picker.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import 'fill_in_blank_screen.dart';
import 'letter_scramble_screen.dart';
import 'matching_screen.dart';
import 'multiple_choice_screen.dart';
import 'sentence_build_screen.dart';
import 'speak_screen.dart';
import 'typing_screen.dart';

/// P6/P7/P8 deneme sayfası: her egzersiz ekranı tek başına elle açılıp
/// doğru ve yanlış cevaplarla denenebilir.
class ExercisePlaygroundScreen extends ConsumerWidget {
  const ExercisePlaygroundScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final wordsAsync = ref.watch(contentWordsProvider);

    return Scaffold(
      key: const Key('screen_exercise_playground'),
      appBar: AppBar(title: Text(l10n.exercisePlaygroundTitle)),
      body: wordsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const SizedBox.shrink(),
        data: (words) {
          if (words.isEmpty) return const SizedBox.shrink();
          final target = words.first; // coffee
          final distractors3 = pickDistractors(
            target: target,
            allWords: words,
            count: 3,
          );
          final opts2 = [target, ...distractors3.take(1)]..shuffle();
          final opts3 = [target, ...distractors3.take(2)]..shuffle();
          final opts4 = [target, ...distractors3]..shuffle();

          void open(String title, Widget exercise) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: Text(title)),
                  body: SafeArea(child: exercise),
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _DemoTile(
                title: 'Seçmeli (2 şık · Görsel + TR → EN)',
                onTap: () => open(
                  'Seçmeli (2 şık)',
                  MultipleChoiceExercise(
                    target: target,
                    options: opts2,
                    mode: MultipleChoiceMode.trToEn,
                    showOptionAudio: true,
                    onCompleted: (_) => Navigator.of(context).pop(),
                  ),
                ),
              ),
              _DemoTile(
                title: 'Seçmeli (3 şık · EN + Ses → TR)',
                onTap: () => open(
                  'Seçmeli (3 şık)',
                  MultipleChoiceExercise(
                    target: target,
                    options: opts3,
                    mode: MultipleChoiceMode.enToTr,
                    onCompleted: (_) => Navigator.of(context).pop(),
                  ),
                ),
              ),
              _DemoTile(
                title: l10n.exerciseMatchingTitle,
                onTap: () => open(
                  l10n.exerciseMatchingTitle,
                  MatchingExercise(
                    words: words.take(5).toList(),
                    onCompleted: () => Navigator.of(context).pop(),
                  ),
                ),
              ),
              _DemoTile(
                title: l10n.exerciseFillBlankTitle,
                onTap: () => open(
                  l10n.exerciseFillBlankTitle,
                  FillInBlankExercise(
                    target: target,
                    options: opts4,
                    onCompleted: (_) => Navigator.of(context).pop(),
                  ),
                ),
              ),
              _DemoTile(
                title: l10n.exerciseTypingTitle,
                onTap: () => open(
                  l10n.exerciseTypingTitle,
                  TypingExercise(
                    target: target,
                    onCompleted: (_) => Navigator.of(context).pop(),
                  ),
                ),
              ),
              _DemoTile(
                title: l10n.exerciseScrambleTitle,
                onTap: () => open(
                  l10n.exerciseScrambleTitle,
                  LetterScrambleExercise(
                    target: target,
                    onCompleted: (_) => Navigator.of(context).pop(),
                  ),
                ),
              ),
              _DemoTile(
                title: l10n.exerciseSentenceBuildTitle,
                onTap: () => open(
                  l10n.exerciseSentenceBuildTitle,
                  SentenceBuildExercise(
                    target: target,
                    onCompleted: (_) => Navigator.of(context).pop(),
                  ),
                ),
              ),
              _DemoTile(
                title: l10n.exerciseSpeakTitle,
                onTap: () => open(
                  l10n.exerciseSpeakTitle,
                  SpeakExercise(
                    promptText: target.en,
                    onCompleted: () => Navigator.of(context).pop(),
                  ),
                ),
              ),
              _DemoTile(
                title: l10n.exerciseSentenceSpeakTitle,
                onTap: () => open(
                  l10n.exerciseSentenceSpeakTitle,
                  SpeakExercise(
                    promptText: target.ornekEn ?? target.en,
                    isSentence: true,
                    onCompleted: () => Navigator.of(context).pop(),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DemoTile extends StatelessWidget {
  const _DemoTile({required this.title, required this.onTap});

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: ListTile(
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          trailing: const Icon(
            Icons.chevron_right,
            color: AppColors.textSecondary,
          ),
          onTap: onTap,
        ),
      ),
    );
  }
}
