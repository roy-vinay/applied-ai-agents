import AppKit

/// The VoiceCursor logo, floating above every window. Click it to start talking, click again when you're done.
/// Drag it anywhere; it remembers where you put it. It never takes focus, so your cursor stays where it was.
final class FloatingLogo {
    enum State { case idle, listening, working, needsAccess }

    private let panel: NSPanel
    private let view: LogoView
    var onClick: (() -> Void)?
    var menu: NSMenu? {
        get { view.contextMenu }
        set { view.contextMenu = newValue }
    }

    var state: State = .idle {
        didSet { view.state = state }
    }

    var frame: NSRect { panel.frame }

    init() {
        let size: CGFloat = 52
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: size, height: size),
                        styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
        panel.level = .floating
        // Only you see it: left out of screenshots, screen recordings and screen sharing.
        panel.sharingType = ProcessInfo.processInfo.environment["VOICECURSOR_SHAREABLE"] == "1" ? .readOnly : .none
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        view = LogoView(frame: NSRect(x: 0, y: 0, width: size, height: size))
        view.toolTip = "Click to talk, click again when you're done. Drag to move. Right-click for settings."
        panel.contentView = view
        view.onClick = { [weak self] in self?.onClick?() }
        view.onMoved = { origin in
            UserDefaults.standard.set(NSStringFromPoint(origin), forKey: "logoOrigin")
        }
        panel.setFrameOrigin(savedOrigin(size: size))
        panel.orderFrontRegardless()
    }

    func resetPosition() {
        UserDefaults.standard.removeObject(forKey: "logoOrigin")
        panel.setFrameOrigin(savedOrigin(size: panel.frame.width))
        panel.orderFrontRegardless()
    }

    private func savedOrigin(size: CGFloat) -> NSPoint {
        if let saved = UserDefaults.standard.string(forKey: "logoOrigin") {
            let point = NSPointFromString(saved)
            if NSScreen.screens.contains(where: { $0.visibleFrame.insetBy(dx: -10, dy: -10).contains(point) }) { return point }
        }
        let visible = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        return NSPoint(x: visible.maxX - size - 24, y: visible.midY)
    }
}

private final class LogoView: NSView {
    var state: FloatingLogo.State = .idle {
        didSet {
            needsDisplay = true
            animate(state == .listening || state == .working)
        }
    }
    var onClick: (() -> Void)?
    var onMoved: ((NSPoint) -> Void)?
    var contextMenu: NSMenu?

    private var dragStart: NSPoint?
    private var windowStart: NSPoint?
    private var dragged = false
    private var timer: Timer?
    private var phase: CGFloat = 0

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        dragStart = NSEvent.mouseLocation
        windowStart = window?.frame.origin
        dragged = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let dragStart, let windowStart else { return }
        let now = NSEvent.mouseLocation
        let dx = now.x - dragStart.x, dy = now.y - dragStart.y
        if !dragged && hypot(dx, dy) < 4 { return }
        dragged = true
        window?.setFrameOrigin(NSPoint(x: windowStart.x + dx, y: windowStart.y + dy))
    }

    override func mouseUp(with event: NSEvent) {
        if dragged {
            if let origin = window?.frame.origin { onMoved?(origin) }
        } else {
            onClick?()
        }
        dragStart = nil
        windowStart = nil
    }

    override func menu(for event: NSEvent) -> NSMenu? { contextMenu }

    private func animate(_ on: Bool) {
        if on, timer == nil {
            timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
                self?.phase += 0.12
                self?.needsDisplay = true
            }
        } else if !on {
            timer?.invalidate()
            timer = nil
        }
    }

    /// A plain circle with a microphone: grey when it isn't listening, red when it is.
    override func draw(_ dirtyRect: NSRect) {
        let circleRect = bounds.insetBy(dx: 6, dy: 6)
        if state == .listening {
            // A soft pulse around the red circle, so it's obvious the mic is live.
            let glow = circleRect.insetBy(dx: -4 * (0.5 + 0.5 * sin(phase)), dy: -4 * (0.5 + 0.5 * sin(phase)))
            NSColor.systemRed.withAlphaComponent(0.25).setFill()
            NSBezierPath(ovalIn: glow).fill()
        }
        let fill: NSColor = state == .listening ? .systemRed : NSColor(white: 0.42, alpha: 0.95)
        fill.setFill()
        NSBezierPath(ovalIn: circleRect).fill()

        let config = NSImage.SymbolConfiguration(pointSize: circleRect.width * 0.42, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
        if let mic = NSImage(systemSymbolName: "mic.fill", accessibilityDescription: "VoiceCursor")?
            .withSymbolConfiguration(config) {
            let size = mic.size
            mic.draw(in: NSRect(x: circleRect.midX - size.width / 2, y: circleRect.midY - size.height / 2,
                                width: size.width, height: size.height))
        }

        if state == .working {
            // Writing: a thin white arc going round the grey circle.
            NSColor.white.withAlphaComponent(0.9).setStroke()
            let start = -phase * 180 / .pi * 2
            let arc = NSBezierPath()
            arc.appendArc(withCenter: NSPoint(x: circleRect.midX, y: circleRect.midY), radius: circleRect.width / 2 - 2,
                          startAngle: start, endAngle: start + 90)
            arc.lineWidth = 2.5
            arc.lineCapStyle = .round
            arc.stroke()
        }
        if state == .needsAccess {
            NSColor.systemOrange.setFill()
            NSBezierPath(ovalIn: NSRect(x: circleRect.maxX - 12, y: circleRect.maxY - 12, width: 12, height: 12)).fill()
        }
    }
}
