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

    static let leads = ["Here is the text:", "Here's the text:", "Here is the message:", "Here's the message:", "Draft:"]

    /// While a reply is still streaming in, the part that is safe to type already: wrappers the model sometimes
    /// adds ("Here's the message:", an opening quote) are left out, and the last two characters are held back in
    /// case they turn out to be a closing quote.
    public static func streamingPrefix(_ partial: String) -> String {
        var text = Substring(partial)
        while let first = text.first, first.isWhitespace { text = text.dropFirst() }
        if text.hasPrefix("<<<") { text = text.dropFirst(3) }
        let lower = text.lowercased()
        for lead in leads {
            let leadLower = lead.lowercased()
            if lower.hasPrefix(leadLower) {
                text = text.dropFirst(lead.count)
                while let first = text.first, first.isWhitespace { text = text.dropFirst() }
                break
            }
            if leadLower.hasPrefix(lower) { return "" } // could still turn into a wrapper; wait
        }
        if let first = text.first, first == "\"" || first == "“" { text = text.dropFirst() }
        return String(text.dropLast(min(2, text.count)))
    }

    /// Strips what models sometimes wrap around the answer.
    public static func cleanReply(_ reply: String) -> String {
        var text = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        for lead in leads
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
