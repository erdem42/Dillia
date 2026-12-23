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
/// Sekmeler hem alt çubuğa dokununca hem de parmakla sağa-sola kaydırınca
/// yumuşak biçimde kayarak değişir; KeepAlive ile her sekmenin durumu korunur.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  late final PageController _pageController;
  bool _animatingProgrammatically = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(
      initialPage: ref.read(selectedTabProvider).index,
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _animateToTab(AppTab target) async {
    if (!_pageController.hasClients) return;
    final currentPage = _pageController.page?.round();
    if (currentPage == target.index) return;

    _animatingProgrammatically = true;
    try {
      await _pageController.animateToPage(
        target.index,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    } finally {
      _animatingProgrammatically = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = ref.watch(selectedTabProvider);
    ref.listen<AppTab>(selectedTabProvider, (prev, next) {
      if (prev != next) {
        _animateToTab(next);
      }
    });

    return Scaffold(
      body: PageView(
        key: const Key('shell_page_view'),
        controller: _pageController,
        physics: const BouncingScrollPhysics(parent: PageScrollPhysics()),
        onPageChanged: (index) {
          if (_animatingProgrammatically) return;
          final tab = AppTab.values[index];
          if (ref.read(selectedTabProvider) != tab) {
            ref.read(selectedTabProvider.notifier).select(tab);
          }
        },
        children: const [
          _KeepAlivePage(child: HomeScreen()),
          _KeepAlivePage(child: AddWordScreen()),
          _KeepAlivePage(child: ListsScreen()),
          _KeepAlivePage(child: PlayScreen(isTab: true)),
        ],
      ),
      bottomNavigationBar: ColoredBox(
        color: AppColors.background,
        child: DecoratedBox(
          decoration: BoxDecoration(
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

class _KeepAlivePage extends StatefulWidget {
  const _KeepAlivePage({required this.child});

  final Widget child;

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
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
