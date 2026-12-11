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

    /// The language to listen in, as a locale identifier such as "en-IN" or "hi-IN"; "" means the Mac's language.
    var localeID = "" {
        didSet { if localeID != oldValue { dropPrepared(); warmUp() } }
    }

    /// The newer transcriber on macOS 26 (an AnalyzerSession), or nil when the older one is in use.
    private var modern: AnyObject?
    private var modernStart: Task<Void, Never>?
    /// A session loaded and waiting, so the next click starts instantly.
    private var prepared: AnyObject?
    private var preparing: Task<Void, Never>?
    /// True when the newer transcriber doesn't support the chosen language, so the older one is used.
    private var useOlderRecognizer = false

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

    static var permissionsGranted: Bool {
        SFSpeechRecognizer.authorizationStatus() == .authorized
            && AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
    }

    /// Loads the speech model ahead of time, so the next click turns the circle red at once.
    func warmUp() {
        guard #available(macOS 26.0, *) else { return }
        guard prepared == nil, preparing == nil else { return }
        let id = localeID
        preparing = Task { @MainActor [weak self] in
            defer { self?.preparing = nil }
            guard let locale = await AnalyzerSession.supportedLocale(for: id) else {
                self?.useOlderRecognizer = true
                return
            }
            let session = AnalyzerSession(locale: locale)
            session.onStatus = { [weak self] note in self?.onStatus?(note) }
            do {
                try await session.prepare()
                guard let self, self.localeID == id else { session.discard(); return }
                self.useOlderRecognizer = false
                self.prepared = session
            } catch {
                NSLog("VoiceCursor: couldn't prepare speech: \(error.localizedDescription)")
            }
        }
    }

    private func dropPrepared() {
        if #available(macOS 26.0, *) { (prepared as? AnalyzerSession)?.discard() }
        prepared = nil
        useOlderRecognizer = false
    }

    /// Starts listening. Calls `problem` on the main thread if it can't.
    func start(problem: @escaping (String) -> Void) {
        guard !isListening else { return }
        wantsToListen = true
        latest = ""
        let go = {
            guard self.wantsToListen else { return } // stopped before permission came back
            if #available(macOS 26.0, *), !self.useOlderRecognizer {
                self.startModern(problem: problem)
                return
            }
            if let issue = self.begin() { problem(issue) } else { self.onStarted?() }
        }
        if Listener.permissionsGranted {
            go() // no round trip to the permission system: start right now
            return
        }
        Listener.requestPermissions { issue in
            if let issue { problem(issue); return }
            go()
        }
    }

    @available(macOS 26.0, *)
    private func startModern(problem: @escaping (String) -> Void) {
        isListening = true
        let id = localeID
        modernStart = Task { @MainActor [weak self] in
            guard let self else { return }
            var session = self.prepared as? AnalyzerSession
            self.prepared = nil
            if session == nil, let warming = self.preparing {
                await warming.value
                session = self.prepared as? AnalyzerSession
                self.prepared = nil
            }
            do {
                if session == nil {
                    guard let locale = await AnalyzerSession.supportedLocale(for: id) else {
                        // The newer transcriber doesn't know this language; use the older one.
                        self.useOlderRecognizer = true
                        self.isListening = false
                        if let issue = self.begin() { problem(issue) } else { self.onStarted?() }
                        return
                    }
                    let fresh = AnalyzerSession(locale: locale)
                    fresh.onStatus = { [weak self] note in self?.onStatus?(note) }
                    try await fresh.prepare()
                    session = fresh
                }
                guard let session, self.wantsToListen else { return }
                session.onText = { [weak self] text in
                    self?.latest = text
                    self?.onPartial?(text)
                }
                self.modern = session
                try session.beginAudio()
                self.onStarted?() // the microphone is live: red now
                try await session.startAnalyzing()
            } catch {
                self.isListening = false
                self.modern = nil
                problem("Couldn't start listening: \(error.localizedDescription)")
            }
        }
    }

    /// Stops listening and hands back everything heard, once the recognizer has finished.
    func stop(_ done: @escaping (String) -> Void) {
        wantsToListen = false
        if #available(macOS 26.0, *), modern != nil || modernStart != nil {
            let starting = modernStart
            modernStart = nil
            isListening = false
            let heardSoFar = latest
            Task { @MainActor [weak self] in
                await starting?.value
                guard let self else { return }
                guard let session = self.modern as? AnalyzerSession else { done(heardSoFar); return }
                self.modern = nil
                session.onText = nil // a new session may already be listening; don't mix them up
                let text = await session.stop()
                done(text.isEmpty ? heardSoFar : text)
                self.warmUp() // get the next one ready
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
        let candidates = localeID.isEmpty ? [Locale.current, Locale(identifier: "en-US")] : [Locale(identifier: localeID)]
        let recognizer = candidates.compactMap { SFSpeechRecognizer(locale: $0) }
            .first { $0.supportsOnDeviceRecognition && $0.isAvailable }
        guard let recognizer else {
            let language = localeID.isEmpty ? "your language" : (Locale.current.localizedString(forIdentifier: localeID) ?? localeID)
            return "macOS has no on-device speech model for \(language) yet. In System Settings > Keyboard > Dictation, turn Dictation on and add \(language), wait a minute for it to download, then try again."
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
