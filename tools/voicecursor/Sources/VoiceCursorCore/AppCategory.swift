import Foundation

/// What kind of place the cursor is in. It sets the tone and shape of the draft.
public enum AppCategory: String, Codable, CaseIterable {
    case email, chat, document, code, other

    public var label: String {
        switch self {
        case .email: return "Email"
        case .chat: return "Chat"
        case .document: return "Document"
        case .code: return "Code"
        case .other: return "Other"
        }
    }

    /// What the drafting model is told about this kind of place.
    public var guidance: String {
        switch self {
        case .email:
            return "This is an email. Write complete sentences, with a greeting and sign-off in their usual style. Keep it brief."
        case .chat:
            return "This is a chat message. Keep it short and casual: one to three sentences, no greeting or sign-off unless they ask."
        case .document:
            return "This is a document. Write clear, plain prose. No greeting or sign-off."
        case .code:
            return "This is a code editor or terminal. Write exactly what they describe, plainly: a code comment, commit message or command. No pleasantries."
        case .other:
            return "Match the text around the cursor. No greeting or sign-off unless they ask."
        }
    }

    /// Places where your exact words matter more than a rewrite start in Literal mode.
    public var startsLiteral: Bool { self == .code }

    private static let byBundle: [String: AppCategory] = [
        "com.apple.mail": .email, "com.microsoft.outlook": .email, "com.readdle.smartemail-mac": .email,
        "com.superhuman.electron": .email, "com.freron.mailmate": .email, "com.airmailapp.airmail2": .email,
        "com.tinyspeck.slackmacgap": .chat, "com.apple.mobilesms": .chat, "com.microsoft.teams": .chat,
        "com.microsoft.teams2": .chat, "com.hnc.discord": .chat, "net.whatsapp.whatsapp": .chat,
        "desktop.whatsapp": .chat, "ru.keepcoder.telegram": .chat, "com.facebook.archon": .chat,
        "us.zoom.xos": .chat, "com.linear": .chat,
        "com.apple.iwork.pages": .document, "com.microsoft.word": .document, "com.apple.notes": .document,
        "notion.id": .document, "com.apple.textedit": .document, "md.obsidian": .document,
        "com.apple.iwork.keynote": .document, "com.microsoft.powerpoint": .document, "com.ulyssesapp.mac": .document,
        "com.apple.dt.xcode": .code, "com.microsoft.vscode": .code, "com.todesktop.230313mzl4w4u92": .code,
        "dev.zed.zed": .code, "com.apple.terminal": .code, "com.googlecode.iterm2": .code,
        "com.sublimetext.4": .code, "com.mitchellh.ghostty": .code, "dev.warp.warp-stable": .code,
    ]

    private static let browserTitles: [(String, AppCategory)] = [
        ("gmail", .email), ("outlook", .email), ("inbox", .email), ("superhuman", .email),
        ("slack", .chat), ("teams", .chat), ("discord", .chat), ("whatsapp", .chat), ("messenger", .chat),
        ("messaging", .chat), ("linkedin", .chat),
        ("google docs", .document), ("notion", .document), ("confluence", .document), ("substack", .document),
        ("github", .code), ("gitlab", .code), ("replit", .code), ("stack overflow", .code),
    ]

    public static func detect(bundleID: String?, windowTitle: String) -> AppCategory {
        let id = (bundleID ?? "").lowercased()
        if let category = byBundle[id] { return category }
        if id.hasPrefix("com.jetbrains.") { return .code }
        let title = windowTitle.lowercased()
        for (word, category) in browserTitles where title.contains(word) { return category }
        return .other
    }
}
