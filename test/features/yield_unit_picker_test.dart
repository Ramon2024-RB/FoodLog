import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/app/theme/foodlog_colors.dart';
import 'package:foodlog/app/theme/foodlog_theme.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/features/recipes/recipe_editor_sheet.dart';
import 'package:material_ui/material_ui.dart';

Finder _chip(YieldUnit unit) => find.byKey(ValueKey('yield-unit-${unit.name}'));

/// Zeigt die Auswahl auf iPhone-Breite (393 pt) und merkt sich die Wahl.
Future<List<YieldUnit>> _pump(
  WidgetTester tester, {
  YieldUnit selected = YieldUnit.portions,
  double textScale = 1,
  bool dark = false,
}) async {
  final changes = <YieldUnit>[];
  tester.view.physicalSize = const Size(1179, 2556);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? FoodLogTheme.dark() : FoodLogTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(393, 852),
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => YieldUnitPicker(
              selected: selected,
              onChanged: (unit) => setState(() {
                selected = unit;
                changes.add(unit);
              }),
            ),
          ),
        ),
      ),
    ),
  );
  return changes;
}

void main() {
  testWidgets('zeigt alle fünf Einheiten in fester Reihenfolge', (
    tester,
  ) async {
    await _pump(tester);
    final labels = ['Portionen', 'Stück', 'Kuchen', 'Brote', 'Bleche'];
    for (final label in labels) {
      expect(find.text(label), findsOneWidget);
    }
    // Lesereihenfolge: Zeile für Zeile, innerhalb der Zeile von links.
    final positions = [
      for (final unit in YieldUnit.values) tester.getTopLeft(_chip(unit)),
    ];
    for (var index = 1; index < positions.length; index++) {
      final before = positions[index - 1];
      final current = positions[index];
      expect(
        current.dy > before.dy ||
            (current.dy == before.dy && current.dx > before.dx),
        isTrue,
      );
    }
  });

  testWidgets('Tippen wählt die Einheit, VoiceOver sagt „ausgewählt“', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final changes = await _pump(tester);
    expect(
      tester.getSemantics(_chip(YieldUnit.portions)),
      isSemantics(isSelected: true, hasSelectedState: true, isButton: true),
    );

    await tester.tap(_chip(YieldUnit.tray));
    await tester.pumpAndSettle();
    expect(changes, [YieldUnit.tray]);
    expect(
      tester.getSemantics(_chip(YieldUnit.tray)),
      isSemantics(
        label: 'Bleche',
        isSelected: true,
        hasSelectedState: true,
        isButton: true,
      ),
    );
    expect(
      tester.getSemantics(_chip(YieldUnit.portions)),
      isSemantics(isSelected: false, hasSelectedState: true, isButton: true),
    );

    await tester.tap(_chip(YieldUnit.bread));
    await tester.pumpAndSettle();
    expect(changes, [YieldUnit.tray, YieldUnit.bread]);
    semantics.dispose();
  });

  testWidgets('Tap-Fläche mindestens 44 × 44', (tester) async {
    await _pump(tester);
    for (final unit in YieldUnit.values) {
      final size = tester.getSize(_chip(unit));
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
    }
  });

  testWidgets('Auswahl in Akzentfarbe, nie Grün', (tester) async {
    for (final dark in [false, true]) {
      await _pump(tester, selected: YieldUnit.bread, dark: dark);
      final context = tester.element(_chip(YieldUnit.bread));
      final colors = FoodLogColors.of(context);
      expect(
        tester.widget<ChoiceChip>(_chip(YieldUnit.bread)).selected,
        isTrue,
      );
      expect(ChipTheme.of(context).selectedColor, colors.primary);
      expect(ChipTheme.of(context).selectedColor, isNot(colors.herb));
    }
  });

  testWidgets('große Schrift bricht um statt überzulaufen', (tester) async {
    await _pump(tester, textScale: 2, dark: true);
    expect(tester.takeException(), isNull);
    final tops = {
      for (final unit in YieldUnit.values) tester.getTopLeft(_chip(unit)).dy,
    };
    expect(tops.length, greaterThan(1));
    for (final unit in YieldUnit.values) {
      expect(tester.getTopRight(_chip(unit)).dx, lessThanOrEqualTo(393));
    }
  });
}
