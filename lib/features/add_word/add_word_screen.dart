import 'package:material_ui/material_ui.dart';

import '../../core/widgets/screen_title.dart';
import '../../l10n/app_localizations.dart';

/// Kelime ekle sekmesi. P1'de boş.
class AddWordScreen extends StatelessWidget {
  const AddWordScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      key: const Key('screen_add_word'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [ScreenTitle(AppLocalizations.of(context).addWordTitle)],
        ),
      ),
    );
  }
}
