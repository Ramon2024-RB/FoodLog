import 'package:path/path.dart' as p;

/// Name des Ordners für Rezeptfotos im Dokumentenordner der App.
const String recipePhotoFolder = 'recipe_photos';

/// Rechnet einen gespeicherten Fotopfad auf den aktuellen Dokumentenordner um.
///
/// Fotos werden mit vollständigem Pfad gespeichert. Unter iOS kann sich der
/// App-Ordner nach einer Neuinstallation oder Wiederherstellung ändern, die
/// Fotos liegen aber weiterhin unter `recipe_photos/<Dateiname>`.
String resolveRecipePhotoPath(String storedPath, String documentsPath) {
  final normalized = storedPath.replaceAll('\\', '/');
  const marker = '/$recipePhotoFolder/';
  final index = normalized.lastIndexOf(marker);
  if (index < 0) {
    return storedPath;
  }

  final fileName = normalized.substring(index + marker.length);
  if (fileName.isEmpty || fileName.contains('/')) {
    return storedPath;
  }

  return p.join(documentsPath, recipePhotoFolder, fileName);
}
