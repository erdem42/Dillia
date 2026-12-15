import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/navigation/navigation_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../add_word/add_word_screen.dart';
import '../home/home_screen.dart';
import '../lists/lists_screen.dart';

/// Alt çubukta 3 sekme: Ana sayfa, Kelime ekle, Listeler (bölüm 14).
/// IndexedStack sekme değişince ekranların durumunu korur.
class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final selected = ref.watch(selectedTabProvider);

    return Scaffold(
      body: IndexedStack(
        index: selected.index,
        children: const [
          HomeScreen(),
          AddWordScreen(),
          ListsScreen(),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        child: BottomNavigationBar(
          key: const Key('bottom_nav'),
          currentIndex: selected.index,
          onTap: (i) =>
              ref.read(selectedTabProvider.notifier).select(AppTab.values[i]),
          items: [
            BottomNavigationBarItem(
              icon: const Icon(Icons.home_outlined),
              label: l10n.tabHome,
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.add_circle_outline),
              label: l10n.tabAddWord,
            ),
            BottomNavigationBarItem(
              icon: const Icon(Icons.format_list_bulleted),
              label: l10n.tabLists,
            ),
          ],
        ),
      ),
    );
  }
}
