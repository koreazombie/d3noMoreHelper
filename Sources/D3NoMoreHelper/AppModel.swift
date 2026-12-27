import AppKit
import HelperCore
import Observation
import UniformTypeIdentifiers

@MainActor @Observable
final class AppModel {
    static let shared = AppModel()

    var config: HelperConfig {
        didSet { if config != oldValue { configChanged() } }
    }
    private(set) var isRunning = false
    private(set) var suspension: Suspension?
    /// Counts the requests to show the main window, which only a scene can open.
    private(set) var windowRequests = 0
    private(set) var isTrusted = false
    private(set) var isGameRunning = false
    private(set) var isGameActive = false
    var errorMessage: String?

    @ObservationIgnored private let sink = EventSink()
    @ObservationIgnored private let monitor = InputMonitor()
    @ObservationIgnored private var engine: RepeatEngine!
    @ObservationIgnored private var trustTimer: Timer?
    @ObservationIgnored private var activity: (any NSObjectProtocol)?

    private static let defaultsKey = "config"
    private static let fileType = UTType(filenameExtension: "d3nmh", conformingTo: .json) ?? .json

    private init() {
        config =
            UserDefaults.standard.data(forKey: Self.defaultsKey)
            .flatMap { try? HelperConfig.decoded(from: $0) } ?? HelperConfig()
        engine = RepeatEngine(sink: sink) { running in
            Task { @MainActor in AppModel.shared.isRunning = running }
        } onSuspensionChange: { suspension in
            Task { @MainActor in AppModel.shared.suspension = suspension }
        }
    }

    func start() {
        configChanged()
        let center = NSWorkspace.shared.notificationCenter
        for name in [
            NSWorkspace.didActivateApplicationNotification, NSWorkspace.didLaunchApplicationNotification,
            NSWorkspace.didTerminateApplicationNotification,
        ] {
            center.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { AppModel.shared.refreshGame() }
            }
        }
        refreshGame()

        // Permission can be granted or revoked at any time; follow it without a relaunch.
        refreshTrust()
        trustTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in
            MainActor.assumeIsolated { AppModel.shared.refreshTrust() }
        }
    }

    func shutDown() {
        monitor.stop()
        engine.shutDown()
    }

    func showWindow() { windowRequests += 1 }

    func toggleRunning() { engine.setRunning(!isRunning) }

    private func configChanged() {
        engine.update(config: config)
        sink.setClickGuard(config.clickGuard)
        UserDefaults.standard.set(try? config.encoded(), forKey: Self.defaultsKey)
    }

    // MARK: Game and permission

    private func refreshGame() {
        let game = NSWorkspace.shared.runningApplications.first { Game.matches($0) && !$0.isTerminated }
        let active = game != nil && NSWorkspace.shared.frontmostApplication == game
        sink.setGame(pid: game?.processIdentifier)
        if isGameRunning, game == nil { engine.setRunning(false) }
        isGameRunning = game != nil
        guard active != isGameActive else { return }
        isGameActive = active
        engine.setGameActive(active && isTrusted)
        // Without this, App Nap would delay the timers while the game is in front.
        if active {
            activity = ProcessInfo.processInfo.beginActivity(
                options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical], reason: "Repeating keys")
        } else if let activity {
            ProcessInfo.processInfo.endActivity(activity)
            self.activity = nil
        }
    }

    private func refreshTrust() {
        let trusted = AXIsProcessTrusted()
        guard trusted != isTrusted else { return }
        isTrusted = trusted
        if trusted {
            monitor.start { [engine] key, isDown in engine?.handle(key, isDown: isDown) }
        } else {
            monitor.stop()
            engine.setRunning(false)
        }
        engine.setGameActive(isGameActive && trusted)
    }

    func requestTrust() {
        // The literal value of kAXTrustedCheckOptionPrompt, a global that Swift 6 rejects.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    func open(_ address: String) {
        if let url = URL(string: address) { NSWorkspace.shared.open(url) }
    }

    // MARK: Files

    func reset() {
        let alert = NSAlert()
        alert.messageText = L("처음 설정으로 되돌릴까요?", "Go back to the default settings?")
        alert.informativeText = L("저장하지 않은 설정은 사라집니다.", "Settings you have not saved to a file will be lost.")
        alert.addButton(withTitle: L("새로 만들기", "New"))
        alert.addButton(withTitle: L("취소", "Cancel"))
        if alert.runModal() == .alertFirstButtonReturn {
            engine.setRunning(false)
            config = HelperConfig()
        }
    }

    func save() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [Self.fileType]
        panel.nameFieldStringValue = "D3NoMoreHelper.d3nmh"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try config.encoded().write(to: url, options: .atomic) } catch {
            errorMessage = error.localizedDescription
        }
    }

    func load() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [Self.fileType, .json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let loaded = try HelperConfig.decoded(from: Data(contentsOf: url))
            engine.setRunning(false)
            config = loaded
        } catch HelperConfig.FileError.newerVersion {
            errorMessage = L("더 새로운 버전에서 만든 파일입니다.", "This file was made by a newer version.")
        } catch {
            errorMessage = L("설정 파일을 읽을 수 없습니다.", "This settings file could not be read.")
        }
    }
}

/// The interface has two languages, chosen by the system's preferred language.
func L(_ korean: String, _ english: String) -> String { prefersKorean ? korean : english }
private let prefersKorean = Locale.preferredLanguages.first?.hasPrefix("ko") ?? false
