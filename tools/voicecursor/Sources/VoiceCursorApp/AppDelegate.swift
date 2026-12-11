import AppKit
import ApplicationServices
import VoiceCursorCore

/// The whole loop: click the floating logo and talk, click again, see the draft, insert it at your cursor.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let listener = Listener()
    private let panel = PreviewPanel()
    private let store = Store()
    private var logo: FloatingLogo!
    private var statusItem: NSStatusItem!
    private var settings: SettingsWindow?

    private enum Phase { case idle, listening, drafting, preview }
    private var phase = Phase.idle {
        didSet { updateLogo() }
    }
    private var revising = false
    /// Counts listening sessions, so a late result from one you already stopped never touches the next.
    private var sessionNumber = 0
    /// True once the microphone is really live, which is when the logo turns red.
    private var micLive = false {
        didSet { updateLogo() }
    }

    private var focus: FocusContext?
    private var transcript = ""
    private var revisions: [String] = []
    private var literal = ""
    private var draft: String?
    private var check = FactCheck()
    private var judgeNote = ""
    private var showingLiteral = false
    private var draftTask: Task<Void, Never>?
    private var accessTimer: Timer?
    /// Types your words at the cursor while you talk; the draft later replaces them in place.
    private var liveTyper: Typer?

    /// Off by default: the text is typed straight at your cursor. On: the draft is shown first, with buttons.
    private var previewFirst: Bool { UserDefaults.standard.bool(forKey: "previewFirst") }
    /// Off by default: the words typed while you talk are kept as they are. On: they're rewritten in place into
    /// what you meant when you stop.
    private var rewriteAfterStop: Bool { UserDefaults.standard.bool(forKey: "rewriteAfterStop") }

    func applicationDidFinishLaunching(_ notification: Notification) {
        logo = FloatingLogo()
        logo.onClick = { [weak self] in self?.logoClicked() }
        logo.menu = makeMenu()
        setUpMenuBar()
        if !AXIsProcessTrusted() { Inserter.askForAccess() }
        listener.localeID = UserDefaults.standard.string(forKey: "speechLocale") ?? ""
        listener.onStatus = { [weak self] note in
            guard let self else { return }
            self.panel.show(status: note, body: "", near: self.anchorNearLogo)
            self.panel.hide(after: 20)
        }
        Listener.requestPermissions { [weak self] _ in self?.listener.warmUp() } // load the speech model now
        NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) {
            [weak self] _ in
            self?.listener.localeID = UserDefaults.standard.string(forKey: "speechLocale") ?? ""
        }
        // Watch for Accessibility being turned on, so the logo's warning dot goes away without a restart.
        accessTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.updateLogo() }
        updateLogo()
        if !UserDefaults.standard.bool(forKey: "setUpOnce") {
            UserDefaults.standard.set(true, forKey: "setUpOnce")
            openSettings()
        }
    }

    private func updateLogo() {
        guard let logo else { return }
        switch phase {
        case .listening: logo.state = micLive ? .listening : .working
        case .drafting: logo.state = .working
        case .idle, .preview: logo.state = AXIsProcessTrusted() ? .idle : .needsAccess
        }
    }

    // MARK: Menus

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(withTitle: "Click the logo to talk, click again when you're done", action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        let settingsItem = menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        let hideItem = menu.addItem(withTitle: "Move the logo back to the side", action: #selector(resetLogo), keyEquivalent: "")
        hideItem.target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit VoiceCursor", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        return menu
    }

    private func setUpMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "waveform", accessibilityDescription: "VoiceCursor")
        statusItem.menu = makeMenu()
    }

    @objc private func openSettings() {
        if settings == nil { settings = SettingsWindow(store: store) }
        settings?.present()
    }

    @objc private func resetLogo() {
        logo.resetPosition()
    }

    // MARK: Talking

    private func logoClicked() {
        switch phase {
        case .idle:
            guard AXIsProcessTrusted() else { explainAccess(); return }
            focus = FocusContext.capture()
            transcript = ""
            revisions = []
            draft = nil
            check = FactCheck()
            revising = false
            startListening()
        case .listening:
            stopListening()
        case .preview:
            startRevision()
        case .drafting:
            return
        }
    }

    private func explainAccess() {
        Inserter.askForAccess()
        panel.show(status: "VoiceCursor needs Accessibility to type at your cursor",
                   body: "Turn on VoiceCursor in System Settings > Privacy & Security > Accessibility, then click the logo again.",
                   tone: .warning,
                   actions: [PreviewPanel.Action(title: "Open Accessibility settings", primary: true) { [weak self] in
                       NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                       self?.panel.hide()
                   }, PreviewPanel.Action(title: "Close") { [weak self] in self?.panel.hide() }],
                   near: anchorNearLogo)
    }

    /// Where the panel goes when the app doesn't report its caret: next to the logo.
    private var anchorNearLogo: NSRect {
        let frame = logo.frame
        return NSRect(x: frame.minX - 320, y: frame.minY, width: 1, height: frame.height)
    }

    private var anchor: NSRect { focus?.caretRect ?? anchorNearLogo }

    private func startRevision() {
        revising = true
        startListening()
    }

    private func startListening() {
        sessionNumber += 1
        micLive = false
        phase = .listening
        listener.hints = store.dictionary.terms
        let status = revising ? "Listening for your change… click the logo when you're done" : "Listening… click the logo when you're done"
        let stop = PreviewPanel.Action(title: "Done", primary: true) { [weak self] in self?.stopListening() }
        let cancel = PreviewPanel.Action(title: "Cancel") { [weak self] in self?.cancelListening() }
        let showWindow = previewFirst || revising
        liveTyper = nil
        if !showWindow, AXIsProcessTrusted(), let focus {
            bringBack(focus)
            liveTyper = Typer(softReturns: focus.category == .chat)
        }
        if showWindow {
            panel.show(status: status, body: revising ? (draft ?? literal) : "", dimBody: revising,
                       actions: [stop, cancel], near: anchor)
        } else {
            panel.hide() // the logo glows red while it listens; nothing else on screen
        }
        listener.onPartial = { [weak self] text in
            guard let self, self.phase == .listening else { return }
            if let typer = self.liveTyper {
                // Your words appear at the cursor as you say them.
                typer.update(to: self.store.dictionary.apply(text))
                return
            }
            guard showWindow else { return }
            self.panel.show(status: status, body: text, actions: [stop, cancel], near: self.anchor)
        }
        listener.onStarted = { [weak self] in
            guard let self, self.phase == .listening else { return }
            self.micLive = true
        }
        listener.start { [weak self] problem in
            guard let self else { return }
            self.phase = .idle
            self.panel.show(status: "Can't listen", body: problem, tone: .warning,
                            actions: [PreviewPanel.Action(title: "Close") { [weak self] in self?.panel.hide() }],
                            near: self.anchor)
        }
    }

    private func stopListening() {
        guard phase == .listening else { return }
        micLive = false
        if let typer = liveTyper, !rewriteAfterStop, !revising {
            // Instant stop: the circle goes grey now and you can click again right away. The last word or two
            // are firmed up in the background and fixed in place, unless you've already started talking again.
            liveTyper = nil
            let mine = sessionNumber
            finish()
            listener.stop { [weak self] heard in
                guard let self, self.sessionNumber == mine else { return }
                let text = self.store.dictionary.apply(heard).trimmingCharacters(in: .whitespacesAndNewlines)
                if text.isEmpty {
                    if typer.typed.isEmpty { self.note("Didn't catch that. Click the circle and speak.") }
                    return
                }
                // Once the circle is grey, nothing already in the field is touched. If the transcriber caught
                // a last word or two after the click, they're added at the end; earlier words are never retyped.
                let shown = typer.typed
                if text.hasPrefix(shown) {
                    typer.update(to: text)
                } else {
                    let shownWords = shown.split(whereSeparator: \.isWhitespace).count
                    let finalWords = text.split(whereSeparator: \.isWhitespace)
                    if finalWords.count > shownWords {
                        typer.type((shown.isEmpty ? "" : " ") + finalWords[shownWords...].joined(separator: " "))
                    }
                }
            }
            return
        }
        phase = .drafting
        listener.stop { [weak self] heard in self?.heard(heard) }
    }

    private func cancelListening() {
        guard phase == .listening else { return }
        micLive = false
        liveTyper?.takeBack()
        liveTyper = nil
        let wasRevising = revising
        listener.stop { _ in }
        if wasRevising {
            revising = false
            phase = .preview
            showPreview()
        } else {
            finish()
        }
    }

    private func heard(_ raw: String) {
        let text = store.dictionary.apply(raw).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            liveTyper?.takeBack()
            liveTyper = nil
            if revising { revising = false; phase = .preview; showPreview(); return }
            phase = .idle
            panel.show(status: "Didn't catch that", body: "Click the logo, speak, then click it again.", tone: .warning,
                       near: anchor)
            panel.hide(after: 2.5)
            return
        }
        if revising {
            revising = false
            revisions.append(text)
            if showingLiteral && draft == nil {
                transcript += " " + text
                literal = LiteralCleanup.clean(transcript)
                phase = .preview
                showPreview()
                return
            }
            makeDraft()
            return
        }
        if let typer = liveTyper, !rewriteAfterStop {
            // Keep what's already in the field. Only the tail changes, if the transcriber firmed up the last words.
            liveTyper = nil
            typer.update(to: text)
            finish()
            return
        }
        transcript = text
        literal = LiteralCleanup.clean(text)
        let category = focus?.category ?? .other
        showingLiteral = category.startsLiteral || !Drafter.isAvailable
        if showingLiteral {
            if previewFirst {
                phase = .preview
                showPreview()
            } else {
                typeAtCursor(literal, note: Drafter.unavailableReason.map { "Typed your words, cleaned up. \($0)" })
            }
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
        if previewFirst || revision != nil {
            panel.show(status: revision == nil ? "Writing…" : "Rewriting…", body: previous ?? literal, dimBody: true,
                       near: anchor)
        }
        let category = focus.category
        let profile = store.profile
        let instructions = DraftPrompt.instructions(category: category, styleNotes: profile.notes(for: category),
                                                    examples: profile.examples(for: category), userName: store.userName)
        let terms = store.dictionary.terms
        let names = [store.userName]
        let transcript = transcript
        let allRevisions = revisions.isEmpty ? nil : revisions.joined(separator: ". ")
        draftTask?.cancel()
        if !previewFirst && revision == nil {
            streamToCursor(instructions: instructions, transcript: transcript, focus: focus, terms: terms, names: names)
            return
        }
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
                    if self.previewFirst {
                        self.phase = .preview
                        self.showPreview(note: "Couldn't write a draft (\(error.localizedDescription)). Showing your words.")
                    } else {
                        self.typeAtCursor(self.literal, note: "Couldn't write a draft (\(error.localizedDescription)), so I typed your words.")
                    }
                    return
                }
            }
            guard let self, !Task.isCancelled, let result else { return }
            self.draft = result
            self.check = lastCheck
            if !self.previewFirst {
                // Straight to your cursor. A draft that changed your facts is never typed: your own words go in instead.
                if lastCheck.passed {
                    self.typeAtCursor(result, note: nil)
                } else {
                    self.typeAtCursor(self.literal, note: "Typed your exact words. The draft changed a fact: "
                              + lastCheck.problems.joined(separator: "; "))
                }
                return
            }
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
        let app = focus?.appName ?? "this app"
        let insert = PreviewPanel.Action(title: "Insert", primary: true) { [weak self] in self?.accept() }
        let change = PreviewPanel.Action(title: "Change it") { [weak self] in self?.startRevision() }
        let discard = PreviewPanel.Action(title: "Discard") { [weak self] in self?.finish() }
        if showingLiteral || draft == nil {
            let reason = note ?? (Drafter.unavailableReason.map { "Your words, cleaned up. \($0)" }
                                  ?? "Your words, cleaned up, for \(app)")
            var actions = [insert]
            if Drafter.isAvailable {
                actions.append(PreviewPanel.Action(title: "Write what I meant") { [weak self] in self?.toggleMode() })
            }
            actions.append(PreviewPanel.Action(title: "Add more") { [weak self] in self?.startRevision() })
            actions.append(discard)
            panel.show(status: reason, body: literal, actions: actions, near: anchor)
            return
        }
        let exact = PreviewPanel.Action(title: "My exact words") { [weak self] in self?.toggleMode() }
        if check.passed {
            panel.show(status: "Draft for \(app) · facts checked\(judgeNote)", body: draft ?? "", tone: .good,
                       actions: [insert, change, exact, discard], near: anchor)
        } else {
            var blocked = insert
            blocked.enabled = false
            panel.show(status: "Not ready: " + check.problems.joined(separator: "; "), body: draft ?? "",
                       hint: "Click Change it and say it again, or use your exact words.", tone: .warning,
                       actions: [blocked, change, exact, discard], near: anchor)
        }
    }

    /// Writes the draft straight into the field, a few words at a time as the model produces them, so you watch
    /// it appear at your cursor. If the finished draft changed one of your facts, it's taken back and your own
    /// words are typed instead.
    private func streamToCursor(instructions: String, transcript: String, focus: FocusContext,
                                terms: [String], names: [String]) {
        guard AXIsProcessTrusted() else {
            typeAtCursor(literal, note: nil) // shows how to turn on Accessibility, and copies the text
            return
        }
        bringBack(focus)
        let typer = liveTyper ?? Typer(softReturns: focus.category == .chat)
        liveTyper = nil
        let prompt = DraftPrompt.prompt(transcript: transcript, appName: focus.appName, category: focus.category,
                                        context: focus.contextText)
        let literal = literal
        draftTask = Task { @MainActor [weak self] in
            do {
                let final = try await Drafter.stream(instructions: instructions, prompt: prompt) { partial in
                    guard !Task.isCancelled else { return }
                    // Your spoken words turn into the draft in place, as it's written.
                    let visible = DraftPrompt.streamingPrefix(partial)
                    if !visible.isEmpty { typer.update(to: visible) }
                }
                guard !Task.isCancelled else { return }
                typer.update(to: final)
                let check = LockedFacts.check(transcript: transcript, draft: final, context: focus.contextText,
                                              allowedNames: names, protectedTerms: terms)
                await typer.flushed()
                guard let self else { return }
                self.draft = final
                self.finish()
                if !check.passed {
                    typer.update(to: literal)
                    self.note("Typed your exact words instead. The draft changed a fact: "
                              + check.problems.joined(separator: "; "))
                }
            } catch {
                guard let self, !Task.isCancelled else { return }
                typer.update(to: literal)
                self.finish()
                self.note("Couldn't write a draft (\(error.localizedDescription)), so I typed your words.")
            }
        }
    }

    private func bringBack(_ focus: FocusContext) {
        if let app = NSRunningApplication(processIdentifier: focus.pid), !app.isActive {
            app.activate(options: [])
        }
    }

    private func note(_ text: String) {
        panel.show(status: text, body: "", tone: .neutral, near: anchorNearLogo)
        panel.hide(after: 6)
    }

    /// Types text at the cursor right away, with an optional short note by the logo.
    private func typeAtCursor(_ text: String, note: String?) {
        guard let focus else { finish(); return }
        finish()
        guard !text.isEmpty else { return }
        if AXIsProcessTrusted() {
            bringBack(focus)
            let typer = liveTyper ?? Typer(softReturns: focus.category == .chat)
            liveTyper = nil
            typer.update(to: text)
            if let note { self.note(note) }
            return
        }
        if Inserter.insert(text, into: focus.pid) == .copiedOnly {
            Inserter.askForAccess()
            panel.show(status: "Copied, but not typed: VoiceCursor needs Accessibility",
                       body: "Press ⌘V to paste it. Turn VoiceCursor on in System Settings > Privacy & Security > Accessibility so it can type for you.",
                       tone: .warning, near: anchorNearLogo)
            panel.hide(after: 8)
        } else if let note {
            panel.show(status: note, body: "", tone: .neutral, near: anchorNearLogo)
            panel.hide(after: 5)
        }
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
        if Inserter.insert(text, into: focus.pid) == .copiedOnly {
            Inserter.askForAccess()
            panel.show(status: "Copied, but not typed: VoiceCursor needs Accessibility",
                       body: "Press ⌘V to paste it now. To have VoiceCursor type at your cursor, turn it on in System Settings > Privacy & Security > Accessibility.",
                       tone: .warning,
                       actions: [PreviewPanel.Action(title: "Open Accessibility settings", primary: true) { [weak self] in
                           NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                           self?.panel.hide()
                       }, PreviewPanel.Action(title: "Close") { [weak self] in self?.panel.hide() }],
                       near: anchor)
        }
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
        draftTask?.cancel()
        draftTask = nil
        panel.hide()
        phase = .idle
        revising = false
    }
}
