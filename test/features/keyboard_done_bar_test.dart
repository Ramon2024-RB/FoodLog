import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/widgets/editor_sheet.dart';
import 'package:foodlog/widgets/floating_tab_bar.dart';
import 'package:foodlog/widgets/keyboard_done_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

/// Höhe der simulierten Tastatur in Punkten.
const double _keyboard = 336;

final Finder _bar = find.byKey(const ValueKey('keyboard-done-bar'));

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  ),
  matching: find.byType(EditableText),
);

bool _anyTextFocused(WidgetTester tester) => tester
    .widgetList<EditableText>(find.byType(EditableText))
    .any((field) => field.focusNode.hasFocus);

/// Simuliert die eingeblendete Tastatur über die `viewInsets`.
void _showKeyboard(WidgetTester tester) {
  tester.view.viewInsets = const FakeViewPadding(bottom: _keyboard * 3);
  addTearDown(tester.view.resetViewInsets);
}

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: find.byType(FloatingTabBar),
      matching: find.text(label),
    ),
  );
  await AppHarness.settle(tester);
}

Future<void> _openNewPantryItem(WidgetTester tester) async {
  await _openTab(tester, 'Vorrat');
  await tester.tap(find.byTooltip('Vorrat hinzufügen'));
  await AppHarness.settle(tester);
}

void main() {
  test('nur Tastaturen ohne Eingabetaste bekommen die Leiste', () {
    expect(KeyboardDoneBar.needsDoneBar(TextInputType.number), isTrue);
    expect(
      KeyboardDoneBar.needsDoneBar(
        const TextInputType.numberWithOptions(decimal: true),
      ),
      isTrue,
    );
    expect(KeyboardDoneBar.needsDoneBar(TextInputType.phone), isTrue);
    expect(
      KeyboardDoneBar.needsDoneBar(
        const TextInputType.numberWithOptions(signed: true),
      ),
      isFalse,
    );
    expect(KeyboardDoneBar.needsDoneBar(TextInputType.text), isFalse);
    expect(KeyboardDoneBar.needsDoneBar(null), isFalse);
  });

  group('Leiste in der App', () {
    late AppHarness harness;

    tearDown(() async => harness.dispose());

    testWidgets('Vorrat: Leiste nur beim Zahlenfeld, direkt über der Tastatur, '
        '„Fertig“ schließt', (tester) async {
      final semantics = tester.ensureSemantics();
      harness = AppHarness.create();
      await tester.runAsync(harness.database);
      await harness.pump(tester);
      await _openNewPantryItem(tester);
      _showKeyboard(tester);
      await tester.pumpAndSettle();

      // Name (Texttastatur mit Eingabetaste): keine Leiste.
      expect(
        tester.widget<EditableText>(_field('Name')).focusNode.hasFocus,
        isTrue,
      );
      expect(_bar, findsNothing);

      await tester.tap(_field('Menge'));
      await tester.pumpAndSettle();
      expect(_bar, findsOneWidget);
      final bar = tester.getRect(_bar);
      expect(bar.bottom, closeTo(852 - _keyboard, 0.5));
      expect(bar.height, greaterThanOrEqualTo(44));
      // Das fokussierte Feld bleibt über der Leiste sichtbar.
      expect(
        tester.getRect(_field('Menge')).bottom,
        lessThanOrEqualTo(bar.top),
      );

      final done = find.descendant(of: _bar, matching: find.text('Fertig'));
      expect(
        tester
            .getSize(find.ancestor(of: done, matching: find.byType(TextButton)))
            .height,
        greaterThanOrEqualTo(44),
      );
      expect(find.bySemanticsLabel('Fertig'), findsOneWidget);
      expect(
        tester.getSemantics(
          find.ancestor(of: done, matching: find.byType(Semantics)).first,
        ),
        isSemantics(
          label: 'Fertig',
          hint: 'Tastatur schließen',
          isButton: true,
        ),
      );

      // Tippen auf die Leiste neben „Fertig“ schließt nicht.
      await tester.tapAt(bar.centerLeft + const Offset(20, 0));
      await tester.pumpAndSettle();
      expect(_bar, findsOneWidget);

      await tester.tap(done);
      await tester.pumpAndSettle();
      expect(_anyTextFocused(tester), isFalse);
      expect(_bar, findsNothing);
      semantics.dispose();
    });

    testWidgets('ohne sichtbare Tastatur keine Leiste', (tester) async {
      harness = AppHarness.create();
      await tester.runAsync(harness.database);
      await harness.pump(tester);
      await _openNewPantryItem(tester);

      await tester.tap(_field('Menge'));
      await tester.pumpAndSettle();
      expect(_bar, findsNothing);

      // Tastatur fährt hoch: Leiste erscheint; Tastatur weg: Leiste weg.
      _showKeyboard(tester);
      await tester.pumpAndSettle();
      expect(_bar, findsOneWidget);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(_bar, findsNothing);
    });

    testWidgets('Rezept-Editor: Zubereitungszeit bekommt die Leiste', (
      tester,
    ) async {
      harness = AppHarness.create();
      await tester.runAsync(harness.database);
      await harness.pump(tester);
      await _openTab(tester, 'Rezepte');
      await tester.tap(find.byTooltip('Rezept hinzufügen'));
      await AppHarness.settle(tester);
      await tester.tap(find.text('Neues Rezept'));
      await AppHarness.settle(tester);
      _showKeyboard(tester);
      await tester.pumpAndSettle();
      expect(_bar, findsNothing);

      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<EditableText>(_field('Zubereitungszeit (Min.)'))
            .focusNode
            .hasFocus,
        isTrue,
      );
      expect(_bar, findsOneWidget);
      expect(find.byType(EditorSheet), findsOneWidget);

      await tester.tap(
        find.descendant(of: _bar, matching: find.text('Fertig')),
      );
      await tester.pumpAndSettle();
      expect(_anyTextFocused(tester), isFalse);
      expect(_bar, findsNothing);
    });

    testWidgets('Bewegung reduzieren: Leiste ohne Einblenden', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      harness = AppHarness.create();
      await tester.runAsync(harness.database);
      await harness.pump(tester);
      await _openNewPantryItem(tester);
      _showKeyboard(tester);
      await tester.tap(_field('Menge'));
      await tester.pump();

      expect(_bar, findsOneWidget);
      expect(
        find.ancestor(
          of: _bar,
          matching: find.byType(TweenAnimationBuilder<double>),
        ),
        findsNothing,
      );
    });
  });
}
