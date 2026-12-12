import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/app_settings.dart';
import 'package:foodlog/widgets/editor_sheet.dart';
import 'package:foodlog/widgets/floating_tab_bar.dart';
import 'package:foodlog/widgets/nav_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

// Bewusst mit der breiten Testschrift: Sie ist der ungünstigste Fall für
// den Kopf „Abbrechen | Titel | Speichern“.

Future<void> _openNewPantryItem(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(FloatingTabBar),
      matching: find.text('Vorrat'),
    ),
  );
  await AppHarness.settle(tester);
  await tester.tap(find.byTooltip('Vorrat hinzufügen'));
  await AppHarness.settle(tester);
}

void main() {
  late AppHarness harness;

  tearDown(() async => harness.dispose());

  testWidgets('Sheet-Kopf bei doppelter Schrift: Titel gekürzt, Aktionen '
      'vollständig und ohne Überlauf', (tester) async {
    harness = AppHarness.create(appearance: Appearance.dark);
    await tester.runAsync(harness.database);
    await harness.pump(tester, textScale: 2);
    await _openNewPantryItem(tester);

    expect(tester.takeException(), isNull);
    final sheet = find.byType(EditorSheet);
    for (final label in ['Abbrechen', 'Speichern']) {
      final action = find.descendant(
        of: sheet,
        matching: find.widgetWithText(NavTextAction, label),
      );
      expect(action, findsOneWidget);
      // Verkleinert statt abgeschnitten: Die Aktion bleibt vollständig.
      expect(
        tester.getTopRight(find.text(label).last).dx,
        lessThanOrEqualTo(tester.getTopRight(action).dx),
      );
      expect(tester.getTopLeft(action).dx, greaterThanOrEqualTo(0));
      expect(tester.getTopRight(action).dx, lessThanOrEqualTo(393));
    }
    final title = find.descendant(
      of: sheet,
      matching: find.text('Vorrat hinzufügen'),
    );
    // Der Titel bleibt einzeilig und wird bei Platzmangel mit „…“ gekürzt.
    final titleText = tester.widget<Text>(title);
    expect(titleText.maxLines, 1);
    expect(titleText.overflow, TextOverflow.ellipsis);
    expect(
      tester.getTopLeft(title).dx,
      greaterThanOrEqualTo(
        tester.getTopRight(find.widgetWithText(NavTextAction, 'Abbrechen')).dx,
      ),
    );
  });
}
