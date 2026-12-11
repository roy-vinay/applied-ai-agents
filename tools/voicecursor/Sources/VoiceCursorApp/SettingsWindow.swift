import AppKit
import ApplicationServices
import AVFoundation
import Speech
import VoiceCursorCore

/// One window for setup: permissions, your name, your writing style and your dictionary.
final class SettingsWindow: NSWindowController, NSWindowDelegate {
    private let store: Store
    private let permissionsLabel = NSTextField(wrappingLabelWithString: "")
    private let modelLabel = NSTextField(wrappingLabelWithString: "")
    private let styleLabel = NSTextField(wrappingLabelWithString: "")
    private let nameField = NSTextField(string: "")
    private let pasteView = NSTextView()
    private let pasteCategory = NSPopUpButton()
    private let dictionaryView = NSTextView()
    private let languagePopup = NSPopUpButton()
    private let languages: [(String, String)] = [
        ("Automatic (my Mac's language)", ""),
        ("English (India): English with Hindi words mixed in", "en-IN"),
        ("Hindi (written in Devanagari)", "hi-IN"),
        ("English (US)", "en-US"),
        ("English (UK)", "en-GB"),
    ]
    private let rewriteBox = NSButton(checkboxWithTitle: "When I stop, rewrite my words in place into what I meant",
                                      target: nil, action: nil)
    private let previewBox = NSButton(checkboxWithTitle: "Show the draft before typing it (off: types straight at your cursor)",
                                      target: nil, action: nil)

    init(store: Store) {
        self.store = store
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 700),
                              styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "VoiceCursor"
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.delegate = self
        build()
        window.center()
    }

    required init?(coder: NSCoder) { nil }

    func present() {
        refresh()
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowDidBecomeKey(_ notification: Notification) { refresh() }

    // MARK: Layout

    private func build() {
        let intro = label("Put your cursor wherever you want to write, click the floating VoiceCursor logo, and say what you "
                          + "want to write, in any order. Click the logo again when you're done. VoiceCursor writes what you "
                          + "meant, in your style, and types it right where your cursor is. "
                          + "Drag the logo anywhere; right-click it for settings.", size: 13)

        let openAccessibility = button("Accessibility settings") {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
        }
        let askAccessibility = button("Ask for access") {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
        }
        let askMic = button("Allow microphone and speech") { [weak self] in
            Listener.requestPermissions { _ in self?.refresh() }
        }

        nameField.placeholderString = "Your name, for sign-offs"
        nameField.target = self
        nameField.action = #selector(saveName)

        let addFolder = button("Add a folder of my writing…") { [weak self] in self?.chooseFolder() }
        let resetStyle = button("Forget my style") { [weak self] in
            self?.store.updateProfile { $0 = StyleProfile() }
            self?.refresh()
        }
        for category in AppCategory.allCases { pasteCategory.addItem(withTitle: category.label) }
        pasteCategory.selectItem(withTitle: AppCategory.email.label)
        let addPasted = button("Add pasted writing") { [weak self] in self?.addPasted() }

        let saveDictionary = button("Save dictionary") { [weak self] in
            guard let self else { return }
            self.store.setDictionary(self.dictionaryView.string)
            self.refresh()
        }

        let views: [NSView] = [
            intro,
            heading("Permissions"), permissionsLabel, row([askAccessibility, openAccessibility, askMic]),
            heading("Speech language"),
            label("Apple's speech models listen in one language at a time. For Hinglish, English (India) keeps Hindi "
                  + "words you mix into English sentences; Hindi writes everything in Devanagari.", size: 12),
            languagePopup,
            heading("Drafting"), modelLabel, rewriteBox, previewBox,
            heading("Your name"), nameField,
            heading("Your writing style"),
            label("VoiceCursor learns how you write only from writing you add here. It never watches what you type.", size: 12),
            styleLabel, row([addFolder, resetStyle]),
            scroll(pasteView, height: 90), row([label("This is from:", size: 12), pasteCategory, addPasted]),
            heading("Dictionary"),
            label("One per line: a name or term (Burq), or a fix for a mishearing (burke => Burq). "
                  + "Terms are spelled right and locked in every draft.", size: 12),
            scroll(dictionaryView, height: 90), row([saveDictionary]),
        ]
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        stack.translatesAutoresizingMaskIntoConstraints = false
        for view in views where !(view is NSStackView) {
            view.widthAnchor.constraint(equalToConstant: 560).isActive = true
        }
        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: content.bottomAnchor),
        ])
        window?.contentView = content
        dictionaryView.string = store.dictionaryText
        previewBox.state = UserDefaults.standard.bool(forKey: "previewFirst") ? .on : .off
        previewBox.target = self
        previewBox.action = #selector(togglePreview)
        for (title, _) in languages { languagePopup.addItem(withTitle: title) }
        let chosen = UserDefaults.standard.string(forKey: "speechLocale") ?? ""
        languagePopup.selectItem(at: languages.firstIndex { $0.1 == chosen } ?? 0)
        languagePopup.target = self
        languagePopup.action = #selector(chooseLanguage)
        rewriteBox.state = UserDefaults.standard.bool(forKey: "rewriteAfterStop") ? .on : .off
        rewriteBox.target = self
        rewriteBox.action = #selector(toggleRewrite)
        nameField.stringValue = store.userName
    }

    private func refresh() {
        let accessibility = AXIsProcessTrusted() ? "✓ Accessibility" : "✗ Accessibility (needed to read the text field and insert)"
        let mic = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized ? "✓ Microphone" : "✗ Microphone"
        let speech = SFSpeechRecognizer.authorizationStatus() == .authorized ? "✓ Speech recognition" : "✗ Speech recognition"
        permissionsLabel.stringValue = [accessibility, mic, speech].joined(separator: "     ")
        let base = Drafter.unavailableReason ?? "✓ Intent mode uses Apple Intelligence on this Mac."
        modelLabel.stringValue = base + " Checking for the optional claim check…"
        Task { @MainActor in
            let judge = await ClaimJudge.isInstalled()
            self.modelLabel.stringValue = base + (judge
                ? " ✓ Claim check: \(ClaimJudge.model) through Ollama also checks each draft for added claims."
                : " Optional: install Ollama and run “ollama pull \(ClaimJudge.model)” to also check drafts for added claims.")
        }
        let count = store.profile.samples.count
        styleLabel.stringValue = count == 0
            ? "No writing added yet, so drafts use neutral defaults."
            : "\(count) passages of your writing. \(store.profile.notes(for: .email))"
    }

    // MARK: Actions

    @objc private func chooseLanguage() {
        let index = max(0, languagePopup.indexOfSelectedItem)
        UserDefaults.standard.set(languages[index].1, forKey: "speechLocale")
    }

    @objc private func toggleRewrite() {
        UserDefaults.standard.set(rewriteBox.state == .on, forKey: "rewriteAfterStop")
    }

    @objc private func togglePreview() {
        UserDefaults.standard.set(previewBox.state == .on, forKey: "previewFirst")
    }

    @objc private func saveName() { store.userName = nameField.stringValue }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.message = "Choose a folder of your own writing: .txt, .md, or exported emails (.eml)."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let added = store.importFolder(url)
        refresh()
        styleLabel.stringValue = "Added \(added) passages. " + styleLabel.stringValue
    }

    private func addPasted() {
        let text = pasteView.string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let category = AppCategory.allCases[max(0, pasteCategory.indexOfSelectedItem)]
        store.updateProfile { $0.add(text, category: category, source: "pasted") }
        pasteView.string = ""
        refresh()
    }

    // MARK: Small builders

    private var actions: [ClosureTarget] = []

    private func button(_ title: String, _ action: @escaping () -> Void) -> NSButton {
        let target = ClosureTarget(action)
        actions.append(target)
        return NSButton(title: title, target: target, action: #selector(ClosureTarget.run))
    }

    private func label(_ text: String, size: CGFloat) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        field.font = .systemFont(ofSize: size)
        return field
    }

    private func heading(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = .systemFont(ofSize: 13, weight: .semibold)
        return field
    }

    private func row(_ views: [NSView]) -> NSStackView {
        let stack = NSStackView(views: views)
        stack.orientation = .horizontal
        stack.spacing = 8
        return stack
    }

    private func scroll(_ textView: NSTextView, height: CGFloat) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        textView.isRichText = false
        textView.font = .systemFont(ofSize: 12)
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.autoresizingMask = [.width]
        textView.isVerticallyResizable = true
        textView.minSize = NSSize(width: 0, height: height)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.frame = NSRect(x: 0, y: 0, width: 556, height: height)
        textView.textContainer?.widthTracksTextView = true
        scroll.documentView = textView
        scroll.heightAnchor.constraint(equalToConstant: height).isActive = true
        return scroll
    }
}

final class ClosureTarget: NSObject {
    private let action: () -> Void
    init(_ action: @escaping () -> Void) { self.action = action }
    @objc func run() { action() }
}
