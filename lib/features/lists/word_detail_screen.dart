import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/database_providers.dart';
import '../../core/database/user_database.dart';
import '../../core/error/app_failure.dart';
import '../../core/learning/word_state.dart';
import '../../core/media/local_media_service.dart';
import '../../core/platform/system_settings_launcher.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/dashed_rounded_box.dart';
import '../../l10n/app_localizations.dart';
import '../word_selection/pronunciation_player.dart';
import 'difficult_words_screen.dart';
import 'list_word_manage_sheets.dart';

final _userWordDetailProvider =
    StreamProvider.family<UserWordRow?, String>((ref, wordId) {
  return ref.watch(userWordsRepositoryProvider).watchWordById(wordId);
});

/// Kelime detayı ekranı (çizim: ekran çizimleri MVP, sayfa 27, P12).
/// - Üst kart: İngilizce, Türkçe, basamak hapı.
/// - Görsel kartı: galeri veya kameradan seçip küçülterek yerel klasöre kaydeder.
/// - Ses kartı: "Kendi sesim" (kısa kayıt, dinle, tekrar kaydet) ve
///   "Telefon sesi" (`flutter_tts` ile yerel dosyaya çevirir).
/// - Sonradan silinmiş dosya çökmez, dosyasız gibi davranır (spec bölüm 13, 19).
class WordDetailScreen extends ConsumerStatefulWidget {
  const WordDetailScreen({
    super.key,
    required this.word,
    required this.stage,
  });

  final UserWordRow word;
  final WordStage stage;

  @override
  ConsumerState<WordDetailScreen> createState() => _WordDetailScreenState();
}

class _WordDetailScreenState extends ConsumerState<WordDetailScreen> {
  String? _statusMessage;
  bool _statusIsError = false;
  bool _micPermissionDenied = false;

  Future<void> _showOneTimeLocalMediaNoticeIfNeeded() async {
    final settings = ref.read(settingsRepositoryProvider);
    final alreadyShown = await settings.isLocalMediaNoticeShown();
    if (alreadyShown || !mounted) return;
    await settings.markLocalMediaNoticeShown();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.localMediaNoSyncNotice)),
    );
  }

  Future<void> _pickImage(UserWordRow currentWord) async {
    final l10n = AppLocalizations.of(context);
    final fromCamera = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                key: const Key('image_source_gallery'),
                leading: Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.accentLight,
                ),
                title: Text(l10n.imageSourceGallery),
                onTap: () => Navigator.of(ctx).pop(false),
              ),
              ListTile(
                key: const Key('image_source_camera'),
                leading: Icon(
                  Icons.photo_camera_outlined,
                  color: AppColors.accentLight,
                ),
                title: Text(l10n.imageSourceCamera),
                onTap: () => Navigator.of(ctx).pop(true),
              ),
            ],
          ),
        ),
      ),
    );
    if (fromCamera == null || !mounted) return;

    try {
      final path = await ref.read(localMediaServiceProvider).pickAndSaveImage(
            wordId: currentWord.id,
            fromCamera: fromCamera,
          );
      if (path == null) return;

      await ref.read(userWordsRepositoryProvider).attachLocalImage(
            wordId: currentWord.id,
            localPath: path,
          );
      setState(() {
        _statusMessage = null;
        _statusIsError = false;
      });
      await _showOneTimeLocalMediaNoticeIfNeeded();
    } on AppFailure catch (f) {
      if (!mounted) return;
      setState(() {
        _statusIsError = true;
        _statusMessage = f.userMessage(l10n);
      });
    }
  }

  Future<void> _attachPhoneTtsAudio(UserWordRow currentWord) async {
    final l10n = AppLocalizations.of(context);
    try {
      final filePath =
          await ref.read(localMediaServiceProvider).synthesizeTtsToFile(
                wordId: currentWord.id,
                englishText: currentWord.en,
              );
      await ref.read(userWordsRepositoryProvider).attachLocalAudio(
            wordId: currentWord.id,
            localPath: filePath,
            sesTuru: 'tts',
          );
      await ref.read(pronunciationPlayerProvider).playFileOrSpeak(
            localFilePath: filePath,
            fallbackText: currentWord.en,
          );
      if (mounted) {
        setState(() {
          _statusMessage = null;
          _statusIsError = false;
          _micPermissionDenied = false;
        });
      }
      await _showOneTimeLocalMediaNoticeIfNeeded();
    } on AppFailure catch (f) {
      if (!mounted) return;
      setState(() {
        _statusIsError = true;
        _statusMessage = f.userMessage(l10n);
      });
    }
  }

  Future<void> _openVoiceRecorder(UserWordRow currentWord) async {
    final l10n = AppLocalizations.of(context);
    final hasPerm =
        await ref.read(localMediaServiceProvider).hasMicrophonePermission();
    if (!hasPerm) {
      if (!mounted) return;
      setState(() {
        _micPermissionDenied = true;
        _statusIsError = true;
        _statusMessage = l10n.errorRecordMicPermission;
      });
      return;
    }

    setState(() {
      _micPermissionDenied = false;
      _statusMessage = null;
    });

    if (!mounted) return;
    final savedPath = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _VoiceRecordSheet(word: currentWord),
    );

    if (savedPath == null || !mounted) return;
    await ref.read(userWordsRepositoryProvider).attachLocalAudio(
          wordId: currentWord.id,
          localPath: savedPath,
          sesTuru: 'kendi',
        );
    await _showOneTimeLocalMediaNoticeIfNeeded();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final currentWord =
        ref.watch(_userWordDetailProvider(widget.word.id)).asData?.value ??
            widget.word;
    final isDifficult = ref
        .watch(effectiveDifficultWordIdsProvider)
        .contains(currentWord.id);

    final hasValidImage =
        UserWordsRepository.hasValidLocalFile(currentWord.gorselYolu);
    final hasValidAudio =
        UserWordsRepository.hasValidLocalFile(currentWord.sesYolu) ||
            currentWord.sesTuru == 'tts';

    final stageLabel = switch (widget.stage) {
      WordStage.yeni => l10n.sessionStageNew,
      WordStage.pekisiyor => l10n.sessionStageReinforcing,
      WordStage.oturmus => l10n.sessionStageMastered,
    };

    return Scaffold(
      key: const Key('screen_word_detail'),
      appBar: AppBar(
        title: Text(
          l10n.wordDetailTitle,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            key: const Key('word_detail_difficult_button'),
            tooltip: isDifficult
                ? l10n.unmarkDifficultTooltip
                : l10n.markDifficultTooltip,
            icon: Icon(
              isDifficult
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_border_rounded,
              color: isDifficult
                  ? AppColors.reviewAccent
                  : AppColors.textSecondary,
            ),
            onPressed: () => toggleDifficultWordAction(
              context,
              ref,
              wordId: currentWord.id,
              wordEn: currentWord.en,
            ),
          ),
          IconButton(
            key: const Key('word_detail_edit_button'),
            tooltip: l10n.editWordTitle,
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              await showEditWordSheet(context, ref, currentWord);
            },
          ),
          IconButton(
            key: const Key('word_detail_delete_button'),
            tooltip: l10n.deleteWordOption,
            icon: Icon(Icons.delete_outline, color: AppColors.wrong),
            onPressed: () async {
              final deleted =
                  await confirmAndDeleteUserWord(context, ref, currentWord);
              if (deleted && context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          // Üst kelime kartı
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
              child: Column(
                children: [
                  Text(
                    currentWord.en,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    currentWord.tr,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                  if (currentWord.ornekEn != null &&
                      currentWord.ornekEn!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      currentWord.ornekEn!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                  if (currentWord.notMetni != null &&
                      currentWord.notMetni!.trim().isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      key: const Key('word_detail_note_card'),
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.sticky_note_2_outlined,
                            size: 17,
                            color: AppColors.accentLight,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              currentWord.notMetni!.trim(),
                              key: const Key('word_detail_note_text'),
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 13.5,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      stageLabel,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Görsel kartı
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.visualSectionTitle,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (hasValidImage)
                        TextButton.icon(
                          key: const Key('word_detail_remove_image'),
                          onPressed: () async {
                            await ref
                                .read(userWordsRepositoryProvider)
                                .clearLocalImage(currentWord.id);
                          },
                          icon: Icon(
                            Icons.close,
                            size: 16,
                            color: AppColors.wrong,
                          ),
                          label: Text(
                            l10n.actionRemove,
                            style: TextStyle(color: AppColors.wrong),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (hasValidImage) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.file(
                        File(currentWord.gorselYolu!),
                        key: const Key('word_detail_image_preview'),
                        height: 150,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  DashedRoundedBox(
                    borderColor: AppColors.accentLight.withValues(alpha: 0.7),
                    backgroundColor: AppColors.background,
                    radius: 14,
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const Key('word_detail_add_image'),
                        onTap: () => _pickImage(currentWord),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.photo_camera_outlined,
                                color: AppColors.accentLight,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                hasValidImage
                                    ? l10n.changeImageButton
                                    : l10n.addImageButton,
                                style: TextStyle(
                                  color: AppColors.accentLight,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Ses kartı (yan yana 2 kutu: Kendi sesim & Telefon sesi)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.audioSectionTitle,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (hasValidAudio && currentWord.sesTuru != null)
                        Container(
                          key: const Key('word_detail_audio_badge'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            currentWord.sesTuru == 'kendi'
                                ? l10n.myVoiceBadge
                                : l10n.phoneVoiceBadge,
                            style: TextStyle(
                              color: AppColors.accentLight,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (hasValidAudio) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const Key('word_detail_listen_attached_audio'),
                            onPressed: () => ref
                                .read(pronunciationPlayerProvider)
                                .playFileOrSpeak(
                                  localFilePath: currentWord.sesYolu,
                                  fallbackText: currentWord.en,
                                ),
                            icon: const Icon(Icons.play_arrow_outlined),
                            label: Text(l10n.flashcardListen),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          key: const Key('word_detail_remove_audio'),
                          onPressed: () async {
                            await ref
                                .read(userWordsRepositoryProvider)
                                .clearLocalAudio(currentWord.id);
                          },
                          icon: Icon(
                            Icons.delete_outline,
                            color: AppColors.wrong,
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _AudioOptionBox(
                          key: const Key('word_detail_record_audio'),
                          icon: Icons.mic_none,
                          title: l10n.myVoiceTitle,
                          subtitle: l10n.myVoiceSubtitle,
                          selected:
                              hasValidAudio && currentWord.sesTuru == 'kendi',
                          onTap: () => _openVoiceRecorder(currentWord),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _AudioOptionBox(
                          key: const Key('word_detail_tts_audio'),
                          icon: Icons.volume_up_outlined,
                          title: l10n.phoneVoiceTitle,
                          subtitle: l10n.phoneVoiceSubtitle,
                          selected:
                              hasValidAudio && currentWord.sesTuru == 'tts',
                          onTap: () => _attachPhoneTtsAudio(currentWord),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          if (_statusMessage != null) ...[
            const SizedBox(height: 14),
            Container(
              key: const Key('word_detail_error_banner'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _statusIsError ? AppColors.wrong : AppColors.accent,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _statusMessage!,
                      style: TextStyle(
                        color: _statusIsError
                            ? AppColors.wrong
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (_micPermissionDenied)
                    TextButton(
                      key: const Key('word_detail_mic_settings_button'),
                      onPressed: SystemSettingsLauncher.openAppSettings,
                      child: Text(l10n.actionGoToSettings),
                    ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),
          Text(
            l10n.wordDetailMediaHint,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _VoiceRecordSheet extends ConsumerStatefulWidget {
  const _VoiceRecordSheet({required this.word});

  final UserWordRow word;

  @override
  ConsumerState<_VoiceRecordSheet> createState() => _VoiceRecordSheetState();
}

class _VoiceRecordSheetState extends ConsumerState<_VoiceRecordSheet> {
  bool _recording = false;
  int _elapsedSeconds = 0;
  Timer? _timer;
  String? _recordedPath;
  String? _errorText;

  @override
  void dispose() {
    _timer?.cancel();
    if (_recording) {
      ref.read(localMediaServiceProvider).cancelVoiceRecording();
    }
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _elapsedSeconds = 0;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _recording) {
        setState(() => _elapsedSeconds++);
      }
    });
  }

  String get _timerLabel {
    final m = (_elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _toggleRecord() async {
    final l10n = AppLocalizations.of(context);
    final service = ref.read(localMediaServiceProvider);
    try {
      if (!_recording) {
        await ref.read(pronunciationPlayerProvider).stop();
        final target = await service.createRecordingTargetPath(widget.word.id);
        await service.startVoiceRecording(target);
        if (mounted) {
          setState(() {
            _recording = true;
            _recordedPath = null;
            _errorText = null;
          });
          _startTimer();
        }
      } else {
        _timer?.cancel();
        final saved = await service.stopVoiceRecording();
        if (mounted) {
          setState(() {
            _recording = false;
            _recordedPath = saved;
          });
        }
      }
    } on AppFailure catch (f) {
      _timer?.cancel();
      if (mounted) {
        setState(() {
          _recording = false;
          _errorText = f.kind == AppErrorKind.storageFull
              ? f.userMessage(l10n)
              : l10n.errorAudioRecordFailed;
        });
      }
    } on Object {
      _timer?.cancel();
      if (mounted) {
        setState(() {
          _recording = false;
          _errorText = l10n.errorAudioRecordFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      key: const Key('voice_record_sheet'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.recordDialogTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              widget.word.en,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.accentLight,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            if (_recording) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: AppColors.wrong,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _timerLabel,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            if (_errorText != null) ...[
              Text(
                _errorText!,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.wrong),
              ),
              const SizedBox(height: 12),
            ],
            if (_recordedPath == null)
              FilledButton.icon(
                key: const Key('voice_record_toggle_button'),
                style: _recording
                    ? FilledButton.styleFrom(
                        backgroundColor: AppColors.wrong,
                        foregroundColor: AppColors.onAccent,
                      )
                    : null,
                onPressed: _toggleRecord,
                icon: Icon(_recording ? Icons.stop : Icons.mic),
                label: Text(
                  _recording ? l10n.recordStopButton : l10n.recordStartButton,
                ),
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('voice_record_listen_button'),
                      onPressed: () => ref
                          .read(pronunciationPlayerProvider)
                          .playFileOrSpeak(
                            localFilePath: _recordedPath,
                            fallbackText: widget.word.en,
                            allowTtsFallback: false,
                          ),
                      icon: const Icon(Icons.volume_up_outlined),
                      label: Text(l10n.flashcardListen),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('voice_record_retry_button'),
                      onPressed: () => setState(() => _recordedPath = null),
                      icon: const Icon(Icons.refresh),
                      label: Text(l10n.recordRerecordButton),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('voice_record_save_button'),
                onPressed: () => Navigator.of(context).pop(_recordedPath),
                child: Text(l10n.recordSaveButton),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AudioOptionBox extends StatelessWidget {
  const _AudioOptionBox({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.selected = false,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? AppColors.accentLight : AppColors.divider,
          width: selected ? 1.8 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
          child: Column(
            children: [
              Icon(icon, color: AppColors.accentLight, size: 24),
              const SizedBox(height: 10),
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
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
