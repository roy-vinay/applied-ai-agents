import Foundation

/// What the drafting model is told. Kept in the core so it can be read and tested without the app.
public enum DraftPrompt {
    public static func instructions(category: AppCategory, styleNotes: String, examples: [String], userName: String) -> String {
        var parts = [
            """
            You write text for \(userName.isEmpty ? "one person" : userName), in their own voice. They speak what they \
            want to say: fragments, things out of order, instructions about tone, and corrections. You write the \
            finished text they meant, ready to go where their cursor is.

            Rules:
            - Keep every name, number, amount, date, time and yes or no decision exactly as they said it.
            - When they correct themselves ("at 2, actually 3"), use the correction.
            - Do not add facts, reasons, promises, apologies or people they did not give you.
            - Instructions about tone or length ("nicely", "keep it short", "be firm") shape the wording. Never write them out.
            - Write as them, in the first person. Never describe what they said.
            - Output only the text to insert. No quotes, no labels, no explanation.
            """,
            category.guidance,
        ]
        if !styleNotes.isEmpty { parts.append("How they write: \(styleNotes)") }
        if !examples.isEmpty {
            let shown = examples.enumerated().map { "Example \($0.offset + 1):\n\($0.element)" }.joined(separator: "\n\n")
            parts.append("Passages they wrote themselves. Match their voice, not their content:\n\n\(shown)")
        }
        return parts.joined(separator: "\n\n")
    }

    public static func prompt(transcript: String, appName: String, category: AppCategory, context: String,
                              previousDraft: String? = nil, revision: String? = nil, problems: [String] = []) -> String {
        var parts = ["Where it goes: \(appName) (\(category.label.lowercased()))."]
        let trimmedContext = context.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedContext.isEmpty {
            parts.append("Text around their cursor, for context only (do not repeat it):\n<<<\n\(trimmedContext)\n>>>")
        }
        parts.append("What they said:\n<<<\n\(transcript)\n>>>")
        if let previousDraft {
            parts.append("Your current draft:\n<<<\n\(previousDraft)\n>>>")
        }
        if let revision {
            parts.append("They asked for this change to the draft:\n<<<\n\(revision)\n>>>\nRewrite the draft with that change.")
        }
        if !problems.isEmpty {
            parts.append("Your last draft got facts wrong: \(problems.joined(separator: "; ")). Write it again and keep their facts exactly.")
        }
        return parts.joined(separator: "\n\n")
    }

    /// Strips what models sometimes wrap around the answer.
    public static func cleanReply(_ reply: String) -> String {
        var text = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        for lead in ["Here is the text:", "Here's the text:", "Here is the message:", "Here's the message:", "Draft:"]
        where text.lowercased().hasPrefix(lead.lowercased()) {
            text = String(text.dropFirst(lead.count)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if text.count >= 2, let first = text.first, let last = text.last,
           (first == "\"" && last == "\"") || (first == "“" && last == "”") {
            text = String(text.dropFirst().dropLast())
        }
        if text.hasPrefix("<<<") { text = String(text.dropFirst(3)) }
        if text.hasSuffix(">>>") { text = String(text.dropLast(3)) }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
