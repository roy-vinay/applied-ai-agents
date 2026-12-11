import Foundation

/// Literal mode: your words, cleaned up. Fillers and stutters go, capitals and a final period come in.
/// Nothing is reworded, and no model is involved.
public enum LiteralCleanup {
    private static let fillers = try! NSRegularExpression(
        pattern: "\\b(?:u+m+|u+h+|u+h+m+|e+r+m+|h+m+)\\b[,.]?\\s*", options: [.caseInsensitive])
    private static let repeats = try! NSRegularExpression(
        pattern: "\\b(\\w+)(?:\\s+\\1\\b)+", options: [.caseInsensitive])
    private static let loneI = try! NSRegularExpression(pattern: "\\bi\\b")
    private static let spaceBeforePunctuation = try! NSRegularExpression(pattern: "\\s+([,.!?;:])")
    private static let spaces = try! NSRegularExpression(pattern: "[ \\t]{2,}")

    public static func clean(_ text: String) -> String {
        var s = text
        s = replace(fillers, in: s, with: "")
        s = replace(repeats, in: s, with: "$1")
        s = replace(loneI, in: s, with: "I")
        s = replace(spaceBeforePunctuation, in: s, with: "$1")
        s = replace(spaces, in: s, with: " ")
        s = s.trimmingCharacters(in: CharacterSet(charactersIn: " ,;\n\t"))
        guard !s.isEmpty else { return "" }
        s = capitalizeSentences(s)
        if let last = s.last, last.isLetter || last.isNumber { s += "." }
        return s
    }

    static func capitalizeSentences(_ text: String) -> String {
        var out = ""
        var capitalizeNext = true
        for ch in text {
            if capitalizeNext && ch.isLetter {
                out += ch.uppercased()
                capitalizeNext = false
                continue
            }
            if ch.isNumber { capitalizeNext = false }
            out.append(ch)
            if ".!?".contains(ch) || ch.isNewline { capitalizeNext = true }
        }
        return out
    }

    private static func replace(_ regex: NSRegularExpression, in text: String, with template: String) -> String {
        regex.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: (text as NSString).length),
                                       withTemplate: template)
    }
}
