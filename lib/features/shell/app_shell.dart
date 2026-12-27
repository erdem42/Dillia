import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/analytics/analytics_service.dart';
import '../../core/database/database_providers.dart';
import '../../core/navigation/navigation_providers.dart';
import '../../core/sync/sync_coordinator.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/app_localizations.dart';
import '../add_word/add_word_screen.dart';
import '../home/home_screen.dart';
import '../lists/lists_screen.dart';
import '../play/play_screen.dart';

/// Alt çubukta yazısız, yansımasız 4 ikon sekme:
/// Ana sayfa, Kelime ekle, Listeler, Oyunlar.
/// Sekmeler arası geçiş kayma animasyonu olmadan doğrudan (`IndexedStack`) yapılır
/// ve her sekmenin durumu korunur.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  void _dismissKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
    SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      if (ref.read(selectedTabProvider) == AppTab.home &&
          (ModalRoute.of(context)?.isCurrent ?? true)) {
        _dismissKeyboard();
      }
      // Arka plandan öne gelince bekleyen bulut kuyruğunu, abonelik durumunu
      // ve yeni gün kota durumunu yenile (spec bölüm 18).
      ref.read(syncCoordinatorProvider).onAppResumed();
      ref.invalidate(dailyQuotaProvider);
      if (ref.read(premiumServiceProvider).isLiveSdkConfigured) {
        unawaited(ref.read(premiumServiceProvider).refreshStatus());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final selected = ref.watch(selectedTabProvider);
    // Giriş yapılmış hesaplarda otomatik arka plan eşitlemesini aktif tut.
    ref.watch(syncCoordinatorProvider);

    ref.listen<AppTab>(selectedTabProvider, (prev, next) {
      if (prev != next) {
        _dismissKeyboard();
        unawaited(
          ref.read(analyticsServiceProvider).logScreenView(
                screenName: 'tab_${next.name}',
                screenClass: 'AppShell',
              ),
        );
      }
    });

    return Scaffold(
      body: IndexedStack(
        key: const Key('shell_indexed_stack'),
        index: selected.index,
        children: [
          ExcludeFocus(
            excluding: selected != AppTab.home,
            child: const HomeScreen(),
          ),
          ExcludeFocus(
            excluding: selected != AppTab.addWord,
            child: const AddWordScreen(),
          ),
          ExcludeFocus(
            excluding: selected != AppTab.lists,
            child: const ListsScreen(),
          ),
          ExcludeFocus(
            excluding: selected != AppTab.play,
            child: const PlayScreen(isTab: true),
          ),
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
                    semanticLabel: l10n.tabHome,
                    icon: Icons.home_outlined,
                    selected: selected == AppTab.home,
                    onTap: () => ref
                        .read(selectedTabProvider.notifier)
                        .select(AppTab.home),
                  ),
                  _NavIconTab(
                    key: const Key('nav_tab_add_word'),
                    semanticLabel: l10n.tabAddWord,
                    icon: Icons.add_circle_outline,
                    selected: selected == AppTab.addWord,
                    onTap: () => ref
                        .read(selectedTabProvider.notifier)
                        .select(AppTab.addWord),
                  ),
                  _NavIconTab(
                    key: const Key('nav_tab_lists'),
                    semanticLabel: l10n.tabLists,
                    icon: Icons.format_list_bulleted,
                    selected: selected == AppTab.lists,
                    onTap: () => ref
                        .read(selectedTabProvider.notifier)
                        .select(AppTab.lists),
                  ),
                  _NavIconTab(
                    key: const Key('nav_tab_play'),
                    semanticLabel: l10n.tabPlay,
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
    required this.semanticLabel,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String semanticLabel;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: semanticLabel,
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
      ),
    );
  }
}
