import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/database/user_database.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import 'create_list_screen.dart';

/// Liste veya kelime silme onay alt sayfası.
Future<bool> showDeleteConfirmSheet(
  BuildContext context, {
  required String title,
  required String body,
  required Key confirmKey,
}) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: AppColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: AppColors.wrong.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.delete_outline,
                  color: AppColors.wrong,
                  size: 30,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 22),
            FilledButton(
              key: confirmKey,
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.wrong,
                foregroundColor: Colors.white,
                overlayColor: Colors.transparent,
                splashFactory: NoSplash.splashFactory,
              ),
              child: Text(l10n.actionDelete),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 52,
              child: OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  overlayColor: Colors.transparent,
                  splashFactory: NoSplash.splashFactory,
                  side: BorderSide(color: AppColors.divider),
                ),
                child: Text(l10n.actionCancel),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  return confirmed == true;
}

/// Liste kartındaki `⋮` menüsü: Liste adını değiştir / Listeyi sil.
/// Liste silindiyse `true` döner.
Future<bool> showListActionsSheet(
  BuildContext context,
  WidgetRef ref,
  UserListSummary summary,
) async {
  final l10n = AppLocalizations.of(context);
  final action = await showModalBottomSheet<String>(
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
              key: const Key('list_menu_rename_option'),
              leading: Icon(Icons.edit_outlined, color: AppColors.accentLight),
              title: Text(
                l10n.renameListTitle,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              onTap: () => Navigator.of(ctx).pop('rename'),
            ),
            ListTile(
              key: const Key('list_menu_delete_option'),
              leading: Icon(Icons.delete_outline, color: AppColors.wrong),
              title: Text(
                l10n.deleteListOption,
                style: TextStyle(
                  color: AppColors.wrong,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onTap: () => Navigator.of(ctx).pop('delete'),
            ),
          ],
        ),
      ),
    ),
  );

  if (!context.mounted || action == null) return false;

  if (action == 'rename') {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => CreateListScreen(
          editingListId: summary.list.id,
          initialName: summary.list.ad,
        ),
      ),
    );
    return false;
  }

  if (action == 'delete') {
    final confirmed = await showDeleteConfirmSheet(
      context,
      title: l10n.deleteListConfirmTitle,
      body: l10n.deleteListConfirmBody,
      confirmKey: const Key('confirm_delete_list_button'),
    );
    if (!confirmed) return false;
    await ref
        .read(userWordsRepositoryProvider)
        .softDeleteList(summary.list.id);
    return true;
  }

  return false;
}

/// Kelime düzenleme (İngilizce, Türkçe, örnek cümle ve liste değiştirme) alt sayfası.
Future<UserWordRow?> showEditWordSheet(
  BuildContext context,
  WidgetRef ref,
  UserWordRow word,
) {
  return showModalBottomSheet<UserWordRow>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _EditWordSheet(word: word),
  );
}

class _EditWordSheet extends ConsumerStatefulWidget {
  const _EditWordSheet({required this.word});

  final UserWordRow word;

  @override
  ConsumerState<_EditWordSheet> createState() => _EditWordSheetState();
}

class _EditWordSheetState extends ConsumerState<_EditWordSheet> {
  late final TextEditingController _enCtrl =
      TextEditingController(text: widget.word.en);
  late final TextEditingController _trCtrl =
      TextEditingController(text: widget.word.tr);
  late final TextEditingController _exampleCtrl =
      TextEditingController(text: widget.word.ornekEn ?? '');
  late final TextEditingController _noteCtrl =
      TextEditingController(text: widget.word.notMetni ?? '');
  late String? _selectedListId = widget.word.listeId;
  String? _errorText;
  bool _saving = false;

  @override
  void dispose() {
    _enCtrl.dispose();
    _trCtrl.dispose();
    _exampleCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context);
    final config = ref.read(appConfigProvider);
    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      final updated = await ref.read(userWordsRepositoryProvider).updateWord(
            wordId: widget.word.id,
            en: _enCtrl.text,
            tr: _trCtrl.text,
            ornekEn: _exampleCtrl.text,
            notMetni: _noteCtrl.text,
            updateNote: true,
            listeId: _selectedListId,
          );
      if (mounted) Navigator.of(context).pop<UserWordRow>(updated);
    } on WordValidationException catch (e) {
      if (!mounted) return;
      final dupText = e.duplicateWordText ?? _enCtrl.text.trim();
      setState(() {
        _saving = false;
        _errorText = switch (e.error) {
          WordValidationError.emptyWord => l10n.validationEmptyWord,
          WordValidationError.wordTooLong =>
            l10n.validationWordTooLong(config.kelimeMaxKarakter),
          WordValidationError.sentenceTooLong =>
            l10n.validationSentenceTooLong(config.cumleMaxKarakter),
          WordValidationError.noteTooLong =>
            l10n.validationNoteTooLong(UserWordsRepository.maxNoteLength),
          WordValidationError.emptyListName => l10n.validationEmptyListName,
          WordValidationError.duplicateWord =>
            (e.existingListName != null && e.existingListName!.isNotEmpty)
                ? l10n.validationDuplicateWord(dupText, e.existingListName!)
                : l10n.validationDuplicateWordSimple(dupText),
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final config = ref.watch(appConfigProvider);
    final lists = ref.watch(userListSummariesProvider).asData?.value ?? const [];
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.editWordTitle,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            if (lists.length > 1) ...[
              Text(
                l10n.targetListLabel,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in lists)
                    GestureDetector(
                      key: Key('edit_word_list_chip_${s.list.id}'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _selectedListId = s.list.id),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _selectedListId == s.list.id
                              ? AppColors.accent.withValues(alpha: 0.18)
                              : AppColors.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _selectedListId == s.list.id
                                ? AppColors.accent
                                : AppColors.divider,
                            width: _selectedListId == s.list.id ? 1.6 : 1,
                          ),
                        ),
                        child: Text(
                          s.list.ad,
                          style: TextStyle(
                            color: _selectedListId == s.list.id
                                ? AppColors.accentLight
                                : AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            _EditField(
              fieldKey: const Key('edit_word_en_input'),
              label: l10n.fieldEnglish,
              controller: _enCtrl,
              maxLength: config.kelimeMaxKarakter,
              autocorrect: false,
            ),
            const SizedBox(height: 12),
            _EditField(
              fieldKey: const Key('edit_word_tr_input'),
              label: l10n.fieldTurkish,
              controller: _trCtrl,
              maxLength: config.kelimeMaxKarakter,
            ),
            const SizedBox(height: 12),
            _EditField(
              fieldKey: const Key('edit_word_example_input'),
              label: l10n.fieldExampleOptional,
              controller: _exampleCtrl,
              maxLength: config.cumleMaxKarakter,
            ),
            const SizedBox(height: 12),
            _EditField(
              fieldKey: const Key('edit_word_note_input'),
              label: l10n.fieldNoteOptional,
              controller: _noteCtrl,
              maxLength: UserWordsRepository.maxNoteLength,
              maxLines: 2,
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorText!,
                style: TextStyle(
                  color: AppColors.wrong,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              key: const Key('edit_word_save_button'),
              onPressed: _saving ? null : _save,
              child: Text(l10n.actionSave),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditField extends StatelessWidget {
  const _EditField({
    required this.fieldKey,
    required this.label,
    required this.controller,
    required this.maxLength,
    this.maxLines = 1,
    this.autocorrect = true,
  });

  final Key fieldKey;
  final String label;
  final TextEditingController controller;
  final int maxLength;
  final int maxLines;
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
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: fieldKey,
          controller: controller,
          maxLength: maxLength,
          maxLines: maxLines,
          autocorrect: autocorrect,
          buildCounter: (
            _, {
            required int currentLength,
            required bool isFocused,
            required int? maxLength,
          }) =>
              null,
          style: TextStyle(color: AppColors.textPrimary, fontSize: 16),
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.background,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.divider),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.accent, width: 1.8),
            ),
          ),
        ),
      ],
    );
  }
}
