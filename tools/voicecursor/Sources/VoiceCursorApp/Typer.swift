import AppKit

/// Types text at the cursor as real keystrokes, so you watch it appear in place as you talk.
///
/// It never falls behind: callers only say what the field should show now, and the typist always works toward
/// the newest version. If three versions arrive while it's busy, it skips straight to the last one instead of
/// typing all three, so words show up as you say them, not seconds later.
final class Typer {
    /// What the field should show (the newest version asked for).
    private(set) var typed = ""
    /// In chat apps Return sends the message, so new lines are typed as Shift+Return.
    private let softReturns: Bool
    private let queue = DispatchQueue(label: "VoiceCursor.typer", qos: .userInteractive)
    private let lock = NSLock()
    private var target = ""
    private var onScreen = "" // only touched on the typing queue
    private var working = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    init(softReturns: Bool) {
        self.softReturns = softReturns
    }

    func type(_ text: String) {
        guard !text.isEmpty else { return }
        update(to: typed + text)
    }

    /// Makes the field show `text`. Only the part after where it differs from what's there is deleted and retyped.
    func update(to text: String) {
        typed = text
        lock.lock()
        target = text
        let start = !working
        working = true
        lock.unlock()
        if start { queue.async { self.drain() } }
    }

    /// Deletes everything this typer typed.
    func takeBack() { update(to: "") }

    /// Waits until the field shows the newest version.
    func flushed() async {
        await withCheckedContinuation { continuation in
            lock.lock()
            if working {
                waiters.append(continuation)
                lock.unlock()
            } else {
                lock.unlock()
                continuation.resume()
            }
        }
    }

    private func drain() {
        while true {
            lock.lock()
            let goal = target
            if goal == onScreen {
                working = false
                let done = waiters
                waiters = []
                lock.unlock()
                done.forEach { $0.resume() }
                return
            }
            lock.unlock()
            apply(from: onScreen, to: goal)
            onScreen = goal
        }
    }

    private func apply(from old: String, to new: String) {
        var oldIndex = old.startIndex, newIndex = new.startIndex
        var common = 0
        while oldIndex != old.endIndex, newIndex != new.endIndex, old[oldIndex] == new[newIndex] {
            common += 1
            oldIndex = old.index(after: oldIndex)
            newIndex = new.index(after: newIndex)
        }
        for _ in 0..<(old.count - common) { Typer.postKey(51, flags: [], pause: 1_500) }
        var run: [UInt16] = []
        func flush() {
            guard !run.isEmpty else { return }
            Typer.postUnicode(run)
            run.removeAll()
        }
        for ch in new[newIndex...] {
            if ch.isNewline {
                flush()
                Typer.postKey(36, flags: softReturns ? .maskShift : [], pause: 3_000)
                continue
            }
            let units = Array(String(ch).utf16)
            if run.count + units.count > 20 { flush() }
            run.append(contentsOf: units)
        }
        flush()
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
        usleep(2_500) // a short beat so apps keep up and nothing is dropped
    }

    private static func postKey(_ key: CGKeyCode, flags: CGEventFlags, pause: useconds_t) {
        let source = CGEventSource(stateID: .hidSystemState)
        for down in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down) else { continue }
            event.flags = flags
            event.post(tap: .cghidEventTap)
        }
        usleep(pause)
    }
}
