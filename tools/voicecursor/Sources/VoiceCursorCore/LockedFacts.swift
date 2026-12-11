import Foundation

/// The parts of what you said that a draft may reword around but never change.
public enum FactKind: String, Hashable {
    case number, day, month, name, negation
}

public struct Fact: Hashable {
    public let kind: FactKind
    /// Normalized, so "three", "3" and "3:00" compare equal.
    public let key: String
    /// As written, for messages.
    public let text: String
    /// "am" or "pm" when said right after a number.
    public let meridiem: String?
    let position: Int

    var display: String {
        if let meridiem { return "\(key) \(meridiem.uppercased())" }
        return kind == .number ? key : text
    }
}

public struct FactCheck: Equatable {
    public var problems: [String]
    public var passed: Bool { problems.isEmpty }
    public init(problems: [String] = []) { self.problems = problems }
}

/// The locked-fact check from the PRD (Section 5.3): rules in code, no model.
/// Every name, number, day, month and "no" in what you said must survive in the draft, and the draft
/// may not bring in a number, day, month or name that isn't in what you said or the text around the cursor.
public enum LockedFacts {

    // MARK: Checking a draft

    /// - Parameters:
    ///   - transcript: what you said.
    ///   - draft: the text about to be inserted.
    ///   - context: text around the cursor and the window title; facts from it may appear in the draft.
    ///   - revision: what you said when asking for a change. Its facts replace earlier ones of the same kind.
    ///   - allowedNames: names the draft may add, such as your own for a sign-off.
    ///   - protectedTerms: dictionary terms, locked whenever you say them.
    public static func check(transcript: String, draft: String, context: String = "", revision: String? = nil,
                             allowedNames: [String] = [], protectedTerms: [String] = []) -> FactCheck {
        let said = facts(in: transcript, protectedTerms: protectedTerms)
        let revised = revision.map { facts(in: $0, protectedTerms: protectedTerms) } ?? []
        let revisedKinds = Set(revised.map(\.kind))
        let fromContext = facts(in: context, protectedTerms: protectedTerms)
        let written = facts(in: draft, protectedTerms: protectedTerms)
        let draftTokens = Tokenizer.tokens(draft)

        var problems: [String] = []
        let required = unique(said.filter { !revisedKinds.contains($0.kind) } + revised)
        for fact in required {
            switch fact.kind {
            case .number:
                let matches = written.filter { $0.kind == .number && $0.key == fact.key }
                if matches.isEmpty {
                    problems.append("\(fact.display) is missing")
                } else if let spoken = fact.meridiem,
                          let other = matches.first(where: { $0.meridiem != nil })?.meridiem,
                          matches.allSatisfy({ $0.meridiem != nil && $0.meridiem != spoken }) {
                    problems.append("\(fact.key) \(spoken.uppercased()) became \(fact.key) \(other.uppercased())")
                }
            case .day, .month:
                if !written.contains(where: { $0.kind == fact.kind && $0.key == fact.key }) {
                    problems.append("\(fact.key.capitalized) is missing")
                }
            case .name:
                if !contains(phrase: fact.key, in: draftTokens) { problems.append("\(fact.text) is missing") }
            case .negation:
                if !hasNegativeSignal(draftTokens) { problems.append("The \"no\" is gone") }
            }
        }

        let sources = said + revised + fromContext
        for kind in [FactKind.number, .day, .month] {
            let allowed = Set(sources.filter { $0.kind == kind }.map(\.key))
            for fact in unique(written) where fact.kind == kind && !allowed.contains(fact.key) {
                let what = kind == .number ? "number" : kind == .day ? "day" : "month"
                problems.append("Added a \(what): \(kind == .number ? fact.text : fact.key.capitalized)")
            }
        }

        var knownWords = Set(Tokenizer.tokens(transcript + " " + (revision ?? "") + " " + context).map(\.lower))
        for name in allowedNames + protectedTerms {
            knownWords.formUnion(Tokenizer.tokens(name).map(\.lower))
        }
        for fact in unique(written) where fact.kind == .name && !knownWords.contains(fact.key) {
            problems.append("Added a name: \(fact.text)")
        }
        return FactCheck(problems: problems)
    }

    // MARK: Finding facts

    public static func facts(in text: String, protectedTerms: [String] = []) -> [Fact] {
        let tokens = Tokenizer.tokens(text)
        var found: [Fact] = []
        var i = 0
        while i < tokens.count {
            let token = tokens[i]
            if token.isNumber {
                found.append(Fact(kind: .number, key: normalizeDigits(token.text), text: token.text,
                                  meridiem: meridiem(tokens, i + 1), position: i))
                i += 1
                continue
            }
            if let words = numberWords(tokens, i) {
                let (value, end) = words
                let text = tokens[i..<end].map(\.text).joined(separator: " ")
                found.append(Fact(kind: .number, key: String(value), text: text,
                                  meridiem: meridiem(tokens, end), position: i))
                i = end
                continue
            }
            if let day = dayKey(token.lower) {
                found.append(Fact(kind: .day, key: day, text: token.text, meridiem: nil, position: i))
            } else if let month = monthKey(tokens, i) {
                found.append(Fact(kind: .month, key: month, text: token.text, meridiem: nil, position: i))
            } else if let ordinal = ordinals[token.lower], nextToMonth(tokens, i) {
                found.append(Fact(kind: .number, key: String(ordinal), text: token.text, meridiem: nil, position: i))
            } else if isNegation(tokens, i) {
                found.append(Fact(kind: .negation, key: "no", text: token.text, meridiem: nil, position: i))
            } else if isName(token) {
                found.append(Fact(kind: .name, key: token.lower, text: token.text, meridiem: nil, position: i))
            }
            i += 1
        }
        for term in protectedTerms {
            let key = Tokenizer.tokens(term).map(\.lower).joined(separator: " ")
            guard !key.isEmpty, contains(phrase: key, in: tokens) else { continue }
            found.append(Fact(kind: .name, key: key, text: term, meridiem: nil, position: Int.max))
        }
        return dropCorrected(found, tokens)
    }

    // MARK: Self-corrections ("at 2, actually 3")

    private static let correctionWords: Set<String> = ["actually", "sorry", "rather", "wait"]
    private static let correctionPairs: Set<String> = ["i mean", "make that", "scratch that", "change that"]

    private static func dropCorrected(_ facts: [Fact], _ tokens: [Token]) -> [Fact] {
        var markers: [Int] = []
        for (i, token) in tokens.enumerated() {
            if correctionWords.contains(token.lower) { markers.append(i) }
            if i + 1 < tokens.count, correctionPairs.contains(token.lower + " " + tokens[i + 1].lower) { markers.append(i) }
        }
        guard !markers.isEmpty else { return facts }
        return facts.filter { fact in
            guard [FactKind.number, .day, .month].contains(fact.kind) else { return true }
            let corrected = facts.contains { later in
                later.kind == fact.kind && later.position > fact.position && later.position - fact.position <= 8
                    && markers.contains { $0 > fact.position && $0 < later.position }
            }
            return !corrected
        }
    }

    // MARK: Numbers

    private static let numberValues: [String: Int] = [
        "zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8,
        "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15,
        "sixteen": 16, "seventeen": 17, "eighteen": 18, "nineteen": 19, "twenty": 20, "thirty": 30,
        "forty": 40, "fifty": 50, "sixty": 60, "seventy": 70, "eighty": 80, "ninety": 90,
        "hundred": 100, "thousand": 1000, "million": 1_000_000,
    ]
    private static let ordinalUnits: [String: Int] = [
        "first": 1, "second": 2, "third": 3, "fourth": 4, "fifth": 5, "sixth": 6, "seventh": 7, "eighth": 8, "ninth": 9,
    ]
    private static let ordinals: [String: Int] = ordinalUnits.merging([
        "tenth": 10, "eleventh": 11, "twelfth": 12, "thirteenth": 13, "fourteenth": 14, "fifteenth": 15,
        "sixteenth": 16, "seventeenth": 17, "eighteenth": 18, "nineteenth": 19, "twentieth": 20, "thirtieth": 30,
    ]) { a, _ in a }
    /// "one" is usually a pronoun ("the one we discussed"); count it only when it plainly is a number.
    private static let afterOne: Set<String> = [
        "pm", "am", "o'clock", "hour", "hours", "day", "days", "week", "weeks", "month", "months", "minute",
        "minutes", "hundred", "thousand", "million", "dollar", "dollars", "percent", "year", "years",
    ]

    static func normalizeDigits(_ text: String) -> String {
        var key = text.replacingOccurrences(of: ",", with: "")
        if key.hasSuffix(":00") { key.removeLast(3) }
        if key.hasSuffix(".00") { key.removeLast(3) }
        return key
    }

    private static func numberWords(_ tokens: [Token], _ start: Int) -> (Int, Int)? {
        guard let first = numberValues[tokens[start].lower] else { return nil }
        if tokens[start].lower == "one" {
            let next = start + 1 < tokens.count ? tokens[start + 1].lower : ""
            let previous = start > 0 ? tokens[start - 1].lower : ""
            guard afterOne.contains(next) || previous == "at" else { return nil }
        }
        if first >= 100 { return nil } // "hundred" on its own isn't a number someone said
        var values = [first]
        var end = start + 1
        while end < tokens.count {
            if let v = numberValues[tokens[end].lower] { values.append(v); end += 1; continue }
            if tokens[end].lower == "and", end + 1 < tokens.count, numberValues[tokens[end + 1].lower] != nil {
                end += 1
                continue
            }
            break
        }
        if let last = values.last, last >= 20, last < 100, last % 10 == 0, end < tokens.count,
           let unit = ordinalUnits[tokens[end].lower] {
            values.append(unit)
            end += 1
        }
        var total = 0, current = 0
        for v in values {
            switch v {
            case 100: current = max(current, 1) * 100
            case 1000, 1_000_000: total += max(current, 1) * v; current = 0
            default: current += v
            }
        }
        return (total + current, end)
    }

    private static func meridiem(_ tokens: [Token], _ i: Int) -> String? {
        guard i < tokens.count else { return nil }
        switch tokens[i].lower {
        case "am", "pm": return tokens[i].lower
        case "a", "p":
            if i + 1 < tokens.count, tokens[i + 1].lower == "m" { return tokens[i].lower + "m" }
            return nil
        default: return nil
        }
    }

    // MARK: Days and months

    private static let days: [String: String] = [
        "monday": "monday", "tuesday": "tuesday", "wednesday": "wednesday", "thursday": "thursday",
        "friday": "friday", "saturday": "saturday", "sunday": "sunday",
        "tue": "tuesday", "tues": "tuesday", "weds": "wednesday", "thu": "thursday", "thur": "thursday",
        "thurs": "thursday", "fri": "friday",
        "today": "today", "tomorrow": "tomorrow", "tonight": "tonight", "yesterday": "yesterday",
        "weekend": "weekend",
    ]
    private static let months: [String: String] = [
        "january": "january", "february": "february", "march": "march", "april": "april", "june": "june",
        "july": "july", "august": "august", "september": "september", "october": "october",
        "november": "november", "december": "december",
        "jan": "january", "feb": "february", "apr": "april", "jun": "june", "jul": "july", "aug": "august",
        "sep": "september", "sept": "september", "oct": "october", "nov": "november", "dec": "december",
    ]

    private static func dayKey(_ word: String) -> String? {
        if let day = days[word] { return day }
        if word.hasSuffix("s"), let day = days[String(word.dropLast())], day.hasSuffix("day") { return day }
        return nil
    }

    private static func monthKey(_ tokens: [Token], _ i: Int) -> String? {
        let word = tokens[i].lower
        if word == "may" {
            let before = i > 0 && tokens[i - 1].isNumber
            let after = i + 1 < tokens.count && (tokens[i + 1].isNumber || ordinals[tokens[i + 1].lower] != nil
                                                 || numberValues[tokens[i + 1].lower] != nil)
            return before || after ? "may" : nil
        }
        return months[word]
    }

    private static func nextToMonth(_ tokens: [Token], _ i: Int) -> Bool {
        for j in [i - 2, i - 1, i + 1, i + 2] where j >= 0 && j < tokens.count {
            if months[tokens[j].lower] != nil || tokens[j].lower == "may" { return true }
        }
        return false
    }

    // MARK: Negation

    private static let negations: Set<String> = ["no", "not", "never", "cannot", "nope", "decline", "declined", "unable"]
    /// "no problem" and "no worries" are friendly, not a no; "no, wait" is a self-correction.
    private static let notANo: Set<String> = [
        "problem", "problems", "worries", "worry", "rush", "pressure", "doubt", "matter", "wait", "sorry", "actually",
        "scratch", "make", "i",
    ]
    private static let declineWords: Set<String> = [
        "unfortunately", "unavailable", "regret", "afraid", "pass", "decline", "declining", "unable",
    ]

    private static func isNegation(_ tokens: [Token], _ i: Int) -> Bool {
        let word = tokens[i].lower
        if word.hasSuffix("n't") { return true }
        guard negations.contains(word) else { return false }
        if word == "no", i + 1 < tokens.count, notANo.contains(tokens[i + 1].lower) { return false }
        return true
    }

    static func hasNegativeSignal(_ tokens: [Token]) -> Bool {
        tokens.indices.contains { isNegation(tokens, $0) || declineWords.contains(tokens[$0].lower) }
    }

    // MARK: Names

    private static let notNames: Set<String> = ["i", "i'm", "i'll", "i've", "i'd", "ok", "okay", "am", "pm", "mr", "mrs", "ms", "dr"]

    private static func isName(_ token: Token) -> Bool {
        guard !token.isSentenceStart, !token.isNumber, token.text.count > 1,
              let first = token.text.first, first.isUppercase else { return false }
        return !notNames.contains(token.lower)
    }

    // MARK: Helpers

    static func contains(phrase: String, in tokens: [Token]) -> Bool {
        let words = phrase.split(separator: " ").map(String.init)
        guard !words.isEmpty, tokens.count >= words.count else { return false }
        for start in 0...(tokens.count - words.count) {
            if words.indices.allSatisfy({ tokens[start + $0].lower == words[$0] }) { return true }
        }
        return false
    }

    private static func unique(_ facts: [Fact]) -> [Fact] {
        var seen = Set<String>()
        return facts.filter { seen.insert("\($0.kind.rawValue)|\($0.key)").inserted }
    }
}
