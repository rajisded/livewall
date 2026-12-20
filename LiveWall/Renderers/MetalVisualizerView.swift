import Metal
import MetalKit
import QuartzCore
import simd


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

@MainActor
final class VisualizerRenderer: NSObject, MTKViewDelegate {
    private let commandQueue: MTLCommandQueue
    private let pipelineState: MTLRenderPipelineState
    private let particlePipeline: MTLRenderPipelineState

    private var startTime = CACurrentMediaTime()
    private var lastFrameTime = CACurrentMediaTime()
    private var particles: [Particle] = []

    var mode: VisualizerMode = .fluidWaveform
    var theme: ColorTheme = .defaultDark
    var targetTheme: ColorTheme = .defaultDark
    var glowIntensity: Double = 0.8
    var particleDensity: Double = 0.7
    var spectrumProvider: () -> AudioSpectrum = { .silent }

    init?(mtkView: MTKView) {
        guard let device = MTLCreateSystemDefaultDevice(),
              let commandQueue = device.makeCommandQueue() else {
            return nil
        }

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
        do {
            pipelineState = try device.makeRenderPipelineState(descriptor: descriptor)
            descriptor.vertexFunction = library.makeFunction(name: "particleVertex")
            descriptor.fragmentFunction = library.makeFunction(name: "particleFragment")
            descriptor.colorAttachments[0].isBlendingEnabled = true
            descriptor.colorAttachments[0].sourceRGBBlendFactor = .one
            descriptor.colorAttachments[0].destinationRGBBlendFactor = .one
            descriptor.colorAttachments[0].writeMask = [.red, .green, .blue]
            particlePipeline = try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            return nil
        }

        super.init()

        mtkView.device = device
        mtkView.delegate = self
        mtkView.framebufferOnly = true
        mtkView.colorPixelFormat = .bgra8Unorm
        mtkView.preferredFramesPerSecond = 60
        mtkView.enableSetNeedsDisplay = false
        mtkView.isPaused = false
        mtkView.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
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
        let factor = 1 - powf(1 - Constants.themeInterpolationSpeed, delta * 60)
        theme = theme.interpolated(toward: targetTheme, factor: factor)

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

        // Metal snapshots these small values, so no frame can overwrite GPU work in flight.
        encoder.setRenderPipelineState(pipelineState)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<VisualizerUniforms>.stride, index: 0)
        spectrum.waveform.withUnsafeBytes {
            encoder.setFragmentBytes($0.baseAddress!, length: $0.count, index: 1)
        }
        spectrum.levels.withUnsafeBytes {
            encoder.setFragmentBytes($0.baseAddress!, length: $0.count, index: 2)
        }
        var waveformCount = UInt32(spectrum.waveform.count)
        var levelCount = UInt32(spectrum.levels.count)
        encoder.setFragmentBytes(&waveformCount, length: MemoryLayout<UInt32>.size, index: 3)
        encoder.setFragmentBytes(&levelCount, length: MemoryLayout<UInt32>.size, index: 4)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)

        if mode == .particleField {
            if particles.isEmpty { initializeParticles() }
            updateParticles(spectrum: spectrum, delta: min(delta, 0.1), time: elapsed)
            encoder.setRenderPipelineState(particlePipeline)
            encoder.setVertexBytes(&uniforms, length: MemoryLayout<VisualizerUniforms>.stride, index: 0)
            // Batch instances below Metal's 4 KB inline data limit.
            let batch = 4095 / MemoryLayout<Particle>.stride
            for start in stride(from: 0, to: particles.count, by: batch) {
                let slice = particles[start..<min(start + batch, particles.count)]
                slice.withUnsafeBytes {
                    encoder.setVertexBytes($0.baseAddress!, length: $0.count, index: 1)
                }
                encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4,
                                       instanceCount: slice.count)
            }
        }
        encoder.endEncoding()

        commandBuffer.present(drawable)
        commandBuffer.commit()
    }

    // MARK: - Private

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

    private func updateParticles(spectrum: AudioSpectrum, delta: Float, time: Float) {
        for index in particles.indices {
            var particle = particles[index]
            let levelIndex = index % spectrum.levels.count
            let energy = spectrum.levels[levelIndex]

            particle.energy = particle.energy.smoothed(toward: energy, factor: 0.15)
            particle.position += particle.velocity * delta * (1.0 + particle.energy * 3.0)
            particle.position += SIMD2(sin(particle.phase + time), cos(particle.phase)) * delta * 0.02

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
        case .ditherWaves: return 5
        case .pixelSpectrum: return 6
        }
    }
}
