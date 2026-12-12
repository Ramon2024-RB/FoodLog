import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var speechInput: SpeechInputChannel?
  private var textRecognition: TextRecognitionChannel?
  private var translation: TranslationChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Mitteilungen der Kochtimer auch anzeigen, während die App offen ist.
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Siri-Kurzbefehle und Spracheingabe der Einkaufsliste.
    if let shortcuts = engineBridge.pluginRegistry.registrar(forPlugin: "FoodLogShortcuts") {
      ShortcutBridge.shared.attach(to: shortcuts)
    }
    if let speech = engineBridge.pluginRegistry.registrar(forPlugin: "FoodLogSpeech") {
      speechInput = SpeechInputChannel(registrar: speech)
    }
    // Texterkennung und Dokumentenscan für Rezepte aus Fotos, Screenshots und
    // Kochbuchseiten (nur auf dem Gerät).
    if let recognition = engineBridge.pluginRegistry.registrar(forPlugin: "FoodLogTextRecognition") {
      textRecognition = TextRecognitionChannel(registrar: recognition)
    }
    // Übersetzung englischer Rezepte ins Deutsche (nur auf dem Gerät).
    if let translator = engineBridge.pluginRegistry.registrar(forPlugin: "FoodLogTranslation") {
      translation = TranslationChannel(registrar: translator)
    }
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "FoodLogSystem") else {
      return
    }
    // Öffnet die Einstellungen der App, z. B. um Mitteilungen zu erlauben.
    let channel = FlutterMethodChannel(
      name: "foodlog/system",
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "openSettings" else {
        result(FlutterMethodNotImplemented)
        return
      }
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      result(nil)
    }
  }
}
