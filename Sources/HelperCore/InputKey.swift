/// A physical key or mouse button.
///
/// Keys are identified by their hardware position (virtual key code), so the
/// active input source (Korean, English, ...) makes no difference.
public enum InputKey: Hashable, Sendable {
    case key(UInt16)
    /// 0 = left, 1 = right, 2 = middle, 3... = side buttons.
    case mouse(Int)

    public static let mouseLeft = InputKey.mouse(0)
    public static let mouseRight = InputKey.mouse(1)

    public var isMouse: Bool {
        if case .mouse = self { return true }
        return false
    }

    static let chatToggles: Set<InputKey> = [.key(0x24), .key(0x4C)]  // Return, Num Enter
    static let escape = InputKey.key(0x35)

    /// Whether pressing it may be part of typing a message. Mouse buttons and
    /// function keys never are.
    var isUsedForTyping: Bool {
        guard case .key(let code) = self else { return false }
        return !(Self.keyNames[code] ?? "").hasPrefix("F") || code == 0x03 || code == 0x75
    }

    public var displayName: String {
        switch self {
        case .key(let code):
            return Self.keyNames[code] ?? "Key \(code)"
        case .mouse(0): return "Mouse Left"
        case .mouse(1): return "Mouse Right"
        case .mouse(2): return "Mouse Middle"
        case .mouse(let number): return "Mouse \(number + 1)"
        }
    }

    /// A dictionary rather than parallel arrays: a code can never be paired
    /// with the wrong name, and unknown codes simply miss.
    static let keyNames: [UInt16: String] = [
        0x00: "A", 0x01: "S", 0x02: "D", 0x03: "F", 0x04: "H", 0x05: "G", 0x06: "Z", 0x07: "X",
        0x08: "C", 0x09: "V", 0x0A: "§", 0x0B: "B", 0x0C: "Q", 0x0D: "W", 0x0E: "E", 0x0F: "R",
        0x10: "Y", 0x11: "T", 0x12: "1", 0x13: "2", 0x14: "3", 0x15: "4", 0x16: "6", 0x17: "5",
        0x18: "=", 0x19: "9", 0x1A: "7", 0x1B: "-", 0x1C: "8", 0x1D: "0", 0x1E: "]", 0x1F: "O",
        0x20: "U", 0x21: "[", 0x22: "I", 0x23: "P", 0x24: "Return", 0x25: "L", 0x26: "J", 0x27: "'",
        0x28: "K", 0x29: ";", 0x2A: "\\", 0x2B: ",", 0x2C: "/", 0x2D: "N", 0x2E: "M", 0x2F: ".",
        0x30: "Tab", 0x31: "Space", 0x32: "`", 0x33: "Delete", 0x35: "Esc",
        0x36: "Right ⌘", 0x37: "Left ⌘", 0x38: "Left ⇧", 0x39: "Caps Lock", 0x3A: "Left ⌥",
        0x3B: "Left ⌃", 0x3C: "Right ⇧", 0x3D: "Right ⌥", 0x3E: "Right ⌃", 0x3F: "fn",
        0x40: "F17", 0x41: "Num .", 0x43: "Num *", 0x45: "Num +", 0x47: "Num Clear",
        0x48: "Volume Up", 0x49: "Volume Down", 0x4A: "Mute", 0x4B: "Num /", 0x4C: "Num Enter",
        0x4E: "Num -", 0x4F: "F18", 0x50: "F19", 0x51: "Num =", 0x52: "Num 0", 0x53: "Num 1",
        0x54: "Num 2", 0x55: "Num 3", 0x56: "Num 4", 0x57: "Num 5", 0x58: "Num 6", 0x59: "Num 7",
        0x5A: "F20", 0x5B: "Num 8", 0x5C: "Num 9", 0x5D: "¥", 0x5E: "_", 0x5F: "Num ,",
        0x60: "F5", 0x61: "F6", 0x62: "F7", 0x63: "F3", 0x64: "F8", 0x65: "F9", 0x66: "英数",
        0x67: "F11", 0x68: "かな", 0x69: "F13", 0x6A: "F16", 0x6B: "F14", 0x6D: "F10", 0x6F: "F12",
        0x71: "F15", 0x72: "Help", 0x73: "Home", 0x74: "Page Up", 0x75: "Forward Delete",
        0x76: "F4", 0x77: "End", 0x78: "F2", 0x79: "Page Down", 0x7A: "F1",
        0x7B: "←", 0x7C: "→", 0x7D: "↓", 0x7E: "↑",
    ]
}

/// Stored as "key:18" or "mouse:1" so settings files stay readable.
extension InputKey: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        if parts.count == 2, parts[0] == "key", let code = UInt16(parts[1]), code <= 0x7F {
            self = .key(code)
        } else if parts.count == 2, parts[0] == "mouse", let number = Int(parts[1]), (0..<32).contains(number) {
            self = .mouse(number)
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown key '\(text)'")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .key(let code): try container.encode("key:\(code)")
        case .mouse(let number): try container.encode("mouse:\(number)")
        }
    }
}
