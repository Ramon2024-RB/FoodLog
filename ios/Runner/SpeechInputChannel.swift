import AVFoundation
import Flutter
import Speech

/// Spracheingabe für die Einkaufsliste (Kanal `foodlog/speech`, Gegenstück
/// lib/features/shopping/speech_input.dart).
///
/// Erkannt wird ausschließlich auf dem Gerät (`requiresOnDeviceRecognition`).
/// Ist das für Deutsch nicht möglich, meldet der Kanal „unavailable“ und die
/// App blendet das Mikrofon aus. Aufnahmen werden nicht gespeichert.
@MainActor
final class SpeechInputChannel {
  private let channel: FlutterMethodChannel
  private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "de-DE"))
  private let audioEngine = AVAudioEngine()
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var task: SFSpeechRecognitionTask?
  private var tapInstalled = false

  private enum SpeechError: Error {
    case unavailable
    case notAuthorized
    case noMicrophone
  }

  init(registrar: FlutterPluginRegistrar) {
    channel = FlutterMethodChannel(name: "foodlog/speech", binaryMessenger: registrar.messenger())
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
      result(availability())
    case "requestPermission":
      Task {
        let permission = await self.requestPermission()
        result(permission)
      }
    case "start":
      do {
        try start()
        result(nil)
      } catch {
        tearDown()
        result(FlutterError(code: "start_failed", message: "\(error)", details: nil))
      }
    case "stop":
      stop()
      result(nil)
    case "cancel":
      task?.cancel()
      tearDown()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// „available“, „unknown“ (vor der ersten Erlaubnis nicht sicher
  /// feststellbar) oder „unavailable“.
  private func availability() -> String {
    guard let recognizer else { return "unavailable" }
    if recognizer.supportsOnDeviceRecognition { return "available" }
    switch SFSpeechRecognizer.authorizationStatus() {
    case .notDetermined, .denied:
      return "unknown"
    default:
      return "unavailable"
    }
  }

  /// Fragt nach Spracherkennung und Mikrofon. „granted“, „denied“ oder
  /// „unavailable“ (keine Erkennung auf dem Gerät).
  private func requestPermission() async -> String {
    let status = await Self.requestSpeechAuthorization()
    switch status {
    case .authorized:
      break
    case .restricted:
      return "unavailable"
    default:
      return "denied"
    }
    guard await AVAudioApplication.requestRecordPermission() else { return "denied" }
    guard recognizer?.supportsOnDeviceRecognition == true else { return "unavailable" }
    return "granted"
  }

  private nonisolated static func requestSpeechAuthorization() async
    -> SFSpeechRecognizerAuthorizationStatus
  {
    await withCheckedContinuation { continuation in
      SFSpeechRecognizer.requestAuthorization { status in
        continuation.resume(returning: status)
      }
    }
  }

  private func start() throws {
    guard let recognizer, recognizer.supportsOnDeviceRecognition else {
      throw SpeechError.unavailable
    }
    guard SFSpeechRecognizer.authorizationStatus() == .authorized,
      AVAudioApplication.shared.recordPermission == .granted
    else { throw SpeechError.notAuthorized }

    task?.cancel()
    tearDown()

    let session = AVAudioSession.sharedInstance()
    try session.setCategory(.record, mode: .measurement, options: .duckOthers)
    try session.setActive(true, options: .notifyOthersOnDeactivation)

    let input = audioEngine.inputNode
    let format = input.outputFormat(forBus: 0)
    guard format.sampleRate > 0, format.channelCount > 0 else { throw SpeechError.noMicrophone }

    let request = SFSpeechAudioBufferRecognitionRequest()
    request.requiresOnDeviceRecognition = true
    request.shouldReportPartialResults = true
    request.addsPunctuation = true
    self.request = request

    Self.installTap(on: input, format: format, request: request)
    tapInstalled = true
    audioEngine.prepare()
    try audioEngine.start()
    task = Self.recognitionTask(recognizer: recognizer, request: request, owner: self)
  }

  // Die Blöcke laufen auf Threads von AVFoundation und Speech. Sie werden
  // deshalb außerhalb des MainActor erzeugt und springen für Rückmeldungen
  // ausdrücklich auf den MainActor zurück.
  private nonisolated static func installTap(
    on input: AVAudioInputNode,
    format: AVAudioFormat,
    request: SFSpeechAudioBufferRecognitionRequest
  ) {
    input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
      request.append(buffer)
    }
  }

  private nonisolated static func recognitionTask(
    recognizer: SFSpeechRecognizer,
    request: SFSpeechAudioBufferRecognitionRequest,
    owner: SpeechInputChannel
  ) -> SFSpeechRecognitionTask {
    recognizer.recognitionTask(with: request) { [weak owner] result, error in
      guard let owner else { return }
      let text = result?.bestTranscription.formattedString
      let isFinal = result?.isFinal ?? false
      let failed = error != nil
      Task { @MainActor in
        owner.deliver(text: text, isFinal: isFinal, failed: failed)
      }
    }
  }

  private func deliver(text: String?, isFinal: Bool, failed: Bool) {
    guard task != nil else { return }
    if let text, !text.isEmpty {
      channel.invokeMethod("onText", arguments: text)
    }
    guard isFinal || failed else { return }
    tearDown()
    channel.invokeMethod("onEnd", arguments: isFinal ? nil : "recognition_failed")
  }

  /// Beendet die Aufnahme; der endgültige Text folgt über `deliver`.
  private func stop() {
    stopAudio()
    request?.endAudio()
  }

  private func stopAudio() {
    if audioEngine.isRunning {
      audioEngine.stop()
    }
    if tapInstalled {
      audioEngine.inputNode.removeTap(onBus: 0)
      tapInstalled = false
    }
  }

  private func tearDown() {
    stopAudio()
    request?.endAudio()
    request = nil
    task = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }
}
