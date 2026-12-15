import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config_provider.dart';
import '../../core/database/database_providers.dart';
import '../../core/repositories/user_words_repository.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/screen_title.dart';
import '../../l10n/app_localizations.dart';

/// Kelime ekle sekmesi (P12, çizim: sayfa 3).
/// Elle ekleme: İngilizce, Türkçe, isteğe bağlı örnek cümle.
/// Uzunluk sınırı: kelime 60, cümle 200 karakter (`AppConfig`'den).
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

  Future<void> _submit() async {
    try {
      await ref.read(userWordsRepositoryProvider).addWord(
            listeId: _selectedListId,
            en: _enCtrl.text,
            tr: _trCtrl.text,
            ornekEn: _exampleCtrl.text.trim().isEmpty
                ? null
                : _exampleCtrl.text.trim(),
          );
      _enCtrl.clear();
      _trCtrl.clear();
      _exampleCtrl.clear();
      ref.invalidate(userListSummariesProvider);
      ref.invalidate(homeDashboardStatsProvider);
      if (mounted) {
        setState(() {
          _isError = false;
          _feedback = 'Kelime eklendi.';
        });
      }
    } on WordValidationException catch (e) {
      final config = ref.read(appConfigProvider);
      final msg = switch (e.error) {
        WordValidationError.emptyWord => 'İngilizce ve Türkçe alanlarını doldur.',
        WordValidationError.wordTooLong =>
          'Kelime en fazla ${config.kelimeMaxKarakter} karakter olabilir.',
        WordValidationError.sentenceTooLong =>
          'Örnek cümle en fazla ${config.cumleMaxKarakter} karakter olabilir.',
        WordValidationError.emptyListName => 'Liste adı boş olamaz.',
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
    final listsAsync = ref.watch(userListSummariesProvider);
    final lists = listsAsync.asData?.value ?? const [];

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
                  if (lists.isNotEmpty) ...[
                    DropdownButtonFormField<String>(
                      initialValue: lists.any((l) => l.list.id == _selectedListId)
                          ? _selectedListId
                          : lists.first.list.id,
                      decoration: const InputDecoration(
                        labelText: 'Eklenecek liste',
                        filled: true,
                        fillColor: AppColors.card,
                      ),
                      items: [
                        for (final s in lists)
                          DropdownMenuItem(
                            value: s.list.id,
                            child: Text(s.list.ad),
                          ),
                      ],
                      onChanged: (v) => setState(() => _selectedListId = v),
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextField(
                    key: const Key('add_word_en_input'),
                    controller: _enCtrl,
                    maxLength: config.kelimeMaxKarakter,
                    decoration: const InputDecoration(
                      labelText: 'İngilizce',
                      filled: true,
                      fillColor: AppColors.card,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('add_word_tr_input'),
                    controller: _trCtrl,
                    maxLength: config.kelimeMaxKarakter,
                    decoration: const InputDecoration(
                      labelText: 'Türkçe',
                      filled: true,
                      fillColor: AppColors.card,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('add_word_example_input'),
                    controller: _exampleCtrl,
                    maxLength: config.cumleMaxKarakter,
                    decoration: const InputDecoration(
                      labelText: 'Örnek cümle (isteğe bağlı)',
                      filled: true,
                      fillColor: AppColors.card,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Görsel ve ses sonra kelimenin kartından eklenir.\nEklersen daha çok egzersiz açılır.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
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
            FilledButton(
              key: const Key('add_word_submit_button'),
              onPressed: _submit,
              child: const Text('Ekle'),
            ),
          ],
        ),
      ),
    );
  }
}
