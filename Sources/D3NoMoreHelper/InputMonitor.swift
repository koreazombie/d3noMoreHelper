import AppKit
import HelperCore

/// Watches real key and button changes in other apps. It only listens: events
/// reach the game untouched, and nothing is stored or logged.
@MainActor
final class InputMonitor {
    private var monitor: Any?
    var isActive: Bool { monitor != nil }

    func start(_ handler: @escaping @Sendable (InputKey, Bool) -> Void) {
        guard monitor == nil else { return }
        let mask: NSEvent.EventTypeMask = [
            .keyDown, .keyUp, .flagsChanged,
            .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp, .otherMouseDown, .otherMouseUp,
        ]
        monitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { event in
            if event.cgEvent?.getIntegerValueField(.eventSourceUserData) == EventSink.eventTag { return }
            for change in Self.changes(in: event) { handler(change.key, change.isDown) }
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    nonisolated static func changes(in event: NSEvent) -> [(key: InputKey, isDown: Bool)] {
        switch event.type {
        case .keyDown:
            // ⌘ shortcuts such as ⌘Tab belong to the system.
            if event.isARepeat || event.modifierFlags.contains(.command) { return [] }
            return [(.key(event.keyCode), true)]
        case .keyUp: return [(.key(event.keyCode), false)]
        case .flagsChanged:
            let key = InputKey.key(event.keyCode)
            // Caps Lock reports a state change, not press and release.
            if event.keyCode == 0x39 { return [(key, true), (key, false)] }
            guard let mask = modifierMasks[event.keyCode] else { return [] }
            return [(key, event.modifierFlags.rawValue & mask != 0)]
        case .leftMouseDown, .rightMouseDown, .otherMouseDown: return [(.mouse(event.buttonNumber), true)]
        case .leftMouseUp, .rightMouseUp, .otherMouseUp: return [(.mouse(event.buttonNumber), false)]
        default: return []
        }
    }

    /// Side-specific flag bits (IOLLEvent.h), which tell a press from a
    /// release even while the same modifier on the other side is held.
    nonisolated private static let modifierMasks: [UInt16: UInt] = [
        0x3B: 0x1, 0x38: 0x2, 0x3C: 0x4, 0x37: 0x8, 0x36: 0x10, 0x3A: 0x20, 0x3D: 0x40, 0x3E: 0x2000,
        0x3F: NSEvent.ModifierFlags.function.rawValue,
    ]
}
