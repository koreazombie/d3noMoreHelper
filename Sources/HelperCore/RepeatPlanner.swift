/// One independently timed repeat.
public enum RepeatSlot: Hashable, Sendable {
    case skill(Int)
    case leftClick
    case rightClick
    case single(Int)

    var isSkill: Bool {
        if case .skill = self { return true }
        return false
    }
}

public struct RepeatAction: Equatable, Sendable {
    public var key: InputKey
    public var intervalMs: Int
}

/// Pure rules for what should be repeating right now.
public enum RepeatPlanner {
    public static func plan(
        config: HelperConfig, isRunning: Bool, isGameActive: Bool, heldKeys: Set<InputKey>
    ) -> [RepeatSlot: RepeatAction] {
        guard isGameActive else { return [:] }
        var plan: [RepeatSlot: RepeatAction] = [:]

        func add(_ slot: RepeatSlot, _ key: InputKey?, _ intervalMs: Int) {
            let interval = HelperConfig.clampInterval(intervalMs)
            if let key, interval > 0 { plan[slot] = RepeatAction(key: key, intervalMs: interval) }
        }
        func addHold(_ slot: RepeatSlot, _ hold: HoldRepeat) {
            if let trigger = hold.trigger, heldKeys.contains(trigger) { add(slot, hold.key, hold.intervalMs) }
        }

        if isRunning {
            let isPaused = config.pauseKeys.contains { $0.map(heldKeys.contains) ?? false }
            for (index, skill) in config.activeSkills.enumerated() where !(isPaused && skill.pausable) {
                add(.skill(index), skill.key, skill.intervalMs)
            }
        }
        // Hold repeats work even while the helper is stopped.
        addHold(.leftClick, config.leftClick)
        addHold(.rightClick, config.rightClick)
        for (index, single) in config.singleRepeats.enumerated() { addHold(.single(index), single) }
        return plan
    }
}
