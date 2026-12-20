import SwiftUI

@main
struct LiveWallApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarView(settings: appDelegate.appState.settings, showSettings: appDelegate.showSettings)
                .environmentObject(appDelegate.appState)
        } label: {
            StatusIcon(state: appDelegate.appState)
        }
        .menuBarExtraStyle(.window)
    }
}

private struct StatusIcon: View {
    @ObservedObject var state: AppState

    var body: some View {
        Image(systemName: state.isActive ? "waveform.circle.fill" : "waveform.circle")
            .accessibilityLabel("LiveWall, \(state.status)")
    }
}
