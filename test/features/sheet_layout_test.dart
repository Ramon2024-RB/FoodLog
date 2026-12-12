import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/app_settings.dart';
import 'package:foodlog/widgets/floating_tab_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

/// Lädt die App-Schrift Nunito, damit Breiten wie auf dem iPhone gemessen
/// werden (statt mit der Testschrift).
Future<void> _loadNunito() async {
  final loader = FontLoader('Nunito');
  for (final weight in ['Regular', 'SemiBold', 'Bold', 'ExtraBold']) {
    final bytes = File('assets/fonts/nunito/Nunito-$weight.ttf')
        .readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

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

/// Ob der Text vollständig in eine Zeile seiner Fläche passt (kein Umbruch,
/// nichts abgeschnitten).
bool _fitsOneLine(WidgetTester tester, Finder text) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: text, matching: find.byType(RichText)),
  );
  final natural = paragraph.getMaxIntrinsicWidth(double.infinity);
  return !paragraph.didExceedMaxLines &&
      natural <= paragraph.size.width + 0.5 &&
      paragraph.size.height < 2 * paragraph.getMinIntrinsicHeight(natural);
}

const _labels = ['MHD', 'Verbrauch bis', 'Keins'];

Finder _segment(String label) => find.byKey(ValueKey('segment-$label'));

void main() {
  late AppHarness harness;

  setUpAll(_loadNunito);
  tearDown(() async => harness.dispose());

  testWidgets('Haltbarkeit bei normaler Schrift: ein Segment-Control, '
      'jede Beschriftung einzeilig', (tester) async {
    harness = AppHarness.create(appearance: Appearance.dark);
    await tester.runAsync(harness.database);
    await harness.pump(tester);
    await _openNewPantryItem(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Verbrauchsdatum'), findsNothing);
    final tops = {
      for (final label in _labels) tester.getTopLeft(_segment(label)).dy,
    };
    expect(tops, hasLength(1));
    // MHD als häufigster Fall zuerst.
    final lefts = [
      for (final label in _labels) tester.getTopLeft(_segment(label)).dx,
    ];
    expect(lefts, orderedEquals([...lefts]..sort()));
    for (final label in _labels) {
      expect(
        _fitsOneLine(
          tester,
          find.descendant(of: _segment(label), matching: find.text(label)),
        ),
        isTrue,
        reason: label,
      );
      expect(tester.getTopRight(_segment(label)).dx, lessThanOrEqualTo(393));
    }

    // Die Datumszeile darunter schreibt „Verbrauchsdatum“ weiter aus.
    await tester.tap(_segment('Verbrauch bis'));
    await tester.pumpAndSettle();
    expect(find.text('Verbrauchsdatum'), findsOneWidget);
  });

  testWidgets('Haltbarkeit bei doppelter Schrift: untereinander, ohne '
      'Umbruch und Überlauf', (tester) async {
    harness = AppHarness.create(appearance: Appearance.dark);
    await tester.runAsync(harness.database);
    await harness.pump(tester, textScale: 2);
    await _openNewPantryItem(tester);

    expect(tester.takeException(), isNull);
    final tops = [
      for (final label in _labels) tester.getTopLeft(_segment(label)).dy,
    ];
    expect(tops, orderedEquals([...tops]..sort()));
    expect(tops.toSet(), hasLength(3));
    for (final label in _labels) {
      expect(
        _fitsOneLine(
          tester,
          find.descendant(of: _segment(label), matching: find.text(label)),
        ),
        isTrue,
        reason: label,
      );
      expect(tester.getTopRight(_segment(label)).dx, lessThanOrEqualTo(393));
      expect(tester.getSize(_segment(label)).height, greaterThanOrEqualTo(44));
    }

    await tester.tap(_segment('Keins'));
    await tester.pumpAndSettle();
    expect(find.text('Ohne Datum gibt es keine Erinnerung.'), findsOneWidget);
  });
}
