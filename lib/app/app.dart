import 'package:material_ui/material_ui.dart';

import '../features/home/home_page.dart';
import '../features/meal_planner/meal_planner_page.dart';
import '../features/pantry/pantry_page.dart';
import '../features/recipes/recipes_page.dart';
import '../features/shopping/shopping_page.dart';
import 'app_tab.dart';
import 'theme/app_theme.dart';

class FoodLogApp extends StatelessWidget {
  const FoodLogApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'FoodLog',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    // Die App ist deutschsprachig; Datumsauswahl und Systemtexte folgen.
    locale: const Locale('de'),
    supportedLocales: const [Locale('de')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: const FoodLogShell(),
  );
}

class FoodLogShell extends StatefulWidget {
  const FoodLogShell({super.key});

  @override
  State<FoodLogShell> createState() => _FoodLogShellState();
}

class _FoodLogShellState extends State<FoodLogShell> {
  AppTab _tab = AppTab.home;

  void _select(AppTab tab) => setState(() => _tab = tab);

  // Jeder Bereich wird beim Wechsel neu aufgebaut und lädt seine Daten
  // frisch, damit z. B. die Einkaufsliste Änderungen aus dem Vorrat zeigt.
  Widget _page() {
    switch (_tab) {
      case AppTab.home:
        return HomePage(onOpenTab: _select);
      case AppTab.recipes:
        return const RecipesPage();
      case AppTab.pantry:
        return const PantryPage();
      case AppTab.shopping:
        return const ShoppingPage();
      case AppTab.plan:
        return const MealPlannerPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: KeyedSubtree(key: ValueKey(_tab), child: _page()),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab.index,
        onDestinationSelected: (i) => _select(AppTab.values[i]),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Start',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'Rezepte',
          ),
          NavigationDestination(
            icon: Icon(Icons.kitchen_outlined),
            selectedIcon: Icon(Icons.kitchen),
            label: 'Vorrat',
          ),
          NavigationDestination(
            icon: Icon(Icons.shopping_cart_outlined),
            selectedIcon: Icon(Icons.shopping_cart),
            label: 'Einkauf',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Plan',
          ),
        ],
      ),
    );
  }
}
