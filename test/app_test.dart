import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/app/app.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('App startet auf Deutsch mit fünf Bereichen', (tester) async {
    await tester.pumpWidget(const FoodLogApp());
    await tester.pump();

    final context = tester.element(find.byType(FoodLogShell));
    expect(Localizations.localeOf(context), const Locale('de'));
    expect(MaterialLocalizations.of(context).cancelButtonLabel, 'Abbrechen');

    for (final label in ['Start', 'Rezepte', 'Vorrat', 'Einkauf', 'Plan']) {
      expect(find.text(label), findsOneWidget);
    }
  });
}
