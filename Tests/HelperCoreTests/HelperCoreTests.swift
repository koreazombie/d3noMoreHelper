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
