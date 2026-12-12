import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../domain/text_layout.dart';

/// Woher die Bilder für die Rezeptübernahme kommen.
///
/// Weitere Quellen (z. B. ein Dokumentenscan mit mehreren Seiten) liefern
/// ebenfalls eine Liste von Bilddateien und durchlaufen danach dieselbe
/// Texterkennung, Zeilenordnung und Zuordnung.
enum RecipeImageSource {
  /// Fotos oder Screenshots aus der Fotomediathek.
  photoLibrary,
}

/// Die Texterkennung ist fehlgeschlagen (Bild nicht lesbar oder Fehler der
/// Erkennung).
class TextRecognitionException implements Exception {
  const TextRecognitionException(this.code);

  final String code;

  @override
  String toString() => 'TextRecognitionException($code)';
}

/// Bilder auswählen und Text darauf erkennen – ausschließlich auf dem
/// Gerät, ohne Netzwerk.
abstract interface class RecipeImageReader {
  /// Höchstzahl Bilder je Übernahme (z. B. ein Rezept über zwei
  /// Screenshots).
  static const int maxImages = 4;

  /// `true`, wenn Texterkennung auf diesem Gerät möglich ist. Sonst wird
  /// die Übernahme aus Fotos nicht angeboten.
  Future<bool> isAvailable();

  /// Lässt Bilder auswählen; liefert die Pfade temporärer Kopien in der
  /// gewählten Reihenfolge oder eine leere Liste bei „Abbrechen“.
  Future<List<String>> pickImages(RecipeImageSource source);

  /// Erkannte Zeilen eines Bildes mit ihrer Lage.
  Future<List<RecognizedLine>> recognizeText(String path);

  /// Löscht die temporären Kopien der ausgewählten Bilder.
  Future<void> discardImages(List<String> paths);
}

/// Bildauswahl über image_picker und Texterkennung über den Kanal
/// `foodlog/text_recognition` (siehe
/// `ios/Runner/TextRecognitionChannel.swift`).
class PlatformRecipeImageReader implements RecipeImageReader {
  static const MethodChannel _channel = MethodChannel(
    'foodlog/text_recognition',
  );

  @override
  Future<bool> isAvailable() async {
    try {
      return await _channel.invokeMethod<String>('availability') == 'available';
    } on MissingPluginException {
      // Nur die iOS-App hat eine Texterkennung.
      return false;
    } on PlatformException catch (error) {
      debugPrint('FoodLog: Texterkennung nicht prüfbar – $error');
      return false;
    }
  }

  @override
  Future<List<String>> pickImages(RecipeImageSource source) async {
    switch (source) {
      case RecipeImageSource.photoLibrary:
        // Volle Auflösung ohne erneute Komprimierung, damit kleine Schrift
        // lesbar bleibt; Metadaten wie der Aufnahmeort werden nicht
        // angefordert.
        final picked = await ImagePicker().pickMultiImage(
          limit: RecipeImageReader.maxImages,
          requestFullMetadata: false,
        );
        return [
          for (final file in picked.take(RecipeImageReader.maxImages))
            file.path,
        ];
    }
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
