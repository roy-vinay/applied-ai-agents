import AVFoundation
import Speech

/// Listens to your microphone while you hold the key, with Apple's on-device speech recognition.
/// Audio is never saved or sent anywhere.
final class Listener {
    /// The words heard so far. Called on the main thread.
    var onPartial: ((String) -> Void)?
    /// Names and jargon from the dictionary, to help the recognizer.
    var hints: [String] = []
    /// Called on the main thread once the microphone is really live, so the logo turns red only then.
    var onStarted: (() -> Void)?
    /// Progress notes, such as a first-time model download.
    var onStatus: ((String) -> Void)?

    /// The newer transcriber on macOS 26 (an AnalyzerSession), or nil when the older one is in use.
    private var modern: AnyObject?
    private var modernStart: Task<Void, Never>?

    private let engine = AVAudioEngine()
    private var recognizer: SFSpeechRecognizer?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private let lock = NSLock()
    private var latest = ""
    private var completion: ((String) -> Void)?
    private var sessionID = UUID()
    private(set) var isListening = false
    private var wantsToListen = false

    /// Asks for speech recognition and the microphone. Calls back on the main thread with a problem, or nil.
    static func requestPermissions(_ done: @escaping (String?) -> Void) {
        SFSpeechRecognizer.requestAuthorization { status in
            DispatchQueue.main.async {
                guard status == .authorized else {
                    done("Allow Speech Recognition for VoiceCursor in System Settings > Privacy & Security.")
                    return
                }
                AVCaptureDevice.requestAccess(for: .audio) { granted in
                    DispatchQueue.main.async {
                        done(granted ? nil : "Allow the microphone for VoiceCursor in System Settings > Privacy & Security.")
                    }
                }
            }
        }
    }

    /// Starts listening. Calls `problem` on the main thread if it can't.
    func start(problem: @escaping (String) -> Void) {
        guard !isListening else { return }
        wantsToListen = true
        latest = ""
        Listener.requestPermissions { issue in
            if let issue { problem(issue); return }
            guard self.wantsToListen else { return } // stopped before permission came back
            if #available(macOS 26.0, *) {
                self.startModern(problem: problem)
                return
            }
            if let issue = self.begin() { problem(issue) } else { self.onStarted?() }
        }
    }

    @available(macOS 26.0, *)
    private func startModern(problem: @escaping (String) -> Void) {
        let session = AnalyzerSession()
        session.onText = { [weak self] text in
            self?.latest = text
            self?.onPartial?(text)
        }
        session.onStatus = { [weak self] note in self?.onStatus?(note) }
        modern = session
        isListening = true
        modernStart = Task { @MainActor [weak self] in
            do {
                try await session.start()
                guard let self, self.wantsToListen else { return }
                self.onStarted?()
            } catch {
                guard let self else { return }
                self.isListening = false
                self.modern = nil
                problem("Couldn't start listening: \(error.localizedDescription)")
            }
        }
    }

    /// Stops listening and hands back everything heard, once the recognizer has finished.
    func stop(_ done: @escaping (String) -> Void) {
        wantsToListen = false
        if #available(macOS 26.0, *), let session = modern as? AnalyzerSession {
            let starting = modernStart
            modern = nil
            modernStart = nil
            isListening = false
            Task { @MainActor [weak self] in
                await starting?.value
                let text = await session.stop()
                done(text.isEmpty ? (self?.latest ?? "") : text)
            }
            return
        }
        guard isListening else { done(latest); return }
        isListening = false
        completion = done
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        lock.lock()
        request?.endAudio()
        lock.unlock()
        let id = sessionID
        // The final result usually arrives within a few hundred milliseconds; don't wait forever.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            guard let self, self.sessionID == id else { return }
            self.finish()
        }
    }

    private func begin() -> String? {
        let candidates = [Locale.current, Locale(identifier: "en-US")]
        let recognizer = candidates.compactMap { SFSpeechRecognizer(locale: $0) }
            .first { $0.supportsOnDeviceRecognition && $0.isAvailable }
        guard let recognizer else {
            return "macOS has no on-device speech model yet. Turn on Dictation in System Settings > Keyboard, wait a minute for it to download, then try again."
        }
        self.recognizer = recognizer
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = true
        request.addsPunctuation = true
        request.taskHint = .dictation
        request.contextualStrings = Array(hints.prefix(100))
        lock.lock()
        self.request = request
        lock.unlock()

        let input = engine.inputNode
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0)) { [weak self] buffer, _ in
            guard let self else { return }
            self.lock.lock()
            let request = self.request
            self.lock.unlock()
            request?.append(buffer)
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            return "Couldn't start the microphone: \(error.localizedDescription)"
        }
        let id = UUID()
        sessionID = id
        isListening = true
        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            DispatchQueue.main.async {
                guard let self, self.sessionID == id else { return }
                if let result {
                    self.latest = result.bestTranscription.formattedString
                    self.onPartial?(self.latest)
                    if result.isFinal { self.finish() }
                }
                if let error {
                    NSLog("VoiceCursor: recognition ended: \(error.localizedDescription)")
                    if !self.isListening { self.finish() }
                }
            }
        }
        return nil
    }

    private func finish() {
        sessionID = UUID()
        task?.cancel()
        task = nil
        lock.lock()
        request = nil
        lock.unlock()
        let done = completion
        completion = nil
        done?(latest)
    }
}
