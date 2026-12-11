import AVFoundation
import Foundation
import Speech

/// Speech to text with Apple's newer on-device transcriber (macOS 26), built for long, natural speech.
/// It is much better than the older dictation recognizer at keeping up with how people actually talk.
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

    private let engine = AVAudioEngine()
    private var analyzer: SpeechAnalyzer?
    private var input: AsyncStream<AnalyzerInput>.Continuation?
    private var resultsTask: Task<Void, Never>?
    private var resultsDone = false
    private var finalized = ""
    private var volatile = ""
    private var engineRunning = false

    var text: String {
        (finalized + " " + volatile).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func start() async throws {
        let wanted = await SpeechTranscriber.supportedLocale(equivalentTo: Locale.current)
        let fallback = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: "en-US"))
        guard let locale = wanted ?? fallback else {
            throw Failure(message: "This Mac has no on-device speech model for your language.")
        }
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
        self.analyzer = analyzer
        let (stream, continuation) = AsyncStream<AnalyzerInput>.makeStream()
        input = continuation

        resultsTask = Task { [weak self] in
            do {
                for try await result in transcriber.results {
                    let piece = String(result.text.characters)
                    let isFinal = result.isFinal
                    await MainActor.run {
                        guard let self else { return }
                        if isFinal {
                            self.finalized += piece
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

        let mic = engine.inputNode
        let micFormat = mic.outputFormat(forBus: 0)
        guard micFormat.sampleRate > 0, let converter = AVAudioConverter(from: micFormat, to: format) else {
            throw Failure(message: "Couldn't open the microphone. Check System Settings > Sound > Input.")
        }
        mic.removeTap(onBus: 0)
        mic.installTap(onBus: 0, bufferSize: 1024, format: micFormat) { buffer, _ in
            guard let converted = AnalyzerSession.convert(buffer, with: converter, to: format) else { return }
            continuation.yield(AnalyzerInput(buffer: converted))
        }
        engine.prepare()
        try engine.start()
        engineRunning = true
    }

    /// Stops the microphone, lets the model finish the last words, and returns everything heard.
    func stop() async -> String {
        if engineRunning {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
            engineRunning = false
        }
        input?.finish()
        input = nil
        try? await analyzer?.finalizeAndFinishThroughEndOfInput()
        // The last words arrive just after finishing; wait for them, but never more than 3 seconds.
        for _ in 0..<30 {
            if await MainActor.run(body: { self.resultsDone }) { break }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        resultsTask?.cancel()
        return await MainActor.run { self.text }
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
