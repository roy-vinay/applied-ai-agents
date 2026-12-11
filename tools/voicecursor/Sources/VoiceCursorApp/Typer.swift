import AppKit

/// Types text at the cursor as real keystrokes, a few characters at a time, so you watch it appear in place
/// the way a streamed reply does. It can also take back everything it typed.
final class Typer {
    /// Everything typed so far, in order.
    private(set) var typed = ""
    /// In chat apps Return sends the message, so new lines are typed as Shift+Return.
    private let softReturns: Bool
    private let queue = DispatchQueue(label: "VoiceCursor.typer")

    init(softReturns: Bool) {
        self.softReturns = softReturns
    }

    func type(_ text: String) {
        guard !text.isEmpty else { return }
        typed += text
        let soft = softReturns
        queue.async {
            var run: [UInt16] = []
            func flush() {
                guard !run.isEmpty else { return }
                Typer.postUnicode(run)
                run.removeAll()
            }
            for ch in text {
                if ch.isNewline {
                    flush()
                    Typer.postKey(36, flags: soft ? .maskShift : [])
                    continue
                }
                let units = Array(String(ch).utf16)
                if run.count + units.count > 16 { flush() }
                run.append(contentsOf: units)
            }
            flush()
        }
    }

    /// Deletes everything this typer typed, with one Backspace per character.
    func takeBack() {
        let count = typed.count
        typed = ""
        guard count > 0 else { return }
        queue.async {
            for _ in 0..<count { Typer.postKey(51, flags: []) }
        }
    }

    /// Waits until every queued keystroke has been sent.
    func flushed() async {
        await withCheckedContinuation { continuation in
            queue.async { continuation.resume() }
        }
    }

    private static func postUnicode(_ units: [UInt16]) {
        let source = CGEventSource(stateID: .hidSystemState)
        var chars = units
        for down in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down) else { continue }
            event.flags = []
            event.keyboardSetUnicodeString(stringLength: chars.count, unicodeString: &chars)
            event.post(tap: .cghidEventTap)
        }
        usleep(6_000) // a short beat so apps keep up and nothing is dropped
    }

    private static func postKey(_ key: CGKeyCode, flags: CGEventFlags) {
        let source = CGEventSource(stateID: .hidSystemState)
        for down in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down) else { continue }
            event.flags = flags
            event.post(tap: .cghidEventTap)
        }
        usleep(6_000)
    }
}
