import SwiftUI

@main
struct D3NoMoreHelperApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    private let model = AppModel.shared

    private var icon: String {
        guard model.isRunning else { return "keyboard" }
        return switch model.suspension {
        case .chat: "ellipsis.bubble.fill"
        case .portal: "house.fill"
        case nil: "keyboard.fill"
        }
    }

    var body: some Scene {
        Window("D3 NoMoreHelper", id: "main") { ContentView(model: model) }
            .windowResizability(.contentSize)
            .windowToolbarStyle(.unified)
        MenuBarExtra {
            MenuContent(model: model)
        } label: {
            Image(systemName: icon)
                .accessibilityLabel("D3 NoMoreHelper")
        }
    }
}

private struct MenuContent: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(model.isRunning ? L("정지", "Stop") : L("시작", "Start"), action: model.toggleRunning)
            .disabled(!model.isTrusted)
        Button(L("설정 열기", "Open settings")) {
            openWindow(id: "main")
            NSApp.activate()
        }
        Divider()
        Button(L("종료", "Quit")) { NSApp.terminate(nil) }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) { AppModel.shared.start() }
    func applicationWillTerminate(_ notification: Notification) { AppModel.shared.shutDown() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
