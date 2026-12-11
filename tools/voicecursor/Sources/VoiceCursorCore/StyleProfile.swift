import Foundation

/// A passage of your own writing.
public struct StyleSample: Codable, Equatable {
    public var text: String
    public var category: AppCategory
    /// Where it came from: a file name, "pasted", or "edit".
    public var source: String
    public var added: Date

    public init(text: String, category: AppCategory, source: String, added: Date = Date()) {
        self.text = text
        self.category = category
        self.source = source
        self.added = added
    }
}

/// How you write, learned only from writing you chose to add. Stored as one small file on this Mac.
public struct StyleProfile: Codable, Equatable {
    public var samples: [StyleSample] = []
    public static let maxSamples = 400

    public init(samples: [StyleSample] = []) { self.samples = samples }

    /// Adds writing, split into passages. Returns how many passages were added.
    @discardableResult
    public mutating func add(_ text: String, category: AppCategory, source: String, now: Date = Date()) -> Int {
        let passages = StyleProfile.passages(text, keepWhole: category == .email || category == .chat)
        let existing = Set(samples.map(\.text))
        let fresh = passages.filter { !existing.contains($0) }
        samples.append(contentsOf: fresh.map { StyleSample(text: $0, category: category, source: source, added: now) })
        if samples.count > StyleProfile.maxSamples {
            samples.removeFirst(samples.count - StyleProfile.maxSamples)
        }
        return fresh.count
    }

    /// A few of your own passages to show the model, from the same kind of place when there are some.
    public func examples(for category: AppCategory, limit: Int = 3, maxCharacters: Int = 1600) -> [String] {
        let usable = samples.reversed().filter { $0.text.count >= 40 }
        let same = usable.filter { $0.category == category }
        let others = usable.filter { $0.category != category }
        var picked: [String] = []
        var used = 0
        for sample in same + others where picked.count < limit {
            let text = String(sample.text.prefix(700))
            guard used + text.count <= maxCharacters else { continue }
            picked.append(text)
            used += text.count
        }
        return picked
    }

    /// Plain-language notes on your habits, for the model.
    public func notes(for category: AppCategory) -> String {
        var pool = samples.filter { $0.category == category }
        if pool.count < 3 { pool = samples }
        guard !pool.isEmpty else { return "" }
        var notes: [String] = []

        let sentences = pool.flatMap { sentenceLengths($0.text) }
        if !sentences.isEmpty {
            let average = Double(sentences.reduce(0, +)) / Double(sentences.count)
            if average < 11 { notes.append("Writes short sentences (about \(Int(average.rounded())) words).") }
            else if average > 20 { notes.append("Writes long sentences (about \(Int(average.rounded())) words).") }
            else { notes.append("Sentences average about \(Int(average.rounded())) words.") }
        }
        if let greeting = mostCommon(pool.compactMap { greeting(in: $0.text) }, atLeast: 2) {
            notes.append("Usually opens with \"\(greeting)\".")
        }
        if let signOff = mostCommon(pool.compactMap { signOff(in: $0.text) }, atLeast: 2) {
            notes.append("Usually signs off with \"\(signOff)\".")
        }
        let exclaiming = pool.filter { $0.text.contains("!") }.count
        if exclaiming * 3 < pool.count { notes.append("Rarely uses exclamation marks.") }
        let emoji = pool.filter { $0.text.unicodeScalars.contains { $0.properties.isEmojiPresentation } }.count
        notes.append(emoji * 4 >= pool.count ? "Uses emoji now and then." : "Doesn't use emoji.")
        if pool.allSatisfy({ !$0.text.contains("—") }) { notes.append("Never uses em dashes.") }
        return notes.joined(separator: " ")
    }

    // MARK: Reading files

    /// The body of an email file: headers, quoted replies and the "On ... wrote:" tail removed.
    public static func emailBody(_ raw: String) -> String {
        var text = raw.replacingOccurrences(of: "\r\n", with: "\n")
        // .emlx files start with a byte count line.
        if let first = text.split(separator: "\n", maxSplits: 1).first, Int(first.trimmingCharacters(in: .whitespaces)) != nil {
            text = String(text.dropFirst(first.count + 1))
        }
        if let range = text.range(of: "\n\n"), text[..<range.lowerBound].contains(":") {
            text = String(text[range.upperBound...])
        }
        var kept: [Substring] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix(">") { continue }
            if trimmed.hasPrefix("On "), trimmed.hasSuffix("wrote:") { break }
            if trimmed.hasPrefix("-----Original Message") || trimmed.hasPrefix("From: ") && !kept.isEmpty { break }
            kept.append(line)
        }
        return kept.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Splits writing into passages of up to about 700 characters, at paragraph breaks.
    public static func passages(_ text: String, keepWhole: Bool = false, maxLength: Int = 700) -> [String] {
        let clean = text.replacingOccurrences(of: "\r\n", with: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return [] }
        if keepWhole && clean.count <= maxLength * 2 { return [clean] }
        var out: [String] = []
        var current = ""
        for paragraph in clean.components(separatedBy: "\n\n") {
            let p = paragraph.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !p.isEmpty else { continue }
            if !current.isEmpty && current.count + p.count + 2 > maxLength {
                out.append(current)
                current = ""
            }
            current = current.isEmpty ? p : current + "\n\n" + p
        }
        if !current.isEmpty { out.append(current) }
        return out
    }

    // MARK: Habits

    private func sentenceLengths(_ text: String) -> [Int] {
        text.components(separatedBy: CharacterSet(charactersIn: ".!?\n"))
            .map { $0.split(separator: " ").count }
            .filter { $0 >= 3 }
    }

    private func greeting(in text: String) -> String? {
        guard let first = text.split(separator: "\n").first?.trimmingCharacters(in: .whitespaces) else { return nil }
        let word = first.split(separator: " ").first.map { String($0).trimmingCharacters(in: .punctuationCharacters) } ?? ""
        let greetings = ["hi", "hey", "hello", "dear", "morning", "hiya", "yo"]
        return greetings.contains(word.lowercased()) ? word : nil
    }

    private func signOff(in text: String) -> String? {
        let lines = text.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard lines.count >= 2 else { return nil }
        // The sign-off is the line before the name, or the last line when it ends with a comma.
        for line in [lines[lines.count - 2], lines[lines.count - 1]] where line.count <= 24 && line.hasSuffix(",") {
            return line
        }
        return nil
    }

    private func mostCommon(_ values: [String], atLeast: Int) -> String? {
        let counts = Dictionary(values.map { ($0, 1) }, uniquingKeysWith: +)
        guard let best = counts.max(by: { $0.value < $1.value }), best.value >= atLeast else { return nil }
        return best.key
    }
}
