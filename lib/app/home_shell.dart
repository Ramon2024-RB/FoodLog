import 'package:material_ui/material_ui.dart';

import '../features/home/today_page.dart';
import '../features/more/more_page.dart';
import '../features/pantry/pantry_page.dart';
import '../features/recipes/recipes_page.dart';
import '../features/shopping/shopping_page.dart';
import '../widgets/floating_tab_bar.dart';
import 'app_scope.dart';
import 'app_tab.dart';

/// Hauptansicht mit schwebender Tab-Leiste. Alle Tabs bleiben im
/// [IndexedStack] erhalten, damit Scrollposition und Eingaben bleiben.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final Map<AppTab, ScrollController> _scrollControllers = {
    for (final tab in AppTab.values) tab: ScrollController(),
  };

  static final List<FloatingTabItem> _items = [
    for (final tab in AppTab.values)
      FloatingTabItem(icon: tab.icon, label: tab.label),
  ];

  @override
  void dispose() {
    for (final controller in _scrollControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _select(AppTab current, AppTab target) {
    if (current == target) {
      // Erneutes Tippen auf den aktiven Tab scrollt nach oben.
      final controller = _scrollControllers[target]!;
      if (controller.hasClients) {
        controller.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
      return;
    }
    AppScope.of(context).openTab(target);
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);

    return ValueListenableBuilder<AppTab>(
      valueListenable: controller.tab,
      builder: (context, tab, _) => Scaffold(
        extendBody: true,
        body: IndexedStack(
          index: tab.index,
          children: [
            TodayPage(scrollController: _scrollControllers[AppTab.today]!),
            RecipesPage(scrollController: _scrollControllers[AppTab.recipes]!),
            PantryPage(scrollController: _scrollControllers[AppTab.pantry]!),
            ShoppingPage(
              scrollController: _scrollControllers[AppTab.shopping]!,
            ),
            MorePage(scrollController: _scrollControllers[AppTab.more]!),
          ],
        ),
        bottomNavigationBar: FloatingTabBar(
          items: _items,
          selectedIndex: tab.index,
          onSelected: (index) => _select(tab, AppTab.values[index]),
        ),
      ),
    );
  }
}
