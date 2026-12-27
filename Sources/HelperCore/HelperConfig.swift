import Foundation

/// A skill repeated while the helper is running.
public struct SkillKey: Codable, Equatable, Sendable {
    public var key: InputKey?
    /// 0 turns the skill off.
    public var intervalMs = 0
    /// Whether holding a pause key stops this skill.
    public var pausable = true

    public init(key: InputKey? = nil, intervalMs: Int = 0, pausable: Bool = true) {
        self.key = key
        self.intervalMs = intervalMs
        self.pausable = pausable
    }
}

/// Repeats `key` while `trigger` is held down.
public struct HoldRepeat: Codable, Equatable, Sendable {
    public var trigger: InputKey?
    public var key: InputKey?
    public var intervalMs = 0

    public init(trigger: InputKey? = nil, key: InputKey? = nil, intervalMs: Int = 0) {
        self.trigger = trigger
        self.key = key
        self.intervalMs = intervalMs
    }
}

/// Suspends every repeat after `key`, because a skill or click would cancel the
/// town portal.
public struct PortalPause: Codable, Equatable, Sendable {
    public var key: InputKey? = .key(0x11)  // T, the game's default
    /// Whether the pause lasts, in town too, until the start key is pressed.
    public var waitsForStartKey = true
    /// The length of the pause otherwise. 0 turns it off.
    public var durationMs = 7_000

    public init() {}

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        key = try values.decodeIfPresent(InputKey.self, forKey: .key)
        durationMs = try values.decode(Int.self, forKey: .durationMs)
        // Missing in settings saved by early 0.2.0 builds.
        waitsForStartKey = try values.decodeIfPresent(Bool.self, forKey: .waitsForStartKey) ?? true
    }

    public var isEnabled: Bool { key != nil && (waitsForStartKey || durationMs > 0) }
}

public struct ClickGuardConfig: Codable, Equatable, Sendable {
    public var isEnabled = false
    public var resolution = GameResolution.automatic

    public init(isEnabled: Bool = false, resolution: GameResolution = .automatic) {
        self.isEnabled = isEnabled
        self.resolution = resolution
    }
}

public struct HelperConfig: Codable, Equatable, Sendable {
    public static let currentVersion = 1
    public static let setupCount = 4
    public static let skillCount = 6
    public static let singleRepeatCount = 3
    public static let pauseKeyCount = 3
    public static let minimumIntervalMs = 10
    public static let maximumIntervalMs = 3_600_000

    /// The game's default skill bar: 1 to 4, left click and right click. All off.
    public static let defaultSkills = [
        InputKey.key(0x12), .key(0x13), .key(0x14), .key(0x15), .mouseLeft, .mouseRight,
    ].map { SkillKey(key: $0) }

    public var version = Self.currentVersion
    public var toggleKey: InputKey?
    public var leftClick = HoldRepeat(key: .mouseLeft)
    public var rightClick = HoldRepeat(key: .mouseRight)
    public var selectedSetup = 0
    public var setups = Array(repeating: defaultSkills, count: setupCount)
    public var singleRepeats = Array(repeating: HoldRepeat(), count: singleRepeatCount)
    public var pauseKeys = [InputKey?](repeating: nil, count: pauseKeyCount)
    public var clickGuard = ClickGuardConfig()
    /// Whether opening the game's chat suspends every repeat.
    public var pausesInChat = true
    public var portalPause = PortalPause()

    public init() {}

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        version = try values.decode(Int.self, forKey: .version)
        toggleKey = try values.decodeIfPresent(InputKey.self, forKey: .toggleKey)
        leftClick = try values.decode(HoldRepeat.self, forKey: .leftClick)
        rightClick = try values.decode(HoldRepeat.self, forKey: .rightClick)
        selectedSetup = try values.decode(Int.self, forKey: .selectedSetup)
        setups = try values.decode([[SkillKey]].self, forKey: .setups)
        singleRepeats = try values.decode([HoldRepeat].self, forKey: .singleRepeats)
        pauseKeys = try values.decode([InputKey?].self, forKey: .pauseKeys)
        clickGuard = try values.decode(ClickGuardConfig.self, forKey: .clickGuard)
        // Missing in settings saved by 0.1.0.
        pausesInChat = try values.decodeIfPresent(Bool.self, forKey: .pausesInChat) ?? true
        portalPause = try values.decodeIfPresent(PortalPause.self, forKey: .portalPause) ?? PortalPause()
    }

    public var activeSkills: [SkillKey] { setups[selectedSetup] }
    /// Whether starting would repeat anything at all.
    public var hasActiveSkill: Bool { activeSkills.contains { $0.key != nil && $0.intervalMs > 0 } }

    // MARK: Files

    public enum FileError: Error, Equatable {
        case newerVersion(Int)
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    public static func decoded(from data: Data) throws -> HelperConfig {
        let config = try JSONDecoder().decode(HelperConfig.self, from: data)
        guard config.version <= currentVersion else { throw FileError.newerVersion(config.version) }
        return config.normalized()
    }

    /// Files can be edited by hand, so force every size and range the rest of
    /// the app relies on.
    public func normalized() -> HelperConfig {
        func fit<T>(_ items: [T], _ count: Int, _ filler: T) -> [T] {
            Array(items.prefix(count)) + Array(repeating: filler, count: max(0, count - items.count))
        }
        var result = self
        result.setups = fit(setups, Self.setupCount, []).map { skills in
            fit(skills, Self.skillCount, SkillKey()).map {
                SkillKey(key: $0.key, intervalMs: Self.clampInterval($0.intervalMs), pausable: $0.pausable)
            }
        }
        result.singleRepeats = fit(singleRepeats, Self.singleRepeatCount, HoldRepeat()).map {
            HoldRepeat(trigger: $0.trigger, key: $0.key, intervalMs: Self.clampInterval($0.intervalMs))
        }
        result.pauseKeys = fit(pauseKeys, Self.pauseKeyCount, nil)
        result.selectedSetup = min(max(selectedSetup, 0), Self.setupCount - 1)
        result.portalPause.durationMs = min(max(portalPause.durationMs, 0), Self.maximumIntervalMs)
        result.leftClick.key = .mouseLeft
        result.rightClick.key = .mouseRight
        result.leftClick.intervalMs = Self.clampInterval(leftClick.intervalMs)
        result.rightClick.intervalMs = Self.clampInterval(rightClick.intervalMs)
        return result
    }

    /// 0 stays 0 (off); anything else lands in the supported range.
    public static func clampInterval(_ value: Int) -> Int {
        value <= 0 ? 0 : min(max(value, minimumIntervalMs), maximumIntervalMs)
    }

    /// The interval in a field that is still being typed in. The minimum is not
    /// applied here, or typing the 5 of 500 would turn it into 10; `normalized()`
    /// applies it before anything repeats.
    public static func typedInterval(_ text: String) -> Int {
        let digits = text.filter { $0.isASCII && $0.isNumber }
        return digits.isEmpty ? 0 : min(Int(digits) ?? .max, maximumIntervalMs)
    }

    /// Keys that already control the helper and so never count as chat keys.
    var controlKeys: Set<InputKey> {
        Set(
            ([toggleKey, leftClick.trigger, rightClick.trigger] + singleRepeats.map(\.trigger) + pauseKeys)
                .compactMap { $0 })
    }

    // MARK: Conflicts

    /// Keys that would do two jobs at once: a control key that is also another
    /// kind of control key, or that is also a repeated skill.
    ///
    /// Sharing one trigger between single repeats is allowed on purpose: it
    /// repeats several keys together.
    public var conflictingKeys: Set<InputKey> {
        var roles: [InputKey: Set<String>] = [:]
        func add(_ key: InputKey?, _ role: String) {
            if let key { roles[key, default: []].insert(role) }
        }
        add(toggleKey, "toggle")
        add(leftClick.trigger, "leftClick")
        add(rightClick.trigger, "rightClick")
        singleRepeats.forEach { add($0.trigger, "single") }
        pauseKeys.forEach { add($0, "pause") }
        if portalPause.isEnabled { add(portalPause.key, "portal") }
        activeSkills.filter { $0.intervalMs > 0 }.forEach { add($0.key, "skill") }
        return Set(roles.filter { $0.value.count > 1 }.keys)
    }
}
