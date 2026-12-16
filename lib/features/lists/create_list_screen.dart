import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/database/user_database.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';

/// Tam ekran "Yeni liste" sayfası (çizim: ekran çizimleri MVP, sayfa 25).
class CreateListScreen extends ConsumerStatefulWidget {
  const CreateListScreen({super.key});

  @override
  ConsumerState<CreateListScreen> createState() => _CreateListScreenState();
}

class _CreateListScreenState extends ConsumerState<CreateListScreen> {
  final TextEditingController _controller = TextEditingController();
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
      final created = await ref
          .read(userWordsRepositoryProvider)
          .createList(_controller.text);
      ref.invalidate(userListSummariesProvider);
      if (mounted) Navigator.of(context).pop<UserListRow>(created);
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
          l10n.newListDialogTitle,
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
                style: const TextStyle(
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
                    borderSide:
                        const BorderSide(color: AppColors.accent, width: 1.5),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                        const BorderSide(color: AppColors.accent, width: 2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.newListMinWordsNote(minWords),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorText!,
                  style: const TextStyle(
                    color: AppColors.wrong,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const Spacer(),
              FilledButton(
                key: const Key('new_list_create_button'),
                onPressed: _saving ? null : _submit,
                child: Text(l10n.actionCreate),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
