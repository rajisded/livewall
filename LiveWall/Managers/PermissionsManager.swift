import AppKit
import AVFoundation
import Combine
import Foundation
import ServiceManagement

/// Checks and requests required macOS permissions.
@MainActor
final class PermissionsManager: ObservableObject {
    @Published var screenRecordingGranted = false
    @Published var microphoneGranted = false

    func refreshStatus() {
        screenRecordingGranted = CGPreflightScreenCaptureAccess()
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            microphoneGranted = true
        default:
            microphoneGranted = false
        }
    }

    func requestScreenRecording() {
        CGRequestScreenCaptureAccess()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.refreshStatus()
        }
    }

    func requestMicrophone() async {
        let granted = await AVCaptureDevice.requestAccess(for: .audio)
        microphoneGranted = granted
    }

    var allRequiredPermissionsGranted: Bool {
        screenRecordingGranted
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
