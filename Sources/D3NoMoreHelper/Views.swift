import HelperCore
import SwiftUI

/// Everything on one screen: status, the skill bar, hold repeats, pause keys.
struct ContentView: View {
    @Bindable var model: AppModel

    var body: some View {
        let conflicts = model.config.conflictingKeys
        VStack(alignment: .leading, spacing: 22) {
            if !model.isTrusted { PermissionBanner(model: model) }
            StatusCard(model: model, conflicts: conflicts)
            SkillBar(config: $model.config, conflicts: conflicts)
            HStack(alignment: .top, spacing: 18) {
                HoldRepeats(config: $model.config, conflicts: conflicts)
                VStack(alignment: .leading, spacing: 18) {
                    PauseKeys(config: $model.config, conflicts: conflicts)
                    ClickGuardCard(guardConfig: $model.config.clickGuard)
                }
                .frame(width: 270)
            }
            if !conflicts.isEmpty {
                Label(
                    L("두 가지 기능에 쓰인 키: ", "Keys doing two jobs: ")
                        + conflicts.map(\.displayName).sorted().joined(separator: ", "),
                    systemImage: "exclamationmark.triangle.fill"
                )
                .font(.callout)
                .foregroundStyle(.orange)
            }
        }
        .padding(22)
        .frame(width: 720)
        .fixedSize()
        .toolbar { toolbar }
        .alert(
            L("오류", "Error"),
            isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })
        ) {} message: {
            Text(model.errorMessage ?? "")
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItemGroup {
            Button(L("새로 만들기", "New"), systemImage: "square.and.pencil", action: model.reset)
                .help(L("새로 만들기", "New"))
            Button(L("불러오기", "Load"), systemImage: "folder", action: model.load)
                .help(L("설정 불러오기", "Load settings"))
            Button(L("저장하기", "Save"), systemImage: "square.and.arrow.down", action: model.save)
                .help(L("설정을 파일로 저장", "Save settings to a file"))
            Menu(L("바로가기", "Links"), systemImage: "link") {
                Section(L("사이트", "Sites")) { linkButtons(Self.sites) }
                Section(L("편의 프로그램", "Tools")) { linkButtons(Self.tools) }
            }
            .help(L("바로가기", "Links"))
        }
    }

    private func linkButtons(_ items: [(name: String, address: String)]) -> some View {
        ForEach(items, id: \.address) { item in Button(item.name) { model.open(item.address) } }
    }

    private static let sites = [
        (
            name: L("디아블로3 공식 홈페이지", "Diablo III official site"),
            address: L("https://diablo3.blizzard.com/ko-kr/", "https://diablo3.blizzard.com/en-us/")
        ),
        (name: L("디아블로2 인벤", "Diablo II Inven (Korean)"), address: "https://diablo2.inven.co.kr/"),
        (name: L("디아블로3 인벤", "Diablo III Inven (Korean)"), address: "https://diablo3.inven.co.kr/"),
        (name: L("디아블로4 인벤", "Diablo IV Inven (Korean)"), address: "https://diablo4.inven.co.kr/"),
    ]
    private static let tools = [
        (name: L("로지텍 G HUB", "Logitech G HUB"), address: "https://www.logitechg.com/innovation/g-hub.html"),
        (name: L("레이저 시냅스 (Mac)", "Razer Synapse (Mac)"), address: "https://www.razer.com/synapse-4-mac"),
        (
            name: L("macOS 마우스 설정", "macOS mouse settings"),
            address: "x-apple.systempreferences:com.apple.Mouse-Settings.extension"
        ),
    ]
}

// MARK: - Building blocks

extension View {
    fileprivate func card() -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 16))
    }
}

private struct SectionTitle: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.headline)
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// Saves on every keystroke: people type a number and go straight back to the
/// game, without Return, and the field keeps its focus in the background.
private struct IntervalField: View {
    @Binding var value: Int
    var label: String
    var help = L("반복 간격입니다. 0이면 꺼지고, 10ms보다 짧으면 10ms로 동작합니다.",
        "Repeat interval. 0 is off; anything below 10 ms runs at 10 ms.")

    var body: some View {
        HStack(spacing: 3) {
            TextField(label, text: text)
                .labelsHidden()
                .textFieldStyle(.plain)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .foregroundStyle(value > 0 ? .primary : .tertiary)
            Text("ms").font(.caption).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(width: 76)
        .background(.background.opacity(0.7), in: .rect(cornerRadius: 7))
        .help(help)
    }

    private var text: Binding<String> {
        Binding(get: { String(value) }, set: { value = HelperConfig.typedInterval($0) })
    }
}

// MARK: - Sections

private struct PermissionBanner: View {
    let model: AppModel

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "hand.raised.fill").font(.title2).foregroundStyle(.orange)
            SectionTitle(
                title: L("손쉬운 사용 권한이 필요합니다", "Accessibility access needed"),
                detail: L("허용하면 다시 실행하지 않아도 바로 동작합니다.", "It works as soon as you allow it. No relaunch needed."))
            Spacer()
            Button(L("권한 설정 열기", "Open Settings"), action: model.requestTrust).buttonStyle(.borderedProminent)
        }
        .padding(14)
        .background(.orange.opacity(0.12), in: .rect(cornerRadius: 16))
    }
}

private struct StatusCard: View {
    @Bindable var model: AppModel
    let conflicts: Set<InputKey>

    var body: some View {
        HStack(spacing: 16) {
            Button(action: model.toggleRunning) {
                Image(systemName: model.isRunning ? "stop.fill" : "play.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 58, height: 58)
                    .background(model.isRunning ? AnyShapeStyle(.green.gradient) : AnyShapeStyle(.red.gradient), in: .circle)
            }
            .buttonStyle(.plain)
            .disabled(!model.isTrusted)
            .opacity(model.isTrusted ? 1 : 0.4)
            .accessibilityLabel(model.isRunning ? L("정지", "Stop") : L("시작", "Start"))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.title2.bold())
                Label(gameStatus, systemImage: "circle.fill")
                    .labelStyle(StatusDotStyle(color: model.isGameActive ? .green : model.isGameRunning ? .yellow : .gray))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                if model.suspension == .portal, model.config.portalPause.waitsForStartKey {
                    Label(
                        L("시작 키를 누르면 이어집니다.", "Press the start key to resume."),
                        systemImage: "house.fill"
                    )
                    .font(.callout)
                    .foregroundStyle(.secondary)
                }
                if !model.config.hasActiveSkill {
                    Label(
                        L("반복할 기술이 없습니다. 기술 아래에 간격을 적으세요.",
                            "No skill to repeat. Enter an interval below a skill."),
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.callout)
                    .foregroundStyle(.orange)
                }
            }
            Spacer()
            Text(L("시작/정지 키", "Start/Stop key")).font(.callout).foregroundStyle(.secondary)
            KeyRecorder(
                key: $model.config.toggleKey, label: L("시작/정지 키", "Start/Stop key"),
                isConflicting: model.config.toggleKey.map(conflicts.contains) ?? false,
                size: CGSize(width: 92, height: 46))
        }
        .animation(.snappy, value: model.isRunning)
    }

    private var title: String {
        guard model.isRunning else { return L("정지됨", "Stopped") }
        switch model.suspension {
        case .chat: return L("채팅 중이라 멈춤", "Paused for chat")
        case .portal: return L("귀환해서 멈춤", "Paused for town portal")
        case nil: break
        }
        return model.isGameActive ? L("반복 중", "Repeating") : L("게임을 기다리는 중", "Waiting for the game")
    }

    private var gameStatus: String {
        if model.isGameActive { return L("디아블로 III 플레이 중", "Playing Diablo III") }
        return model.isGameRunning
            ? L("디아블로 III가 뒤에 있음", "Diablo III is in the background")
            : L("디아블로 III가 꺼져 있음", "Diablo III is not running")
    }
}

private struct StatusDotStyle: LabelStyle {
    let color: Color
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon.font(.system(size: 8)).foregroundStyle(color)
            configuration.title
        }
    }
}

/// Six large keycaps, laid out like the skill bar in the game.
private struct SkillBar: View {
    @Binding var config: HelperConfig
    let conflicts: Set<InputKey>

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                SectionTitle(
                    title: L("기술", "Skills"),
                    detail: L("키캡을 누르고 키를 입력하세요. 마우스 클릭은 키캡을 우클릭해 고릅니다.",
                        "Click a keycap, then press a key. Right-click it to choose a mouse click."))
                Spacer()
                Picker(L("세팅", "Setup"), selection: $config.selectedSetup) {
                    ForEach(0..<HelperConfig.setupCount, id: \.self) { Text(L("세팅 \($0 + 1)", "Setup \($0 + 1)")) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            HStack(spacing: 0) {
                ForEach(0..<HelperConfig.skillCount, id: \.self) { index in
                    SkillTile(
                        number: index + 1, skill: $config.setups[config.selectedSetup][index], conflicts: conflicts
                    )
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .card()
    }
}

private struct SkillTile: View {
    let number: Int
    @Binding var skill: SkillKey
    let conflicts: Set<InputKey>

    var body: some View {
        let title = L("기술 \(number)", "Skill \(number)")
        let isOn = skill.key != nil && skill.intervalMs > 0
        VStack(spacing: 9) {
            KeyRecorder(
                key: $skill.key, label: title, allowsPrimaryButtons: true,
                isConflicting: isOn && skill.key.map(conflicts.contains) ?? false, isDimmed: !isOn,
                size: CGSize(width: 76, height: 76))
            IntervalField(value: $skill.intervalMs, label: L("\(title) 간격", "\(title) interval"))
            Toggle(isOn: $skill.pausable) {
                Label(L("일시정지", "Pausable"), systemImage: skill.pausable ? "pause.circle.fill" : "pause.circle")
                    .font(.caption)
            }
            .toggleStyle(.button)
            .buttonStyle(.borderless)
            .tint(skill.pausable ? .accentColor : .secondary)
            .help(L("켜 두면 일시정지키를 누르는 동안 이 기술이 멈춥니다.", "When on, this skill stops while a pause key is held."))
        }
    }
}

private struct HoldRepeats: View {
    @Binding var config: HelperConfig
    let conflicts: Set<InputKey>

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(
                title: L("누르는 동안 반복", "Repeat while held"),
                detail: L("정지 상태에서도 게임 안에서는 동작합니다.", "Works in the game even while stopped."))
            row(L("좌클릭", "Left click"), $config.leftClick, isFixed: true)
            row(L("우클릭", "Right click"), $config.rightClick, isFixed: true)
            ForEach(0..<HelperConfig.singleRepeatCount, id: \.self) { index in
                row(L("단일 \(index + 1)", "Single \(index + 1)"), $config.singleRepeats[index], isFixed: false)
            }
        }
        .card()
    }

    private func row(_ title: String, _ hold: Binding<HoldRepeat>, isFixed: Bool) -> some View {
        HStack(spacing: 8) {
            Text(title).frame(width: 66, alignment: .leading)
            KeyRecorder(
                key: hold.trigger, label: L("\(title) 누를 키", "\(title) hold key"),
                isConflicting: hold.wrappedValue.trigger.map(conflicts.contains) ?? false)
            Image(systemName: "arrow.right").foregroundStyle(.tertiary).accessibilityHidden(true)
            KeyRecorder(key: hold.key, label: L("\(title) 반복할 키", "\(title) repeated key"), allowsPrimaryButtons: true)
                .disabled(isFixed)
                .allowsHitTesting(!isFixed)
            IntervalField(value: hold.intervalMs, label: L("\(title) 간격", "\(title) interval"))
        }
    }
}

private struct PauseKeys: View {
    @Binding var config: HelperConfig
    let conflicts: Set<InputKey>

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(
                title: L("일시정지키", "Pause keys"),
                detail: L("누르고 있는 동안 기술이 멈춥니다.", "Skills stop while one is held."))
            HStack(spacing: 5) {
                ForEach(0..<HelperConfig.pauseKeyCount, id: \.self) { index in
                    KeyRecorder(
                        key: $config.pauseKeys[index], label: L("일시정지 \(index + 1)", "Pause \(index + 1)"),
                        allowsPrimaryButtons: true,
                        isConflicting: config.pauseKeys[index].map(conflicts.contains) ?? false)
                }
            }
            Divider()
            HStack {
                SectionTitle(
                    title: L("채팅 중 멈춤", "Pause in chat"),
                    detail: L("Enter로 열면 멈추고, 닫으면 이어집니다.", "Return pauses; closing chat resumes."))
                Spacer()
                Toggle(L("채팅 중 멈춤", "Pause in chat"), isOn: $config.pausesInChat)
                    .toggleStyle(.switch).labelsHidden()
            }
            Divider()
            SectionTitle(
                title: L("귀환하면 멈춤", "Pause for town portal"),
                detail: config.portalPause.waitsForStartKey
                    ? L("귀환 키를 누르면 시작 키를 누를 때까지 멈춥니다.", "The portal key pauses until you press start.")
                    : L("귀환 키를 누르면 적은 시간만큼 모두 멈춥니다.", "The portal key stops everything for this long."))
            HStack(spacing: 8) {
                KeyRecorder(
                    key: $config.portalPause.key, label: L("귀환 키", "Portal key"),
                    isConflicting: config.portalPause.isEnabled
                        && config.portalPause.key.map(conflicts.contains) ?? false)
                if !config.portalPause.waitsForStartKey {
                    IntervalField(
                        value: $config.portalPause.durationMs, label: L("귀환 중 멈출 시간", "Portal pause length"),
                        help: L("멈춰 있을 시간입니다. 0이면 끕니다.", "How long to stay paused. 0 is off."))
                }
            }
            Toggle(L("시작 키를 누를 때까지 멈춤", "Stay paused until start"), isOn: $config.portalPause.waitsForStartKey)
        }
        .card()
    }
}

private struct ClickGuardCard: View {
    @Binding var guardConfig: ClickGuardConfig

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionTitle(
                    title: L("클릭 보호", "Click guard"),
                    detail: L("게임 UI 위에서는 자동 클릭을 막습니다.", "No auto-clicks on the game interface."))
                Spacer()
                Toggle(L("클릭 보호", "Click guard"), isOn: $guardConfig.isEnabled).toggleStyle(.switch).labelsHidden()
            }
            Picker(L("해상도", "Resolution"), selection: $guardConfig.resolution) {
                ForEach(GameResolution.allCases, id: \.self) {
                    Text($0 == .automatic ? L("자동 (게임 창)", "Automatic") : $0.rawValue)
                }
            }
            .disabled(!guardConfig.isEnabled)
            .help(L("보호 영역은 근사값입니다. 게임 해상도는 바뀌지 않습니다.",
                "Protected areas are approximate. The game's resolution is not changed."))
        }
        .card()
    }
}
