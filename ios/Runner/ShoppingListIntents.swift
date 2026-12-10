import AppIntents

/// Siri-Kurzbefehl „Zur Einkaufsliste hinzufügen“: setzt einen oder mehrere
/// Artikel auf die Liste, ohne die App zu öffnen.
///
/// App Shortcuts brauchen weder die Siri-Berechtigung (Entitlement) noch
/// `NSSiriUsageDescription`; beides gilt nur für SiriKit-Intents.
struct AddToShoppingListIntent: AppIntent {
  static let title: LocalizedStringResource = "Zur Einkaufsliste hinzufügen"
  static let openAppWhenRun = false

  @Parameter(
    title: "Artikel",
    requestValueDialog: IntentDialog("Was soll auf die Einkaufsliste?")
  )
  var items: String

  func perform() async throws -> some IntentResult & ProvidesDialog {
    let message: String
    do {
      let outcome = try ShoppingListWriter.add(items, to: ShoppingListWriter.databaseURL)
      message = ShoppingListWriter.reply(for: outcome)
      if case .added = outcome {
        // Ist die App geöffnet, zeigt sie die neuen Artikel sofort.
        await MainActor.run { ShortcutBridge.shared.notifyDataChanged() }
      }
    } catch {
      message = ShoppingListWriter.failureReply
    }
    return .result(dialog: "\(message)")
  }
}

/// Siri-Kurzbefehl „Einkaufsliste öffnen“: öffnet FoodLog im Tab Einkauf.
struct OpenShoppingListIntent: AppIntent {
  static let title: LocalizedStringResource = "Einkaufsliste öffnen"
  static let openAppWhenRun = true

  @MainActor
  func perform() async throws -> some IntentResult {
    ShortcutBridge.shared.openShoppingList()
    return .result()
  }
}

/// Sätze für Siri und die Kurzbefehle-App. Jeder Satz enthält den App-Namen.
struct FoodLogShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: AddToShoppingListIntent(),
      phrases: [
        "Zur \(.applicationName) Einkaufsliste hinzufügen",
        "\(.applicationName) Einkaufsliste ergänzen",
        "Etwas auf die \(.applicationName) Einkaufsliste setzen",
        "Auf die \(.applicationName) Einkaufsliste setzen",
        "In \(.applicationName) etwas auf die Einkaufsliste setzen",
      ],
      shortTitle: "Zur Einkaufsliste",
      systemImageName: "cart.badge.plus"
    )
    AppShortcut(
      intent: OpenShoppingListIntent(),
      phrases: [
        "\(.applicationName) Einkaufsliste öffnen",
        "Einkaufsliste in \(.applicationName) öffnen",
        "Zeig mir die \(.applicationName) Einkaufsliste",
      ],
      shortTitle: "Einkaufsliste öffnen",
      systemImageName: "cart"
    )
  }
}
