import AppKit
import ApplicationServices
import Carbon.HIToolbox
import VoiceCursorCore

/// The whole loop: hold the key and talk, let go, see the draft, insert it or not.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let hotKeys = HotKeys()
    private let listener = Listener()
    private let panel = PreviewPanel()
    private let store = Store()
    private var statusItem: NSStatusItem!
    private var settings: SettingsWindow?

    private enum Phase { case idle, listening, drafting, preview }
    private var phase = Phase.idle
    private var revising = false

    private var focus: FocusContext?
    private var transcript = ""
    private var revisions: [String] = []
    private var literal = ""
    private var draft: String?
    private var check = FactCheck()
    private var judgeNote = ""
    private var showingLiteral = false
    private var previewKeys: [UInt32] = []
    private var draftTask: Task<Void, Never>?

    private let talkHint = "⌃⌥Space"

    func applicationDidFinishLaunching(_ notification: Notification) {
        setUpMenuBar()
        hotKeys.register(keyCode: kVK_Space, modifiers: controlKey | optionKey,
                         down: { [weak self] in self?.talkPressed() },
                         up: { [weak self] in self?.talkReleased() })
        if !AXIsProcessTrusted() || !UserDefaults.standard.bool(forKey: "setUpOnce") {
            UserDefaults.standard.set(true, forKey: "setUpOnce")
            openSettings()
        }
    }

    // MARK: Menu bar

    private func setUpMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "waveform", accessibilityDescription: "VoiceCursor")
        let menu = NSMenu()
        menu.addItem(withTitle: "Hold \(talkHint) to talk, let go to see the draft", action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        let settingsItem = menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit VoiceCursor", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
    }

    @objc private func openSettings() {
        if settings == nil { settings = SettingsWindow(store: store) }
        settings?.present()
    }

    // MARK: Talking

    private func talkPressed() {
        switch phase {
        case .idle:
            focus = FocusContext.capture()
            transcript = ""
            revisions = []
            draft = nil
            check = FactCheck()
            revising = false
            startListening()
        case .preview:
            revising = true
            removePreviewKeys()
            startListening()
        case .listening, .drafting:
            return // key repeat, or still writing
        }
    }

    private func startListening() {
        phase = .listening
        listener.hints = store.dictionary.terms
        let caret = focus?.caretRect
        let status = revising ? "Listening for your change…" : "Listening…"
        panel.show(status: status, body: revising ? (draft ?? "") : "", hint: "Let go of \(talkHint) when you're done",
                   dimBody: revising, near: caret)
        listener.onPartial = { [weak self] text in
            guard let self, self.phase == .listening else { return }
            self.panel.show(status: status, body: text, hint: "Let go of \(self.talkHint) when you're done", near: caret)
        }
        listener.start { [weak self] problem in
            guard let self else { return }
            self.panel.show(status: "Can't listen", body: problem, hint: "", tone: .warning, near: caret)
            self.phase = .idle
            self.panel.hide(after: 6)
        }
    }

    private func talkReleased() {
        guard phase == .listening else { return }
        phase = .drafting
        listener.stop { [weak self] heard in self?.heard(heard) }
    }

    private func heard(_ raw: String) {
        let text = store.dictionary.apply(raw).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            if revising { phase = .preview; showPreview(); return }
            phase = .idle
            panel.show(status: "Didn't catch that", body: "", hint: "Hold \(talkHint) and speak, then let go.",
                       tone: .warning, near: focus?.caretRect)
            panel.hide(after: 2)
            return
        }
        if revising {
            revisions.append(text)
            if showingLiteral && draft == nil {
                // A change to your exact words: add it on.
                literal = LiteralCleanup.clean(transcript + " " + text)
                transcript += " " + text
                phase = .preview
                showPreview()
                return
            }
            makeDraft()
            return
        }
        transcript = text
        literal = LiteralCleanup.clean(text)
        let category = focus?.category ?? .other
        showingLiteral = category.startsLiteral || !Drafter.isAvailable
        if showingLiteral {
            phase = .preview
            showPreview()
        } else {
            makeDraft()
        }
    }

    // MARK: Drafting

    private func makeDraft() {
        guard let focus else { return }
        phase = .drafting
        showingLiteral = false
        judgeNote = ""
        let previous = draft
        let revision = revisions.last
        panel.show(status: revision == nil ? "Writing…" : "Rewriting…", body: previous ?? literal, hint: "",
                   dimBody: true, near: focus.caretRect)
        let category = focus.category
        let profile = store.profile
        let instructions = DraftPrompt.instructions(category: category, styleNotes: profile.notes(for: category),
                                                    examples: profile.examples(for: category), userName: store.userName)
        let terms = store.dictionary.terms
        let names = [store.userName]
        let transcript = transcript
        let allRevisions = revisions.isEmpty ? nil : revisions.joined(separator: ". ")
        draftTask?.cancel()
        draftTask = Task { @MainActor [weak self] in
            var problems: [String] = []
            var result: String?
            var lastCheck = FactCheck()
            for _ in 0..<2 {
                let prompt = DraftPrompt.prompt(transcript: transcript, appName: focus.appName, category: category,
                                                context: focus.contextText, previousDraft: result ?? previous,
                                                revision: revision, problems: problems)
                do {
                    let text = try await Drafter.draft(instructions: instructions, prompt: prompt)
                    guard !Task.isCancelled else { return }
                    result = text
                    lastCheck = LockedFacts.check(transcript: transcript, draft: text, context: focus.contextText,
                                                  revision: allRevisions, allowedNames: names, protectedTerms: terms)
                    if lastCheck.passed { break }
                    problems = lastCheck.problems
                } catch {
                    guard let self, !Task.isCancelled else { return }
                    self.showingLiteral = true
                    self.phase = .preview
                    self.showPreview(note: "Couldn't write a draft (\(error.localizedDescription)). Showing your words.")
                    return
                }
            }
            guard let self, !Task.isCancelled, let result else { return }
            self.draft = result
            self.check = lastCheck
            self.phase = .preview
            self.showPreview()
            if lastCheck.passed { self.runClaimCheck(on: result, said: ([transcript] + self.revisions).joined(separator: " ")) }
        }
    }

    private func runClaimCheck(on text: String, said: String) {
        let context = focus?.contextText ?? ""
        Task { @MainActor [weak self] in
            let verdict = await ClaimJudge.check(said: said, context: context, draft: text)
            guard let self, self.phase == .preview, self.draft == text else { return }
            switch verdict {
            case .skipped: return
            case .passed: self.judgeNote = " · no added claims"
            case .flagged(let what): self.check.problems.append("may add: \(what)")
            }
            self.showPreview()
        }
    }

    // MARK: Preview

    private func showPreview(note: String? = nil) {
        addPreviewKeys()
        let caret = focus?.caretRect
        let app = focus?.appName ?? "this app"
        if showingLiteral || draft == nil {
            let reason = note ?? (Drafter.unavailableReason.map { "Your words, cleaned up. \($0)" }
                                  ?? "Your words, cleaned up, for \(app)")
            let canDraft = Drafter.isAvailable
            panel.show(status: reason, body: literal,
                       hint: "↩ Insert    \(canDraft ? "⇥ Write what I meant    " : "")\(talkHint) Add more    ⎋ Discard",
                       tone: .neutral, near: caret)
            return
        }
        if check.passed {
            panel.show(status: "Draft for \(app) · facts checked\(judgeNote)", body: draft ?? "",
                       hint: "↩ Insert    \(talkHint) Change it    ⇥ My exact words    ⎋ Discard", tone: .good, near: caret)
        } else {
            panel.show(status: "Not ready: " + check.problems.joined(separator: "; "), body: draft ?? "",
                       hint: "\(talkHint) Try again    ⇥ My exact words    ⎋ Discard", tone: .warning, near: caret)
        }
    }

    private func addPreviewKeys() {
        guard previewKeys.isEmpty else { return }
        let keys: [(Int, () -> Void)] = [
            (kVK_Return, { [weak self] in self?.accept() }),
            (kVK_ANSI_KeypadEnter, { [weak self] in self?.accept() }),
            (kVK_Escape, { [weak self] in self?.finish() }),
            (kVK_Tab, { [weak self] in self?.toggleMode() }),
        ]
        previewKeys = keys.compactMap { hotKeys.register(keyCode: $0.0, modifiers: 0, down: $0.1) }
    }

    private func removePreviewKeys() {
        previewKeys.forEach(hotKeys.unregister)
        previewKeys = []
    }

    private func accept() {
        guard phase == .preview, let focus else { return }
        let text: String
        if showingLiteral || draft == nil {
            text = literal
        } else {
            guard check.passed, let draft else { NSSound.beep(); return }
            text = draft
        }
        finish()
        guard !text.isEmpty else { return }
        Inserter.insert(text, into: focus.pid)
    }

    private func toggleMode() {
        guard phase == .preview else { return }
        if showingLiteral {
            guard Drafter.isAvailable else { NSSound.beep(); return }
            if draft == nil { makeDraft(); return }
            showingLiteral = false
        } else {
            showingLiteral = true
        }
        showPreview()
    }

    private func finish() {
        removePreviewKeys()
        draftTask?.cancel()
        draftTask = nil
        panel.hide()
        phase = .idle
        revising = false
    }
}
