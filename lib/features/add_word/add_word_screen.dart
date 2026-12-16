import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/screen_title.dart';
import '../../l10n/app_localizations.dart';

/// Kelime ekle sekmesi (çizim: ekran çizimleri MVP, sayfa 3).
///
/// - En üstte büyük "Kelime ekle" başlığı.
/// - Altında "Eklenecek liste" iki satırlı kartı (sağda aşağı ok).
/// - Dışarıdan üst etiketli, yuvarlatılmış 3 yazı alanı:
///   İngilizce, Türkçe, Örnek cümle (isteğe bağlı).
/// - Altında bilgilendirme notu ve en altta tam genişlikte turkuaz "Ekle" düğmesi.
class AddWordScreen extends ConsumerStatefulWidget {
  const AddWordScreen({super.key});

  @override
  ConsumerState<AddWordScreen> createState() => _AddWordScreenState();
}

class _AddWordScreenState extends ConsumerState<AddWordScreen> {
  final _enCtrl = TextEditingController();
  final _trCtrl = TextEditingController();
  final _exampleCtrl = TextEditingController();
  String? _selectedListId;
  String? _feedback;
  bool _isError = false;

  @override
  void dispose() {
    _enCtrl.dispose();
    _trCtrl.dispose();
    _exampleCtrl.dispose();
    super.dispose();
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
                    style: const TextStyle(color: AppColors.textSecondary),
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
                        ? const Icon(Icons.check, color: AppColors.accentLight)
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
      setState(() => _selectedListId = chosen);
    }
  }

  Future<void> _createNewList() async {
    final l10n = AppLocalizations.of(context);
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        title: Text(l10n.newListDialogTitle),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(hintText: l10n.listNameHint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: Text(l10n.actionCreate),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    final created = await ref.read(userWordsRepositoryProvider).createList(name);
    ref.invalidate(userListSummariesProvider);
    if (mounted) setState(() => _selectedListId = created.id);
  }

  Future<void> _submit(List<UserListSummary> lists) async {
    final l10n = AppLocalizations.of(context);
    final effectiveListId = lists.any((l) => l.list.id == _selectedListId)
        ? _selectedListId
        : (lists.isNotEmpty ? lists.first.list.id : null);

    try {
      await ref.read(userWordsRepositoryProvider).addWord(
            listeId: effectiveListId,
            en: _enCtrl.text,
            tr: _trCtrl.text,
            ornekEn: _exampleCtrl.text.trim().isEmpty
                ? null
                : _exampleCtrl.text.trim(),
          );
      _enCtrl.clear();
      _trCtrl.clear();
      _exampleCtrl.clear();
      ref
        ..invalidate(userListSummariesProvider)
        ..invalidate(homeDashboardStatsProvider);
      if (mounted) {
        setState(() {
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final config = ref.watch(appConfigProvider);
    final lists = ref.watch(userListSummariesProvider).asData?.value ?? const [];

    final selectedList =
        lists.where((l) => l.list.id == _selectedListId).firstOrNull ??
            lists.firstOrNull;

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
              child: ListView(
                children: [
                  // Eklenecek liste kartı (çizim sayfa 3)
                  Material(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(16),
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
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    selectedList?.list.ad ??
                                        l10n.selectListPlaceholder,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.keyboard_arrow_down,
                              color: AppColors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _LabeledInput(
                    fieldKey: const Key('add_word_en_input'),
                    label: l10n.fieldEnglish,
                    controller: _enCtrl,
                    maxLength: config.kelimeMaxKarakter,
                    autocorrect: false,
                  ),
                  const SizedBox(height: 18),
                  _LabeledInput(
                    fieldKey: const Key('add_word_tr_input'),
                    label: l10n.fieldTurkish,
                    controller: _trCtrl,
                    maxLength: config.kelimeMaxKarakter,
                  ),
                  const SizedBox(height: 18),
                  _LabeledInput(
                    fieldKey: const Key('add_word_example_input'),
                    label: l10n.fieldExampleOptional,
                    controller: _exampleCtrl,
                    maxLength: config.cumleMaxKarakter,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.addWordMediaHint,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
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
                ],
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('add_word_submit_button'),
              onPressed: () => _submit(lists),
              style: FilledButton.styleFrom(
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
          style: const TextStyle(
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
          buildCounter: (
            _, {
            required int currentLength,
            required bool isFocused,
            required int? maxLength,
          }) =>
              null,
          style: const TextStyle(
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
              borderSide: const BorderSide(color: AppColors.divider),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.accent, width: 1.8),
            ),
          ),
        ),
      ],
    );
  }
}
