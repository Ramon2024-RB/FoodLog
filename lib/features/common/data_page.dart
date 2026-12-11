import 'package:material_ui/material_ui.dart';

import '../../data/app_database.dart';
import 'stores.dart';

/// Gemeinsames Laden für Seiten: öffnet die Datenbank, lädt beim Start,
/// nach jeder Datenänderung und beim Zurückkehren in die App neu.
///
/// Fehler werden nur protokolliert; angezeigt wird ein verständlicher Text
/// mit „Erneut versuchen“.
mixin DataPage<T extends StatefulWidget> on State<T> {
  final Stores stores = Stores();
  bool loading = true;
  bool loadFailed = false;

  /// Ursache des letzten Ladefehlers für eine passende Meldung.
  Object? loadError;
  late final AppLifecycleListener _lifecycle;

  /// Liest die Daten (synchron) in den Zustand der Seite.
  void readData();

  @override
  void initState() {
    super.initState();
    // Nach Mitternacht ändern sich „Heute“ und die Haltbarkeiten.
    _lifecycle = AppLifecycleListener(onResume: refresh);
    AppDatabase.changes.addListener(_onDataChanged);
    _open();
  }

  @override
  void dispose() {
    AppDatabase.changes.removeListener(_onDataChanged);
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    try {
      await stores.open();
      if (!mounted) return;
      loading = false;
      refresh();
    } on Object catch (error, stackTrace) {
      _failed(error, stackTrace);
    }
  }

  void _failed(Object error, StackTrace stackTrace) {
    debugPrint('FoodLog: Daten nicht geladen – $error');
    debugPrintStack(stackTrace: stackTrace);
    if (!mounted) return;
    setState(() {
      loading = false;
      loadFailed = true;
      loadError = error;
    });
  }

  /// Lädt die Daten neu.
  void refresh() {
    if (!mounted || loading) return;
    try {
      readData();
      setState(() {
        loadFailed = false;
        loadError = null;
      });
    } on Object catch (error, stackTrace) {
      _failed(error, stackTrace);
    }
  }

  /// „Erneut versuchen“ nach einem Ladefehler.
  void retry() {
    setState(() {
      loading = true;
      loadFailed = false;
    });
    _open();
  }

  void _onDataChanged() {
    if (!loadFailed) refresh();
  }
}
