import AVFoundation
import MetalKit
import SwiftUI

@main
struct Checks {
    static func main() async throws {
        try checkAudio()
        print("Audio layouts, FFT and silence passed")
        if CommandLine.arguments.contains("--graphics") {
            try await checkGraphics()
            print("Metal modes and window teardown passed")
        }
    }

    private static func checkAudio() throws {
        for interleaved in [true, false] {
            let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 48_000,
                                       channels: 2, interleaved: interleaved)!
            let pcm = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 480)!
            pcm.frameLength = 480
            let channels = pcm.floatChannelData!
            for i in 0..<480 {
                channels[0][i * pcm.stride] = 0.75
                channels[interleaved ? 0 : 1][i * pcm.stride + (interleaved ? 1 : 0)] = -0.25
            }
            var sample: CMSampleBuffer?
            var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 48_000),
                                            presentationTimeStamp: .zero, decodeTimeStamp: .invalid)
            let status = CMSampleBufferCreate(allocator: nil, dataBuffer: nil, dataReady: false,
                                              makeDataReadyCallback: nil, refcon: nil,
                                              formatDescription: format.formatDescription,
                                              sampleCount: 480, sampleTimingEntryCount: 1,
                                              sampleTimingArray: &timing, sampleSizeEntryCount: 0,
                                              sampleSizeArray: nil, sampleBufferOut: &sample)
            precondition(status == noErr, "Create sample: \(status)")
            let buffer = sample!
            try buffer.setDataBuffer(fromAudioBufferList: pcm.audioBufferList)
            precondition(AudioSampleExtractor.extractFloatSamples(from: buffer) == Array(repeating: 0.25, count: 480))
        }
        let analyzer = SpectrumAnalyzer()
        let tone = (0..<512).map { sin(Float($0) * 2 * .pi * 10 / 512) }
        for _ in 0..<100 {
            let result = analyzer.analyze(samples: tone, sensitivity: 1)
            precondition(result.levels.count == 64 && result.waveform.count == 256)
            precondition(result.levels[2] > 0.5 && result.levels.allSatisfy { (0...1).contains($0) })
            let quiet = analyzer.analyze(samples: [], sensitivity: 1)
            precondition(quiet.levels == AudioSpectrum.silent.levels)
        }
    }

    @MainActor
    private static func checkGraphics() async throws {
        _ = NSApplication.shared
        let delegate = AppDelegate()
        let state = delegate.appState
        precondition(!state.settings.isEnabled && !state.settings.hasCompletedOnboarding)
        delegate.applicationDidFinishLaunching(Notification(name: NSApplication.didFinishLaunchingNotification))
        weak var welcome: NSWindow?
        welcome = NSApp.windows.first { $0.title == "Welcome to LiveWall" }
        precondition(welcome != nil)
        welcome?.close()
        delegate.showSettings()
        NSApp.windows.first { $0.title == "LiveWall Settings" }?.close()
        try await Task.sleep(for: .milliseconds(500))
        precondition(welcome == nil)
        state.mediaManager.setEnabled(true)
        try await Task.sleep(for: .seconds(6))
        state.mediaManager.setEnabled(false)
        precondition(!state.mediaManager.isMediaActive)
        print("Onboarding, settings and media lifecycle passed")
        let menu = NSHostingView(rootView: MenuBarView(settings: state.settings, showSettings: {})
            .environmentObject(state))
        let window = NSWindow(contentRect: .init(origin: .zero, size: menu.fittingSize),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = menu
        window.isReleasedWhenClosed = false
        window.layoutIfNeeded()
        precondition(menu.bounds.width == 336 && menu.bounds.height < 440)
        if let path = ProcessInfo.processInfo.environment["LIVEWALL_MENU_PREVIEW"],
           let bitmap = menu.bitmapImageRepForCachingDisplay(in: menu.bounds) {
            menu.cacheDisplay(in: menu.bounds, to: bitmap)
            try bitmap.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        }
        window.close()
        let manager = WallpaperWindowManager()
        let settings = AppSettings()
        manager.configure(settings: settings, theme: .defaultDark) { .silent }
        precondition(manager.activeDisplayCount > 0)
        weak var view: MTKView?
        view = NSApp.windows.compactMap { $0.contentView as? MTKView }.first
        weak var renderer: VisualizerRenderer?
        renderer = view?.delegate as? VisualizerRenderer
        precondition(renderer != nil)
        view?.isPaused = true
        view?.autoResizeDrawable = false
        view?.drawableSize = CGSize(width: 640, height: 360)
        for mode in VisualizerMode.allCases {
            renderer?.mode = mode
            view?.draw()
        }
        manager.fade(visible: false, duration: 0.05)
        manager.fade(visible: true, duration: 0.05)
        try await Task.sleep(for: .milliseconds(150))
        precondition(manager.activeDisplayCount > 0)
        manager.fade(visible: false, duration: 0.05)
        try await Task.sleep(for: .milliseconds(250))
        precondition(manager.activeDisplayCount == 0 && renderer == nil && view == nil)
    }
}
