import AVFoundation
import Flutter
import Speech

/// Spracheingabe für die Einkaufsliste (Kanal `foodlog/speech`, Gegenstück
/// lib/features/shopping/speech_input.dart).
///
/// Erkannt wird ausschließlich auf dem Gerät (`requiresOnDeviceRecognition`).
/// Ist das für Deutsch nicht möglich, meldet der Kanal „unavailable“ und die
/// App blendet das Mikrofon aus. Aufnahmen werden nicht gespeichert.
///
/// Sprechpausen beenden die Aufnahme nicht: Schließt die Erkennung nach einer
/// Pause ihren Abschnitt ab (`isFinal`), läuft das Mikrofon weiter und ein
/// neuer Abschnitt beginnt sofort. Zusammengesetzt wird der Text in
/// lib/domain/speech_transcript.dart. Die Aufnahme endet erst mit „stop“
/// (Nutzer, Stille oder Höchstdauer in der App), „cancel“ oder einem Fehler.
@MainActor
final class SpeechInputChannel {
  private let channel: FlutterMethodChannel
  private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "de-DE"))
  private let audioEngine = AVAudioEngine()
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var task: SFSpeechRecognitionTask?
  private var tapInstalled = false
  /// Leitet die Audiodaten des Mikrofons an den aktuellen Abschnitt weiter.
  private let relay = SpeechBufferRelay()
  /// Zählt die Abschnitte, damit verspätete Rückmeldungen früherer
  /// Abschnitte nichts mehr auslösen.
  private var segment = 0
  /// Die Aufnahme wurde mit „stop“ beendet; der nächste Abschluss ist das Ende.
  private var stopping = false
  /// Fehlgeschlagene Abschnitte in Folge ohne erkannten Text.
  private var failuresInRow = 0
  private static let maxFailuresInRow = 3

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
        task?.cancel()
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

    stopping = false
    failuresInRow = 0
    startSegment(recognizer: recognizer)
    Self.installTap(on: input, format: format, relay: relay)
    tapInstalled = true
    audioEngine.prepare()
    try audioEngine.start()
  }

  /// Beginnt einen neuen Abschnitt der Erkennung. Das Mikrofon läuft dabei
  /// weiter; ab sofort gehen die Audiodaten an den neuen Abschnitt.
  private func startSegment(recognizer: SFSpeechRecognizer) {
    let request = SFSpeechAudioBufferRecognitionRequest()
    request.requiresOnDeviceRecognition = true
    request.shouldReportPartialResults = true
    request.addsPunctuation = true
    let previous = self.request
    self.request = request
    relay.request = request
    previous?.endAudio()
    segment += 1
    task = Self.recognitionTask(
      recognizer: recognizer, request: request, segment: segment, owner: self)
  }

  // Die Blöcke laufen auf Threads von AVFoundation und Speech. Sie werden
  // deshalb außerhalb des MainActor erzeugt und springen für Rückmeldungen
  // ausdrücklich auf den MainActor zurück.
  private nonisolated static func installTap(
    on input: AVAudioInputNode,
    format: AVAudioFormat,
    relay: SpeechBufferRelay
  ) {
    input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
      relay.append(buffer)
    }
  }

  private nonisolated static func recognitionTask(
    recognizer: SFSpeechRecognizer,
    request: SFSpeechAudioBufferRecognitionRequest,
    segment: Int,
    owner: SpeechInputChannel
  ) -> SFSpeechRecognitionTask {
    recognizer.recognitionTask(with: request) { [weak owner] result, error in
      guard let owner else { return }
      let text = result?.bestTranscription.formattedString
      let isFinal = result?.isFinal ?? false
      // Ab iOS 17 schließt die Erkennung auf dem Gerät eine Äußerung nach
      // einer Pause mit Metadaten ab und beginnt danach oft neu.
      let pause = result?.speechRecognitionMetadata != nil
      let failed = error != nil
      Task { @MainActor in
        owner.deliver(
          segment: segment, text: text, pause: pause, isFinal: isFinal, failed: failed)
      }
    }
  }

  private func deliver(segment: Int, text: String?, pause: Bool, isFinal: Bool, failed: Bool) {
    guard task != nil, segment == self.segment else { return }
    let ended = isFinal || failed
    let heard = !(text ?? "").isEmpty
    if heard {
      failuresInRow = 0
    }
    if heard || ended {
      let arguments: [String: Any] = [
        "text": text ?? "",
        "pause": pause,
        "segmentEnd": ended,
      ]
      channel.invokeMethod("onText", arguments: arguments)
    }
    guard ended else { return }
    if !stopping, let recognizer, audioEngine.isRunning {
      if failed, !heard {
        failuresInRow += 1
      }
      if failuresInRow < Self.maxFailuresInRow {
        // Pause oder abgebrochener Abschnitt: weiter zuhören.
        startSegment(recognizer: recognizer)
        return
      }
    }
    tearDown()
    channel.invokeMethod("onEnd", arguments: isFinal ? nil : "recognition_failed")
  }

  /// Beendet die Aufnahme; der endgültige Text folgt über `deliver`.
  private func stop() {
    guard task != nil else { return }
    stopping = true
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
    relay.request = nil
    request?.endAudio()
    request = nil
    task = nil
    stopping = false
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }
}

/// Übergibt die Audiodaten aus dem Tap (Audio-Thread) an den aktuellen
/// Abschnitt der Erkennung. Der Abschnitt wird auf dem MainActor gewechselt;
/// die Sperre schützt den Zugriff über die Threads hinweg.
final class SpeechBufferRelay: @unchecked Sendable {
  private let lock = NSLock()
  private var current: SFSpeechAudioBufferRecognitionRequest?

  var request: SFSpeechAudioBufferRecognitionRequest? {
    get { lock.withLock { current } }
    set { lock.withLock { current = newValue } }
  }

  func append(_ buffer: AVAudioPCMBuffer) {
    request?.append(buffer)
  }
}
