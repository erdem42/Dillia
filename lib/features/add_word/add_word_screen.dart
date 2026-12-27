import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/analytics/analytics_service.dart';
import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/entitlements/entitlements_provider.dart';
import '../../core/error/app_failure.dart';
import '../../core/media/local_media_service.dart';
import '../../core/navigation/navigation_providers.dart';
import '../../core/platform/system_settings_launcher.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/dashed_rounded_box.dart';
import '../../core/widgets/screen_title.dart';
import '../../l10n/app_localizations.dart';
import '../lists/create_list_screen.dart';
import '../monetization/monetization_navigation.dart';
import '../word_selection/pronunciation_player.dart';

/// Kelime ekle sekmesi:
/// - Eklenecek liste seçici
/// - İngilizce, Türkçe, Örnek cümle (isteğe bağlı)
/// - Aynı sayfada doğrudan Görsel (galeri/kamera) ve Ses (Kendi sesim / Telefon sesi) ekleme
/// - Tam genişlikte "Ekle" düğmesi
class AddWordScreen extends ConsumerStatefulWidget {
  const AddWordScreen({super.key});

  @override
  ConsumerState<AddWordScreen> createState() => _AddWordScreenState();
}

class _AddWordScreenState extends ConsumerState<AddWordScreen> {
  final _scrollCtrl = ScrollController();
  final _enCtrl = TextEditingController();
  final _trCtrl = TextEditingController();
  final _exampleCtrl = TextEditingController();
  String? _selectedListId;
  String? _draftImagePath;
  String? _draftAudioPath;
  String? _draftAudioType; // 'kendi' veya 'tts'
  bool _showAdvancedMedia = false;
  bool _micPermissionDenied = false;
  String? _feedback;
  bool _isError = false;

  String get _draftKey => 'draft_${DateTime.now().millisecondsSinceEpoch}';

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _enCtrl.dispose();
    _trCtrl.dispose();
    _exampleCtrl.dispose();
    super.dispose();
  }

  Future<void> _showOneTimeLocalMediaNoticeIfNeeded() async {
    final settings = ref.read(settingsRepositoryProvider);
    final alreadyShown = await settings.isLocalMediaNoticeShown();
    if (alreadyShown || !mounted) return;
    await settings.markLocalMediaNoticeShown();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _isError = false;
      _feedback = l10n.localMediaNoSyncNotice;
    });
  }

  Future<void> _pickDraftImage() async {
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
                key: const Key('add_word_image_gallery'),
                leading: Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.accentLight,
                ),
                title: Text(l10n.imageSourceGallery),
                onTap: () => Navigator.of(ctx).pop(false),
              ),
              ListTile(
                key: const Key('add_word_image_camera'),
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
            wordId: _draftKey,
            fromCamera: fromCamera,
          );
      if (path == null || !mounted) return;
      setState(() {
        _draftImagePath = path;
        _isError = false;
        _feedback = null;
      });
      await _showOneTimeLocalMediaNoticeIfNeeded();
    } on AppFailure catch (f) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _feedback = f.userMessage(l10n);
      });
    }
  }

  Future<void> _attachDraftTtsAudio() async {
    final l10n = AppLocalizations.of(context);
    final cleanEn = _enCtrl.text.trim();
    if (cleanEn.isEmpty) {
      setState(() {
        _isError = true;
        _feedback = l10n.addWordEnterEnglishFirstForAudio;
      });
      return;
    }

    try {
      final filePath =
          await ref.read(localMediaServiceProvider).synthesizeTtsToFile(
                wordId: _draftKey,
                englishText: cleanEn,
              );
      await ref.read(pronunciationPlayerProvider).playFileOrSpeak(
            localFilePath: filePath,
            fallbackText: cleanEn,
          );
      if (!mounted) return;
      setState(() {
        _draftAudioPath = filePath;
        _draftAudioType = 'tts';
        _micPermissionDenied = false;
        _isError = false;
        _feedback = null;
      });
      await _showOneTimeLocalMediaNoticeIfNeeded();
    } on AppFailure catch (f) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _feedback = f.userMessage(l10n);
      });
    }
  }

  Future<void> _openDraftVoiceRecorder() async {
    final l10n = AppLocalizations.of(context);
    final hasPerm =
        await ref.read(localMediaServiceProvider).hasMicrophonePermission();
    if (!hasPerm) {
      if (!mounted) return;
      setState(() {
        _micPermissionDenied = true;
        _isError = true;
        _feedback = l10n.errorRecordMicPermission;
      });
      return;
    }

    setState(() {
      _micPermissionDenied = false;
      _feedback = null;
    });

    if (!mounted) return;
    final savedPath = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.card,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _DraftVoiceRecordSheet(
        englishWord: _enCtrl.text.trim(),
        draftId: _draftKey,
      ),
    );

    if (savedPath == null || !mounted) return;
    setState(() {
      _draftAudioPath = savedPath;
      _draftAudioType = 'kendi';
      _isError = false;
      _feedback = null;
    });
    await _showOneTimeLocalMediaNoticeIfNeeded();
  }

  Future<void> _openListPicker(List<UserListSummary> lists) async {
    final l10n = AppLocalizations.of(context);
    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.targetListLabel,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              if (lists.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    l10n.noListsYetHint,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              else
                for (final s in lists)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      s.list.ad,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: s.list.id == _selectedListId
                        ? Icon(Icons.check, color: AppColors.accentLight)
                        : null,
                    onTap: () => Navigator.of(ctx).pop(s.list.id),
                  ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop('__new__'),
                child: Text(l10n.newListPlusButton),
              ),
            ],
          ),
        ),
      ),
    );

    if (!mounted || chosen == null) return;
    if (chosen == '__new__') {
      await _createNewList();
    } else {
      ref.read(preselectedAddWordListIdProvider.notifier).selectList(null);
      setState(() => _selectedListId = chosen);
    }
  }

  Future<void> _createNewList() async {
    final created = await Navigator.of(context).push<dynamic>(
      MaterialPageRoute<dynamic>(
        builder: (_) => const CreateListScreen(),
      ),
    );
    if (created != null && mounted) {
      ref.read(preselectedAddWordListIdProvider.notifier).selectList(null);
      setState(() => _selectedListId = created.id as String);
    }
  }

  Future<void> _submit(List<UserListSummary> lists) async {
    final l10n = AppLocalizations.of(context);
    final preselectedId = ref.read(preselectedAddWordListIdProvider);
    final candidateId = preselectedId ?? _selectedListId;
    String? effectiveListId =
        lists.any((l) => l.list.id == candidateId)
            ? candidateId
            : (lists.isNotEmpty ? lists.first.list.id : null);

    try {
      if (effectiveListId == null &&
          _enCtrl.text.trim().isNotEmpty &&
          _trCtrl.text.trim().isNotEmpty) {
        final defaultList = await ref
            .read(userWordsRepositoryProvider)
            .createList(l10n.defaultUserListName);
        effectiveListId = defaultList.id;
        _selectedListId = defaultList.id;
      }

      final hasImage = _draftImagePath != null && _draftImagePath!.isNotEmpty;
      final hasAudio = _draftAudioPath != null && _draftAudioPath!.isNotEmpty;
      await ref.read(userWordsRepositoryProvider).addWord(
            listeId: effectiveListId,
            en: _enCtrl.text,
            tr: _trCtrl.text,
            ornekEn: _exampleCtrl.text.trim().isEmpty
                ? null
                : _exampleCtrl.text.trim(),
            gorselYolu: _draftImagePath,
            sesYolu: _draftAudioPath,
            sesTuru: _draftAudioType,
          );
      unawaited(
        ref.read(analyticsServiceProvider).logCustomWordAdded(
              hasImage: hasImage,
              hasAudio: hasAudio,
            ),
      );
      _enCtrl.clear();
      _trCtrl.clear();
      _exampleCtrl.clear();
      FocusManager.instance.primaryFocus?.unfocus();
      if (mounted) {
        setState(() {
          _draftImagePath = null;
          _draftAudioPath = null;
          _draftAudioType = null;
          _showAdvancedMedia = false;
          _micPermissionDenied = false;
          _isError = false;
          _feedback = l10n.wordAddedSuccess;
        });
      }
    } on WordValidationException catch (e) {
      final config = ref.read(appConfigProvider);
      final msg = switch (e.error) {
        WordValidationError.emptyWord => l10n.validationEmptyWord,
        WordValidationError.wordTooLong =>
          l10n.validationWordTooLong(config.kelimeMaxKarakter),
        WordValidationError.sentenceTooLong =>
          l10n.validationSentenceTooLong(config.cumleMaxKarakter),
        WordValidationError.emptyListName => l10n.validationEmptyListName,
      };
      if (mounted) {
        setState(() {
          _isError = true;
          _feedback = msg;
        });
      }
    }
  }

  Future<void> _handlePhotoExtractionTap() async {
    final l10n = AppLocalizations.of(context);
    final entitlements = ref.read(entitlementsProvider);
    if (!entitlements.photoExtraction) {
      final unlocked = await openPaywall(
        context,
        lockedFeatureName: l10n.featurePhotoExtraction,
      );
      if (!unlocked || !mounted) return;
    }
    if (!mounted) return;
    setState(() {
      _isError = false;
      _feedback = l10n.photoExtractionReadyNotice;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final config = ref.watch(appConfigProvider);
    final monetizationEnabled = ref.watch(monetizationEnabledProvider);
    final entitlements = ref.watch(entitlementsProvider);
    final lists = ref.watch(userListSummariesProvider).asData?.value ?? const [];
    final preselectedId = ref.watch(preselectedAddWordListIdProvider);
    final effectiveSelectedId = preselectedId ?? _selectedListId;

    final selectedList =
        lists.where((l) => l.list.id == effectiveSelectedId).firstOrNull ??
            lists.firstOrNull;
    final hasDraftImage = UserWordsRepository.hasValidLocalFile(_draftImagePath);
    final hasDraftAudio = _draftAudioType != null;

    return SafeArea(
      key: const Key('screen_add_word'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ScreenTitle(l10n.addWordTitle),
            const SizedBox(height: 18),
            Expanded(
              child: SingleChildScrollView(
                controller: _scrollCtrl,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                  // Eklenecek liste kartı
                  Material(
                    color: AppColors.card,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: AppColors.divider),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: const Key('add_word_list_picker'),
                      onTap: () => _openListPicker(lists),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.targetListLabel,
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    selectedList?.list.ad ??
                                        l10n.selectListPlaceholder,
                                    style: TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.keyboard_arrow_down,
                              color: AppColors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _LabeledInput(
                    fieldKey: const Key('add_word_en_input'),
                    label: l10n.fieldEnglish,
                    controller: _enCtrl,
                    maxLength: config.kelimeMaxKarakter,
                    autocorrect: false,
                  ),
                  const SizedBox(height: 16),
                  _LabeledInput(
                    fieldKey: const Key('add_word_tr_input'),
                    label: l10n.fieldTurkish,
                    controller: _trCtrl,
                    maxLength: config.kelimeMaxKarakter,
                  ),
                  const SizedBox(height: 16),
                  _LabeledInput(
                    fieldKey: const Key('add_word_example_input'),
                    label: l10n.fieldExampleOptional,
                    controller: _exampleCtrl,
                    maxLength: config.cumleMaxKarakter,
                  ),
                  const SizedBox(height: 18),

                  // "Gelişmiş" ve "Fotoğraftan kelime çıkar" düğmeleri
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      OutlinedButton.icon(
                        key: const Key('add_word_advanced_toggle'),
                        onPressed: () {
                          final opening = !_showAdvancedMedia;
                          setState(() => _showAdvancedMedia = opening);
                          if (opening) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (!_scrollCtrl.hasClients) return;
                              _scrollCtrl.animateTo(
                                _scrollCtrl.position.maxScrollExtent,
                                duration: const Duration(milliseconds: 240),
                                curve: Curves.easeOutCubic,
                              );
                            });
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          overlayColor: Colors.transparent,
                          splashFactory: NoSplash.splashFactory,
                          foregroundColor: (_showAdvancedMedia ||
                                  hasDraftImage ||
                                  hasDraftAudio)
                              ? AppColors.accentLight
                              : AppColors.textSecondary,
                          side: BorderSide(
                            color: (_showAdvancedMedia ||
                                    hasDraftImage ||
                                    hasDraftAudio)
                                ? AppColors.accent
                                : AppColors.divider,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: Icon(
                          _showAdvancedMedia
                              ? Icons.expand_less_rounded
                              : Icons.tune_rounded,
                          size: 18,
                        ),
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(l10n.addWordAdvancedButton),
                            if (hasDraftImage || hasDraftAudio) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      AppColors.accent.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  l10n.addWordAdvancedAttachedBadge,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.accentLight,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (monetizationEnabled)
                        OutlinedButton.icon(
                          key: const Key('add_word_photo_extraction_button'),
                          onPressed: _handlePhotoExtractionTap,
                          style: OutlinedButton.styleFrom(
                            overlayColor: Colors.transparent,
                            splashFactory: NoSplash.splashFactory,
                            foregroundColor: entitlements.photoExtraction
                                ? AppColors.accentLight
                                : AppColors.textSecondary,
                            side: BorderSide(
                              color: entitlements.photoExtraction
                                  ? AppColors.accent
                                  : AppColors.divider,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: Icon(
                            entitlements.photoExtraction
                                ? Icons.document_scanner_outlined
                                : Icons.lock_outline_rounded,
                            size: 18,
                          ),
                          label: Text(l10n.photoExtractionButton),
                        ),
                    ],
                  ),

                  if (_showAdvancedMedia) ...[
                    const SizedBox(height: 12),
                    Text(
                      l10n.addWordOptionalMediaTitle,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (hasDraftImage) ...[
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.file(
                                  File(_draftImagePath!),
                                  height: 136,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) => SizedBox(
                                    height: 96,
                                    child: Center(
                                      child: Icon(
                                        Icons.image_outlined,
                                        size: 42,
                                        color: AppColors.accentLight,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  TextButton.icon(
                                    key: const Key('add_word_image_button'),
                                    onPressed: _pickDraftImage,
                                    icon: const Icon(
                                      Icons.photo_camera_outlined,
                                      size: 18,
                                    ),
                                    label: Text(l10n.changeImageButton),
                                  ),
                                  const SizedBox(width: 8),
                                  TextButton.icon(
                                    key: const Key(
                                      'add_word_remove_image_button',
                                    ),
                                    onPressed: () =>
                                        setState(() => _draftImagePath = null),
                                    icon: Icon(
                                      Icons.close,
                                      size: 18,
                                      color: AppColors.wrong,
                                    ),
                                    label: Text(
                                      l10n.actionRemove,
                                      style: TextStyle(color: AppColors.wrong),
                                    ),
                                  ),
                                ],
                              ),
                            ] else
                              DashedRoundedBox(
                                radius: 14,
                                borderColor:
                                    AppColors.accent.withValues(alpha: 0.65),
                                backgroundColor: AppColors.background,
                                child: GestureDetector(
                                  key: const Key('add_word_image_button'),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: _pickDraftImage,
                                  child: SizedBox(
                                    height: 52,
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.photo_camera_outlined,
                                          size: 20,
                                          color: AppColors.accentLight,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          l10n.addImageButton,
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
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _DraftAudioOptionTile(
                                    key: const Key(
                                      'add_word_record_voice_button',
                                    ),
                                    icon: Icons.mic_none,
                                    title: l10n.myVoiceTitle,
                                    subtitle: l10n.myVoiceSubtitle,
                                    selected: _draftAudioType == 'kendi',
                                    onTap: _openDraftVoiceRecorder,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _DraftAudioOptionTile(
                                    key: const Key('add_word_tts_voice_button'),
                                    icon: Icons.volume_up_outlined,
                                    title: l10n.phoneVoiceTitle,
                                    subtitle: l10n.phoneVoiceSubtitle,
                                    selected: _draftAudioType == 'tts',
                                    onTap: _attachDraftTtsAudio,
                                  ),
                                ),
                              ],
                            ),
                            if (hasDraftAudio) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      key: const Key(
                                        'add_word_listen_audio_button',
                                      ),
                                      onPressed: () => ref
                                          .read(pronunciationPlayerProvider)
                                          .playFileOrSpeak(
                                            localFilePath: _draftAudioPath,
                                            fallbackText: _enCtrl.text.trim(),
                                            allowTtsFallback:
                                                _draftAudioType == 'tts',
                                          ),
                                      icon: const Icon(
                                        Icons.play_arrow_outlined,
                                        size: 20,
                                      ),
                                      label: Text(l10n.flashcardListen),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    key: const Key(
                                      'add_word_remove_audio_button',
                                    ),
                                    onPressed: () => setState(() {
                                      _draftAudioPath = null;
                                      _draftAudioType = null;
                                    }),
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: AppColors.wrong,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (_micPermissionDenied) ...[
                              const SizedBox(height: 8),
                              OutlinedButton(
                                key: const Key('add_word_mic_settings_button'),
                                onPressed:
                                    SystemSettingsLauncher.openAppSettings,
                                child: Text(l10n.actionGoToSettings),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (_feedback != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _feedback!,
                      key: const Key('add_word_feedback'),
                      style: TextStyle(
                        color: _isError ? AppColors.wrong : AppColors.correct,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('add_word_submit_button'),
              onPressed: () => _submit(lists),
              style: FilledButton.styleFrom(
                overlayColor: Colors.transparent,
                splashFactory: NoSplash.splashFactory,
                minimumSize: const Size.fromHeight(56),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: Text(l10n.actionAdd),
            ),
          ],
        ),
      ),
    );
  }
}

class _DraftAudioOptionTile extends StatelessWidget {
  const _DraftAudioOptionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.accentLight : AppColors.divider,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, color: AppColors.accentLight, size: 22),
            const SizedBox(height: 6),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DraftVoiceRecordSheet extends ConsumerStatefulWidget {
  const _DraftVoiceRecordSheet({
    required this.englishWord,
    required this.draftId,
  });

  final String englishWord;
  final String draftId;

  @override
  ConsumerState<_DraftVoiceRecordSheet> createState() =>
      _DraftVoiceRecordSheetState();
}

class _DraftVoiceRecordSheetState
    extends ConsumerState<_DraftVoiceRecordSheet> {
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
    final media = ref.read(localMediaServiceProvider);
    try {
      if (!_recording) {
        await ref.read(pronunciationPlayerProvider).stop();
        final target = await media.createRecordingTargetPath(widget.draftId);
        await media.startVoiceRecording(target);
        if (mounted) {
          setState(() {
            _recording = true;
            _errorText = null;
          });
          _startTimer();
        }
      } else {
        _timer?.cancel();
        final out = await media.stopVoiceRecording();
        if (mounted) {
          setState(() {
            _recording = false;
            _recordedPath = out;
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
            if (widget.englishWord.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                widget.englishWord,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.accentLight,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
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
                key: const Key('draft_voice_record_toggle_button'),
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
                      key: const Key('draft_voice_record_listen_button'),
                      onPressed: () => ref
                          .read(pronunciationPlayerProvider)
                          .playFileOrSpeak(
                            localFilePath: _recordedPath,
                            fallbackText: widget.englishWord,
                            allowTtsFallback: false,
                          ),
                      icon: const Icon(Icons.volume_up_outlined),
                      label: Text(l10n.flashcardListen),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('draft_voice_record_retry_button'),
                      onPressed: () => setState(() => _recordedPath = null),
                      icon: const Icon(Icons.refresh),
                      label: Text(l10n.recordRerecordButton),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('draft_voice_record_save_button'),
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

class _LabeledInput extends StatelessWidget {
  const _LabeledInput({
    required this.fieldKey,
    required this.label,
    required this.controller,
    required this.maxLength,
    this.autocorrect = true,
  });

  final Key fieldKey;
  final String label;
  final TextEditingController controller;
  final int maxLength;
  final bool autocorrect;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: fieldKey,
          controller: controller,
          maxLength: maxLength,
          autocorrect: autocorrect,
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          buildCounter: (
            _, {
            required int currentLength,
            required bool isFocused,
            required int? maxLength,
          }) =>
              null,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.card,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: AppColors.divider),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: AppColors.accent, width: 1.8),
            ),
          ),
        ),
      ],
    );
  }
}
