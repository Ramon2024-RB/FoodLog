import 'dart:io';

import 'package:foodlog/data/app_database.dart';

/// Legt ein leeres Dokumente-Verzeichnis an und öffnet darin die
/// App-Datenbank. Wird nach dem Test wieder entfernt.
class TempDatabase {
  TempDatabase._(this.directory, this.database);

  final Directory directory;
  final AppDatabase database;

  static TempDatabase create() {
    final directory = Directory.systemTemp.createTempSync('foodlog_test_');
    return TempDatabase._(
      directory,
      AppDatabase.openInDirectory(directory.path),
    );
  }

  Future<AppDatabase> opener() async => database;

  void dispose() {
    database.close();
    directory.deleteSync(recursive: true);
  }
}
