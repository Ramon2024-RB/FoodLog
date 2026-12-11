import 'package:material_ui/material_ui.dart';

import '../data/schema.dart';

/// Kurze Meldung als schwebende SnackBar.
void showMessage(BuildContext context, String text) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Meldung mit „Rückgängig“ (4 Sekunden).
void showUndoMessage(
  BuildContext context,
  String text, {
  required VoidCallback onUndo,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        duration: const Duration(seconds: 4),
        persist: false,
        action: SnackBarAction(label: 'Rückgängig', onPressed: onUndo),
      ),
    );
}

/// Verständlicher Fehlertext ohne technische Details; der eigentliche
/// Fehler wird nur für die Entwicklung protokolliert.
void showFailure(
  BuildContext context,
  String text, {
  Object? error,
  StackTrace? stackTrace,
}) {
  if (error != null) {
    debugPrint('FoodLog: $text – $error');
    if (stackTrace != null) debugPrintStack(stackTrace: stackTrace);
  }
  showMessage(context, text);
}

/// Standardtext, wenn etwas nicht gespeichert werden konnte.
const String saveFailedText =
    'Das konnte nicht gespeichert werden. Bitte versuche es noch einmal.';

/// „[what] konnte nicht gespeichert werden. …“; bei Formularen mit dem
/// Zusatz, dass die Eingaben erhalten bleiben.
String saveFailedFor(String what, {bool form = false}) =>
    '$what konnte nicht gespeichert werden. Bitte versuche es noch einmal.'
    '${form ? ' Deine Eingaben sind noch da.' : ''}';

/// Text für Ladefehler, z. B. „Die Rezepte konnten nicht geladen werden.“
String loadFailedFor(String what) =>
    '$what konnten nicht geladen werden. Bitte versuche es noch einmal.';

/// Verständliche Meldung für bekannte Ursachen eines Ladefehlers oder
/// `null`, wenn der allgemeine Text passt.
String? describeLoadError(Object? error) => switch (error) {
  SchemaTooNewException() =>
    'Diese Daten stammen aus einer neueren FoodLog-Version. Bitte '
        'aktualisiere die App.',
  SchemaMigrationException() =>
    'Deine Daten konnten nicht für diese FoodLog-Version übernommen werden. '
        'Unter „Mehr“ → „Backup“ kannst du ein Backup wiederherstellen.',
  _ => null,
};
