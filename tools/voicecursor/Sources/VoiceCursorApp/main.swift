import AppKit
import VoiceCursorCore

// Test modes, used by CI and handy from Terminal:
//   VoiceCursor --check "what you said" "the draft" ["context"]   prints any fact problems; exit 1 if any
//   VoiceCursor --literal "what you said"                         prints Literal mode output
//   VoiceCursor --draft "what you said" [bundle id]               writes a draft with Apple Intelligence
func argument(after flag: String, _ offset: Int = 1) -> String? {
    let arguments = CommandLine.arguments
    guard let i = arguments.firstIndex(of: flag), arguments.count > i + offset else { return nil }
    return arguments[i + offset]
}

if let said = argument(after: "--check"), let draft = argument(after: "--check", 2) {
    let check = LockedFacts.check(transcript: said, draft: draft, context: argument(after: "--check", 3) ?? "")
    print(check.passed ? "passed" : check.problems.joined(separator: "\n"))
    exit(check.passed ? 0 : 1)
}

if let said = argument(after: "--literal") {
    print(LiteralCleanup.clean(said))
    exit(0)
}

if let said = argument(after: "--draft") {
    if let reason = Drafter.unavailableReason {
        print("unavailable: \(reason)")
        exit(3)
    }
    let category = AppCategory.detect(bundleID: argument(after: "--draft", 2), windowTitle: "")
    Task.detached {
        do {
            let instructions = DraftPrompt.instructions(category: category, styleNotes: "", examples: [], userName: NSFullUserName())
            let prompt = DraftPrompt.prompt(transcript: said, appName: category.label, category: category, context: "")
            let text = try await Drafter.draft(instructions: instructions, prompt: prompt)
            let check = LockedFacts.check(transcript: said, draft: text, allowedNames: [NSFullUserName()])
            print(text)
            print("---\n" + (check.passed ? "facts checked" : check.problems.joined(separator: "\n")))
            exit(check.passed ? 0 : 1)
        } catch {
            print("error: \(error.localizedDescription)")
            exit(2)
        }
    }
    dispatchMain()
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory) // lives in the menu bar; never takes focus from the app you're writing in
app.run()
