import AVFoundation
import Speech

/**
 * Talking to Grandma instead of typing. Speech becomes text in the chat field as you speak; you stop,
 * read it over, and send it like a typed message.
 *
 * Long dictation: recognition on the device has no time limit, but Apple's server recognition stops
 * after about a minute. When a pass ends while you're still talking, the text so far is kept and a new
 * pass starts, so a long message comes through whole.
 */
@MainActor @Observable
final class VoiceInput {
    enum Status: Equatable { case idle, listening, denied, unavailable }
    private(set) var status: Status = .idle
    /// Everything heard so far, plus whatever was typed before the mic was tapped
    private(set) var transcript = ""

    private var committed = ""
    private let engine = AVAudioEngine()
    private let box = RequestBox()
    private var task: SFSpeechRecognitionTask?
    private var emptyPasses = 0
    private let recognizer = SFSpeechRecognizer(locale: .current) ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US"))

    var isListening: Bool { status == .listening }

    /// Starts listening, keeping `typed` in front of what's said
    func start(after typed: String) async {
        guard status != .listening else { return }
        guard await Self.authorize() else { status = .denied; return }
        guard let recognizer, recognizer.isAvailable else { status = .unavailable; return }
        let typed = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        committed = typed.isEmpty ? "" : typed + " "
        transcript = typed
        emptyPasses = 0
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            let input = engine.inputNode
            input.removeTap(onBus: 0)
            Self.installTap(on: input, box: box)
            engine.prepare()
            try engine.start()
        } catch {
            status = .unavailable
            return
        }
        status = .listening
        beginPass(recognizer)
    }

    /// Stops listening; the transcript stays for the user to read and send
    func stop() {
        guard status == .listening else { return }
        status = .idle
        box.request?.endAudio()
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// After sending: forget the transcript
    func clear() { transcript = ""; committed = "" }

    // MARK: Recognition passes

    private func beginPass(_ recognizer: SFSpeechRecognizer) {
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
        request.addsPunctuation = true
        // On the device when it can: private, offline and with no one-minute limit
        if recognizer.supportsOnDeviceRecognition { request.requiresOnDeviceRecognition = true }
        box.request = request
        task = Self.recognize(recognizer, request) { [weak self] text, final, failed in
            self?.heard(text, final: final, failed: failed, request: request)
        }
    }

    private func heard(_ text: String?, final: Bool, failed: Bool, request: SFSpeechAudioBufferRecognitionRequest) {
        guard request === box.request else { return } // a pass that's already been replaced
        if let text, !text.isEmpty {
            transcript = committed + text
            emptyPasses = 0
        }
        guard final || failed else { return }
        // The pass ended. Still listening means it hit its time limit or a pause: keep the text, go on.
        committed = transcript.isEmpty ? "" : transcript + " "
        if status == .listening, let recognizer {
            emptyPasses += (text ?? "").isEmpty ? 1 : 0
            if emptyPasses >= 3 { stop() } else { beginPass(recognizer) }
        }
    }

    // MARK: Off the main actor (audio and recognition call back on their own threads)

    /// The microphone tap runs on the audio thread, so it's made outside the main actor
    nonisolated private static func installTap(on input: AVAudioInputNode, box: RequestBox) {
        let format = input.outputFormat(forBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in box.request?.append(buffer) }
    }

    nonisolated private static func recognize(_ recognizer: SFSpeechRecognizer, _ request: SFSpeechAudioBufferRecognitionRequest,
                                              _ handle: @escaping @MainActor (String?, Bool, Bool) -> Void) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            let text = result?.bestTranscription.formattedString
            let final = result?.isFinal ?? false
            let failed = error != nil
            Task { @MainActor in handle(text, final, failed) }
        }
    }

    nonisolated static func authorize() async -> Bool {
        let speech = await withCheckedContinuation { c in
            SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) }
        }
        guard speech else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }
}

/// The current recognition request, shared with the audio thread
private final class RequestBox: @unchecked Sendable {
    private let lock = NSLock()
    private var _request: SFSpeechAudioBufferRecognitionRequest?
    var request: SFSpeechAudioBufferRecognitionRequest? {
        get { lock.lock(); defer { lock.unlock() }; return _request }
        set { lock.lock(); _request = newValue; lock.unlock() }
    }
}
