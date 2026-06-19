import SwiftUI

@main
struct LiveWallApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("LiveWall", systemImage: menuBarIcon) {
            MenuBarView()
                .environmentObject(appDelegate.appState)
        }
        .menuBarExtraStyle(.window)
    }

    private var menuBarIcon: String {
        appDelegate.appState.isActive ? "waveform.circle.fill" : "waveform.circle"
    }
}
