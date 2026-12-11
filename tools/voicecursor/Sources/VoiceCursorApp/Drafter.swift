import Foundation
import VoiceCursorCore
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Writes the draft with Apple's on-device model (Apple Intelligence). Nothing leaves the Mac.
enum Drafter {
    struct Unavailable: LocalizedError {
        let reason: String
        var errorDescription: String? { reason }
    }

    /// Why Intent mode can't run on this Mac, or nil when it can.
    static var unavailableReason: String? {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return nil
            case .unavailable(.deviceNotEligible):
                return "This Mac can't run Apple Intelligence, so VoiceCursor uses Literal mode."
            case .unavailable(.appleIntelligenceNotEnabled):
                return "Turn on Apple Intelligence in System Settings to use Intent mode."
            case .unavailable(.modelNotReady):
                return "Apple Intelligence is still getting ready. Intent mode will work in a few minutes."
            case .unavailable:
                return "Apple Intelligence isn't available right now."
            }
        }
        #endif
        return "Intent mode needs macOS 26 with Apple Intelligence."
    }

    static var isAvailable: Bool { unavailableReason == nil }

    static func draft(instructions: String, prompt: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            if let reason = unavailableReason { throw Unavailable(reason: reason) }
            let session = LanguageModelSession(instructions: instructions)
            let response = try await session.respond(to: prompt)
            return DraftPrompt.cleanReply(response.content)
        }
        #endif
        throw Unavailable(reason: unavailableReason ?? "Intent mode isn't available.")
    }

    /// Like `draft`, but hands over the reply as it is written, so it can be typed while it streams in.
    static func stream(instructions: String, prompt: String,
                       onPartial: @escaping @MainActor (String) -> Void) async throws -> String {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            if let reason = unavailableReason { throw Unavailable(reason: reason) }
            let session = LanguageModelSession(instructions: instructions)
            var latest = ""
            for try await snapshot in session.streamResponse(to: prompt) {
                latest = snapshot.content
                await onPartial(latest)
            }
            return DraftPrompt.cleanReply(latest)
        }
        #endif
        throw Unavailable(reason: unavailableReason ?? "Intent mode isn't available.")
    }
}

/// The optional second half of the check (PRD Section 5.3): a local model through Ollama asks whether the
/// draft adds a claim you didn't make. Skipped quietly when Ollama or the model isn't installed.
enum ClaimJudge {
    static let model = "qwen3:8b"
    private static let base = URL(string: "http://127.0.0.1:11434")!

    enum Verdict: Equatable {
        case skipped
        case passed
        case flagged(String)
    }

    static func isInstalled() async -> Bool {
        var request = URLRequest(url: base.appendingPathComponent("api/tags"))
        request.timeoutInterval = 1.5
        guard let data = try? await URLSession.shared.data(for: request).0,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let models = json["models"] as? [[String: Any]] else { return false }
        return models.contains { ($0["name"] as? String)?.hasPrefix(model) == true }
    }

    static func check(said: String, context: String, draft: String) async -> Verdict {
        guard await isInstalled() else { return .skipped }
        let prompt = """
        /no_think
        You check a drafted message against what the writer said. Reply with JSON only: \
        {"adds": true or false, "what": "the added claim, or empty"}.
        "adds" is true only if the draft states a fact, reason, promise or apology that is not in what the writer \
        said or in the context. Greetings, sign-offs, politeness and rewording are fine.

        What the writer said:
        \(said)

        Context:
        \(context.isEmpty ? "(none)" : String(context.suffix(1500)))

        Draft:
        \(draft)
        """
        var request = URLRequest(url: base.appendingPathComponent("api/generate"))
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = ["model": model, "prompt": prompt, "stream": false, "format": "json",
                                   "options": ["temperature": 0]]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        guard let data = try? await URLSession.shared.data(for: request).0,
              let outer = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let reply = outer["response"] as? String,
              let replyData = reply.data(using: .utf8),
              let verdict = try? JSONSerialization.jsonObject(with: replyData) as? [String: Any] else { return .skipped }
        if verdict["adds"] as? Bool == true {
            let what = (verdict["what"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return .flagged(what.isEmpty ? "a claim you didn't make" : what)
        }
        return .passed
    }
}
