import CoreGraphics
import Flutter
import Foundation
import ImageIO
import UIKit
import Vision

/// Texterkennung für die Rezeptübernahme aus Fotos, Screenshots und
/// gescannten Kochbuchseiten (Kanal `foodlog/text_recognition`, Gegenstück
/// lib/features/recipes/import/recipe_image_reader.dart). Den Scan selbst
/// übernimmt `DocumentScanner` (Methoden `scanAvailability`,
/// `scanDocument`).
///
/// Erkannt wird mit `VNRecognizeTextRequest` ausschließlich auf dem Gerät;
/// Vision nutzt dafür kein Netzwerk. Die App liest nur die Bilddatei, die ihr
/// übergeben wird, und speichert weder Bild noch Text.
///
/// Rückgabe je Bild: Liste von Zeilen `{text, x, y, width, height}`. Die
/// Werte sind normiert (0…1) mit Ursprung **oben links**; Vision liefert
/// den Ursprung unten links, umgerechnet wird in `topLeftBox(_:)`. Die
/// Lesereihenfolge (Spalten, Tabellen, Absätze) bestimmt die Dart-Seite in
/// lib/domain/text_layout.dart.
@MainActor
final class TextRecognitionChannel {
  private let channel: FlutterMethodChannel
  /// Liefert den Flutter-ViewController, über dem der Scanner erscheint.
  private let registrar: FlutterPluginRegistrar
  private let scanner = DocumentScanner()

  private enum RecognitionError: Error {
    case unreadableImage
  }

  init(registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
    channel = FlutterMethodChannel(
      name: "foodlog/text_recognition",
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterMethodNotImplemented)
        return
      }
      self.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "availability":
      // Vision erkennt Text ab iOS 13 auf dem Gerät; die App setzt iOS 17
      // voraus.
      result("available")
    case "scanAvailability":
      result(DocumentScanner.isSupported ? "available" : "unsupported")
    case "scanDocument":
      guard let presenter = presentingViewController() else {
        result(FlutterError(code: "no_view_controller", message: nil, details: nil))
        return
      }
      scanner.scan(presentingFrom: presenter, result: result)
    case "recognize":
      guard let arguments = call.arguments as? [String: Any],
        let path = arguments["path"] as? String, !path.isEmpty
      else {
        result(FlutterError(code: "invalid_arguments", message: "path fehlt", details: nil))
        return
      }
      Task {
        do {
          let lines = try await Self.recognize(path: path)
          result(lines.map { Self.dictionary(for: $0) })
        } catch RecognitionError.unreadableImage {
          result(FlutterError(code: "unreadable_image", message: nil, details: nil))
        } catch {
          result(
            FlutterError(code: "recognition_failed", message: "\(error)", details: nil))
        }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Oberster sichtbarer ViewController über der Flutter-Ansicht.
  private func presentingViewController() -> UIViewController? {
    var controller = registrar.viewController
    while let presented = controller?.presentedViewController, !presented.isBeingDismissed {
      controller = presented
    }
    return controller
  }

  private nonisolated static func dictionary(for line: RecognizedTextLine) -> [String: Any] {
    [
      "text": line.text,
      "x": Double(line.box.minX),
      "y": Double(line.box.minY),
      "width": Double(line.box.width),
      "height": Double(line.box.height),
    ]
  }

  /// Erkennt den Text außerhalb des Main-Threads; das Ergebnis kommt auf dem
  /// aufrufenden MainActor-Task zurück.
  private nonisolated static func recognize(path: String) async throws -> [RecognizedTextLine] {
    try await withCheckedThrowingContinuation { continuation in
      DispatchQueue.global(qos: .userInitiated).async {
        do {
          continuation.resume(returning: try Self.performRecognition(path: path))
        } catch {
          continuation.resume(throwing: error)
        }
      }
    }
  }

  /// Führt die Erkennung synchron aus (läuft auf einer Hintergrund-Queue).
  private nonisolated static func performRecognition(path: String) throws -> [RecognizedTextLine] {
    let url = URL(fileURLWithPath: path)
    guard FileManager.default.isReadableFile(atPath: path) else {
      throw RecognitionError.unreadableImage
    }
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.recognitionLanguages = ["de-DE", "en-US"]
    request.usesLanguageCorrection = true
    // Mit der Ausrichtung aus der Datei beziehen sich die Koordinaten auf
    // das aufrecht angezeigte Bild (wichtig bei Fotos im Hochformat).
    let handler = VNImageRequestHandler(
      url: url, orientation: orientation(of: url), options: [:])
    try handler.perform([request])
    let observations = request.results ?? []
    return observations.compactMap { observation in
      guard let candidate = observation.topCandidates(1).first else { return nil }
      let text = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !text.isEmpty else { return nil }
      return RecognizedTextLine(text: text, box: topLeftBox(observation.boundingBox))
    }
  }

  /// Ausrichtung laut Bilddatei (EXIF); ohne Angabe aufrecht.
  private nonisolated static func orientation(of url: URL) -> CGImagePropertyOrientation {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
      let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)
        as? [CFString: Any],
      let raw = properties[kCGImagePropertyOrientation] as? UInt32,
      let orientation = CGImagePropertyOrientation(rawValue: raw)
    else { return .up }
    return orientation
  }

  /// Rechnet eine normierte Vision-Box (Ursprung unten links) in eine Box
  /// mit Ursprung oben links um und begrenzt sie auf das Bild:
  /// `y_oben = 1 − (y_vision + höhe)`.
  nonisolated static func topLeftBox(_ box: CGRect) -> CGRect {
    let visible = box.standardized.intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
    guard !visible.isNull else { return .zero }
    return CGRect(
      x: visible.minX,
      y: 1 - visible.maxY,
      width: visible.width,
      height: visible.height
    )
  }
}

/// Eine erkannte Zeile mit normierter Lage (0…1, Ursprung oben links).
struct RecognizedTextLine: Sendable, Equatable {
  let text: String
  let box: CGRect
}
