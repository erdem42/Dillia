import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// Profil ve ayarlar. P1'de boş; ana sayfanın sağ üstünden açılır.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('screen_profile'),
      appBar: AppBar(
        title: Text(
          AppLocalizations.of(context).profileTitle,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: const SizedBox.expand(),
    );
  }
}
