import Foundation

/// Delivers synthetic input. Called only on the engine's queue.
public protocol InputSink: AnyObject, Sendable {
    /// Asked right before each press, e.g. to refuse clicks on the game interface.
    func shouldPress(_ key: InputKey) -> Bool
    func send(_ key: InputKey, isDown: Bool)
}

/// Why every repeat is on hold although the helper is on.
public enum Suspension: Sendable {
    case chat
    case portal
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
    private let onSuspensionChange: @Sendable (Suspension?) -> Void

    private var config = HelperConfig()
    private var isRunning = false
    private var isGameActive = false
    /// A guess from the keys alone: the game does not tell anyone that its chat
    /// is open or that a portal is being cast.
    private var isChatOpen = false
    private var isPortalPaused = false
    private var portalEnd: DispatchWorkItem?
    private var heldKeys: Set<InputKey> = []
    private var timers: [RepeatSlot: Running] = [:]
    private var lastFired: [RepeatSlot: (action: RepeatAction, time: DispatchTime)] = [:]
    private var pressed: [InputKey: Int] = [:]

    /// Both callbacks are called on a private queue.
    public init(
        sink: any InputSink, onRunningChange: @escaping @Sendable (Bool) -> Void,
        onSuspensionChange: @escaping @Sendable (Suspension?) -> Void = { _ in }
    ) {
        self.sink = sink
        self.onRunningChange = onRunningChange
        self.onSuspensionChange = onSuspensionChange
    }

    // MARK: Inputs

    public func update(config: HelperConfig) {
        queue.async { [self] in
            self.config = config.normalized()
            if !config.pausesInChat { suspend(chat: false) }
            if !config.portalPause.isEnabled { suspend(portal: false) }
            reconcile()
        }
    }

    public func setRunning(_ running: Bool) {
        queue.async { [self] in
            suspend(chat: false, portal: false)
            changeRunning(to: running)
        }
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
                if key == config.toggleKey { return toggle(with: key) }
                followChat(key)
                followPortal(key)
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
            suspend(chat: false, portal: false)
            changeRunning(to: false)
            for key in pressed.keys { sink.send(key, isDown: false) }
            pressed.removeAll()
        }
    }

    // MARK: Chat and town portal

    /// Chat comes first: closing it must bring a portal pause back, not end it.
    private var suspension: Suspension? { isChatOpen ? .chat : isPortalPaused ? .portal : nil }

    /// Return opens the chat and sends the message; Esc closes it.
    private func followChat(_ key: InputKey) {
        guard config.pausesInChat, !config.controlKeys.contains(key) else { return }
        if InputKey.chatToggles.contains(key) {
            suspend(chat: !isChatOpen)
        } else if key == .escape {
            suspend(chat: false)
        }
    }

    private func followPortal(_ key: InputKey) {
        let portal = config.portalPause
        guard key == portal.key, portal.isEnabled, !isChatOpen else { return }
        if portal.waitsForStartKey {
            // While stopped, the start key is not expected, so nothing may wait for it.
            if isRunning { suspend(portal: true) }
            return
        }
        suspend(portal: true)
        let end = DispatchWorkItem { [weak self] in
            self?.suspend(portal: false)
            self?.reconcile()
        }
        portalEnd = end
        queue.asyncAfter(deadline: .now() + .milliseconds(portal.durationMs), execute: end)
    }

    private func toggle(with key: InputKey) {
        // The letter belongs to the message.
        if isChatOpen, key.isUsedForTyping { return }
        // During a pause the start key always gets the repeats going again. It is
        // also the way out when Return meant something other than chat.
        let resumes = suspension != nil
        suspend(chat: false, portal: false)
        changeRunning(to: resumes || !isRunning)
    }

    /// Changes the given reasons to pause and leaves the others alone.
    private func suspend(chat: Bool? = nil, portal: Bool? = nil) {
        let before = suspension
        if let chat { isChatOpen = chat }
        if let portal {
            portalEnd?.cancel()
            portalEnd = nil
            isPortalPaused = portal
        }
        if suspension != before { onSuspensionChange(suspension) }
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
            config: config, isRunning: isRunning, isGameActive: isGameActive && suspension == nil,
            heldKeys: heldKeys)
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
