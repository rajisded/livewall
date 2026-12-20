import AppKit
import SwiftUI

/// AppKit delegate handling menu bar lifecycle and window management.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let appState = AppState()
    private var onboardingWindow: NSWindow?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        if !appState.settings.hasCompletedOnboarding {
            showOnboarding()
        }

        appState.start()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        appState.permissionsManager.refreshStatus()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func showSettings() {
        if let settingsWindow {
            settingsWindow.makeKeyAndOrderFront(nil)
            NSApp.activate()
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 620),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "LiveWall Settings"
        window.center()
        window.contentView = NSHostingView(rootView: SettingsView().environmentObject(appState))
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
        settingsWindow = window
    }

    func windowWillClose(_ notification: Notification) {
        if notification.object as? NSWindow === onboardingWindow {
            onboardingWindow = nil
        }
    }

    private func showOnboarding() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 560),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        onboardingWindow = window
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.title = "Welcome to LiveWall"
        window.center()
        window.contentView = NSHostingView(rootView: OnboardingView().environmentObject(appState))
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }
}
