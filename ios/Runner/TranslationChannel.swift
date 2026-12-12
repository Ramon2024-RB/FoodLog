import Flutter
import Foundation
import SwiftUI
import Translation
import UIKit

/// Übersetzung englischer Rezepte ins Deutsche (Kanal `foodlog/translation`,
/// Gegenstück lib/features/recipes/import/recipe_translator.dart).
///
/// Übersetzt wird mit Apples Translation-Framework ausschließlich auf dem
/// Gerät. Fehlt das Sprachpaket Englisch–Deutsch, zeigt das System beim
/// ersten Übersetzen selbst den Dialog zum Laden; das Paket kommt von Apple,
/// die Texte verlassen das Gerät nicht. Die App speichert weder Texte noch
/// Ergebnisse.
///
/// Methoden:
/// - `availability` → `installed`, `supported` (Sprachpaket muss geladen
///   werden), `unsupported` oder `unavailable` (vor iOS 18).
/// - `translate` mit `{texts: [String]}` → `[String]` in derselben
///   Reihenfolge. Fehlercodes: `unsupported`, `cancelled` (abgebrochen oder
///   Laden des Sprachpakets abgelehnt), `failed`.
/// - `cancel` bricht eine laufende Übersetzung ab.
///
/// Programmatisch übersetzen lässt sich bis iOS 18 nur über die
/// SwiftUI-Modifikation `.translationTask`. Dafür wird für die Dauer einer
/// Übersetzung eine unsichtbare SwiftUI-Ansicht (1 × 1 pt, transparent, ohne
/// Bedienung) als Kind des Flutter-ViewControllers eingehängt und danach
/// wieder entfernt.
@MainActor
final class TranslationChannel {
  private let channel: FlutterMethodChannel
  private let registrar: FlutterPluginRegistrar

  /// Laufende Übersetzung: Antwort an Flutter und eingehängte Ansicht.
  private struct PendingTranslation {
    let id: UUID
    let result: FlutterResult
    let host: UIViewController
  }

  private var pending: PendingTranslation?

  init(registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
    channel = FlutterMethodChannel(
      name: "foodlog/translation",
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
      guard #available(iOS 18.0, *) else {
        result("unavailable")
        return
      }
      Task {
        result(await TranslationSupport.status())
      }
    case "translate":
      guard let arguments = call.arguments as? [String: Any],
        let texts = arguments["texts"] as? [String]
      else {
        result(FlutterError(code: "invalid_arguments", message: "texts fehlt", details: nil))
        return
      }
      guard #available(iOS 18.0, *) else {
        result(FlutterError(code: "unsupported", message: nil, details: nil))
        return
      }
      guard !texts.isEmpty else {
        result([String]())
        return
      }
      start(texts: texts, result: result)
    case "cancel":
      finishPending(with: FlutterError(code: "cancelled", message: nil, details: nil))
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  @available(iOS 18.0, *)
  private func start(texts: [String], result: @escaping FlutterResult) {
    // Es läuft immer nur eine Übersetzung; eine ältere gilt als abgebrochen.
    finishPending(with: FlutterError(code: "cancelled", message: nil, details: nil))
    guard let parent = registrar.viewController else {
      result(FlutterError(code: "failed", message: "kein ViewController", details: nil))
      return
    }
    let id = UUID()
    let host = UIHostingController(
      rootView: TranslationHostView(texts: texts) { [weak self] outcome in
        self?.complete(id: id, outcome: outcome)
      }
    )
    host.view.backgroundColor = .clear
    host.view.isUserInteractionEnabled = false
    host.view.accessibilityElementsHidden = true
    host.view.frame = CGRect(x: 0, y: 0, width: 1, height: 1)
    parent.addChild(host)
    parent.view.addSubview(host.view)
    host.didMove(toParent: parent)
    pending = PendingTranslation(id: id, result: result, host: host)
  }

  /// Ergebnis der Ansicht; veraltete Ergebnisse (bereits abgebrochen)
  /// werden verworfen.
  private func complete(id: UUID, outcome: TranslationOutcome) {
    guard let current = pending, current.id == id else { return }
    switch outcome {
    case .translated(let texts):
      finishPending(with: texts)
    case .failed(let code):
      finishPending(with: FlutterError(code: code, message: nil, details: nil))
    }
  }

  /// Beantwortet die laufende Übersetzung und entfernt die Ansicht. Das
  /// Entfernen beendet auch eine noch laufende `.translationTask`.
  private func finishPending(with value: Any?) {
    guard let current = pending else { return }
    pending = nil
    current.host.willMove(toParent: nil)
    current.host.view.removeFromSuperview()
    current.host.removeFromParent()
    current.result(value)
  }
}

/// Ergebnis einer Übersetzung: Texte in der Reihenfolge der Anfrage oder
/// ein Fehlercode für Flutter.
enum TranslationOutcome: Sendable, Equatable {
  case translated([String])
  case failed(String)

  /// Ordnet die übersetzten Texte über ihre Kennung (Index als Text) der
  /// Anfrage zu. Fehlt eine Übersetzung, bleibt der Ausgangstext stehen.
  static func ordered(
    sources: [String],
    translations: [(clientIdentifier: String?, targetText: String)]
  ) -> [String] {
    var result = sources
    for translation in translations {
      guard let identifier = translation.clientIdentifier,
        let index = Int(identifier), result.indices.contains(index)
      else { continue }
      result[index] = translation.targetText
    }
    return result
  }
}

/// Sprachpaar und Verfügbarkeit der Übersetzung auf dem Gerät.
@available(iOS 18.0, *)
enum TranslationSupport {
  static var configuration: TranslationSession.Configuration {
    TranslationSession.Configuration(
      source: Locale.Language(identifier: "en"),
      target: Locale.Language(identifier: "de")
    )
  }

  /// Verfügbarkeit Englisch → Deutsch als Text für Flutter.
  static func status() async -> String {
    let availability = LanguageAvailability()
    let status = await availability.status(
      from: Locale.Language(identifier: "en"),
      to: Locale.Language(identifier: "de")
    )
    switch status {
    case .installed:
      return "installed"
    case .supported:
      return "supported"
    case .unsupported:
      return "unsupported"
    @unknown default:
      return "unsupported"
    }
  }

  /// Fehlercode nach einer gescheiterten Übersetzung. Ist das Sprachpaket
  /// danach noch nicht geladen, hat der Nutzer das Laden abgelehnt.
  static func failureCode(for error: any Error) async -> String {
    if error is CancellationError { return "cancelled" }
    switch await status() {
    case "unsupported":
      return "unsupported"
    case "supported":
      return "cancelled"
    default:
      return "failed"
    }
  }
}

/// Unsichtbare Ansicht, die die Übersetzung über `.translationTask`
/// ausführt und das Ergebnis einmal meldet.
@available(iOS 18.0, *)
private struct TranslationHostView: View {
  let texts: [String]
  let onFinish: @MainActor @Sendable (TranslationOutcome) -> Void

  var body: some View {
    Color.clear
      .frame(width: 1, height: 1)
      .accessibilityHidden(true)
      .translationTask(TranslationSupport.configuration) { session in
        let requests = texts.enumerated().map { index, text in
          TranslationSession.Request(sourceText: text, clientIdentifier: String(index))
        }
        let outcome: TranslationOutcome
        do {
          let responses = try await session.translations(from: requests)
          outcome = .translated(
            TranslationOutcome.ordered(
              sources: texts,
              translations: responses.map {
                (clientIdentifier: $0.clientIdentifier, targetText: $0.targetText)
              }
            )
          )
        } catch {
          outcome = .failed(await TranslationSupport.failureCode(for: error))
        }
        await MainActor.run {
          onFinish(outcome)
        }
      }
  }
}
