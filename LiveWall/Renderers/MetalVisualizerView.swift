import Metal
import MetalKit
import QuartzCore
import simd
import SwiftUI

/// Uniform buffer matching the Metal shader struct layout.
struct VisualizerUniforms {
    var time: Float
    var deltaTime: Float
    var averageLevel: Float
    var bassLevel: Float
    var midLevel: Float
    var trebleLevel: Float
    var glowIntensity: Float
    var particleDensity: Float
    var mode: Int32
    var resolution: SIMD2<Float>
    var primaryColor: SIMD4<Float>
    var secondaryColor: SIMD4<Float>
    var accentColor: SIMD4<Float>
    var backgroundColor: SIMD4<Float>
}

/// GPU particle state for the particle field visualizer mode.
struct Particle {
    var position: SIMD2<Float>
    var velocity: SIMD2<Float>
    var size: Float
    var energy: Float
    var phase: Float
}

/// High-performance Metal renderer driving all visualizer modes at 60 FPS.
final class VisualizerRenderer: NSObject, MTKViewDelegate {
    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let pipelineState: MTLRenderPipelineState
    private var uniformBuffer: MTLBuffer?
    private var waveformBuffer: MTLBuffer?
    private var levelsBuffer: MTLBuffer?
    private var particlesBuffer: MTLBuffer?

    private var startTime = CACurrentMediaTime()
    private var lastFrameTime = CACurrentMediaTime()
    private var particles: [Particle] = []

    var mode: VisualizerMode = .fluidWaveform
    var theme: ColorTheme = .defaultDark
    var targetFPS: Int = 60
    var glowIntensity: Double = 0.8
    var particleDensity: Double = 0.7
    var spectrumProvider: () -> AudioSpectrum = { .silent }

    init?(mtkView: MTKView) {
        guard let device = MTLCreateSystemDefaultDevice(),
              let commandQueue = device.makeCommandQueue() else {
            return nil
        }

        self.device = device
        self.commandQueue = commandQueue

        guard let library = device.makeDefaultLibrary(),
              let vertexFunction = library.makeFunction(name: "visualizerVertex"),
              let fragmentFunction = library.makeFunction(name: "visualizerFragment") else {
            return nil
        }

        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertexFunction
        descriptor.fragmentFunction = fragmentFunction
        descriptor.colorAttachments[0].pixelFormat = mtkView.colorPixelFormat
        descriptor.colorAttachments[0].isBlendingEnabled = true
        descriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        descriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha

        do {
            pipelineState = try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            return nil
        }

        super.init()

        mtkView.device = device
        mtkView.delegate = self
        mtkView.framebufferOnly = false
        mtkView.colorPixelFormat = .bgra8Unorm
        mtkView.preferredFramesPerSecond = 60
        mtkView.enableSetNeedsDisplay = false
        mtkView.isPaused = false
        mtkView.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)

        initializeParticles()
        allocateBuffers()
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let drawable = view.currentDrawable,
              let renderPassDescriptor = view.currentRenderPassDescriptor,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPassDescriptor) else {
            return
        }

        let now = CACurrentMediaTime()
        let delta = Float(now - lastFrameTime)
        lastFrameTime = now
        let elapsed = Float(now - startTime)

        let spectrum = spectrumProvider()
        updateParticles(spectrum: spectrum, delta: delta)

        var uniforms = VisualizerUniforms(
            time: elapsed,
            deltaTime: delta,
            averageLevel: spectrum.averageLevel,
            bassLevel: spectrum.bassLevel,
            midLevel: spectrum.midLevel,
            trebleLevel: spectrum.trebleLevel,
            glowIntensity: Float(glowIntensity),
            particleDensity: Float(particleDensity),
            mode: modeIndex(mode),
            resolution: SIMD2(Float(view.drawableSize.width), Float(view.drawableSize.height)),
            primaryColor: theme.primary,
            secondaryColor: theme.secondary,
            accentColor: theme.accent,
            backgroundColor: theme.background
        )

        uniformBuffer?.contents().copyMemory(from: &uniforms, byteCount: MemoryLayout<VisualizerUniforms>.stride)

        if let waveformBuffer {
            let waveform = spectrum.waveform
            waveformBuffer.contents().copyMemory(from: waveform, byteCount: waveform.count * MemoryLayout<Float>.size)
        }

        if let levelsBuffer {
            let levels = spectrum.levels
            levelsBuffer.contents().copyMemory(from: levels, byteCount: levels.count * MemoryLayout<Float>.size)
        }

        if let particlesBuffer {
            particlesBuffer.contents().copyMemory(from: particles, byteCount: particles.count * MemoryLayout<Particle>.stride)
        }

        encoder.setRenderPipelineState(pipelineState)
        encoder.setFragmentBuffer(uniformBuffer, offset: 0, index: 0)
        encoder.setFragmentBuffer(waveformBuffer, offset: 0, index: 1)
        encoder.setFragmentBuffer(levelsBuffer, offset: 0, index: 2)
        encoder.setFragmentBuffer(particlesBuffer, offset: 0, index: 3)

        var waveformCount = UInt32(Constants.waveformSampleCount)
        var levelCount = UInt32(Constants.spectrumBarCount)
        var particleCount = UInt32(particles.count)
        encoder.setFragmentBytes(&waveformCount, length: MemoryLayout<UInt32>.size, index: 4)
        encoder.setFragmentBytes(&levelCount, length: MemoryLayout<UInt32>.size, index: 5)
        encoder.setFragmentBytes(&particleCount, length: MemoryLayout<UInt32>.size, index: 6)

        // Full-screen triangle.
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()

        commandBuffer.present(drawable)
        commandBuffer.commit()
    }

    // MARK: - Private

    private func allocateBuffers() {
        uniformBuffer = device.makeBuffer(length: MemoryLayout<VisualizerUniforms>.stride, options: .storageModeShared)
        waveformBuffer = device.makeBuffer(length: Constants.waveformSampleCount * MemoryLayout<Float>.size, options: .storageModeShared)
        levelsBuffer = device.makeBuffer(length: Constants.spectrumBarCount * MemoryLayout<Float>.size, options: .storageModeShared)
        particlesBuffer = device.makeBuffer(length: Constants.particleCount * MemoryLayout<Particle>.stride, options: .storageModeShared)
    }

    private func initializeParticles() {
        particles = (0..<Constants.particleCount).map { index in
            let fi = Float(index)
            return Particle(
                position: SIMD2(Float.random(in: 0...1), Float.random(in: 0...1)),
                velocity: SIMD2(Float.random(in: -0.02...0.02), Float.random(in: -0.02...0.02)),
                size: Float.random(in: 1.5...4.0),
                energy: Float.random(in: 0.1...0.5),
                phase: fi * 0.01
            )
        }
    }

    private func updateParticles(spectrum: AudioSpectrum, delta: Float) {
        for index in particles.indices {
            var particle = particles[index]
            let levelIndex = index % spectrum.levels.count
            let energy = spectrum.levels[levelIndex]

            particle.energy = particle.energy.smoothed(toward: energy, factor: 0.15)
            particle.position += particle.velocity * delta * (1.0 + particle.energy * 3.0)
            particle.position += SIMD2(sin(particle.phase + Float(CACurrentMediaTime())), cos(particle.phase)) * delta * 0.02

            if particle.position.x < 0 || particle.position.x > 1 {
                particle.velocity.x *= -1
                particle.position.x = min(max(particle.position.x, 0), 1)
            }
            if particle.position.y < 0 || particle.position.y > 1 {
                particle.velocity.y *= -1
                particle.position.y = min(max(particle.position.y, 0), 1)
            }

            particles[index] = particle
        }
    }

    private func modeIndex(_ mode: VisualizerMode) -> Int32 {
        switch mode {
        case .fluidWaveform: return 0
        case .circularBars: return 1
        case .particleField: return 2
        case .glowingOrbs: return 3
        case .flowingGradients: return 4
        }
    }
}

/// NSViewRepresentable wrapping an MTKView for SwiftUI integration.
struct MetalVisualizerView: NSViewRepresentable {
    var mode: VisualizerMode
    var theme: ColorTheme
    var targetFPS: Int
    var glowIntensity: Double
    var particleDensity: Double
    var spectrumProvider: () -> AudioSpectrum

    func makeNSView(context: Context) -> MTKView {
        let mtkView = MTKView()
        mtkView.preferredFramesPerSecond = targetFPS
        context.coordinator.renderer = VisualizerRenderer(mtkView: mtkView)
        return mtkView
    }

    func updateNSView(_ nsView: MTKView, context: Context) {
        nsView.preferredFramesPerSecond = targetFPS
        guard let renderer = context.coordinator.renderer else { return }
        renderer.mode = mode
        renderer.theme = theme
        renderer.targetFPS = targetFPS
        renderer.glowIntensity = glowIntensity
        renderer.particleDensity = particleDensity
        renderer.spectrumProvider = spectrumProvider
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    final class Coordinator {
        var renderer: VisualizerRenderer?
    }
}

/// Full-screen visualizer host used inside wallpaper windows.
struct MetalVisualizerHostView: View {
    var mode: VisualizerMode
    var theme: ColorTheme
    var targetFPS: Int
    var glowIntensity: Double
    var particleDensity: Double
    var spectrumProvider: () -> AudioSpectrum

    var body: some View {
        MetalVisualizerView(
            mode: mode,
            theme: theme,
            targetFPS: targetFPS,
            glowIntensity: glowIntensity,
            particleDensity: particleDensity,
            spectrumProvider: spectrumProvider
        )
        .ignoresSafeArea()
    }
}
