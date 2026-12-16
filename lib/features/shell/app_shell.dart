import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/navigation/navigation_providers.dart';
import '../../core/theme/app_colors.dart';
import '../add_word/add_word_screen.dart';
import '../home/home_screen.dart';
import '../lists/lists_screen.dart';
import '../play/play_screen.dart';

/// Alt çubukta yazısız, yansımasız 4 ikon sekme:
/// Ana sayfa, Kelime ekle, Listeler, Oyunlar.
/// IndexedStack sekme değişince ekranların durumunu korur.
class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedTabProvider);

    return Scaffold(
      body: IndexedStack(
        index: selected.index,
        children: const [
          HomeScreen(),
          AddWordScreen(),
          ListsScreen(),
          PlayScreen(isTab: true),
        ],
      ),
      bottomNavigationBar: ColoredBox(
        color: AppColors.background,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.divider)),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              key: const Key('bottom_nav'),
              height: 60,
              child: Row(
                children: [
                  _NavIconTab(
                    key: const Key('nav_tab_home'),
                    icon: Icons.home_outlined,
                    selected: selected == AppTab.home,
                    onTap: () => ref
                        .read(selectedTabProvider.notifier)
                        .select(AppTab.home),
                  ),
                  _NavIconTab(
                    key: const Key('nav_tab_add_word'),
                    icon: Icons.add_circle_outline,
                    selected: selected == AppTab.addWord,
                    onTap: () => ref
                        .read(selectedTabProvider.notifier)
                        .select(AppTab.addWord),
                  ),
                  _NavIconTab(
                    key: const Key('nav_tab_lists'),
                    icon: Icons.format_list_bulleted,
                    selected: selected == AppTab.lists,
                    onTap: () => ref
                        .read(selectedTabProvider.notifier)
                        .select(AppTab.lists),
                  ),
                  _NavIconTab(
                    key: const Key('nav_tab_play'),
                    icon: Icons.sports_esports_outlined,
                    selected: selected == AppTab.play,
                    onTap: () => ref
                        .read(selectedTabProvider.notifier)
                        .select(AppTab.play),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavIconTab extends StatelessWidget {
  const _NavIconTab({
    super.key,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: Icon(
            icon,
            size: 26,
            color: selected ? AppColors.accentLight : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
