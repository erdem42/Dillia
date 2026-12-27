import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/analytics/analytics_service.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/database/user_database.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';

/// Tam ekran "Yeni liste" veya "Liste adını değiştir" sayfası (sayfa 25).
class CreateListScreen extends ConsumerStatefulWidget {
  const CreateListScreen({
    super.key,
    this.editingListId,
    this.initialName,
  });

  final String? editingListId;
  final String? initialName;

  bool get isEditing => editingListId != null;

  @override
  ConsumerState<CreateListScreen> createState() => _CreateListScreenState();
}

class _CreateListScreenState extends ConsumerState<CreateListScreen> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialName ?? '');
  String? _errorText;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context);
    final config = ref.read(appConfigProvider);
    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      if (widget.isEditing) {
        await ref
            .read(userWordsRepositoryProvider)
            .renameList(widget.editingListId!, _controller.text);
        if (mounted) Navigator.of(context).pop<bool>(true);
      } else {
        final created = await ref
            .read(userWordsRepositoryProvider)
            .createList(_controller.text);
        unawaited(ref.read(analyticsServiceProvider).logCustomListCreated());
        if (mounted) Navigator.of(context).pop<UserListRow>(created);
      }
    } on WordValidationException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorText = switch (e.error) {
          WordValidationError.emptyListName => l10n.validationEmptyListName,
          WordValidationError.wordTooLong =>
            l10n.validationWordTooLong(config.kelimeMaxKarakter),
          _ => l10n.validationEmptyListName,
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final minWords = ref.watch(appConfigProvider).setCalismaMinKelime;

    return Scaffold(
      key: const Key('screen_create_list'),
      appBar: AppBar(
        leading: IconButton(
          key: const Key('create_list_close_button'),
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close),
        ),
        title: Text(
          widget.isEditing ? l10n.renameListTitle : l10n.newListDialogTitle,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.listNameHint,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('new_list_name_input'),
                controller: _controller,
                autofocus: true,
                onSubmitted: (_) => _submit(),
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
                    borderSide:
                        BorderSide(color: AppColors.accent, width: 1.5),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                        BorderSide(color: AppColors.accent, width: 2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.newListMinWordsNote(minWords),
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorText!,
                  style: TextStyle(
                    color: AppColors.wrong,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const Spacer(),
              FilledButton(
                key: const Key('new_list_create_button'),
                onPressed: _saving ? null : _submit,
                child: Text(
                  widget.isEditing ? l10n.actionSave : l10n.actionCreate,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
