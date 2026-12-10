import 'dart:io';

import 'package:path/path.dart' as p;

/// Verwaltung der Rezeptfotos im Dokumente-Verzeichnis der App.
///
/// In der Datenbank steht nur der relative Pfad (`recipe_photos/<id>.jpg`).
/// Der absolute Pfad wird erst beim Anzeigen mit dem aktuellen
/// Dokumente-Verzeichnis zusammengesetzt.
class PhotoFiles {
  const PhotoFiles(this.documentsPath);

  /// Unterordner für Rezeptfotos.
  static const String directoryName = 'recipe_photos';

  static const List<String> _allowedExtensions = [
    '.jpg',
    '.jpeg',
    '.png',
    '.heic',
    '.webp',
  ];

  final String documentsPath;

  /// Kürzt einen gespeicherten Pfad auf `recipe_photos/<datei>`.
  /// Bereits relative Pfade bleiben unverändert.
  static String relativePathFor(String storedPath) {
    final normalized = storedPath.replaceAll(r'\', '/');
    if (!p.posix.isAbsolute(normalized) &&
        !RegExp(r'^[A-Za-z]:/').hasMatch(normalized)) {
      return storedPath;
    }
    return p.posix.join(directoryName, p.posix.basename(normalized));
  }

  /// Absoluter Pfad einer gespeicherten Fotodatei.
  File resolve(String relativePath) =>
      File(p.join(documentsPath, relativePath));

  /// Kopiert ein ausgewähltes Foto in den App-Ordner und liefert den
  /// relativen Pfad für die Datenbank.
  Future<String> importPhoto(String sourcePath, String photoId) async {
    final directory = Directory(p.join(documentsPath, directoryName));
    await directory.create(recursive: true);
    final extension = p.extension(sourcePath).toLowerCase();
    final safeExtension = _allowedExtensions.contains(extension)
        ? extension
        : '.jpg';
    final relative = p.posix.join(directoryName, '$photoId$safeExtension');
    await File(sourcePath).copy(resolve(relative).path);
    return relative;
  }

  /// Relative Pfade aller Fotodateien im App-Ordner.
  List<String> storedPaths() {
    final directory = Directory(p.join(documentsPath, directoryName));
    if (!directory.existsSync()) return [];
    return [
      for (final file in directory.listSync().whereType<File>())
        p.posix.join(directoryName, p.basename(file.path)),
    ];
  }

  /// Löscht Fotodateien. Bereits fehlende Dateien sind kein Fehler, weil
  /// das Ziel – die Datei ist weg – dann schon erreicht ist.
  Future<void> delete(Iterable<String> relativePaths) async {
    for (final relative in relativePaths.toSet()) {
      final file = resolve(relative);
      try {
        await file.delete();
      } on PathNotFoundException {
        continue;
      }
    }
  }
}
