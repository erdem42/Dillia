import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Alt çubuktaki sekmeler: Ana sayfa, Kelime ekle, Listeler, Oyunlar.
enum AppTab { home, addWord, lists, play }

class SelectedTabController extends Notifier<AppTab> {
  @override
  AppTab build() => AppTab.home;

  void select(AppTab tab) => state = tab;
}

final selectedTabProvider = NotifierProvider<SelectedTabController, AppTab>(
  SelectedTabController.new,
);

/// Listeler → "Tarihe göre kelimeler" satırına dokunulduğunda Oyunlar
/// sekmesinde seçilecek tarihi tutar.
class SelectedPlayDayController extends Notifier<String?> {
  @override
  String? build() => null;

  void selectDay(String? isoDay) => state = isoDay;
}

final selectedPlayDayProvider =
    NotifierProvider<SelectedPlayDayController, String?>(
  SelectedPlayDayController.new,
);

/// Liste içi ekranından "Kelime ekle"ye basıldığında seçili gelecek liste kimliği.
class PreselectedAddWordListController extends Notifier<String?> {
  @override
  String? build() => null;

  void selectList(String? listId) => state = listId;
}

final preselectedAddWordListIdProvider =
    NotifierProvider<PreselectedAddWordListController, String?>(
  PreselectedAddWordListController.new,
);

/// Uygulamanın tek Navigator anahtarı. Hata ekranından ana sayfaya dönmek
/// için kullanılır.
final appNavigatorKeyProvider = Provider<GlobalKey<NavigatorState>>(
  (ref) => GlobalKey<NavigatorState>(debugLabel: 'appNavigator'),
);
