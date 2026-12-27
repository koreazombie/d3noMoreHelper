import SwiftUI

@main
struct D3NoMoreHelperApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @Environment(\.openWindow) private var openWindow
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
            .onChange(of: model.windowRequests) {
                openWindow(id: "main")
                NSApp.activate()
            }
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

    var body: some View {
        Button(model.isRunning ? L("정지", "Stop") : L("시작", "Start"), action: model.toggleRunning)
            .disabled(!model.isTrusted)
        Button(L("설정 열기", "Open settings"), action: model.showWindow)
        Divider()
        Button(L("종료", "Quit")) { NSApp.terminate(nil) }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) { AppModel.shared.start() }
    func applicationWillTerminate(_ notification: Notification) { AppModel.shared.shutDown() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// Clicking the Dock icon. SwiftUI does not bring a closed window back by
    /// itself here, probably because the menu bar item counts as a visible window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        AppModel.shared.showWindow()
        return true
    }
}
