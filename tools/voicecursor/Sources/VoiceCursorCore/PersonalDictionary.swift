import Foundation

/// Names and jargon, learned once. Each line is a term ("Burq"), or a fix for a mishearing ("burke => Burq").
/// Terms help the recognizer, are spelled right in what you said, and are locked in every draft.
public struct PersonalDictionary {
    public struct Entry: Equatable {
        public let heard: String
        public let written: String
    }

    public let entries: [Entry]

    public init(text: String) {
        entries = text.split(whereSeparator: \.isNewline).compactMap { raw in
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#") else { return nil }
            let parts = line.components(separatedBy: "=>")
            if parts.count == 2 {
                let heard = parts[0].trimmingCharacters(in: .whitespaces)
                let written = parts[1].trimmingCharacters(in: .whitespaces)
                guard !heard.isEmpty, !written.isEmpty else { return nil }
                return Entry(heard: heard, written: written)
            }
            return Entry(heard: line, written: line)
        }
    }

    /// The written forms, for recognizer hints and the locked-fact check.
    public var terms: [String] { Array(Set(entries.map(\.written))).sorted() }

    /// Fixes mishearings and the capitalization of terms in a transcript.
    public func apply(_ text: String) -> String {
        var out = text
        for entry in entries.sorted(by: { $0.heard.count > $1.heard.count }) {
            let pattern = "\\b" + NSRegularExpression.escapedPattern(for: entry.heard) + "\\b"
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
            out = regex.stringByReplacingMatches(in: out, range: NSRange(location: 0, length: (out as NSString).length),
                                                 withTemplate: NSRegularExpression.escapedTemplate(for: entry.written))
        }
        return out
    }
}
