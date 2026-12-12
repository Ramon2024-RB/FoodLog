import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/pantry_storage.dart';
import 'package:foodlog/data/shopping_storage.dart';
import 'package:foodlog/features/shopping/shopping_page.dart';
import 'package:foodlog/widgets/floating_tab_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

/// Legt Artikel an und öffnet den Tab „Einkauf“.
Future<void> _openShopping(
  WidgetTester tester,
  AppHarness harness,
  List<String> names, {
  double textScale = 1,
}) async {
  await tester.runAsync(() async {
    await harness.database();
    final storage = ShoppingStorage();
    await storage.initialize();
    for (final name in names) {
      storage.add(name: name, quantity: 1, unit: 'Stück');
    }
  });
  await harness.pump(tester, textScale: textScale);
  await tester.tap(
    find.descendant(
      of: find.byType(FloatingTabBar),
      matching: find.text('Einkauf'),
    ),
  );
  await AppHarness.settle(tester);
}

Future<List<String>> _shoppingNames(WidgetTester tester) async {
  final names = await tester.runAsync(() async {
    final storage = ShoppingStorage();
    await storage.initialize();
    return [for (final item in storage.getItems()) item.name];
  });
  return names!..sort();
}

Future<List<String>> _pantryNames(WidgetTester tester) async {
  final names = await tester.runAsync(() async {
    final storage = PantryStorage();
    await storage.initialize();
    return [for (final item in storage.getItems()) item.name];
  });
  return names!..sort();
}

Finder _transferButton(int count) =>
    find.text('In den Vorrat übernehmen ($count)');

/// Hakt einen Artikel über seine Zeile ab.
Future<void> _check(WidgetTester tester, String name) async {
  await tester.tap(find.text(name));
  await AppHarness.settle(tester);
}

/// Wartet, bis abgehakte Artikel in „Erledigt“ gewandert sind.
Future<void> _waitUntilSettled(WidgetTester tester) async {
  await tester.pump(ShoppingPage.completeDelay);
  await AppHarness.settle(tester);
}

void main() {
  late AppHarness harness;

  tearDown(() async => harness.dispose());

  testWidgets('Button erscheint erst mit abgehakten Artikeln und zählt auch '
      'gerade abgehakte', (tester) async {
    harness = AppHarness.create();
    await _openShopping(tester, harness, ['Nudeln', 'Reis', 'Spülmittel']);

    expect(find.textContaining('In den Vorrat übernehmen'), findsNothing);

    await _check(tester, 'Nudeln');
    // Noch vor dem Wechsel nach „Erledigt“ sichtbar.
    expect(_transferButton(1), findsOneWidget);
    expect(find.textContaining('Erledigt ('), findsNothing);

    await _check(tester, 'Reis');
    expect(_transferButton(2), findsOneWidget);
    await _waitUntilSettled(tester);
    expect(_transferButton(2), findsOneWidget);
    expect(find.text('Erledigt (2)'), findsOneWidget);
    expect(
      find.bySemanticsLabel('2 erledigte Artikel in den Vorrat übernehmen'),
      findsOneWidget,
    );

    // Wieder offen: Der Button verschwindet mit dem letzten Haken.
    await _check(tester, 'Reis');
    await _check(tester, 'Nudeln');
    expect(find.textContaining('In den Vorrat übernehmen'), findsNothing);
    await _waitUntilSettled(tester);
  });

  testWidgets('Button übernimmt die Artikel in den Vorrat, Rückgängig stellt '
      'alles wieder her', (tester) async {
    harness = AppHarness.create();
    await _openShopping(tester, harness, ['Nudeln', 'Reis', 'Spülmittel']);
    await _check(tester, 'Nudeln');
    await _check(tester, 'Reis');

    // Direkt nach dem Abhaken, also noch während der kurzen Verzögerung.
    await tester.tap(_transferButton(2));
    await AppHarness.settle(tester);

    expect(find.text('2 Artikel in den Vorrat übernommen'), findsOneWidget);
    expect(find.textContaining('In den Vorrat übernehmen'), findsNothing);
    expect(await _shoppingNames(tester), ['Spülmittel']);
    expect(await _pantryNames(tester), ['Nudeln', 'Reis']);

    await tester.tap(find.text('Rückgängig'));
    await AppHarness.settle(tester);
    expect(await _shoppingNames(tester), ['Nudeln', 'Reis', 'Spülmittel']);
    expect(await _pantryNames(tester), isEmpty);
    expect(_transferButton(2), findsOneWidget);
    await _waitUntilSettled(tester);
  });

  testWidgets('Frische Ware fragt vor dem Übernehmen nach dem Datum', (
    tester,
  ) async {
    harness = AppHarness.create();
    await _openShopping(tester, harness, ['Milch', 'Nudeln']);
    await _check(tester, 'Milch');
    await _check(tester, 'Nudeln');
    await _waitUntilSettled(tester);

    await tester.tap(_transferButton(2));
    await AppHarness.settle(tester);
    expect(
      find.text(
        'Für frische Ware kannst du ein Datum eintragen. Ohne '
        'Datum wird keins gespeichert.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Übernehmen'));
    await AppHarness.settle(tester);

    expect(find.text('2 Artikel in den Vorrat übernommen'), findsOneWidget);
    expect(await _shoppingNames(tester), isEmpty);
    expect(await _pantryNames(tester), ['Milch', 'Nudeln']);
  });

  testWidgets('Menü „Erledigte entfernen“ übernimmt weiterhin in den Vorrat', (
    tester,
  ) async {
    harness = AppHarness.create();
    await _openShopping(tester, harness, ['Nudeln', 'Reis']);
    await _check(tester, 'Nudeln');
    await _waitUntilSettled(tester);

    await tester.tap(find.byTooltip('Weitere Aktionen'));
    await AppHarness.settle(tester);
    await tester.tap(find.text('Erledigte entfernen'));
    await AppHarness.settle(tester);
    await tester.tap(find.text('In den Vorrat übernehmen'));
    await AppHarness.settle(tester);

    expect(find.text('1 Artikel in den Vorrat übernommen'), findsOneWidget);
    expect(await _shoppingNames(tester), ['Reis']);
    expect(await _pantryNames(tester), ['Nudeln']);
  });

  testWidgets('Button bleibt bei großer Schrift lesbar', (tester) async {
    harness = AppHarness.create();
    await _openShopping(tester, harness, ['Nudeln', 'Reis'], textScale: 2);
    await _check(tester, 'Nudeln');
    await _waitUntilSettled(tester);
    await tester.scrollUntilVisible(
      _transferButton(1),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ShoppingPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await AppHarness.settle(tester);

    expect(_transferButton(1), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
