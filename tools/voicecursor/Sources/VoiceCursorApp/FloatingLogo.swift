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
        let size: CGFloat = 60
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: size, height: size),
                        styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
        panel.level = .floating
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
    private lazy var icon: NSImage = NSApp.applicationIconImage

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

    override func draw(_ dirtyRect: NSRect) {
        let inset = bounds.insetBy(dx: 6, dy: 6)
        icon.draw(in: inset.insetBy(dx: -inset.width * 0.1, dy: -inset.height * 0.1))
        let ringRect = bounds.insetBy(dx: 3, dy: 3)
        switch state {
        case .idle:
            break
        case .listening:
            let alpha = 0.55 + 0.45 * sin(phase)
            NSColor.systemRed.withAlphaComponent(alpha).setStroke()
            let ring = NSBezierPath(ovalIn: ringRect)
            ring.lineWidth = 4
            ring.stroke()
        case .working:
            NSColor.white.withAlphaComponent(0.9).setStroke()
            let center = NSPoint(x: bounds.midX, y: bounds.midY)
            let start = -phase * 180 / .pi * 2
            let arc = NSBezierPath()
            arc.appendArc(withCenter: center, radius: ringRect.width / 2, startAngle: start, endAngle: start + 100)
            arc.lineWidth = 4
            arc.lineCapStyle = .round
            arc.stroke()
        case .needsAccess:
            NSColor.systemOrange.setFill()
            NSBezierPath(ovalIn: NSRect(x: bounds.maxX - 18, y: bounds.maxY - 18, width: 14, height: 14)).fill()
        }
    }
}
