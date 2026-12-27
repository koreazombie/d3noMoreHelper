import CoreGraphics
import Foundation
import Testing

@testable import HelperCore

private let one = InputKey.key(0x12)
private let two = InputKey.key(0x13)
private let toggle = InputKey.key(0x32)
private let shift = InputKey.key(0x38)

private func sampleConfig() -> HelperConfig {
    var config = HelperConfig()
    config.toggleKey = toggle
    config.setups[0][0] = SkillKey(key: one, intervalMs: 20)
    config.setups[0][1] = SkillKey(key: two, intervalMs: 20, pausable: false)
    config.pauseKeys[1] = shift
    return config
}

@Suite struct KeyTests {
    @Test func letterOAndDigitZeroAreDistinct() {
        #expect(InputKey.key(0x1F).displayName == "O")
        #expect(InputKey.key(0x1D).displayName == "0")
    }

    @Test func onlyMouseAndFunctionKeysAreNotTyping() {
        for key in [InputKey.mouse(2), .key(0x7A), .key(0x5A)] { #expect(!key.isUsedForTyping) }  // F1, F20
        for key in [InputKey.key(0x03), .key(0x75), toggle, shift, one, .key(0x7F)] {  // F, Forward Delete, ...
            #expect(key.isUsedForTyping)
        }
    }

    @Test func namesAreUnique() {
        #expect(Set(InputKey.keyNames.values).count == InputKey.keyNames.count)
    }

    @Test func everyCodeHasSomeName() {
        for code in UInt16.min...UInt16.max { #expect(!InputKey.key(code).displayName.isEmpty) }
    }
}

@Suite struct ConfigTests {
    @Test func roundTrips() throws {
        var config = sampleConfig()
        config.setups[2][5] = SkillKey(key: .mouseRight, intervalMs: 30)
        config.clickGuard = ClickGuardConfig(isEnabled: true, resolution: .r2560x1440)
        #expect(try HelperConfig.decoded(from: config.encoded()) == config)
    }

    @Test func readsSettingsSavedBeforeChatPause() throws {
        var config = sampleConfig()
        config.pausesInChat = false
        #expect(try HelperConfig.decoded(from: config.encoded()).pausesInChat == false)
        var old = try #require(JSONSerialization.jsonObject(with: config.encoded()) as? [String: Any])
        old["pausesInChat"] = nil
        old["portalPause"] = nil
        config.pausesInChat = true
        #expect(try HelperConfig.decoded(from: JSONSerialization.data(withJSONObject: old)) == config)
    }

    @Test func readsPortalSettingsSavedBeforeWaitingForTheStartKey() throws {
        var config = sampleConfig()
        config.portalPause.durationMs = 1_234
        config.portalPause.waitsForStartKey = false
        #expect(try HelperConfig.decoded(from: config.encoded()) == config)
        var old = try #require(JSONSerialization.jsonObject(with: config.encoded()) as? [String: Any])
        var portal = try #require(old["portalPause"] as? [String: Any])
        portal["waitsForStartKey"] = nil
        old["portalPause"] = portal
        config.portalPause.waitsForStartKey = true
        #expect(try HelperConfig.decoded(from: JSONSerialization.data(withJSONObject: old)) == config)
    }

    @Test func startsWithTheGamesDefaultSkillKeysTurnedOff() {
        for setup in HelperConfig().setups {
            #expect(setup.map { $0.key?.displayName } == ["1", "2", "3", "4", "Mouse Left", "Mouse Right"])
            #expect(setup.allSatisfy { $0.intervalMs == 0 })
        }
        #expect(HelperConfig().conflictingKeys.isEmpty)
    }

    @Test func readsTypedIntervals() {
        #expect(HelperConfig.typedInterval("") == 0)
        #expect(HelperConfig.typedInterval("0") == 0)
        #expect(HelperConfig.typedInterval("5") == 5)
        #expect(HelperConfig.typedInterval("01,000") == 1000)
        #expect(HelperConfig.typedInterval("-250 ms") == 250)
        #expect(HelperConfig.typedInterval(String(repeating: "9", count: 40)) == HelperConfig.maximumIntervalMs)
    }

    @Test func knowsWhetherAnySkillWouldRepeat() {
        var config = HelperConfig()
        #expect(!config.hasActiveSkill)
        config.setups[1][0].intervalMs = 500
        #expect(!config.hasActiveSkill)
        config.selectedSetup = 1
        #expect(config.hasActiveSkill)
        config.setups[1][0].key = nil
        #expect(!config.hasActiveSkill)
    }

    @Test func repairsHandEditedSizesAndRanges() {
        var config = HelperConfig()
        config.setups = [[SkillKey(key: one, intervalMs: 3)]]
        config.singleRepeats = []
        config.pauseKeys = Array(repeating: shift, count: 9)
        config.selectedSetup = 99
        config.leftClick.key = one
        let fixed = config.normalized()
        #expect(fixed.setups.count == 4 && fixed.setups.allSatisfy { $0.count == 6 })
        #expect(fixed.setups[0][0].intervalMs == 10)
        #expect(fixed.singleRepeats.count == 3 && fixed.pauseKeys.count == 3)
        #expect(fixed.selectedSetup == 3)
        #expect(fixed.leftClick.key == .mouseLeft)
    }

    @Test func rejectsBadFiles() throws {
        #expect(throws: (any Error).self) { try HelperConfig.decoded(from: Data("{}".utf8)) }
        var future = HelperConfig()
        future.version = 2
        let data = try future.encoded()
        #expect(throws: HelperConfig.FileError.newerVersion(2)) { try HelperConfig.decoded(from: data) }
        #expect(throws: (any Error).self) {
            try JSONDecoder().decode([InputKey].self, from: Data(#"["key:99999"]"#.utf8))
        }
    }

    @Test func findsConflicts() {
        var config = sampleConfig()
        #expect(config.conflictingKeys.isEmpty)
        config.singleRepeats[0].trigger = two
        config.singleRepeats[1].trigger = two
        #expect(config.conflictingKeys == [two])
        config.setups[0][1].intervalMs = 0
        #expect(config.conflictingKeys.isEmpty)
    }
}

@Suite struct PlannerTests {
    private func slots(running: Bool = true, active: Bool = true, held: Set<InputKey> = []) -> Set<RepeatSlot> {
        var config = sampleConfig()
        config.rightClick = HoldRepeat(trigger: .key(0x05), key: .mouseRight, intervalMs: 50)
        config.singleRepeats[0] = HoldRepeat(trigger: .key(0x07), key: one, intervalMs: 50)
        return Set(
            RepeatPlanner.plan(config: config, isRunning: running, isGameActive: active, heldKeys: held).keys)
    }

    @Test func skillsNeedRunning() {
        #expect(slots() == [.skill(0), .skill(1)])
        #expect(slots(running: false).isEmpty)
    }

    @Test func nothingRunsOutsideTheGame() {
        #expect(slots(active: false, held: [.key(0x05), .key(0x07)]).isEmpty)
    }

    @Test func pauseStopsOnlyCheckedSkills() {
        #expect(slots(held: [shift]) == [.skill(1)])
    }

    @Test func holdRepeatsWorkWhileStopped() {
        #expect(slots(running: false, held: [.key(0x05), .key(0x07)]) == [.rightClick, .single(0)])
    }
}

@Suite struct ClickGuardTests {
    private let window = CGRect(x: 100, y: 50, width: 1920, height: 1080)

    private func hit(_ x: CGFloat, _ y: CGFloat, _ window: CGRect, _ resolution: GameResolution = .automatic) -> Bool {
        ClickGuard.isInterface(CGPoint(x: x, y: y), window: window, resolution: resolution)
    }

    @Test func blocksInterfaceOnly() {
        #expect(hit(100 + 960, 50 + 1040, window))
        #expect(hit(100 + 1850, 50 + 100, window))
        #expect(!hit(100 + 960, 50 + 540, window))
        #expect(!hit(0, 0, window))
    }

    @Test func scalesWithTheWindow() {
        let small = CGRect(x: 0, y: 0, width: 960, height: 540)
        #expect(hit(480, 520, small))
        #expect(!hit(480, 270, small))
    }

    @Test func presetIgnoresLetterbox() {
        // 16:9 picture on a 16:10 screen: 60 px bars at top and bottom.
        let screen = CGRect(x: 0, y: 0, width: 1920, height: 1200)
        #expect(ClickGuard.pictureFrame(in: screen, resolution: .r1920x1080).minY == 60)
        #expect(!hit(960, 1190, screen, .r1920x1080))
        #expect(hit(960, 1100, screen, .r1920x1080))
    }
}

private final class RecordingSink: InputSink, @unchecked Sendable {
    private let lock = NSLock()
    private var events: [(key: InputKey, isDown: Bool)] = []
    let allowed: Bool
    init(allowed: Bool = true) { self.allowed = allowed }

    func shouldPress(_ key: InputKey) -> Bool { allowed }
    func send(_ key: InputKey, isDown: Bool) { lock.withLock { events.append((key, isDown)) } }
    func count(_ key: InputKey, down: Bool = true) -> Int {
        lock.withLock { events.count { $0.key == key && $0.isDown == down } }
    }
}

@Suite(.serialized) struct EngineTests {
    private func wait(_ ms: Int) async throws { try await Task.sleep(for: .milliseconds(ms)) }

    @Test func toggleStartsAndStops() async throws {
        let sink = RecordingSink()
        let engine = RepeatEngine(sink: sink) { _ in }
        engine.update(config: sampleConfig())
        engine.handle(toggle, isDown: true)  // ignored: the game is not in front
        try await wait(60)
        #expect(sink.count(one) == 0)

        engine.setGameActive(true)
        engine.handle(toggle, isDown: true)
        engine.handle(toggle, isDown: false)
        try await wait(200)
        #expect(sink.count(one) >= 3)

        engine.handle(toggle, isDown: true)
        try await wait(60)
        let stopped = sink.count(one)
        try await wait(100)
        #expect(sink.count(one) == stopped)
        #expect(sink.count(one, down: false) == stopped)
    }

    @Test func leavingTheGameSuspends() async throws {
        let sink = RecordingSink()
        let engine = RepeatEngine(sink: sink) { _ in }
        engine.update(config: sampleConfig())
        engine.setGameActive(true)
        engine.setRunning(true)
        try await wait(60)
        engine.setGameActive(false)
        try await wait(40)
        let suspended = sink.count(one)
        #expect(suspended > 0)
        try await wait(80)
        #expect(sink.count(one) == suspended)
        engine.setGameActive(true)
        try await wait(80)
        #expect(sink.count(one) > suspended)
        engine.shutDown()
    }

    @Test func pauseKeepsLongIntervals() async throws {
        let sink = RecordingSink()
        let engine = RepeatEngine(sink: sink) { _ in }
        var config = sampleConfig()
        config.setups[0][0].intervalMs = 5_000
        engine.update(config: config)
        engine.setGameActive(true)
        engine.setRunning(true)
        try await wait(40)
        for _ in 0..<3 {
            engine.handle(shift, isDown: true)
            engine.handle(shift, isDown: false)
        }
        try await wait(60)
        #expect(sink.count(one) == 1)
        engine.shutDown()
    }

    /// Presses `keys` one after another and tells whether skills repeat afterwards.
    private func repeats(
        after keys: [InputKey], toggleKey: InputKey = .mouse(2), change: (inout HelperConfig) -> Void = { _ in }
    ) async throws -> Bool {
        let sink = RecordingSink()
        let engine = RepeatEngine(sink: sink) { _ in }
        var config = sampleConfig()
        config.toggleKey = toggleKey
        change(&config)
        engine.update(config: config)
        engine.setGameActive(true)
        engine.setRunning(true)
        for key in keys {
            engine.handle(key, isDown: true)
            engine.handle(key, isDown: false)
        }
        try await wait(40)
        let before = sink.count(one)
        try await wait(100)
        engine.shutDown()
        return sink.count(one) > before
    }

    @Test func chatPausesUntilItCloses() async throws {
        let enter = InputKey.key(0x24), numEnter = InputKey.key(0x4C), esc = InputKey.key(0x35)
        #expect(try await !repeats(after: [enter]))
        #expect(try await !repeats(after: [numEnter, two, two]))
        #expect(try await repeats(after: [enter, two, enter]))
        #expect(try await repeats(after: [enter, two, esc]))
        #expect(try await repeats(after: [esc]))
        #expect(try await !repeats(after: [esc, enter]))
    }

    @Test func chatPauseCanBeTurnedOff() async throws {
        #expect(try await repeats(after: [.key(0x24)]) { $0.pausesInChat = false })
        // Return as a control key is not a chat key.
        #expect(try await repeats(after: [.key(0x24)]) { $0.pauseKeys[0] = .key(0x24) })
    }

    @Test func startKeyDuringChat() async throws {
        let enter = InputKey.key(0x24)
        // A button cannot be part of a message, so it means "go".
        #expect(try await repeats(after: [enter, .mouse(2)]))
        // A letter is typed, and changes nothing once the chat closes.
        #expect(try await !repeats(after: [enter, toggle], toggleKey: toggle))
        #expect(try await repeats(after: [enter, toggle, enter], toggleKey: toggle))
    }

    @Test func portalPausesUntilTheStartKey() async throws {
        let portal = InputKey.key(0x11), enter = InputKey.key(0x24), start = InputKey.mouse(2)
        // The saved time plays no part.
        #expect(try await !repeats(after: [portal]) { $0.portalPause.durationMs = 30 })
        #expect(try await !repeats(after: [portal, portal]) { $0.portalPause.durationMs = 0 })
        #expect(try await repeats(after: [portal, start]))
        #expect(try await !repeats(after: [portal, start, start]))
        // Chatting in town does not end the pause.
        #expect(try await !repeats(after: [portal, enter, enter]))
        #expect(try await repeats(after: [portal, enter, start]))
        // A portal while stopped leaves the start key as it is.
        #expect(try await repeats(after: [start, portal, start]))
    }

    @Test func holdRepeatsStillWorkAfterAPortalWhileStopped() async throws {
        let sink = RecordingSink()
        let engine = RepeatEngine(sink: sink) { _ in }
        var config = sampleConfig()
        config.singleRepeats[0] = HoldRepeat(trigger: .key(0x07), key: two, intervalMs: 20)
        engine.update(config: config)
        engine.setGameActive(true)
        engine.handle(.key(0x11), isDown: true)
        engine.handle(.key(0x11), isDown: false)
        engine.handle(.key(0x07), isDown: true)
        try await wait(80)
        engine.shutDown()
        #expect(sink.count(two) > 0)
    }

    @Test func portalPausesForAWhile() async throws {
        let portal = InputKey.key(0x11), enter = InputKey.key(0x24)
        func repeats(after keys: [InputKey], change: (inout HelperConfig) -> Void = { _ in }) async throws -> Bool {
            try await self.repeats(after: keys) {
                $0.portalPause.waitsForStartKey = false
                change(&$0)
            }
        }
        #expect(try await !repeats(after: [portal]))
        #expect(try await repeats(after: [portal]) { $0.portalPause.durationMs = 30 })
        #expect(try await repeats(after: [portal]) { $0.portalPause.durationMs = 0 })
        #expect(try await repeats(after: [portal]) { $0.portalPause.key = nil })
        // Typed into the chat, it is only a letter.
        #expect(try await repeats(after: [enter, portal, enter]))
        #expect(try await repeats(after: [portal, .mouse(2)]))
        // The end of the portal must not end a chat opened meanwhile.
        #expect(try await !repeats(after: [portal, enter]) { $0.portalPause.durationMs = 30 })
    }

    @Test func pressingPortalAgainStartsOver() async throws {
        let sink = RecordingSink()
        let engine = RepeatEngine(sink: sink) { _ in }
        var config = sampleConfig()
        config.portalPause.waitsForStartKey = false
        config.portalPause.durationMs = 200
        engine.update(config: config)
        engine.setGameActive(true)
        engine.setRunning(true)
        for _ in 0..<2 {
            engine.handle(.key(0x11), isDown: true)
            engine.handle(.key(0x11), isDown: false)
            try await wait(130)
        }
        let paused = sink.count(one)  // 260 ms after the first press
        try await wait(170)
        engine.shutDown()
        #expect(paused <= 1)
        #expect(sink.count(one) > paused)
    }

    @Test func chatAlsoPausesHoldRepeatsAndSurvivesSwitchingApps() async throws {
        let sink = RecordingSink()
        let engine = RepeatEngine(sink: sink) { _ in }
        var config = sampleConfig()
        config.singleRepeats[0] = HoldRepeat(trigger: .key(0x07), key: two, intervalMs: 20)
        engine.update(config: config)
        engine.setGameActive(true)
        engine.handle(.key(0x24), isDown: true)
        engine.handle(.key(0x24), isDown: false)
        engine.setGameActive(false)
        engine.setGameActive(true)
        engine.handle(.key(0x07), isDown: true)
        try await wait(80)
        engine.shutDown()
        #expect(sink.count(two) == 0)
    }

    @Test func refusedPressesAreNotSent() async throws {
        let sink = RecordingSink(allowed: false)
        let engine = RepeatEngine(sink: sink) { _ in }
        engine.update(config: sampleConfig())
        engine.setGameActive(true)
        engine.setRunning(true)
        try await wait(60)
        engine.shutDown()
        #expect(sink.count(one) == 0 && sink.count(one, down: false) == 0)
    }

    @Test func rapidTogglingLeavesNoKeyDown() async throws {
        let sink = RecordingSink()
        let engine = RepeatEngine(sink: sink) { _ in }
        engine.update(config: sampleConfig())
        engine.setGameActive(true)
        for _ in 0..<2_001 {
            engine.handle(toggle, isDown: true)
            engine.handle(toggle, isDown: false)
        }
        try await wait(50)
        engine.shutDown()
        try await wait(50)
        #expect(sink.count(one) > 0)
        #expect(sink.count(one) == sink.count(one, down: false))
    }
}
