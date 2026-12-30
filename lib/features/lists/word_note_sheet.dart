import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/database_providers.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';

/// Herhangi bir kelime (öğrenilen sistem kelimesi veya kullanıcının kendi kelimesi)
/// için hızlı not ekleme / düzenleme / silme alt sayfasını açar.
Future<void> showWordNoteSheet(
  BuildContext context,
  WidgetRef ref, {
  required String wordId,
  required String wordEn,
  required String wordTr,
}) async {
  FocusManager.instance.primaryFocus?.unfocus();
  final currentNote = ref.read(effectiveWordNotesMapProvider)[wordId] ?? '';
  final saved = await showModalBottomSheet<String?>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _WordNoteSheet(
      wordId: wordId,
      wordEn: wordEn,
      wordTr: wordTr,
      initialNote: currentNote,
    ),
  );

  if (saved == null || !context.mounted) return;
  final l10n = AppLocalizations.of(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          saved.isEmpty
              ? l10n.wordNoteRemovedNotice
              : l10n.wordNoteSavedNotice,
        ),
        duration: const Duration(milliseconds: 1500),
      ),
    );
}

class _WordNoteSheet extends ConsumerStatefulWidget {
  const _WordNoteSheet({
    required this.wordId,
    required this.wordEn,
    required this.wordTr,
    required this.initialNote,
  });

  final String wordId;
  final String wordEn;
  final String wordTr;
  final String initialNote;

  @override
  ConsumerState<_WordNoteSheet> createState() => _WordNoteSheetState();
}

class _WordNoteSheetState extends ConsumerState<_WordNoteSheet> {
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.initialNote);
  bool _saving = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _save({bool clear = false}) async {
    if (_saving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _saving = true);

    final nextText = clear ? '' : _ctrl.text.trim();
    final userWordsRepo = ref.read(userWordsRepositoryProvider);
    final existingOwn = await userWordsRepo.getWordById(widget.wordId);

    if (existingOwn != null && !existingOwn.silindi) {
      await userWordsRepo.updateWord(
        wordId: existingOwn.id,
        en: existingOwn.en,
        tr: existingOwn.tr,
        ornekEn: existingOwn.ornekEn,
        notMetni: nextText,
        updateNote: true,
        listeId: existingOwn.listeId,
      );
    } else {
      await ref
          .read(settingsRepositoryProvider)
          .setSystemWordNote(widget.wordId, nextText);
    }

    if (mounted) {
      Navigator.of(context).pop(nextText);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final hasExisting = widget.initialNote.trim().isNotEmpty;

    return SafeArea(
      key: const Key('word_note_sheet'),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.sticky_note_2_outlined,
                  color: AppColors.accentLight,
                  size: 21,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.wordNoteSheetTitle(widget.wordEn),
                        style: const TextStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        widget.wordTr,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed:
                      _saving ? null : () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.close_rounded,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('word_note_sheet_input'),
              controller: _ctrl,
              autofocus: true,
              minLines: 2,
              maxLines: 4,
              maxLength: UserWordsRepository.maxNoteLength,
              buildCounter: (
                _, {
                required int currentLength,
                required bool isFocused,
                required int? maxLength,
              }) =>
                  null,
              decoration: InputDecoration(
                hintText: l10n.fieldNoteHint,
                filled: true,
                fillColor: AppColors.background,
                contentPadding: const EdgeInsets.all(14),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: AppColors.divider),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: AppColors.accent, width: 1.7),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                if (hasExisting) ...[
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: OutlinedButton(
                        key: const Key('word_note_sheet_remove_button'),
                        onPressed: _saving ? null : () => _save(clear: true),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.wrong,
                          side: BorderSide(color: AppColors.wrong),
                        ),
                        child: Text(l10n.actionRemove),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 50,
                    child: FilledButton(
                      key: const Key('word_note_sheet_save_button'),
                      onPressed: _saving ? null : () => _save(),
                      child: Text(l10n.actionSave),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
