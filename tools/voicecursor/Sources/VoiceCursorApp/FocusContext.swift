import AppKit
import ApplicationServices
import VoiceCursorCore

/// Where the cursor is when you start talking: the app, the window, the text around the cursor,
/// and where the caret is on screen. Read through Accessibility, on this Mac only.
struct FocusContext {
    var appName: String
    var bundleID: String?
    var pid: pid_t
    var windowTitle: String
    var textBefore: String
    var textAfter: String
    var selectedText: String
    /// The caret in screen coordinates (origin at the bottom left), when the app reports it.
    var caretRect: NSRect?
    var category: AppCategory

    /// What the model and the fact check may draw on: window title and nearby text.
    var contextText: String {
        var parts: [String] = []
        if !windowTitle.isEmpty { parts.append("Window: \(windowTitle)") }
        let near = (textBefore + (selectedText.isEmpty ? "" : selectedText) + textAfter)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !near.isEmpty { parts.append(near) }
        return parts.joined(separator: "\n")
    }

    static func capture() -> FocusContext {
        let app = NSWorkspace.shared.frontmostApplication
        let pid = app?.processIdentifier ?? 0
        var context = FocusContext(appName: app?.localizedName ?? "this app", bundleID: app?.bundleIdentifier, pid: pid,
                                   windowTitle: "", textBefore: "", textAfter: "", selectedText: "",
                                   caretRect: nil, category: .other)
        if pid != 0, AXIsProcessTrusted() {
            let appElement = AXUIElementCreateApplication(pid)
            // Chrome and Electron apps (Slack, Notion) only fill in their text fields for assistive apps that ask.
            AXUIElementSetAttributeValue(appElement, "AXManualAccessibility" as CFString, kCFBooleanTrue)
            let chromium = ["com.google.chrome", "com.brave.browser", "com.microsoft.edgemac", "company.thebrowser.browser"]
            if chromium.contains((app?.bundleIdentifier ?? "").lowercased()) {
                AXUIElementSetAttributeValue(appElement, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
            }
            if let window = element(appElement, kAXFocusedWindowAttribute) {
                context.windowTitle = string(window, kAXTitleAttribute) ?? ""
            }
            if let field = element(appElement, kAXFocusedUIElementAttribute) {
                context.read(field)
            }
        }
        context.category = AppCategory.detect(bundleID: context.bundleID, windowTitle: context.windowTitle)
        return context
    }

    private mutating func read(_ field: AXUIElement) {
        selectedText = FocusContext.string(field, kAXSelectedTextAttribute) ?? ""
        var range = CFRange(location: 0, length: 0)
        var haveRange = false
        if let value = FocusContext.attribute(field, kAXSelectedTextRangeAttribute),
           CFGetTypeID(value) == AXValueGetTypeID() {
            haveRange = AXValueGetValue(value as! AXValue, .cfRange, &range)
        }
        if let text = FocusContext.string(field, kAXValueAttribute) {
            let ns = text as NSString
            let caret = haveRange ? min(max(range.location, 0), ns.length) : ns.length
            let end = min(caret + max(range.length, 0), ns.length)
            let start = max(0, caret - 1500)
            textBefore = ns.substring(with: NSRange(location: start, length: caret - start))
            textAfter = ns.substring(with: NSRange(location: end, length: min(300, ns.length - end)))
        }
        caretRect = FocusContext.caretBounds(field, range: haveRange ? range : nil)
    }

    private static func caretBounds(_ field: AXUIElement, range: CFRange?) -> NSRect? {
        var rect = CGRect.zero
        if var r = range, let rangeValue = AXValueCreate(.cfRange, &r) {
            var out: CFTypeRef?
            if AXUIElementCopyParameterizedAttributeValue(field, kAXBoundsForRangeParameterizedAttribute as CFString,
                                                          rangeValue, &out) == .success,
               let out, CFGetTypeID(out) == AXValueGetTypeID() {
                AXValueGetValue(out as! AXValue, .cgRect, &rect)
            }
        }
        if rect.width <= 0 && rect.height <= 0 {
            // No caret position: use the bottom of the text field itself.
            var origin = CGPoint.zero, size = CGSize.zero
            guard let p = attribute(field, kAXPositionAttribute), CFGetTypeID(p) == AXValueGetTypeID(),
                  let s = attribute(field, kAXSizeAttribute), CFGetTypeID(s) == AXValueGetTypeID(),
                  AXValueGetValue(p as! AXValue, .cgPoint, &origin), AXValueGetValue(s as! AXValue, .cgSize, &size),
                  size.width > 0 else { return nil }
            rect = CGRect(x: origin.x, y: origin.y + min(size.height, 400) - 20, width: 1, height: 20)
        }
        // Accessibility measures from the top of the main screen; AppKit from the bottom.
        guard let mainHeight = NSScreen.screens.first?.frame.height else { return nil }
        return NSRect(x: rect.minX, y: mainHeight - rect.maxY, width: max(rect.width, 1), height: max(rect.height, 1))
    }

    // MARK: Accessibility helpers

    static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    static func element(_ element: AXUIElement, _ name: String) -> AXUIElement? {
        guard let value = attribute(element, name), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    static func string(_ element: AXUIElement, _ name: String) -> String? {
        attribute(element, name) as? String
    }
}
