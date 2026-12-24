import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/content_database.dart';
import '../../core/database/database_providers.dart';
import '../../core/navigation/navigation_providers.dart';
import '../../core/quota/local_day.dart';
import '../../core/repositories/review_repository.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/photo_slide_switcher.dart';
import '../../core/widgets/screen_title.dart';
import '../../l10n/app_localizations.dart';
import '../exercises/matching_screen.dart';
import '../exercises/speak_screen.dart';
import '../exercises/speech_service.dart';
import '../first_learning/first_learning_session_screen.dart';
import '../word_selection/pronunciation_player.dart';
import 'zipla_kelime_game_screen.dart';

/// ISO tarih (`YYYY-MM-DD`) değerini `Bugün`, `Dün` veya `4 Aralık` biçiminde biçimlendirir.
String formatTurkishDayLabel(String iso, AppLocalizations l10n) {
  final today = LocalDay.fromDateTime(DateTime.now());
  final yesterday = today.addDays(-1);
  if (iso == today.iso) return l10n.dayToday;
  if (iso == yesterday.iso) return l10n.dayYesterday;
  try {
    final parts = iso.split('-');
    if (parts.length == 3) {
      final dt = DateTime(
        int.parse(parts[0]),
        int.parse(parts[1]),
        int.parse(parts[2]),
      );
      return DateFormat('d MMMM', 'tr').format(dt);
    }
  } catch (_) {}
  return iso;
}

/// Oyunlar sekmesi ve Oyna ekranı:
/// - Üstte yan yana iki buton: "Sistem kelimeleri" ve "Kendi kelimelerin".
///   Aktif olan butonun kelimeleri açılır, birbirine karışmaz.
/// - Minimal kelime dizilimi.
/// - Canlı, renkli, geçişli (gradyan) oyun kartları.
/// - Hiçbir oyun puan vermez, olay yazmaz, FSRS tekrar zamanını değiştirmez.
class PlayScreen extends ConsumerStatefulWidget {
  const PlayScreen({super.key, this.isTab = false});

  final bool isTab;

  @override
  ConsumerState<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends ConsumerState<PlayScreen> {
  static const String _allOwnWordsKey = '__all__';

  WordSource _selectedSource = WordSource.sistem;
  String? _localSelectedDay;
  SpeechStatus _speechStatus = SpeechStatus.unavailable;
  final Set<String> _completedGames = {};
  bool _showAllDayWords = false;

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
    final l10n = AppLocalizations.of(context);
    final config = ref.watch(appConfigProvider);
    final wordsAsync = ref.watch(contentWordsProvider);
    final ownWordRows =
        ref.watch(_activeOwnWordRowsProvider).asData?.value ?? const [];
    final eventsAsync = ref.watch(_learnedEventsProvider);
    final externalSelectedDay = ref.watch(selectedPlayDayProvider);
    final soundEnabled =
        ref.watch(soundEnabledProvider).asData?.value ?? true;

    final body = wordsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const SizedBox.shrink(),
      data: (allSystemWords) {
        final isSystemSelected = _selectedSource == WordSource.sistem;
        final events = eventsAsync.asData?.value ?? const [];
        final today = LocalDay.fromDateTime(DateTime.now());

        late final List<ContentWord> dayWords;
        late final List<String> dayOptions;
        late final String activeDayKey;
        late final String wordsCardTitle;

        if (isSystemSelected) {
          final sysMap = {for (final w in allSystemWords) w.id: w};
          final byDay = <String, List<ContentWord>>{};
          for (final e in events) {
            if (e.kaynak != WordSource.sistem.value) continue;
            final wid = e.kelimeId;
            if (wid == null) continue;
            final w = sysMap[wid];
            if (w == null) continue;
            final list = byDay.putIfAbsent(e.yerelGun, () => []);
            if (!list.any((x) => x.id == w.id)) list.add(w);
          }

          final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
          final chosenDay = externalSelectedDay ?? _localSelectedDay;
          activeDayKey = chosenDay != null && byDay.containsKey(chosenDay)
              ? chosenDay
              : (days.isNotEmpty ? days.first : today.iso);
          dayOptions = days.isNotEmpty ? days : [today.iso];
          final hasLearnedForDay = byDay.containsKey(activeDayKey);
          dayWords = byDay[activeDayKey] ??
              allSystemWords.take(config.eslestirmeMaxCift).toList();
          wordsCardTitle = hasLearnedForDay
              ? l10n.playLearnedThatDay
              : l10n.playSampleWordsTitle;
        } else {
          final allOwnWords =
              ownWordRows.map(UserWordsRepository.toExerciseWord).toList();
          final ownMap = {for (final w in allOwnWords) w.id: w};

          final byDay = <String, List<ContentWord>>{};
          for (final e in events) {
            if (e.kaynak != WordSource.kendi.value) continue;
            final wid = e.kelimeId;
            if (wid == null) continue;
            final w = ownMap[wid];
            if (w == null) continue;
            final list = byDay.putIfAbsent(e.yerelGun, () => []);
            if (!list.any((x) => x.id == w.id)) list.add(w);
          }

          final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
          dayOptions = [_allOwnWordsKey, ...days];
          final chosen = _localSelectedDay;
          activeDayKey = (chosen != null && dayOptions.contains(chosen))
              ? chosen
              : _allOwnWordsKey;
          dayWords = activeDayKey == _allOwnWordsKey
              ? allOwnWords
              : (byDay[activeDayKey] ?? const []);
          wordsCardTitle = activeDayKey == _allOwnWordsKey
              ? l10n.playOwnWordsTab
              : l10n.playLearnedThatDay;
        }

        final speechReady =
            soundEnabled && _speechStatus == SpeechStatus.ready;
        final canPlayPairGames = dayWords.length >= 2;
        final canPlaySingleWordGames = dayWords.isNotEmpty;

        void openMatching() {
          if (!canPlayPairGames) return;
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: AppBar(title: Text(l10n.exerciseMatchingTitle)),
                body: SafeArea(
                  child: MatchingExercise(
                    words: dayWords,
                    audioEnabled: soundEnabled,
                    onCompleted: () {
                      setState(() => _completedGames.add('matching'));
                      Navigator.of(context).pop();
                    },
                  ),
                ),
              ),
            ),
          );
        }

        void openSpeak() {
          if (!speechReady || !canPlaySingleWordGames) return;
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => _SpeakPlaySessionPage(
                words: dayWords,
                onDone: () {
                  setState(() => _completedGames.add('speak'));
                  Navigator.of(context).pop();
                },
              ),
            ),
          );
        }

        void openExamples() {
          if (!canPlaySingleWordGames) return;
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => _ExamplesPlayPage(
                words: dayWords,
                onDone: () {
                  setState(() => _completedGames.add('examples'));
                  Navigator.of(context).pop();
                },
              ),
            ),
          );
        }

        Future<void> openZipla() async {
          if (!canPlayPairGames) return;
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ZiplaKelimeGameScreen(words: dayWords),
            ),
          );
          if (mounted) setState(() => _completedGames.add('zipla'));
        }

        return ListView(
          padding: EdgeInsets.fromLTRB(20, widget.isTab ? 16 : 12, 20, 24),
          children: [
            if (widget.isTab) ...[
              ScreenTitle(l10n.tabPlay),
              const SizedBox(height: 14),
            ],

            // Üstte yan yana 2 buton: Sistem kelimeleri & Kendi kelimelerin
            Container(
              key: const Key('play_source_selector'),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.divider),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _TwoSegmentTab(
                      key: const Key('play_source_system'),
                      label: l10n.systemWordsTitle,
                      selected: isSystemSelected,
                      onTap: () {
                        setState(() {
                          _selectedSource = WordSource.sistem;
                          _localSelectedDay = null;
                          _showAllDayWords = false;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _TwoSegmentTab(
                      key: const Key('play_source_own'),
                      label: l10n.playOwnWordsTab,
                      selected: !isSystemSelected,
                      onTap: () {
                        ref
                            .read(selectedPlayDayProvider.notifier)
                            .selectDay(null);
                        setState(() {
                          _selectedSource = WordSource.kendi;
                          _localSelectedDay = _allOwnWordsKey;
                          _showAllDayWords = false;
                        });
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Tarih filtresi
            if (isSystemSelected || dayOptions.length > 1) ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final d in dayOptions) ...[
                      _DayPill(
                        label: d == _allOwnWordsKey
                            ? l10n.levelFilterAll
                            : formatTurkishDayLabel(d, l10n),
                        selected: d == activeDayKey,
                        onTap: () {
                          if (isSystemSelected) {
                            ref
                                .read(selectedPlayDayProvider.notifier)
                                .selectDay(d);
                          }
                          setState(() {
                            _localSelectedDay = d;
                            _showAllDayWords = false;
                          });
                        },
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ] else
              const SizedBox(height: 4),

            // Minimal kelime alanı
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            wordsCardTitle,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        Text(
                          '${dayWords.length}',
                          style: TextStyle(
                            color: AppColors.accentLight,
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (dayWords.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          l10n.noWordsYet,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 14,
                          ),
                        ),
                      )
                    else
                      _MinimalWordsGrid(
                        words: _showAllDayWords || dayWords.length <= 6
                            ? dayWords
                            : dayWords.take(6).toList(),
                        soundEnabled: soundEnabled,
                        onSpeak: (word) =>
                            ref.read(pronunciationPlayerProvider).playWord(word),
                      ),
                    if (dayWords.length > 6) ...[
                      const SizedBox(height: 6),
                      Center(
                        child: TextButton.icon(
                          key: const Key('play_toggle_all_words_button'),
                          onPressed: () => setState(
                            () => _showAllDayWords = !_showAllDayWords,
                          ),
                          icon: Icon(
                            _showAllDayWords
                                ? Icons.expand_less
                                : Icons.expand_more,
                            size: 17,
                            color: AppColors.accentLight,
                          ),
                          label: Text(
                            _showAllDayWords
                                ? l10n.playShowFewerWords
                                : l10n.playShowAllWords(dayWords.length),
                            style: TextStyle(
                              color: AppColors.accentLight,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              l10n.playGamesHeader,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),

            // Cafcaflı, renkli gradyan oyun kartları
            _VibrantGameCard(
              key: const Key('play_game_zipla'),
              icon: Icons.rocket_launch_rounded,
              gradientColors: const [
                Color(0xFF7C3AED),
                Color(0xFFC026D3),
                Color(0xFFEC4899),
              ],
              title: l10n.playZiplaTitle,
              subtitle: !canPlayPairGames
                  ? l10n.playNeedAtLeastTwoWords
                  : (_completedGames.contains('zipla')
                      ? l10n.playDoneBadge
                      : l10n.playZiplaSubtitle),
              isCompleted:
                  canPlayPairGames && _completedGames.contains('zipla'),
              buttonLabel: _completedGames.contains('zipla')
                  ? l10n.playAgainButton
                  : l10n.actionStart,
              onTap: canPlayPairGames ? openZipla : null,
            ),
            const SizedBox(height: 12),
            _VibrantGameCard(
              key: const Key('play_game_matching'),
              icon: Icons.compare_arrows_rounded,
              gradientColors: const [
                Color(0xFF059669),
                Color(0xFF0D9488),
                Color(0xFF06B6D4),
              ],
              title: l10n.exerciseMatchingTitle,
              subtitle: !canPlayPairGames
                  ? l10n.playNeedAtLeastTwoWords
                  : (_completedGames.contains('matching')
                      ? l10n.playDoneBadge
                      : l10n.playMatchingSubtitle),
              isCompleted:
                  canPlayPairGames && _completedGames.contains('matching'),
              buttonLabel: _completedGames.contains('matching')
                  ? l10n.playAgainButton
                  : l10n.actionStart,
              onTap: canPlayPairGames ? openMatching : null,
            ),
            const SizedBox(height: 12),
            _VibrantGameCard(
              key: const Key('play_game_speak'),
              icon: Icons.mic_rounded,
              gradientColors: const [
                Color(0xFFEA580C),
                Color(0xFFF97316),
                Color(0xFFF59E0B),
              ],
              title: l10n.playSpeakTitle,
              subtitle: !canPlaySingleWordGames
                  ? l10n.noWordsYet
                  : (speechReady
                      ? (_completedGames.contains('speak')
                          ? l10n.playDoneBadge
                          : l10n.playSpeakSubtitle)
                      : l10n.playSpeakUnavailable),
              isCompleted:
                  canPlaySingleWordGames && _completedGames.contains('speak'),
              buttonLabel: _completedGames.contains('speak')
                  ? l10n.playAgainButton
                  : l10n.actionStart,
              onTap: speechReady && canPlaySingleWordGames ? openSpeak : null,
            ),
            const SizedBox(height: 12),
            _VibrantGameCard(
              key: const Key('play_game_examples'),
              icon: Icons.auto_stories_rounded,
              gradientColors: const [
                Color(0xFF1D4ED8),
                Color(0xFF2563EB),
                Color(0xFF38BDF8),
              ],
              title: l10n.sessionExamplesTitle,
              subtitle: !canPlaySingleWordGames
                  ? l10n.noWordsYet
                  : (_completedGames.contains('examples')
                      ? l10n.playDoneBadge
                      : l10n.playExamplesSubtitle),
              isCompleted: canPlaySingleWordGames &&
                  _completedGames.contains('examples'),
              buttonLabel: _completedGames.contains('examples')
                  ? l10n.playAgainButton
                  : l10n.actionStart,
              onTap: canPlaySingleWordGames ? openExamples : null,
            ),
            const SizedBox(height: 16),
            Text(
              speechReady ? l10n.playFooterReady : l10n.playFooterNoSpeech,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        );
      },
    );

    if (widget.isTab) {
      return SafeArea(
        key: const Key('screen_play'),
        child: body,
      );
    }

    return Scaffold(
      key: const Key('screen_play'),
      appBar: AppBar(
        title: Text(
          l10n.playSectionTitle,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: body,
    );
  }
}

final _learnedEventsProvider = StreamProvider((ref) {
  return ref.watch(reviewRepositoryProvider).watchLearnedEvents();
});

final _activeOwnWordRowsProvider = StreamProvider((ref) {
  return ref.watch(userWordsRepositoryProvider).watchAllActiveWords();
});

class _TwoSegmentTab extends StatelessWidget {
  const _TwoSegmentTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? AppColors.onAccent : AppColors.textSecondary,
            fontWeight: FontWeight.w800,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }
}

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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.accent : AppColors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.divider,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.onAccent : AppColors.textSecondary,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

/// Cafcaflı, renkli gradyan ve parıltılı oyun kartı.
class _VibrantGameCard extends StatelessWidget {
  const _VibrantGameCard({
    super.key,
    required this.icon,
    required this.gradientColors,
    required this.title,
    required this.subtitle,
    required this.isCompleted,
    required this.buttonLabel,
    required this.onTap,
  });

  final IconData icon;
  final List<Color> gradientColors;
  final String title;
  final String subtitle;
  final bool isCompleted;
  final String buttonLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final colors = enabled
        ? gradientColors
        : [
            AppColors.card,
            AppColors.card,
          ];

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
          border: enabled ? null : Border.all(color: AppColors.divider),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: gradientColors.first.withValues(alpha: 0.30),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Stack(
          children: [
            if (enabled) ...[
              Positioned(
                right: -22,
                top: -24,
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.13),
                  ),
                ),
              ),
              Positioned(
                left: 36,
                bottom: -30,
                child: Container(
                  width: 74,
                  height: 74,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
              ),
            ],
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: enabled
                          ? Colors.white.withValues(alpha: 0.20)
                          : AppColors.background,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: enabled
                            ? Colors.white.withValues(alpha: 0.28)
                            : AppColors.divider,
                      ),
                    ),
                    child: Icon(
                      icon,
                      size: 26,
                      color: enabled ? Colors.white : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16.5,
                            color:
                                enabled ? Colors.white : AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: enabled
                                ? Colors.white.withValues(alpha: 0.88)
                                : AppColors.textSecondary,
                            fontSize: 12.8,
                            fontWeight:
                                isCompleted ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: enabled
                          ? Colors.white
                          : AppColors.background.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      buttonLabel,
                      style: TextStyle(
                        color: enabled
                            ? gradientColors.first
                            : AppColors.textSecondary.withValues(alpha: 0.6),
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),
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
    final l10n = AppLocalizations.of(context);
    final word = widget.words[_index];
    final ratio = widget.words.isNotEmpty
        ? ((_index + 1) / widget.words.length).clamp(0.0, 1.0)
        : 1.0;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${l10n.playSpeakTitle} · ${_index + 1} / ${widget.words.length}',
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 6,
                  backgroundColor: AppColors.card,
                  color: AppColors.accent,
                ),
              ),
            ),
            Expanded(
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
          ],
        ),
      ),
    );
  }
}

class _ExamplesPlayPage extends StatefulWidget {
  const _ExamplesPlayPage({required this.words, required this.onDone});

  final List<ContentWord> words;
  final VoidCallback onDone;

  @override
  State<_ExamplesPlayPage> createState() => _ExamplesPlayPageState();
}

class _ExamplesPlayPageState extends State<_ExamplesPlayPage> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ratio = widget.words.isNotEmpty
        ? ((_index + 1) / widget.words.length).clamp(0.0, 1.0)
        : 1.0;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${l10n.sessionExamplesTitle} · ${_index + 1} / ${widget.words.length}',
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 6,
                  backgroundColor: AppColors.card,
                  color: AppColors.accent,
                ),
              ),
            ),
            Expanded(
              child: SwipeableExampleReviewCarousel(
                words: widget.words,
                onPageChanged: (idx) => setState(() => _index = idx),
                onFinished: widget.onDone,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Günün kelimelerini sade, minimal 2 sütunlu satırlar halinde çizer.
class _MinimalWordsGrid extends StatelessWidget {
  const _MinimalWordsGrid({
    required this.words,
    required this.soundEnabled,
    required this.onSpeak,
  });

  final List<ContentWord> words;
  final bool soundEnabled;
  final void Function(ContentWord word) onSpeak;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < words.length; i += 2) {
      if (i > 0) {
        rows.add(
          Divider(
            height: 12,
            color: AppColors.divider.withValues(alpha: 0.45),
          ),
        );
      }
      final left = words[i];
      final right = i + 1 < words.length ? words[i + 1] : null;
      rows.add(
        Row(
          children: [
            Expanded(
              child: _MinimalWordItem(
                word: left,
                soundEnabled: soundEnabled,
                onTap: soundEnabled ? () => onSpeak(left) : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: right != null
                  ? _MinimalWordItem(
                      word: right,
                      soundEnabled: soundEnabled,
                      onTap: soundEnabled ? () => onSpeak(right) : null,
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      );
    }
    return Column(
      key: const Key('play_day_words_grid'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}

class _MinimalWordItem extends StatelessWidget {
  const _MinimalWordItem({
    required this.word,
    required this.soundEnabled,
    required this.onTap,
  });

  final ContentWord word;
  final bool soundEnabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            if (soundEnabled) ...[
              Icon(
                Icons.volume_up_outlined,
                size: 15,
                color: AppColors.accentLight.withValues(alpha: 0.85),
              ),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: word.en,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    TextSpan(
                      text: ' · ${word.tr}',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
