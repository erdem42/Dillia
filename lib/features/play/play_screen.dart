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
import '../word_selection/pronunciation_player.dart';
import 'zipla_kelime_game_screen.dart';

/// ISO tarih (`YYYY-MM-DD`) değerini çizimdeki gibi `Bugün`, `Dün` veya
/// `4 Aralık` biçiminde biçimlendirir (sayfa 2, 4, 31).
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

/// Oyunlar sekmesi ve Oyna ekranı (spec bölüm 5, 7, P13, çizim: sayfa 2 & 31).
///
/// - Alt navigasyon çubuğunda (`isTab: true`) "Oyunlar" başlığıyla tam sekme
///   olarak çalışır; ayrı sayfa olarak açıldığında (`isTab: false`) üst çubukla açılır.
/// - Tarih seçici (Bugün, Dün, `4 Aralık` gibi tarihler).
/// - O gün öğrenilen kelimeler (henüz kelime öğrenilmediyse başlangıç kelimeleriyle
///   hemen denenebilir).
/// - Kartların tamamı ve düğmeler tıklanabilirdir.
/// - Hiçbir oyun puan vermez, olay yazmaz, FSRS tekrar zamanını değiştirmez.
class PlayScreen extends ConsumerStatefulWidget {
  const PlayScreen({super.key, this.isTab = false});

  final bool isTab;

  @override
  ConsumerState<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends ConsumerState<PlayScreen> {
  static const String _allListWordsKey = '__all__';

  /// `null` = Sistem kelimeleri; doluysa seçilen kullanıcı listesinin `id`si.
  String? _selectedListId;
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
    final userLists =
        ref.watch(userListSummariesProvider).asData?.value ?? const [];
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
        final activeListSummary = _selectedListId == null
            ? null
            : userLists
                .where((s) => s.list.id == _selectedListId)
                .firstOrNull;
        final isSystemSelected = activeListSummary == null;

        final events = eventsAsync.asData?.value ?? const [];
        final today = LocalDay.fromDateTime(DateTime.now());

        late final List<ContentWord> dayWords;
        late final List<String> dayOptions;
        late final String activeDayKey;
        late final String wordsCardTitle;

        if (isSystemSelected) {
          // SADECE sistem kelimeleri ve sistem ilk_ogrenme_tamam olayları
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
          // SADECE seçilen kullanıcı listesine ait kendi kelimeleri (sistem kelimeleri karışmaz)
          final listWords = ownWordRows
              .where((r) => r.listeId == activeListSummary.list.id)
              .map(UserWordsRepository.toExerciseWord)
              .toList();
          final listMap = {for (final w in listWords) w.id: w};

          final byDay = <String, List<ContentWord>>{};
          for (final e in events) {
            if (e.kaynak != WordSource.kendi.value) continue;
            final wid = e.kelimeId;
            if (wid == null) continue;
            final w = listMap[wid];
            if (w == null) continue;
            final list = byDay.putIfAbsent(e.yerelGun, () => []);
            if (!list.any((x) => x.id == w.id)) list.add(w);
          }

          final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
          dayOptions = [_allListWordsKey, ...days];
          final chosen = _localSelectedDay;
          activeDayKey =
              (chosen != null && dayOptions.contains(chosen))
                  ? chosen
                  : _allListWordsKey;
          dayWords = activeDayKey == _allListWordsKey
              ? listWords
              : (byDay[activeDayKey] ?? const []);
          wordsCardTitle = activeDayKey == _allListWordsKey
              ? activeListSummary.list.ad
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

            // Kaynak / Liste seçici: Sistem kelimeleri + kullanıcının kendi listeleri ayrı ayrı
            SingleChildScrollView(
              key: const Key('play_source_selector'),
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _SourceSelectorTab(
                    key: const Key('play_source_system'),
                    icon: Icons.menu_book_outlined,
                    label: l10n.systemWordsTitle,
                    selected: isSystemSelected,
                    onTap: () {
                      setState(() {
                        _selectedListId = null;
                        _localSelectedDay = null;
                        _showAllDayWords = false;
                      });
                    },
                  ),
                  for (final summary in userLists) ...[
                    const SizedBox(width: 8),
                    _SourceSelectorTab(
                      key: Key('play_source_list_${summary.list.id}'),
                      icon: Icons.format_list_bulleted,
                      label: '${summary.list.ad} (${summary.totalWords})',
                      selected: activeListSummary?.list.id == summary.list.id,
                      onTap: () {
                        ref
                            .read(selectedPlayDayProvider.notifier)
                            .selectDay(null);
                        setState(() {
                          _selectedListId = summary.list.id;
                          _localSelectedDay = _allListWordsKey;
                          _showAllDayWords = false;
                        });
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Seçilen kaynağa özel tarih filtresi
            if (isSystemSelected || dayOptions.length > 1) ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final d in dayOptions) ...[
                      _DayPill(
                        label: d == _allListWordsKey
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
              const SizedBox(height: 16),
            ] else
              const SizedBox(height: 4),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            wordsCardTitle,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            l10n.systemWordsCount(dayWords.length),
                            style: TextStyle(
                              color: AppColors.accentLight,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (dayWords.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          l10n.noWordsYet,
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 14,
                          ),
                        ),
                      )
                    else
                      _DayWordsGrid(
                        words: _showAllDayWords || dayWords.length <= 6
                            ? dayWords
                            : dayWords.take(6).toList(),
                        soundEnabled: soundEnabled,
                        onSpeak: (word) => ref
                            .read(pronunciationPlayerProvider)
                            .playFileOrSpeak(
                              localFilePath: word.sesKelime.isNotEmpty
                                  ? word.sesKelime
                                  : null,
                              fallbackText: word.en,
                            ),
                      ),
                    if (dayWords.length > 6) ...[
                      const SizedBox(height: 10),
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
                            size: 18,
                            color: AppColors.accentLight,
                          ),
                          label: Text(
                            _showAllDayWords
                                ? l10n.playShowFewerWords
                                : l10n.playShowAllWords(dayWords.length),
                            style: TextStyle(
                              color: AppColors.accentLight,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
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
            _GameCard(
              key: const Key('play_game_matching'),
              icon: Icons.compare_arrows,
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
              filled: canPlayPairGames && !_completedGames.contains('matching'),
              onTap: canPlayPairGames ? openMatching : null,
            ),
            const SizedBox(height: 10),
            _GameCard(
              key: const Key('play_game_speak'),
              icon: Icons.mic_none,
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
              filled: speechReady &&
                  canPlaySingleWordGames &&
                  !_completedGames.contains('speak'),
              onTap: speechReady && canPlaySingleWordGames ? openSpeak : null,
            ),
            const SizedBox(height: 10),
            _GameCard(
              key: const Key('play_game_examples'),
              icon: Icons.notes,
              title: l10n.sessionExamplesTitle,
              subtitle: !canPlaySingleWordGames
                  ? l10n.noWordsYet
                  : (_completedGames.contains('examples')
                      ? l10n.playDoneBadge
                      : l10n.playExamplesSubtitle),
              isCompleted:
                  canPlaySingleWordGames && _completedGames.contains('examples'),
              buttonLabel: _completedGames.contains('examples')
                  ? l10n.playAgainButton
                  : l10n.actionStart,
              filled: false,
              onTap: canPlaySingleWordGames ? openExamples : null,
            ),
            const SizedBox(height: 10),
            _GameCard(
              key: const Key('play_game_zipla'),
              icon: Icons.sports_esports_outlined,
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
              filled: canPlayPairGames && !_completedGames.contains('zipla'),
              onTap: canPlayPairGames ? openZipla : null,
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

final _learnedEventsProvider = FutureProvider((ref) async {
  final events = await ref.watch(reviewRepositoryProvider).getAllEvents();
  return events
      .where((e) => e.tur == ReviewEventType.ilkOgrenmeTamam.value)
      .toList();
});

final _activeOwnWordRowsProvider = FutureProvider((ref) async {
  return ref.watch(userWordsRepositoryProvider).getAllActiveWords();
});

class _SourceSelectorTab extends StatelessWidget {
  const _SourceSelectorTab({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.accent.withValues(alpha: 0.18)
              : AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.accent : AppColors.divider,
            width: selected ? 1.7 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected ? AppColors.accentLight : AppColors.textSecondary,
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                color: selected ? AppColors.accentLight : AppColors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
          ],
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
    required this.isCompleted,
    required this.buttonLabel,
    required this.filled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool isCompleted;
  final String buttonLabel;
  final bool filled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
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
                child: Icon(
                  icon,
                  color: onTap != null
                      ? AppColors.accentLight
                      : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: onTap != null
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: isCompleted
                            ? AppColors.correct
                            : AppColors.textSecondary,
                        fontSize: 13,
                        fontWeight:
                            isCompleted ? FontWeight.w600 : FontWeight.w400,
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
                    padding: const EdgeInsets.symmetric(horizontal: 16),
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
                    padding: const EdgeInsets.symmetric(horizontal: 16),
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
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${l10n.playSpeakTitle} · ${_index + 1} / ${widget.words.length}',
        ),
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
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.sessionExamplesTitle)),
      body: ListView.separated(
        padding: const EdgeInsets.all(20),
        itemCount: words.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index == words.length) {
            return FilledButton(
              onPressed: onDone,
              child: Text(l10n.sessionSummaryFinish),
            );
          }
          final w = words[index];
          final hasExample =
              w.ornekEn != null && w.ornekEn!.trim().isNotEmpty;
          final sentence = hasExample ? w.ornekEn! : w.en;
          final meaning =
              (w.ornekTr != null && w.ornekTr!.trim().isNotEmpty)
                  ? w.ornekTr!
                  : w.tr;
          void playAudio() {
            ref.read(pronunciationPlayerProvider).playFileOrSpeak(
                  localFilePath:
                      !hasExample && w.sesKelime.isNotEmpty ? w.sesKelime : null,
                  fallbackText: sentence,
                );
          }

          return Card(
            child: ListTile(
              onTap: playAudio,
              title: Text(
                sentence,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(meaning),
              trailing: IconButton(
                icon: Icon(
                  Icons.volume_up_outlined,
                  color: AppColors.accentLight,
                ),
                onPressed: playAudio,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Günün kelimelerini dağınık balonlar yerine eşit genişlikli, hizalı 2 sütunlu
/// mini kelime kartları halinde çizer (İngilizce + Türkçe + ses ikonu).
class _DayWordsGrid extends StatelessWidget {
  const _DayWordsGrid({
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
        rows.add(const SizedBox(height: 8));
      }
      final left = words[i];
      final right = i + 1 < words.length ? words[i + 1] : null;
      rows.add(
        Row(
          children: [
            Expanded(
              child: _DayWordTile(
                word: left,
                soundEnabled: soundEnabled,
                onTap: soundEnabled ? () => onSpeak(left) : null,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: right != null
                  ? _DayWordTile(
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

class _DayWordTile extends StatelessWidget {
  const _DayWordTile({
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
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.divider),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    word.en,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    word.tr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            if (soundEnabled) ...[
              const SizedBox(width: 6),
              Icon(
                Icons.volume_up_outlined,
                size: 17,
                color: AppColors.accentLight,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
