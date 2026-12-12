import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/models/recipe.dart';
import 'package:foodlog/data/recipe_storage.dart';
import 'package:foodlog/widgets/floating_tab_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

// Alle Rezepte sind für die Tests erfunden.

const Recipe _tart = Recipe(
  id: 'tart',
  title: 'Apfeltarte',
  description: '',
  ingredients: [
    IngredientEntry.item('200 g Mehl'),
    IngredientEntry.item('100 g Butter'),
    IngredientEntry.item('3 Äpfel'),
  ],
  steps: ['Teig kneten.', 'Äpfel schneiden.', 'Tarte backen.'],
  minutes: 60,
  yieldCount: 1,
  yieldUnit: YieldUnit.cakes,
  folderIds: [],
  favorite: false,
);

RecipePhoto _stepPhoto(String path, int index) => RecipePhoto(
  id: path,
  recipeId: _tart.id,
  path: path,
  stepIndex: index,
  position: 0,
);

Future<RecipeStorage> _storage(WidgetTester tester) async {
  final storage = await tester.runAsync(() async {
    final storage = RecipeStorage();
    await storage.initialize();
    return storage;
  });
  return storage!;
}

/// Semantik-Knoten mit [label] als eigener Aktion, in Reihenfolge.
Finder _withAction(String label) => find.byWidgetPredicate(
  (widget) =>
      widget is Semantics &&
      (widget.properties.customSemanticsActions?.keys.any(
            (action) => action.label == label,
          ) ??
          false),
);

/// Löst die VoiceOver-Aktion [label] des [index]-ten Elements aus, das
/// [owner] als Aktion hat (z. B. „Schritt löschen“ für Schritte).
Future<void> _perform(
  WidgetTester tester,
  String owner,
  int index,
  String label,
) async {
  final semantics = tester.widget<Semantics>(_withAction(owner).at(index));
  final actions = semantics.properties.customSemanticsActions!;
  final action = actions.keys.firstWhere((action) => action.label == label);
  actions[action]!();
  await AppHarness.settle(tester);
}

/// Beschriftungen der Aktionen des [index]-ten Elements.
List<String> _actionLabels(WidgetTester tester, String owner, int index) => [
  for (final action
      in tester
          .widget<Semantics>(_withAction(owner).at(index))
          .properties
          .customSemanticsActions!
          .keys)
    action.label ?? '',
];

List<String> _fieldTexts(WidgetTester tester, String labelPrefix) => [
  for (final field in tester.widgetList<TextField>(find.byType(TextField)))
    if (field.decoration?.labelText?.startsWith(labelPrefix) ?? false)
      field.controller!.text,
];

void main() {
  late AppHarness harness;

  tearDown(() => harness.dispose());

  Future<RecipeStorage> openEditor(
    WidgetTester tester, {
    List<RecipePhoto> photos = const [],
  }) async {
    harness = AppHarness.create();
    await tester.runAsync(() async {
      await harness.database();
      await harness.settings.hideGettingStarted();
    });
    final storage = await _storage(tester);
    await tester.runAsync(() => storage.saveRecipeWithPhotos(_tart, photos));
    await harness.pump(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(FloatingTabBar),
        matching: find.text('Rezepte'),
      ),
    );
    await AppHarness.settle(tester);
    await tester.tap(find.text('Alle Rezepte'));
    await AppHarness.settle(tester);
    await tester.tap(find.text('Apfeltarte').last);
    await AppHarness.settle(tester);
    // Hohe Ansicht, damit alle Felder des Editors gebaut werden.
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.tap(find.text('Bearbeiten'));
    await AppHarness.settle(tester);
    return storage;
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Speichern'));
    await AppHarness.settle(tester);
  }

  Map<String, int?> photoIndexes(RecipeStorage storage) => {
    for (final photo in storage.getPhotos(_tart.id))
      photo.path: photo.stepIndex,
  };

  testWidgets('Schritt am Ziehgriff verschieben: Nummern und gespeicherte '
      'Reihenfolge', (tester) async {
    final storage = await openEditor(tester);
    expect(find.byIcon(Icons.drag_handle_rounded), findsNWidgets(6));

    // Schritt 1 an Position 3 ziehen.
    final handle = find.byIcon(Icons.drag_handle_rounded).at(3);
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await tester.pump();
    final stepHeight =
        tester.getCenter(find.byIcon(Icons.drag_handle_rounded).at(4)).dy -
        tester.getCenter(handle).dy;
    for (var i = 0; i < 20; i++) {
      await gesture.moveBy(Offset(0, stepHeight * 2.4 / 20));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await AppHarness.settle(tester);

    expect(_fieldTexts(tester, 'Schritt'), [
      'Äpfel schneiden.',
      'Tarte backen.',
      'Teig kneten.',
    ]);
    expect(find.text('Schritt 3'), findsOneWidget);
    await save(tester);
    expect(storage.getRecipe(_tart.id)!.steps, [
      'Äpfel schneiden.',
      'Tarte backen.',
      'Teig kneten.',
    ]);
  });

  testWidgets('Schrittfotos wandern beim Verschieben mit (bestehendes '
      'Rezept)', (tester) async {
    final storage = await openEditor(
      tester,
      photos: [_stepPhoto('teig.jpg', 0), _stepPhoto('backen.jpg', 2)],
    );
    // „Teig kneten.“ zweimal nach unten.
    await _perform(tester, 'Schritt löschen', 0, 'Nach unten');
    await _perform(tester, 'Schritt löschen', 1, 'Nach unten');
    expect(_fieldTexts(tester, 'Schritt'), [
      'Äpfel schneiden.',
      'Tarte backen.',
      'Teig kneten.',
    ]);
    await save(tester);
    expect(photoIndexes(storage), {'backen.jpg': 1, 'teig.jpg': 2});

    // Erneut bearbeiten: Fotos hängen weiter am richtigen Schritt.
    await tester.tap(find.text('Bearbeiten'));
    await AppHarness.settle(tester);
    await _perform(tester, 'Schritt löschen', 2, 'Nach oben');
    await save(tester);
    expect(storage.getRecipe(_tart.id)!.steps, [
      'Äpfel schneiden.',
      'Teig kneten.',
      'Tarte backen.',
    ]);
    expect(photoIndexes(storage), {'teig.jpg': 1, 'backen.jpg': 2});
  });

  testWidgets('Löschen eines Schritts passt die Indizes der Fotos an', (
    tester,
  ) async {
    final storage = await openEditor(
      tester,
      photos: [_stepPhoto('teig.jpg', 0), _stepPhoto('backen.jpg', 2)],
    );
    await _perform(tester, 'Schritt löschen', 1, 'Schritt löschen');
    expect(find.text('Schritt 3'), findsNothing);
    await save(tester);
    expect(storage.getRecipe(_tart.id)!.steps, [
      'Teig kneten.',
      'Tarte backen.',
    ]);
    expect(photoIndexes(storage), {'teig.jpg': 0, 'backen.jpg': 1});
  });

  testWidgets('VoiceOver-Aktionen „Nach oben“/„Nach unten“ für Zutaten und '
      'Schritte nur, wo möglich', (tester) async {
    final storage = await openEditor(tester);
    expect(_actionLabels(tester, 'Schritt löschen', 0), [
      'Schritt löschen',
      'Nach unten',
    ]);
    expect(_actionLabels(tester, 'Schritt löschen', 1), [
      'Schritt löschen',
      'Nach oben',
      'Nach unten',
    ]);
    expect(_actionLabels(tester, 'Schritt löschen', 2), [
      'Schritt löschen',
      'Nach oben',
    ]);
    expect(_actionLabels(tester, 'Löschen', 0), ['Löschen', 'Nach unten']);

    await _perform(tester, 'Löschen', 2, 'Nach oben');
    expect(_fieldTexts(tester, 'Zutat'), [
      '200 g Mehl',
      '3 Äpfel',
      '100 g Butter',
    ]);
    await save(tester);
    expect(storage.getRecipe(_tart.id)!.ingredientLines, [
      '200 g Mehl',
      '3 Äpfel',
      '100 g Butter',
    ]);
  });

  testWidgets('Ziehgriff schließt die Tastatur, der Text bleibt erhalten', (
    tester,
  ) async {
    await openEditor(tester);
    final firstStep = find.widgetWithText(TextField, 'Teig kneten.');
    await tester.tap(firstStep);
    await tester.enterText(firstStep, 'Teig kneten und kühlen.');
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.context?.widget, isNotNull);
    expect(tester.testTextInput.isVisible, isTrue);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.drag_handle_rounded).at(3)),
    );
    await tester.pump();
    await gesture.up();
    await AppHarness.settle(tester);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(_fieldTexts(tester, 'Schritt').first, 'Teig kneten und kühlen.');
  });
}
