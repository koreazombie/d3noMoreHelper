import Foundation

/// Delivers synthetic input. Called only on the engine's queue.
public protocol InputSink: AnyObject, Sendable {
    /// Asked right before each press, e.g. to refuse clicks on the game interface.
    func shouldPress(_ key: InputKey) -> Bool
    func send(_ key: InputKey, isDown: Bool)
}

/// Owns all timers. Every piece of mutable state is touched only on `queue`,
/// so starting, stopping and firing can never race each other.
public final class RepeatEngine: @unchecked Sendable {
    private struct Running {
        let action: RepeatAction
        let timer: any DispatchSourceTimer
    }

    private let queue = DispatchQueue(label: "D3NoMoreHelper.engine", qos: .userInteractive)
    private let sink: any InputSink
    private let onRunningChange: @Sendable (Bool) -> Void

    private var config = HelperConfig()
    private var isRunning = false
    private var isGameActive = false
    private var heldKeys: Set<InputKey> = []
    private var timers: [RepeatSlot: Running] = [:]
    private var lastFired: [RepeatSlot: (action: RepeatAction, time: DispatchTime)] = [:]
    private var pressed: [InputKey: Int] = [:]

    /// `onRunningChange` is called on a private queue.
    public init(sink: any InputSink, onRunningChange: @escaping @Sendable (Bool) -> Void) {
        self.sink = sink
        self.onRunningChange = onRunningChange
    }

    // MARK: Inputs

    public func update(config: HelperConfig) {
        queue.async { [self] in
            self.config = config.normalized()
            reconcile()
        }
    }

    public func setRunning(_ running: Bool) {
        queue.async { [self] in changeRunning(to: running) }
    }

    /// The game came to the front, or left it. Leaving suspends every repeat.
    public func setGameActive(_ active: Bool) {
        queue.async { [self] in
            isGameActive = active
            // Key releases may be missed while another app is in front.
            heldKeys.removeAll()
            reconcile()
        }
    }

    /// A real key or button changed. Auto-repeat and synthetic events must not be passed in.
    public func handle(_ key: InputKey, isDown: Bool) {
        queue.async { [self] in
            guard isGameActive else { return }
            if isDown {
                guard heldKeys.insert(key).inserted else { return }
                if key == config.toggleKey { return changeRunning(to: !isRunning) }
            } else {
                heldKeys.remove(key)
            }
            reconcile()
        }
    }

    /// Stops everything and releases any key that is still down. Blocks until done.
    public func shutDown() {
        queue.sync {
            isGameActive = false
            changeRunning(to: false)
            for key in pressed.keys { sink.send(key, isDown: false) }
            pressed.removeAll()
        }
    }

    // MARK: Timers

    private func changeRunning(to running: Bool) {
        if running != isRunning {
            isRunning = running
            lastFired.removeAll()
            onRunningChange(running)
        }
        reconcile()
    }

    /// Starts and cancels timers until they match the plan.
    private func reconcile() {
        let plan = RepeatPlanner.plan(
            config: config, isRunning: isRunning, isGameActive: isGameActive, heldKeys: heldKeys)
        for (slot, running) in timers where plan[slot] != running.action {
            running.timer.cancel()
            timers[slot] = nil
        }
        for (slot, action) in plan where timers[slot] == nil {
            timers[slot] = Running(action: action, timer: startTimer(slot, action))
        }
    }

    private func startTimer(_ slot: RepeatSlot, _ action: RepeatAction) -> any DispatchSourceTimer {
        let interval = DispatchTimeInterval.milliseconds(action.intervalMs)
        var start = DispatchTime.now()
        // A skill coming back from a pause keeps its rhythm instead of firing early.
        if slot.isSkill, let last = lastFired[slot], last.action == action {
            start = max(start, last.time + interval)
        }
        let timer = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
        timer.schedule(deadline: start, repeating: interval, leeway: .milliseconds(1))
        timer.setEventHandler { [weak self] in
            self?.lastFired[slot] = (action, .now())
            self?.press(action)
        }
        timer.resume()
        return timer
    }

    private func press(_ action: RepeatAction) {
        let key = action.key
        guard sink.shouldPress(key) else { return }
        pressed[key, default: 0] += 1
        sink.send(key, isDown: true)
        // Games poll input per frame, so hold briefly instead of releasing at once.
        queue.asyncAfter(deadline: .now() + .milliseconds(min(15, action.intervalMs / 2))) { [self] in
            guard let count = pressed[key] else { return }  // already released by shutDown
            pressed[key] = count > 1 ? count - 1 : nil
            sink.send(key, isDown: false)
        }
    }
}
