import SwiftUI
import S98Kit

@main
struct NinetyEightApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel()

    var body: some Scene {
        Window("NinetyEight", id: "main") {
            RootView()
                .environment(model)
                .task { if !DevFlags.active { model.start() } }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1440, height: 920)

    }
}

/// Dev/test runs (snapshots, self-tests) must never touch a real keyboard from the app's own model.
enum DevFlags {
    static let active = CommandLine.arguments.contains { ["--snapshot", "--music-snapshots", "--music-selftest", "--music-protest", "--repro-hang"].contains($0) }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
    }

    // Keep running in the menu bar (clock sync) after the window closes.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
