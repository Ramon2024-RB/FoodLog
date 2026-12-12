import 'package:flutter_test/flutter_test.dart';
import 'package:foodlog/data/shopping_storage.dart';
import 'package:foodlog/features/shopping/shopping_page.dart';
import 'package:foodlog/features/shopping/speech_input.dart';
import 'package:foodlog/widgets/floating_tab_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

Future<void> _openShopping(WidgetTester tester, AppHarness harness) async {
  await tester.runAsync(harness.database);
  await harness.pump(tester);
  await tester.tap(
    find.descendant(
      of: find.byType(FloatingTabBar),
      matching: find.text('Einkauf'),
    ),
  );
  await AppHarness.settle(tester);
}

Future<List<String>> _storedNames(WidgetTester tester) async {
  final names = await tester.runAsync(() async {
    final storage = ShoppingStorage();
    await storage.initialize();
    return [for (final item in storage.getItems()) item.name];
  });
  return names!..sort();
}

void main() {
  late AppHarness harness;

  tearDown(() async => harness.dispose());

  testWidgets('Mikrofon ist ausgeblendet, wenn keine Erkennung auf dem '
      'Gerät möglich ist', (tester) async {
    harness = AppHarness.create();
    harness.speech.state = SpeechAvailability.unavailable;
    await _openShopping(tester, harness);

    expect(find.byTooltip('Spracheingabe'), findsNothing);
    expect(find.byIcon(Icons.mic_none_rounded), findsNothing);
    expect(find.text('Füge oben Artikel hinzu, z. B. „2 l Milch“.'), findsOne);
  });

  testWidgets('Mikrofon erscheint nur bei leerem Feld', (tester) async {
    harness = AppHarness.create();
    harness.speech.state = SpeechAvailability.available;
    await _openShopping(tester, harness);

    expect(find.byTooltip('Spracheingabe'), findsOneWidget);
    expect(
      find.text('Füge Artikel hinzu – per Tastatur oder Sprache.'),
      findsOne,
    );
    await tester.enterText(find.byType(TextField), 'Milch');
    await tester.pump();
    expect(find.byTooltip('Spracheingabe'), findsNothing);
    expect(find.byTooltip('Hinzufügen'), findsOneWidget);
    // Erst beim Tippen auf das Mikrofon wird nach der Erlaubnis gefragt.
    expect(harness.speech.permissionRequests, 0);
  });

  testWidgets('Gesprochene Artikel erscheinen getrennt und lassen sich '
      'abwählen', (tester) async {
    harness = AppHarness.create();
    harness.speech.state = SpeechAvailability.unknown;
    await _openShopping(tester, harness);

    await tester.tap(find.byTooltip('Spracheingabe'));
    await tester.pump();
    expect(harness.speech.permissionRequests, 1);
    expect(harness.speech.recording, isTrue);
    expect(find.text('Ich höre zu …'), findsOneWidget);

    harness.speech.hear('Milch, 2 Eier');
    await tester.pump();
    expect(find.text('Milch, 2 Eier'), findsOneWidget);

    harness.speech.finalText = 'Milch, 2 Eier und Tomaten';
    await tester.tap(find.byTooltip('Spracheingabe beenden'));
    await AppHarness.settle(tester);

    expect(find.byType(FilterChip), findsNWidgets(3));
    expect(find.widgetWithText(FilterChip, 'Milch'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, '2 Stück Eier'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Tomaten'));
    await tester.pump();
    final tomatoes = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'Tomaten'),
    );
    expect(tomatoes.selected, isFalse);
    expect(
      find.text('Tippe auf einen Artikel, um ihn abzuwählen.'),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(FilledButton, 'Hinzufügen (2)'));
    await AppHarness.settle(tester);

    expect(find.byType(FilterChip), findsNothing);
    expect(await _storedNames(tester), ['Eier', 'Milch']);
  });

  testWidgets('Sprechpausen beenden die Aufnahme nicht, erst lange Stille', (
    tester,
  ) async {
    harness = AppHarness.create();
    harness.speech.state = SpeechAvailability.available;
    await _openShopping(tester, harness);

    await tester.tap(find.byTooltip('Spracheingabe'));
    await tester.pump();
    expect(
      find.text(
        'Sprich einfach weiter – tippe auf Fertig, wenn du alles hast.',
      ),
      findsOneWidget,
    );
    harness.speech.hear('Butter');
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 4));
    expect(harness.speech.recording, isTrue);
    expect(find.byType(FilterChip), findsNothing);

    // Neuer Text nach der Pause verlängert die Wartezeit.
    harness.speech.hear('Butter, Käse');
    await tester.pump(const Duration(seconds: 7));
    expect(harness.speech.recording, isTrue);
    // Gleicher Text zählt nicht als neu.
    harness.speech.hear('Butter, Käse');
    await tester.pump(const Duration(seconds: 1));
    await AppHarness.settle(tester);

    expect(harness.speech.recording, isFalse);
    expect(find.widgetWithText(FilterChip, 'Butter'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Käse'), findsOneWidget);
    expect(await _storedNames(tester), isEmpty);
  });

  testWidgets('Ohne Wort endet die Aufnahme nach der Wartezeit', (
    tester,
  ) async {
    harness = AppHarness.create();
    harness.speech.state = SpeechAvailability.available;
    await _openShopping(tester, harness);

    await tester.tap(find.byTooltip('Spracheingabe'));
    await tester.pump(ShoppingPage.speechSilence - const Duration(seconds: 1));
    expect(harness.speech.recording, isTrue);
    await tester.pump(const Duration(seconds: 1));
    await AppHarness.settle(tester);

    expect(harness.speech.recording, isFalse);
    expect(
      find.text('Nichts verstanden. Bitte versuche es noch einmal.'),
      findsOneWidget,
    );
  });

  testWidgets('Aufnahme endet spätestens nach der Höchstdauer', (tester) async {
    harness = AppHarness.create();
    harness.speech.state = SpeechAvailability.available;
    await _openShopping(tester, harness);

    await tester.tap(find.byTooltip('Spracheingabe'));
    await tester.pump();
    var text = 'Milch';
    var elapsed = Duration.zero;
    while (elapsed < ShoppingPage.speechMaxDuration) {
      harness.speech.hear(text);
      text = '$text, Brot';
      await tester.pump(const Duration(seconds: 5));
      elapsed += const Duration(seconds: 5);
      if (elapsed < ShoppingPage.speechMaxDuration) {
        expect(harness.speech.recording, isTrue);
      }
    }
    await AppHarness.settle(tester);

    expect(harness.speech.recording, isFalse);
    expect(find.byType(FilterChip), findsWidgets);
    expect(await _storedNames(tester), isEmpty);
  });

  testWidgets('„Fertig“ beendet die Aufnahme, übernommen wird erst per '
      'Tippen', (tester) async {
    harness = AppHarness.create();
    harness.speech.state = SpeechAvailability.available;
    await _openShopping(tester, harness);

    await tester.tap(find.byTooltip('Spracheingabe'));
    await tester.pump();
    harness.speech.hear('Milch, Eier, Tomaten');
    await tester.pump();
    harness.speech.finalText = 'Milch, Eier, Tomaten, Brot';
    await tester.tap(find.widgetWithText(TextButton, 'Fertig'));
    await AppHarness.settle(tester);

    expect(harness.speech.recording, isFalse);
    expect(find.text('Fertig'), findsNothing);
    expect(find.byType(FilterChip), findsNWidgets(4));
    expect(await _storedNames(tester), isEmpty);

    await tester.tap(find.widgetWithText(FilledButton, 'Hinzufügen (4)'));
    await AppHarness.settle(tester);
    expect(await _storedNames(tester), ['Brot', 'Eier', 'Milch', 'Tomaten']);
  });

  testWidgets('Abgelehnte Erlaubnis führt in die Einstellungen', (
    tester,
  ) async {
    harness = AppHarness.create();
    harness.speech
      ..state = SpeechAvailability.available
      ..permission = SpeechPermission.denied;
    await _openShopping(tester, harness);

    await tester.tap(find.byTooltip('Spracheingabe'));
    await AppHarness.settle(tester);
    expect(find.text('Spracheingabe nicht erlaubt'), findsOneWidget);
    expect(harness.speech.recording, isFalse);

    await tester.tap(find.text('Einstellungen öffnen'));
    await AppHarness.settle(tester);
    expect(harness.speech.settingsOpened, 1);
  });

  testWidgets('Ohne Erkennung auf dem Gerät verschwindet das Mikrofon nach '
      'dem Erlauben', (tester) async {
    harness = AppHarness.create();
    harness.speech
      ..state = SpeechAvailability.unknown
      ..permission = SpeechPermission.unavailable;
    await _openShopping(tester, harness);

    await tester.tap(find.byTooltip('Spracheingabe'));
    await AppHarness.settle(tester);
    expect(find.byTooltip('Spracheingabe'), findsNothing);
    expect(
      find.text('Die Spracheingabe ist auf diesem iPhone nicht verfügbar.'),
      findsOneWidget,
    );
  });
}
