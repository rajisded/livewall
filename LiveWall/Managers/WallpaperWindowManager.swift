import Combine
import MetalKit

@MainActor
final class WallpaperWindowManager: ObservableObject {
    private struct Display {
        let window: NSWindow
        let view: MTKView
        let renderer: VisualizerRenderer
    }

    @Published private(set) var activeDisplayCount = 0
    private var displays: [Display] = []
    private var opacity: CGFloat = 0
    private var transition: Task<Void, Never>?

    func setTheme(_ theme: ColorTheme) {
        for display in displays { display.renderer.targetTheme = theme }
    }

    func configure(settings: AppSettings, theme: ColorTheme, spectrum: @escaping () -> AudioSpectrum) {
        let screens = NSScreen.screens
        let count = settings.showOnAllDisplays ? screens.count : min(1, screens.count)
        trim(to: count)
        for (index, screen) in screens.prefix(count).enumerated() {
            if index == displays.count {
                let view = MTKView(frame: screen.frame)
                guard let renderer = VisualizerRenderer(mtkView: view) else { break }
                let window = NSWindow(contentRect: screen.frame, styleMask: .borderless,
                                      backing: .buffered, defer: false)
                window.isReleasedWhenClosed = false
                window.contentView = view
                window.hasShadow = false
                window.ignoresMouseEvents = true
                window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
                window.level = NSWindow.Level(rawValue: Constants.wallpaperWindowLevel)
                window.alphaValue = opacity
                renderer.theme = theme
                displays.append(Display(window: window, view: view, renderer: renderer))
                window.orderFrontRegardless()
            }
            let display = displays[index]
            if display.window.frame != screen.frame { display.window.setFrame(screen.frame, display: true) }
            display.view.preferredFramesPerSecond = settings.targetFPS
            display.renderer.mode = settings.visualizerMode
            display.renderer.targetTheme = theme
            display.renderer.glowIntensity = settings.glowIntensity
            display.renderer.particleDensity = settings.particleDensity
            display.renderer.spectrumProvider = spectrum
        }
        if activeDisplayCount != displays.count { activeDisplayCount = displays.count }
    }

    private func trim(to count: Int) {
        while displays.count > count {
            let display = displays.removeLast()
            display.view.isPaused = true
            display.view.delegate = nil
            display.window.close()
        }
        if activeDisplayCount != displays.count { activeDisplayCount = displays.count }
    }

    func fade(visible: Bool, duration: TimeInterval) {
        transition?.cancel()
        let start = opacity
        let target: CGFloat = visible ? 1 : 0
        let time = CACurrentMediaTime()
        transition = Task { [weak self] in
            while !Task.isCancelled, let self {
                let t = min((CACurrentMediaTime() - time) / max(0.001, duration), 1)
                let eased = t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2
                opacity = start + (target - start) * eased
                displays.forEach { $0.window.alphaValue = opacity }
                if t >= 1 {
                    if !visible { trim(to: 0) }
                    return
                }
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }
}
