import AppKit
import HelperCore

/// Finds and tracks the running game.
enum Game {
    /// Current Diablo III builds ship without a bundle identifier, so the
    /// executable name is checked too. The launcher has a different name.
    static func matches(_ app: NSRunningApplication) -> Bool {
        app.bundleIdentifier == "com.blizzard.diablo3"
            || app.executableURL?.lastPathComponent == "Diablo III"
    }
}

/// Posts synthetic input to the game.
///
/// `@unchecked Sendable`: `pid` and `clickGuard` are guarded by `lock`, the
/// window cache is touched only on the engine's queue.
final class EventSink: InputSink, @unchecked Sendable {
    /// Tags our own events so the monitor never mistakes them for real input.
    static let eventTag: Int64 = 0x4433_4E4D

    private let lock = NSLock()
    private var pid: pid_t?
    private var clickGuard = ClickGuardConfig()
    private var windowCache: (pid: pid_t, frame: CGRect?, expires: ContinuousClock.Instant)?

    func setGame(pid: pid_t?) { lock.withLock { self.pid = pid } }
    func setClickGuard(_ config: ClickGuardConfig) { lock.withLock { clickGuard = config } }

    func shouldPress(_ key: InputKey) -> Bool {
        let (pid, clickGuard) = lock.withLock { (self.pid, self.clickGuard) }
        guard let pid else { return false }
        guard key.isMouse, let window = windowFrame(of: pid) else { return true }
        let point = Self.cursorLocation
        // Outside the window the click would land in another app.
        guard window.contains(point) else { return false }
        return !clickGuard.isEnabled
            || !ClickGuard.isInterface(point, window: window, resolution: clickGuard.resolution)
    }

    func send(_ key: InputKey, isDown: Bool) {
        switch key {
        case .key(let code):
            guard let pid = lock.withLock({ pid }),
                let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: isDown)
            else { return }
            // A held ⌘ must not turn a repeated Q into ⌘Q.
            event.flags = []
            event.setIntegerValueField(.eventSourceUserData, value: Self.eventTag)
            event.postToPid(pid)
        case .mouse(let number):
            let type: CGEventType =
                switch number {
                case 0: isDown ? .leftMouseDown : .leftMouseUp
                case 1: isDown ? .rightMouseDown : .rightMouseUp
                default: isDown ? .otherMouseDown : .otherMouseUp
                }
            guard let button = CGMouseButton(rawValue: UInt32(min(number, 2))),
                let event = CGEvent(
                    mouseEventSource: nil, mouseType: type, mouseCursorPosition: Self.cursorLocation,
                    mouseButton: button)
            else { return }
            event.setIntegerValueField(.mouseEventButtonNumber, value: Int64(number))
            event.setIntegerValueField(.mouseEventClickState, value: 1)
            event.setIntegerValueField(.eventSourceUserData, value: Self.eventTag)
            event.post(tap: .cghidEventTap)
        }
    }

    private static var cursorLocation: CGPoint { CGEvent(source: nil)?.location ?? .zero }

    /// The largest on-screen window of the game, looked up at most twice a second.
    private func windowFrame(of pid: pid_t) -> CGRect? {
        let now = ContinuousClock.now
        if let cache = windowCache, cache.pid == pid, cache.expires > now { return cache.frame }
        let windows =
            CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] ?? []
        let frame =
            windows
            .filter { $0[kCGWindowOwnerPID as String] as? pid_t == pid }
            .compactMap { info -> CGRect? in
                guard let bounds = info[kCGWindowBounds as String] as? NSDictionary else { return nil }
                return CGRect(dictionaryRepresentation: bounds)
            }
            .max { $0.width * $0.height < $1.width * $1.height }
        windowCache = (pid, frame, now + .milliseconds(500))
        return frame
    }
}
