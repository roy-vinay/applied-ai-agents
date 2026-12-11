import Foundation

/// A word or number from a piece of text, with enough context to tell names from sentence starts.
public struct Token: Equatable {
    /// The text as written.
    public let text: String
    /// Lowercased, curly apostrophes straightened, and a trailing possessive 's removed.
    public let lower: String
    /// True when the token starts a sentence or a line, where capital letters say nothing about names.
    public let isSentenceStart: Bool
    /// True for tokens made of digits, such as 3, 1,200 or 3:30.
    public let isNumber: Bool
}

public enum Tokenizer {
    private static let pattern = try! NSRegularExpression(
        pattern: "\\d+(?:[.,:]\\d+)*|\\p{L}[\\p{L}'’]*")

    public static func tokens(_ text: String) -> [Token] {
        let ns = text as NSString
        var out: [Token] = []
        for match in pattern.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let word = ns.substring(with: match.range)
            let location = match.range.location
            let from = max(0, location - 16)
            let before = ns.substring(with: NSRange(location: from, length: location - from))
            out.append(Token(text: word,
                             lower: normalize(word),
                             isSentenceStart: startsSentence(after: before),
                             isNumber: word.first?.isNumber ?? false))
        }
        return out
    }

    static func normalize(_ word: String) -> String {
        var w = word.lowercased().replacingOccurrences(of: "’", with: "'")
        if w.hasSuffix("'s") { w.removeLast(2) }
        if w.hasSuffix("'") { w.removeLast() }
        return w
    }

    private static func startsSentence(after before: String) -> Bool {
        for ch in before.reversed() {
            if ch.isNewline { return true }
            if ch == " " || ch == "\t" || "\"'“”‘’([*•-".contains(ch) { continue }
            return ".!?".contains(ch)
        }
        // Only spaces before it: the start of the text (or a long indent), so treat it as a start.
        return true
    }
}
