import Flutter

/// Verbindung der Siri-Kurzbefehle zur Flutter-Oberfläche (Kanal
/// `foodlog/shortcuts`, Gegenstück lib/app/app_shortcuts.dart).
@MainActor
final class ShortcutBridge {
  static let shared = ShortcutBridge()

  private static let shoppingTab = "shopping"

  private var channel: FlutterMethodChannel?

  /// Tab-Wunsch, den Flutter noch nicht übernommen hat, z. B. weil die App
  /// erst durch den Kurzbefehl gestartet wurde.
  private var pendingTab: String?

  func attach(to registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "foodlog/shortcuts",
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "takePendingTab" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(self?.takePendingTab())
    }
    self.channel = channel
  }

  /// Öffnet den Tab Einkauf; läuft Flutter noch nicht, holt die App den
  /// Wunsch beim Start ab.
  func openShoppingList() {
    pendingTab = Self.shoppingTab
    channel?.invokeMethod("openTab", arguments: Self.shoppingTab) { [weak self] response in
      if (response as? Bool) == true {
        self?.pendingTab = nil
      }
    }
  }

  /// Meldet Flutter, dass der Kurzbefehl Daten geändert hat.
  func notifyDataChanged() {
    channel?.invokeMethod("dataChanged", arguments: nil)
  }

  private func takePendingTab() -> String? {
    defer { pendingTab = nil }
    return pendingTab
  }
}
