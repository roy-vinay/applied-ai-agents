import AppKit

/// The small floating panel near the cursor: what VoiceCursor heard, the draft, and buttons to act on it.
/// It never takes focus, so the app you're typing in stays in front and the text lands at your cursor.
final class PreviewPanel {
    enum Tone { case neutral, good, warning }

    struct Action {
        let title: String
        var primary = false
        var enabled = true
        let run: () -> Void
    }

    private let panel: NSPanel
    private let status = NSTextField(labelWithString: "")
    private let body = NSTextField(wrappingLabelWithString: "")
    private let hint = NSTextField(labelWithString: "")
    private let buttons = NSStackView()
    private var targets: [ClosureTarget] = []
    private let stack: NSStackView
    private var anchor: NSRect?
    private var hideWork: DispatchWorkItem?

    var isVisible: Bool { panel.isVisible }

    init() {
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 420, height: 100),
                        styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
        panel.isFloatingPanel = true
        // Only you see it: left out of screenshots, screen recordings and screen sharing.
        panel.sharingType = ProcessInfo.processInfo.environment["VOICECURSOR_SHAREABLE"] == "1" ? .readOnly : .none
        panel.level = .popUpMenu
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]

        let background = NSVisualEffectView()
        background.material = .popover
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 12
        background.layer?.masksToBounds = true

        status.font = .systemFont(ofSize: 11, weight: .semibold)
        status.lineBreakMode = .byTruncatingTail
        body.font = .systemFont(ofSize: 14)
        body.isSelectable = false
        body.preferredMaxLayoutWidth = 440
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor

        buttons.orientation = .horizontal
        buttons.spacing = 8
        stack = NSStackView(views: [status, body, hint, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 12, left: 14, bottom: 12, right: 14)
        stack.translatesAutoresizingMaskIntoConstraints = false
        background.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: background.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: background.trailingAnchor),
            stack.topAnchor.constraint(equalTo: background.topAnchor),
            stack.bottomAnchor.constraint(equalTo: background.bottomAnchor),
            body.widthAnchor.constraint(lessThanOrEqualToConstant: 440),
            status.widthAnchor.constraint(lessThanOrEqualToConstant: 440),
        ])
        panel.contentView = background
    }

    /// Shows or updates the panel. `near` is the caret; the first position sticks until the panel hides.
    func show(status statusText: String, body bodyText: String, hint hintText: String = "",
              tone: Tone = .neutral, dimBody: Bool = false, actions: [Action] = [], near caret: NSRect?) {
        hideWork?.cancel()
        status.stringValue = statusText
        switch tone {
        case .neutral: status.textColor = .secondaryLabelColor
        case .good: status.textColor = .systemGreen
        case .warning: status.textColor = .systemOrange
        }
        body.stringValue = bodyText
        body.isHidden = bodyText.isEmpty
        body.textColor = dimBody ? .secondaryLabelColor : .labelColor
        hint.stringValue = hintText
        hint.isHidden = hintText.isEmpty
        buttons.arrangedSubviews.forEach { $0.removeFromSuperview() }
        targets = actions.map { ClosureTarget($0.run) }
        for (action, target) in zip(actions, targets) {
            let button = FirstClickButton(title: action.title, target: target, action: #selector(ClosureTarget.run))
            button.bezelStyle = .rounded
            button.isEnabled = action.enabled
            if action.primary { button.keyEquivalent = "\r" } // drawn as the default button; the click is what counts
            buttons.addArrangedSubview(button)
        }
        buttons.isHidden = actions.isEmpty

        if !panel.isVisible { anchor = caret ?? NSRect(origin: NSEvent.mouseLocation, size: NSSize(width: 1, height: 1)) }
        stack.layoutSubtreeIfNeeded()
        var size = stack.fittingSize
        size.width = max(size.width, 300)
        panel.setContentSize(size)
        panel.setFrameOrigin(origin(for: size))
        panel.orderFrontRegardless()
    }

    func hide(after delay: TimeInterval = 0) {
        hideWork?.cancel()
        guard delay > 0 else {
            panel.orderOut(nil)
            anchor = nil
            return
        }
        let work = DispatchWorkItem { [weak self] in
            self?.panel.orderOut(nil)
            self?.anchor = nil
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func origin(for size: NSSize) -> NSPoint {
        let caret = anchor ?? .zero
        let screen = NSScreen.screens.first { $0.frame.contains(caret.origin) } ?? NSScreen.main ?? NSScreen.screens[0]
        let visible = screen.visibleFrame
        var x = caret.minX - 14
        var y = caret.minY - size.height - 8          // below the line you're typing on
        if y < visible.minY { y = caret.maxY + 8 }     // no room below: above it
        x = min(max(x, visible.minX + 8), visible.maxX - size.width - 8)
        y = min(max(y, visible.minY + 8), visible.maxY - size.height - 8)
        return NSPoint(x: x, y: y)
    }
}

/// A button that works on the first click, even though the panel never becomes the active window.
final class FirstClickButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
