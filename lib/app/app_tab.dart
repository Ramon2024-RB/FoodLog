import 'package:material_ui/material_ui.dart';

/// Bereiche der Tab-Leiste.
enum AppTab {
  today('Heute', Icons.today_rounded),
  recipes('Rezepte', Icons.menu_book_rounded),
  pantry('Vorrat', Icons.kitchen_rounded),
  shopping('Einkauf', Icons.shopping_cart_rounded),
  more('Mehr', Icons.more_horiz_rounded);

  const AppTab(this.label, this.icon);

  final String label;
  final IconData icon;
}
