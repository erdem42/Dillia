import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/quota/local_day.dart';
import '../../core/repositories/review_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/photo_slide_switcher.dart';
import '../exercises/matching_screen.dart';
import '../exercises/speak_screen.dart';
import '../exercises/speech_service.dart';
import '../word_selection/pronunciation_player.dart';
import 'zipla_kelime_game_screen.dart';

/// Oyna ekranı (spec bölüm 5, 7, P13, çizim: Oyna & Oyna konuşma yok).
///
/// - Tarih seçici (Bugün, Dün, öğrenme yapılan tarihler).
/// - O gün öğrenilen kelimeler.
/// - 4 isteğe bağlı oyun: Eşleştirme, Telaffuz kontrol, Örnek cümleler,
///   Zıpla Kelime 3D.
/// - Hiçbiri puan vermez, olay yazmaz, FSRS tekrar zamanını değiştirmez.
class PlayScreen extends ConsumerStatefulWidget {
  const PlayScreen({super.key});

  @override
  ConsumerState<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends ConsumerState<PlayScreen> {
  String? _selectedDay;
  SpeechStatus _speechStatus = SpeechStatus.unavailable;
  final Set<String> _completedGames = {};

  @override
  void initState() {
    super.initState();
    _checkSpeech();
  }

  Future<void> _checkSpeech() async {
    final status = await ref.read(speechServiceProvider).checkAvailability();
    if (mounted) setState(() => _speechStatus = status);
  }

  @override
  Widget build(BuildContext context) {
    final wordsAsync = ref.watch(contentWordsProvider);
    final eventsAsync = ref.watch(_learnedEventsProvider);

    return Scaffold(
      key: const Key('screen_play'),
      appBar: AppBar(title: const Text('Oyna')),
      body: wordsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const SizedBox.shrink(),
        data: (allWords) {
          final wordMap = {for (final w in allWords) w.id: w};
          final events = eventsAsync.asData?.value ?? const [];

          final byDay = <String, List<ContentWord>>{};
          for (final e in events) {
            final wid = e.kelimeId;
            if (wid == null) continue;
            final w = wordMap[wid];
            if (w == null) continue;
            final list = byDay.putIfAbsent(e.yerelGun, () => []);
            if (!list.any((x) => x.id == w.id)) list.add(w);
          }

          final today = LocalDay.fromDateTime(DateTime.now());
          final yesterday = today.addDays(-1);
          final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
          final activeDay = _selectedDay != null && byDay.containsKey(_selectedDay)
              ? _selectedDay!
              : (days.isNotEmpty ? days.first : today.iso);
          final dayWords = byDay[activeDay] ?? allWords.take(5).toList();
          final speechReady = _speechStatus == SpeechStatus.ready;

          String dayLabel(String iso) {
            if (iso == today.iso) return 'Bugün';
            if (iso == yesterday.iso) return 'Dün';
            return iso;
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              if (days.isNotEmpty) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final d in days) ...[
                        _DayPill(
                          label: dayLabel(d),
                          selected: d == activeDay,
                          onTap: () => setState(() => _selectedDay = d),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'O gün öğrendiğin kelimeler',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          Text(
                            '${dayWords.length} kelime',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final w in dayWords)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                w.en,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Oyunlar',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              _GameCard(
                key: const Key('play_game_matching'),
                icon: Icons.compare_arrows,
                title: 'Eşleştirme',
                subtitle: _completedGames.contains('matching')
                    ? '✓ Bitti'
                    : 'İngilizce ve Türkçeyi eşleştir',
                buttonLabel: _completedGames.contains('matching')
                    ? 'Tekrar oyna'
                    : 'Başla',
                filled: !_completedGames.contains('matching'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('Eşleştirme')),
                      body: SafeArea(
                        child: MatchingExercise(
                          words: dayWords,
                          onCompleted: () {
                            setState(() => _completedGames.add('matching'));
                            Navigator.of(context).pop();
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _GameCard(
                key: const Key('play_game_speak'),
                icon: Icons.mic_none,
                title: 'Telaffuz kontrol',
                subtitle: speechReady
                    ? (_completedGames.contains('speak')
                        ? '✓ Bitti'
                        : 'Sesli söyle')
                    : 'Konuşma tanıma hazır değil',
                buttonLabel: _completedGames.contains('speak')
                    ? 'Tekrar oyna'
                    : 'Başla',
                filled: speechReady && !_completedGames.contains('speak'),
                onTap: speechReady
                    ? () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => _SpeakPlaySessionPage(
                              words: dayWords,
                              onDone: () {
                                setState(() => _completedGames.add('speak'));
                                Navigator.of(context).pop();
                              },
                            ),
                          ),
                        )
                    : null,
              ),
              const SizedBox(height: 10),
              _GameCard(
                key: const Key('play_game_examples'),
                icon: Icons.subject,
                title: 'Örnek cümleler',
                subtitle: _completedGames.contains('examples')
                    ? '✓ Bitti'
                    : 'Sesle ve Türkçesiyle',
                buttonLabel: _completedGames.contains('examples')
                    ? 'Tekrar oyna'
                    : 'Başla',
                filled: false,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => _ExamplesPlayPage(
                      words: dayWords,
                      onDone: () {
                        setState(() => _completedGames.add('examples'));
                        Navigator.of(context).pop();
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _GameCard(
                key: const Key('play_game_zipla'),
                icon: Icons.sports_esports_outlined,
                title: 'Zıpla Kelime 3D',
                subtitle: _completedGames.contains('zipla')
                    ? '✓ Bitti'
                    : 'Doğru kelimeye zıpla',
                buttonLabel: _completedGames.contains('zipla')
                    ? 'Tekrar oyna'
                    : 'Başla',
                filled: true,
                onTap: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ZiplaKelimeGameScreen(
                        words: dayWords.length >= 2 ? dayWords : allWords,
                      ),
                    ),
                  );
                  if (mounted) setState(() => _completedGames.add('zipla'));
                },
              ),
              const SizedBox(height: 16),
              Text(
                speechReady
                    ? 'Oyunlar isteğe bağlıdır. Puan vermez, tekrar zamanını değiştirmez.'
                    : 'Telaffuz için internet ve telefonun İngilizce ses paketi gerekir. Hazır olunca açılır.',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

final _learnedEventsProvider = FutureProvider((ref) async {
  final events = await ref.watch(reviewRepositoryProvider).getAllEvents();
  return events
      .where((e) => e.tur == ReviewEventType.ilkOgrenmeTamam.value)
      .toList();
});

class _DayPill extends StatelessWidget {
  const _DayPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.accent : AppColors.card,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? AppColors.accent : AppColors.divider,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.onAccent : AppColors.textSecondary,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.filled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String buttonLabel;
  final bool filled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: AppColors.accentLight),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: subtitle.startsWith('✓')
                          ? AppColors.correct
                          : AppColors.textSecondary,
                      fontSize: 13,
                      fontWeight: subtitle.startsWith('✓')
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (filled)
              FilledButton(
                onPressed: onTap,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(88, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(buttonLabel),
              )
            else
              OutlinedButton(
                onPressed: onTap,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(88, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  disabledForegroundColor:
                      AppColors.textSecondary.withValues(alpha: 0.5),
                  side: BorderSide(
                    color: onTap != null
                        ? AppColors.accentLight
                        : AppColors.divider.withValues(alpha: 0.6),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(buttonLabel),
              ),
          ],
        ),
      ),
    );
  }
}

class _SpeakPlaySessionPage extends StatefulWidget {
  const _SpeakPlaySessionPage({required this.words, required this.onDone});

  final List<ContentWord> words;
  final VoidCallback onDone;

  @override
  State<_SpeakPlaySessionPage> createState() => _SpeakPlaySessionPageState();
}

class _SpeakPlaySessionPageState extends State<_SpeakPlaySessionPage> {
  int _index = 0;

  void _next() {
    if (_index + 1 >= widget.words.length) {
      widget.onDone();
    } else {
      setState(() => _index++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final word = widget.words[_index];
    return Scaffold(
      appBar: AppBar(
        title: Text('Telaffuz kontrol · ${_index + 1} / ${widget.words.length}'),
      ),
      body: SafeArea(
        child: PhotoSlideSwitcher(
          child: KeyedSubtree(
            key: ValueKey('play_speak_${word.id}_$_index'),
            child: SpeakExercise(
              promptText: word.en,
              onCompleted: _next,
            ),
          ),
        ),
      ),
    );
  }
}

class _ExamplesPlayPage extends ConsumerWidget {
  const _ExamplesPlayPage({required this.words, required this.onDone});

  final List<ContentWord> words;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Örnek cümleler')),
      body: ListView.separated(
        padding: const EdgeInsets.all(20),
        itemCount: words.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index == words.length) {
            return FilledButton(onPressed: onDone, child: const Text('Bitir'));
          }
          final w = words[index];
          final sentence = w.ornekEn ?? w.en;
          return Card(
            child: ListTile(
              title: Text(
                sentence,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: w.ornekTr != null ? Text(w.ornekTr!) : null,
              trailing: IconButton(
                icon: const Icon(
                  Icons.volume_up_outlined,
                  color: AppColors.accentLight,
                ),
                onPressed: () => ref
                    .read(pronunciationPlayerProvider)
                    .speakEnglish(sentence),
              ),
            ),
          );
        },
      ),
    );
  }
}
