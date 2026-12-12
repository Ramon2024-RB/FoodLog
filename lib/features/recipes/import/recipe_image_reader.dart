import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../domain/text_layout.dart';

/// Woher die Bilder für die Rezeptübernahme kommen.
///
/// Jede Quelle liefert eine Liste von Bilddateien; danach laufen alle durch
/// dieselbe Texterkennung, Zeilenordnung und Zuordnung.
enum RecipeImageSource {
  /// Fotos oder Screenshots aus der Fotomediathek.
  photoLibrary,

  /// Kochbuchseiten mit dem Dokumentenscanner der Kamera (iOS, auch
  /// mehrere Seiten). Die Seiten kommen bereits zugeschnitten und entzerrt.
  documentScan,
}

/// Ausgewählte oder gescannte Bilder in der Reihenfolge des Rezepts.
class PickedImages {
  const PickedImages(this.paths, {this.omittedPages = 0});

  /// Nichts ausgewählt („Abbrechen“).
  static const PickedImages none = PickedImages([]);

  /// Pfade der temporären Bilddateien.
  final List<String> paths;

  /// Gescannte Seiten über der Höchstzahl, die nicht ausgewertet werden.
  final int omittedPages;

  bool get isEmpty => paths.isEmpty;
}

/// Die Texterkennung ist fehlgeschlagen (Bild nicht lesbar oder Fehler der
/// Erkennung).
class TextRecognitionException implements Exception {
  const TextRecognitionException(this.code);

  final String code;

  @override
  String toString() => 'TextRecognitionException($code)';
}

/// Der Zugriff auf die Kamera ist in den Einstellungen nicht erlaubt.
class CameraAccessDeniedException implements Exception {
  const CameraAccessDeniedException();

  @override
  String toString() => 'CameraAccessDeniedException';
}

/// Bilder auswählen und Text darauf erkennen – ausschließlich auf dem
/// Gerät, ohne Netzwerk.
abstract interface class RecipeImageReader {
  /// Höchstzahl Bilder je Übernahme (z. B. ein Rezept über zwei
  /// Screenshots).
  static const int maxImages = 4;

  /// Höchstzahl ausgewerteter Seiten eines Dokumentenscans; weitere Seiten
  /// verwirft das Gerät (gleicher Wert in
  /// `ios/Runner/DocumentScanner.swift`).
  static const int maxScanPages = 6;

  /// Quellen, die auf diesem Gerät angeboten werden. Leer, wenn keine
  /// Texterkennung möglich ist; der Dokumentenscan zusätzlich nur mit
  /// geeigneter Kamera.
  Future<Set<RecipeImageSource>> availableSources();

  /// Lässt Bilder auswählen bzw. Seiten scannen; liefert die Pfade
  /// temporärer Dateien in der Reihenfolge des Rezepts oder
  /// [PickedImages.none] bei „Abbrechen“. Wirft
  /// [CameraAccessDeniedException], wenn die Kamera nicht erlaubt ist.
  Future<PickedImages> pickImages(RecipeImageSource source);

  /// Erkannte Zeilen eines Bildes mit ihrer Lage.
  Future<List<RecognizedLine>> recognizeText(String path);

  /// Löscht die temporären Kopien der ausgewählten Bilder.
  Future<void> discardImages(List<String> paths);
}

/// Bildauswahl über image_picker, Dokumentenscan und Texterkennung über den
/// Kanal `foodlog/text_recognition` (siehe
/// `ios/Runner/TextRecognitionChannel.swift` und
/// `ios/Runner/DocumentScanner.swift`).
class PlatformRecipeImageReader implements RecipeImageReader {
  static const MethodChannel _channel = MethodChannel(
    'foodlog/text_recognition',
  );

  @override
  Future<Set<RecipeImageSource>> availableSources() async {
    if (!await _isAvailable('availability')) return const {};
    return {
      RecipeImageSource.photoLibrary,
      if (await _isAvailable('scanAvailability'))
        RecipeImageSource.documentScan,
    };
  }

  /// Fragt eine Verfügbarkeit ab; ohne Kanal (z. B. Android) oder bei
  /// Fehlern gilt sie als nicht gegeben.
  Future<bool> _isAvailable(String method) async {
    try {
      return await _channel.invokeMethod<String>(method) == 'available';
    } on MissingPluginException {
      // Nur die iOS-App hat Texterkennung und Dokumentenscanner.
      return false;
    } on PlatformException catch (error) {
      debugPrint('FoodLog: Verfügbarkeit ($method) nicht prüfbar – $error');
      return false;
    }
  }

  @override
  Future<PickedImages> pickImages(RecipeImageSource source) async {
    switch (source) {
      case RecipeImageSource.photoLibrary:
        // Volle Auflösung ohne erneute Komprimierung, damit kleine Schrift
        // lesbar bleibt; Metadaten wie der Aufnahmeort werden nicht
        // angefordert.
        final picked = await ImagePicker().pickMultiImage(
          limit: RecipeImageReader.maxImages,
          requestFullMetadata: false,
        );
        return PickedImages([
          for (final file in picked.take(RecipeImageReader.maxImages))
            file.path,
        ]);
      case RecipeImageSource.documentScan:
        return _scanDocument();
    }
  }

  /// Öffnet den Dokumentenscanner. Das Gerät schreibt höchstens
  /// [RecipeImageReader.maxScanPages] Seiten als JPEG in den temporären
  /// Ordner der App und meldet die Gesamtzahl gescannter Seiten.
  Future<PickedImages> _scanDocument() async {
    final Map<Object?, Object?>? result;
    try {
      result = await _channel.invokeMapMethod<Object?, Object?>('scanDocument');
    } on PlatformException catch (error) {
      if (error.code == 'camera_denied') {
        throw const CameraAccessDeniedException();
      }
      rethrow;
    }
    // `null` = vom Nutzer abgebrochen.
    if (result == null) return PickedImages.none;
    final paths = [
      for (final path in result['paths'] as List<Object?>? ?? const [])
        if (path is String && path.isNotEmpty) path,
    ];
    final kept = paths.take(RecipeImageReader.maxScanPages).toList();
    // Mehr Seiten als erlaubt sollte das Gerät nicht liefern; sicherheitshalber
    // werden sie nicht ausgewertet und sofort gelöscht.
    await discardImages(paths.skip(kept.length).toList());
    final pageCount = switch (result['pageCount']) {
      final int count => count,
      _ => paths.length,
    };
    return PickedImages(
      kept,
      omittedPages: pageCount > kept.length ? pageCount - kept.length : 0,
    );
  }

  @override
  Future<List<RecognizedLine>> recognizeText(String path) async {
    try {
      final result = await _channel.invokeListMethod<Object?>('recognize', {
        'path': path,
      });
      return [
        for (final item in result ?? const <Object?>[])
          if (item is Map<Object?, Object?>) RecognizedLine.fromMap(item),
      ];
    } on PlatformException catch (error) {
      throw TextRecognitionException(error.code);
    } on MissingPluginException {
      throw const TextRecognitionException('unavailable');
    }
  }

  @override
  Future<void> discardImages(List<String> paths) async {
    for (final path in paths) {
      try {
        final file = File(path);
        if (await file.exists()) await file.delete();
      } on FileSystemException catch (error) {
        debugPrint('FoodLog: Temporäres Bild nicht gelöscht – $error');
      }
    }
  }
}
