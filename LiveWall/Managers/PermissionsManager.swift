import AppKit
import Combine
import Foundation
import ServiceManagement

/// Checks and requests required macOS permissions.
@MainActor
final class PermissionsManager: ObservableObject {
    @Published var screenRecordingGranted = false

    func refreshStatus() {
        screenRecordingGranted = CGPreflightScreenCaptureAccess()
    }

    func requestScreenRecording() {
        if !CGRequestScreenCaptureAccess(),
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.refreshStatus()
        }
    }
}

/// Manages Launch at Login using SMAppService (macOS 13+).
@MainActor
enum LaunchAtLoginManager {
    static func setEnabled(_ enabled: Bool) throws {
        let service = SMAppService.mainApp
        if enabled {
            try service.register()
        } else {
            try service.unregister()
        }
    }

    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }
}
