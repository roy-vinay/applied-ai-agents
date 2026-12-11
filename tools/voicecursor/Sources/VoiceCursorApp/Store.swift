import Foundation
import VoiceCursorCore

/// Everything VoiceCursor keeps, as plain files in ~/Library/Application Support/VoiceCursor on this Mac.
final class Store {
    let folder: URL
    private(set) var profile = StyleProfile()
    private(set) var dictionaryText = ""

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        folder = support.appendingPathComponent("VoiceCursor", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: profileURL),
           let saved = try? JSONDecoder().decode(StyleProfile.self, from: data) {
            profile = saved
        }
        dictionaryText = (try? String(contentsOf: dictionaryURL, encoding: .utf8)) ?? ""
    }

    private var profileURL: URL { folder.appendingPathComponent("style-profile.json") }
    private var dictionaryURL: URL { folder.appendingPathComponent("dictionary.txt") }

    var dictionary: PersonalDictionary { PersonalDictionary(text: dictionaryText) }

    /// Your name, for sign-offs. The fact check lets drafts add it.
    var userName: String {
        get { UserDefaults.standard.string(forKey: "userName") ?? NSFullUserName() }
        set { UserDefaults.standard.set(newValue, forKey: "userName") }
    }

    func updateProfile(_ change: (inout StyleProfile) -> Void) {
        change(&profile)
        if let data = try? JSONEncoder().encode(profile) { try? data.write(to: profileURL, options: .atomic) }
    }

    func setDictionary(_ text: String) {
        dictionaryText = text
        try? text.write(to: dictionaryURL, atomically: true, encoding: .utf8)
    }

    /// Reads your writing from a folder: .txt, .md, .eml and .emlx files, up to 2,000 files.
    func importFolder(_ url: URL) -> Int {
        guard let files = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey],
                                                         options: [.skipsHiddenFiles]) else { return 0 }
        var added = 0
        var seen = 0
        var texts: [(String, AppCategory, String)] = []
        for case let file as URL in files {
            let ext = file.pathExtension.lowercased()
            guard ["txt", "md", "markdown", "eml", "emlx"].contains(ext) else { continue }
            seen += 1
            if seen > 2000 { break }
            guard let raw = (try? String(contentsOf: file, encoding: .utf8))
                    ?? (try? String(contentsOf: file, encoding: .isoLatin1)) else { continue }
            let isEmail = ext == "eml" || ext == "emlx"
            let text = isEmail ? StyleProfile.emailBody(raw) : raw
            texts.append((text, isEmail ? .email : .document, file.lastPathComponent))
        }
        updateProfile { profile in
            for (text, category, source) in texts { added += profile.add(text, category: category, source: source) }
        }
        return added
    }
}
