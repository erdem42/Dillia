import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Alt çubuktaki sekmeler (bölüm 14). Sıra çizimdeki gibidir.
enum AppTab { home, addWord, lists }

class SelectedTabController extends Notifier<AppTab> {
  @override
  AppTab build() => AppTab.home;

  void select(AppTab tab) => state = tab;
}

final selectedTabProvider = NotifierProvider<SelectedTabController, AppTab>(
  SelectedTabController.new,
);

/// Uygulamanın tek Navigator anahtarı. Hata ekranından ana sayfaya dönmek
/// için kullanılır.
final appNavigatorKeyProvider = Provider<GlobalKey<NavigatorState>>(
  (ref) => GlobalKey<NavigatorState>(debugLabel: 'appNavigator'),
);
