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

    public var version = Self.currentVersion
    public var toggleKey: InputKey?
    public var leftClick = HoldRepeat(key: .mouseLeft)
    public var rightClick = HoldRepeat(key: .mouseRight)
    public var selectedSetup = 0
    public var setups = Array(repeating: Array(repeating: SkillKey(), count: skillCount), count: setupCount)
    public var singleRepeats = Array(repeating: HoldRepeat(), count: singleRepeatCount)
    public var pauseKeys = [InputKey?](repeating: nil, count: pauseKeyCount)
    public var clickGuard = ClickGuardConfig()

    public init() {}

    public var activeSkills: [SkillKey] { setups[selectedSetup] }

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
        activeSkills.filter { $0.intervalMs > 0 }.forEach { add($0.key, "skill") }
        return Set(roles.filter { $0.value.count > 1 }.keys)
    }
}
