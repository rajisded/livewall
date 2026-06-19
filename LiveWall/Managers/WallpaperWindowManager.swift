import AppKit
import Combine
import QuartzCore
import SwiftUI

/// Manages full-screen desktop-level windows for live wallpaper on each display.
@MainActor
final class WallpaperWindowManager: ObservableObject {
    @Published private(set) var isVisualizerVisible = false
    @Published private(set) var activeDisplayCount = 0

    private var wallpaperWindows: [NSWindow] = []
    private var fadeProgress: CGFloat = 0
    private var fadeTimer: Timer?
    private var screenObserver: NSObjectProtocol?

    init() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleScreenChange()
            }
        }
    }

    deinit {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
        fadeTimer?.invalidate()
    }

    func showVisualizer(
        mode: VisualizerMode,
        theme: ColorTheme,
        settings: AppSettings,
        spectrumProvider: @escaping () -> AudioSpectrum
    ) {
        createWindowsIfNeeded(mode: mode, theme: theme, settings: settings, spectrumProvider: spectrumProvider)
        animateFade(to: 1.0, duration: settings.fadeDuration)
        isVisualizerVisible = true
    }

    func hideVisualizer(duration: TimeInterval = 0.6) {
        animateFade(to: 0, duration: duration) { [weak self] in
            self?.destroyWindows()
            self?.isVisualizerVisible = false
        }
    }

    func updateConfiguration(
        mode: VisualizerMode,
        theme: ColorTheme,
        settings: AppSettings,
        spectrumProvider: @escaping () -> AudioSpectrum
    ) {
        guard isVisualizerVisible else { return }
        recreateWindows(mode: mode, theme: theme, settings: settings, spectrumProvider: spectrumProvider)
    }

    // MARK: - Private

    private func handleScreenChange() {
        guard isVisualizerVisible else { return }
        // Windows will be recreated on next show; for now update frames.
        let screens = NSScreen.screens
        for (index, window) in wallpaperWindows.enumerated() where index < screens.count {
            window.setFrame(screens[index].frame, display: true)
        }
        activeDisplayCount = wallpaperWindows.count
    }

    private func createWindowsIfNeeded(
        mode: VisualizerMode,
        theme: ColorTheme,
        settings: AppSettings,
        spectrumProvider: @escaping () -> AudioSpectrum
    ) {
        guard wallpaperWindows.isEmpty else { return }
        recreateWindows(mode: mode, theme: theme, settings: settings, spectrumProvider: spectrumProvider)
    }

    private func recreateWindows(
        mode: VisualizerMode,
        theme: ColorTheme,
        settings: AppSettings,
        spectrumProvider: @escaping () -> AudioSpectrum
    ) {
        destroyWindows()

        let screens = settings.showOnAllDisplays ? NSScreen.screens : Array(NSScreen.screens.prefix(1))

        for screen in screens {
            let window = makeWallpaperWindow(
                frame: screen.frame,
                mode: mode,
                theme: theme,
                settings: settings,
                spectrumProvider: spectrumProvider
            )
            wallpaperWindows.append(window)
            window.orderFrontRegardless()
        }

        activeDisplayCount = wallpaperWindows.count
    }

    private func makeWallpaperWindow(
        frame: NSRect,
        mode: VisualizerMode,
        theme: ColorTheme,
        settings: AppSettings,
        spectrumProvider: @escaping () -> AudioSpectrum
    ) -> NSWindow {
        let contentView = MetalVisualizerHostView(
            mode: mode,
            theme: theme,
            targetFPS: settings.targetFPS,
            glowIntensity: settings.glowIntensity,
            particleDensity: settings.particleDensity,
            spectrumProvider: spectrumProvider
        )

        let window = NSWindow(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false,
            screen: NSScreen.screens.first { $0.frame == frame }
        )

        window.contentView = NSHostingView(rootView: contentView)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.level = NSWindow.Level(rawValue: Constants.wallpaperWindowLevel)
        window.setFrame(frame, display: true)
        window.alphaValue = fadeProgress

        return window
    }

    private func destroyWindows() {
        wallpaperWindows.forEach { $0.orderOut(nil) }
        wallpaperWindows.removeAll()
        activeDisplayCount = 0
    }

    private func animateFade(to target: CGFloat, duration: TimeInterval, completion: (() -> Void)? = nil) {
        fadeTimer?.invalidate()

        let start = fadeProgress
        let startTime = CACurrentMediaTime()

        fadeTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] timer in
            guard let self else {
                timer.invalidate()
                return
            }

            let elapsed = CACurrentMediaTime() - startTime
            let progress = min(elapsed / duration, 1.0)
            let eased = self.easeInOut(progress)
            self.fadeProgress = start + (target - start) * CGFloat(eased)

            self.wallpaperWindows.forEach { $0.alphaValue = self.fadeProgress }

            if progress >= 1.0 {
                timer.invalidate()
                completion?()
            }
        }
    }

    private func easeInOut(_ t: Double) -> Double {
        t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2
    }
}
