import AVFoundation
import Foundation
import Speech

/// Speech to text with Apple's newer on-device transcriber (macOS 26), built for long, natural speech.
///
/// A session is made ready ahead of time (`prepare`): the model is loaded, the audio format worked out, and the
/// microphone set up but not turned on. Then a click only has to switch the microphone on, so the circle turns
/// red at once. Audio heard before the model is fully running waits in a queue, so no first word is lost.
@available(macOS 26.0, *)
final class AnalyzerSession {
    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// Everything heard so far. Called on the main thread.
    var onText: ((String) -> Void)?
    /// Progress notes, such as a first-time model download. Called on the main thread.
    var onStatus: ((String) -> Void)?

    let locale: Locale
    private let engine = AVAudioEngine()
    private var transcriber: SpeechTranscriber?
    private var analyzer: SpeechAnalyzer?
    private var format: AVAudioFormat?
    private var converter: AVAudioConverter?
    private var stream: AsyncStream<AnalyzerInput>?
    private var input: AsyncStream<AnalyzerInput>.Continuation?
    private var resultsTask: Task<Void, Never>?
    private var resultsDone = false
    private var finalized = ""
    private var volatile = ""
    private var engineRunning = false

    init(locale: Locale) {
        self.locale = locale
    }

    /// The closest language this transcriber supports to the one asked for ("" means the Mac's language),
    /// or nil when it supports none of them.
    static func supportedLocale(for identifier: String) async -> Locale? {
        if !identifier.isEmpty {
            return await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: identifier))
        }
        if let current = await SpeechTranscriber.supportedLocale(equivalentTo: Locale.current) { return current }
        return await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: "en-US"))
    }

    var text: String {
        let gap = finalized.isEmpty || finalized.hasSuffix(" ") || volatile.hasPrefix(" ") ? "" : " "
        return (finalized + gap + volatile).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Everything slow, done before you click: model download and load, audio formats, the microphone graph.
    func prepare() async throws {
        let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [],
                                            reportingOptions: [.volatileResults, .fastResults], attributeOptions: [])
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            await MainActor.run { self.onStatus?("Downloading the speech model (first time only)…") }
            try await request.downloadAndInstall()
        }
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else {
            throw Failure(message: "The speech model didn't report an audio format.")
        }
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        try await analyzer.prepareToAnalyze(in: format)

        let micFormat = engine.inputNode.outputFormat(forBus: 0)
        guard micFormat.sampleRate > 0, let converter = AVAudioConverter(from: micFormat, to: format) else {
            throw Failure(message: "Couldn't open the microphone. Check System Settings > Sound > Input.")
        }
        engine.prepare()

        let (stream, continuation) = AsyncStream<AnalyzerInput>.makeStream()
        self.transcriber = transcriber
        self.analyzer = analyzer
        self.format = format
        self.converter = converter
        self.stream = stream
        self.input = continuation
    }

    /// Turns the microphone on. Fast: everything else was done in `prepare`.
    func beginAudio() throws {
        guard let format, let converter, let input else { throw Failure(message: "The speech model isn't ready.") }
        let mic = engine.inputNode
        mic.removeTap(onBus: 0)
        mic.installTap(onBus: 0, bufferSize: 1024, format: mic.outputFormat(forBus: 0)) { buffer, _ in
            guard let converted = AnalyzerSession.convert(buffer, with: converter, to: format) else { return }
            input.yield(AnalyzerInput(buffer: converted))
        }
        try engine.start()
        engineRunning = true
    }

    /// Starts the model reading the audio. Audio captured since `beginAudio` is waiting in the queue.
    func startAnalyzing() async throws {
        guard let analyzer, let transcriber, let stream else { throw Failure(message: "The speech model isn't ready.") }
        resultsTask = Task { [weak self] in
            do {
                for try await result in transcriber.results {
                    let piece = String(result.text.characters)
                    let isFinal = result.isFinal
                    await MainActor.run {
                        guard let self else { return }
                        if isFinal {
                            let needsSpace = !self.finalized.isEmpty && !self.finalized.hasSuffix(" ")
                                && !piece.hasPrefix(" ")
                            self.finalized += (needsSpace ? " " : "") + piece
                            self.volatile = ""
                        } else {
                            self.volatile = piece
                        }
                        self.onText?(self.text)
                    }
                }
            } catch {
                NSLog("VoiceCursor: transcription ended: \(error.localizedDescription)")
            }
            await MainActor.run { self?.resultsDone = true }
        }
        try await analyzer.start(inputSequence: stream)
    }

    /// Stops the microphone right away, then lets the model finish the last words and returns everything heard.
    func stop() async -> String {
        if engineRunning {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
            engineRunning = false
        }
        input?.finish()
        input = nil
        try? await analyzer?.finalizeAndFinishThroughEndOfInput()
        // The last words arrive just after finishing; wait for them, but never more than a second.
        for _ in 0..<10 {
            if await MainActor.run(body: { self.resultsDone }) { break }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        resultsTask?.cancel()
        return await MainActor.run { self.text }
    }

    /// Releases a prepared session that was never used.
    func discard() {
        input?.finish()
        input = nil
    }

    private static func convert(_ buffer: AVAudioPCMBuffer, with converter: AVAudioConverter,
                                to format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let ratio = format.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 1024
        guard let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return nil }
        var consumed = false
        var error: NSError?
        converter.convert(to: out, error: &error) { _, status in
            if consumed {
                status.pointee = .noDataNow
                return nil
            }
            consumed = true
            status.pointee = .haveData
            return buffer
        }
        return error == nil && out.frameLength > 0 ? out : nil
    }
}
