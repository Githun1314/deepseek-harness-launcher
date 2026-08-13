import SwiftUI

@main
struct HarnessLauncherApp: App {
    @StateObject private var launcher = LauncherModel()

    var body: some Scene {
        WindowGroup {
            LauncherView()
                .environmentObject(launcher)
                .frame(minWidth: 1060, minHeight: 700)
                .ignoresSafeArea(.container, edges: .top)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1240, height: 800)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Harness") {
                Button("启动") { launcher.start() }
                    .keyboardShortcut("r", modifiers: [.command])
                    .disabled(!launcher.canStart)
                Button("停止") { launcher.stop() }
                    .keyboardShortcut(".", modifiers: [.command])
                    .disabled(!launcher.canStop)
                Divider()
                Button("在浏览器中打开") { launcher.openInBrowser() }
                    .disabled(launcher.serverURL == nil)
            }
        }
    }
}
