import AVFoundation
import Flutter
import Foundation
import UIKit
import VisionKit

/// Dokumentenscan für die Rezeptübernahme aus Kochbüchern (Methode
/// `scanDocument` im Kanal `foodlog/text_recognition`, siehe
/// TextRecognitionChannel.swift; Gegenstück
/// lib/features/recipes/import/recipe_image_reader.dart).
///
/// Nutzt Apples Dokumentenscanner (`VNDocumentCameraViewController`) mit
/// Kantenerkennung, Entzerrung und mehreren Seiten. Die gesicherten Seiten
/// werden einzeln als JPEG in den temporären Ordner der App geschrieben
/// (Datenschutzklasse „complete“) und als Pfade in Seitenreihenfolge
/// zurückgegeben; die Dart-Seite löscht sie nach der Übernahme. Abbrechen
/// liefert `nil`.
///
/// Rückgabe: `{paths: [String], pageCount: Int}`; `pageCount` ist die Zahl
/// gescannter Seiten, `paths` enthält höchstens `DocumentScanPages.maxPages`.
///
/// Das Delegate-Protokoll von VisionKit ist nicht als MainActor markiert,
/// ruft aber immer auf dem Main-Thread auf. `@preconcurrency` übernimmt diese
/// Zusicherung und prüft sie zur Laufzeit.
@MainActor
final class DocumentScanner: NSObject, @preconcurrency VNDocumentCameraViewControllerDelegate {
  /// Antwort an Flutter für den laufenden Scan; `nil`, wenn keiner läuft.
  private var pendingResult: FlutterResult?

  private enum ScanError: Error {
    case encodingFailed
  }

  /// `false` z. B. im Simulator oder ohne geeignete Kamera; dann bietet die
  /// App den Scan nicht an.
  static var isSupported: Bool {
    VNDocumentCameraViewController.isSupported
  }

  /// Zeigt den Scanner über [presenter]. Die Antwort folgt, sobald der
  /// Nutzer sichert, abbricht oder ein Fehler auftritt.
  func scan(presentingFrom presenter: UIViewController, result: @escaping FlutterResult) {
    guard pendingResult == nil else {
      result(FlutterError(code: "scan_in_progress", message: nil, details: nil))
      return
    }
    guard Self.isSupported else {
      result(FlutterError(code: "unsupported", message: nil, details: nil))
      return
    }
    switch AVCaptureDevice.authorizationStatus(for: .video) {
    case .denied, .restricted:
      result(FlutterError(code: "camera_denied", message: nil, details: nil))
      return
    default:
      // Noch nicht gefragt: Der Scanner fragt beim Öffnen selbst nach.
      break
    }
    let controller = VNDocumentCameraViewController()
    controller.delegate = self
    pendingResult = result
    presenter.present(controller, animated: true)
  }

  // MARK: - VNDocumentCameraViewControllerDelegate

  func documentCameraViewController(
    _ controller: VNDocumentCameraViewController,
    didFinishWith scan: VNDocumentCameraScan
  ) {
    controller.dismiss(animated: true)
    let pageCount = scan.pageCount
    let keptPages = DocumentScanPages.keptPageCount(of: pageCount)
    let session = UUID().uuidString
    Task {
      var paths: [String] = []
      do {
        for index in 0..<keptPages {
          // Je Seite nur ein Bild im Speicher: kodieren, schreiben, freigeben.
          let data = try Self.jpegData(of: scan, page: index)
          let url = DocumentScanPages.fileURL(session: session, page: index)
          try await Self.write(data, to: url)
          paths.append(url.path(percentEncoded: false))
        }
        finish(["paths": paths, "pageCount": pageCount] as [String: Any])
      } catch {
        Self.removeFiles(atPaths: paths)
        finish(FlutterError(code: "scan_failed", message: "\(error)", details: nil))
      }
    }
  }

  func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
    controller.dismiss(animated: true)
    // Abbruch durch den Nutzer ist kein Fehler.
    finish(nil)
  }

  func documentCameraViewController(
    _ controller: VNDocumentCameraViewController,
    didFailWithError error: Error
  ) {
    controller.dismiss(animated: true)
    finish(FlutterError(code: "scan_failed", message: "\(error)", details: nil))
  }

  // MARK: - Hilfen

  /// Beantwortet den laufenden Scan genau einmal.
  private func finish(_ value: Any?) {
    guard let result = pendingResult else { return }
    pendingResult = nil
    result(value)
  }

  /// JPEG einer Seite; das Seitenbild wird sofort wieder freigegeben.
  private static func jpegData(of scan: VNDocumentCameraScan, page index: Int) throws -> Data {
    let data = autoreleasepool {
      scan.imageOfPage(at: index).jpegData(compressionQuality: DocumentScanPages.jpegQuality)
    }
    guard let data else { throw ScanError.encodingFailed }
    return data
  }

  /// Schreibt außerhalb des Main-Threads, geschützt bis zum Entsperren des
  /// Geräts (`completeFileProtection`).
  private nonisolated static func write(_ data: Data, to url: URL) async throws {
    try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
      DispatchQueue.global(qos: .userInitiated).async {
        do {
          try data.write(to: url, options: [.atomic, .completeFileProtection])
          continuation.resume()
        } catch {
          continuation.resume(throwing: error)
        }
      }
    }
  }

  /// Entfernt bereits geschriebene Seiten, wenn der Scan scheitert.
  private nonisolated static func removeFiles(atPaths paths: [String]) {
    for path in paths {
      try? FileManager.default.removeItem(atPath: path)
    }
  }
}

/// Begrenzung und Dateinamen der gescannten Seiten (ohne UI, testbar).
enum DocumentScanPages {
  /// Höchstzahl ausgewerteter Seiten (gleicher Wert wie
  /// `RecipeImageReader.maxScanPages` in Dart). Weitere Seiten werden nicht
  /// geschrieben; die App weist darauf hin.
  static let maxPages = 6

  /// Hohe Qualität, damit kleine Schrift lesbar bleibt.
  static let jpegQuality: CGFloat = 0.9

  /// Zahl der Seiten, die geschrieben und ausgewertet werden.
  static func keptPageCount(of pageCount: Int) -> Int {
    min(max(pageCount, 0), maxPages)
  }

  /// Eindeutiger Dateiname je Scan und Seite (Seiten ab 1 gezählt).
  static func fileName(session: String, page index: Int) -> String {
    "foodlog-scan-\(session)-\(index + 1).jpg"
  }

  /// Ablage im temporären Ordner des App-Containers.
  static func fileURL(
    session: String,
    page index: Int,
    in directory: URL = FileManager.default.temporaryDirectory
  ) -> URL {
    directory.appending(path: fileName(session: session, page: index), directoryHint: .notDirectory)
  }
}
