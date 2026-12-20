import AVFoundation
import Combine
import CoreMedia
import Foundation
import ScreenCaptureKit

/// Real-time audio spectrum data shared with the Metal renderer.
struct AudioSpectrum: Equatable {
    var levels: [Float]
    var waveform: [Float]
    var averageLevel: Float
    var bassLevel: Float
    var midLevel: Float
    var trebleLevel: Float
    var isActive: Bool

    static let silent = AudioSpectrum(
        levels: Array(repeating: 0, count: Constants.spectrumBarCount),
        waveform: Array(repeating: 0, count: Constants.waveformSampleCount),
        averageLevel: 0,
        bassLevel: 0,
        midLevel: 0,
        trebleLevel: 0,
        isActive: false
    )
}

/// Captures system-wide audio via ScreenCaptureKit and produces FFT spectrum data.
@MainActor
final class AudioCaptureManager: NSObject, ObservableObject {
    @Published private(set) var spectrum: AudioSpectrum = .silent
    @Published private(set) var isCapturing = false
    @Published private(set) var lastError: String?

    private let queue = DispatchQueue(label: "com.livewall.audio", qos: .userInitiated)
    private var output: AudioOutput?
    private var stream: SCStream?
    private var requested = false
    private var transitioning = false
    private var sensitivity: Float = 1

    func updateSensitivity(_ value: Double) {
        sensitivity = Float(value)
        if let output {
            queue.async { output.sensitivity = Float(value) }
        }
    }

    // Serialize start/stop across suspension points, honoring the last toggle.
    func setEnabled(_ enabled: Bool) {
        requested = enabled
        guard !transitioning, enabled != isCapturing else { return }
        transitioning = true
        Task {
            defer { transitioning = false }
            while requested != isCapturing {
                if requested {
                    await startCapture()
                    if lastError != nil { break }
                } else {
                    await stopCapture()
                }
            }
        }
    }

    private func startCapture() async {
        lastError = nil
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
            guard let display = content.displays.first else {
                lastError = "No display available for audio capture."
                return
            }

            let filter = SCContentFilter(display: display, excludingWindows: [])
            let configuration = SCStreamConfiguration()
            configuration.capturesAudio = true
            configuration.sampleRate = 48_000
            configuration.channelCount = 2
            configuration.excludesCurrentProcessAudio = true
            configuration.width = 2
            configuration.height = 2
            configuration.minimumFrameInterval = CMTime(value: 1, timescale: 1)
            configuration.queueDepth = 3

            guard requested else { return }
            let output = AudioOutput()
            output.sensitivity = sensitivity
            output.publish = { [weak self, weak output] result in
                guard let self, let output, self.output === output, self.requested else { return }
                self.spectrum = result
            }
            output.failed = { [weak self, weak output] message in
                guard let self, let output, self.output === output else { return }
                self.lastError = message
                self.clearStream()
            }
            self.output = output
            let stream = SCStream(filter: filter, configuration: configuration, delegate: output)
            self.stream = stream
            try stream.addStreamOutput(output, type: .audio, sampleHandlerQueue: queue)
            try await stream.startCapture()
            isCapturing = self.stream === stream
        } catch {
            lastError = error.localizedDescription
            clearStream()
        }
    }

    private func stopCapture() async {
        let active = stream
        clearStream()
        do { try await active?.stopCapture() }
        catch { lastError = error.localizedDescription }
    }

    private func clearStream() {
        if let stream, let output { try? stream.removeStreamOutput(output, type: .audio) }
        output = nil
        stream = nil
        isCapturing = false
        spectrum = .silent
    }
}

/// DSP state belongs to the serial sample queue. Callbacks are installed before capture.
private final class AudioOutput: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    var sensitivity: Float = 1
    var publish: (@MainActor @Sendable (AudioSpectrum) -> Void)?
    var failed: (@MainActor @Sendable (String) -> Void)?
    private let analyzer = SpectrumAnalyzer()
    private var smoothedLevels = AudioSpectrum.silent.levels
    private var smoothedWaveform = AudioSpectrum.silent.waveform
    private var silent = true

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        let message = error.localizedDescription
        Task { @MainActor [failed] in failed?(message) }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio, let samples = AudioSampleExtractor.extractFloatSamples(from: buffer) else { return }
        if silent && samples.allSatisfy({ $0 == 0 }) { return }
        let result = analyzer.analyze(samples: samples, sensitivity: sensitivity)

        smoothedLevels.smooth(toward: result.levels, factor: Constants.audioSmoothingFactor)
        smoothedWaveform.smooth(toward: result.waveform, factor: Constants.audioSmoothingFactor)

        let average = smoothedLevels.reduce(0, +) / Float(smoothedLevels.count)
        let bass = averageRange(smoothedLevels, 0..<8)
        let mid = averageRange(smoothedLevels, 8..<32)
        let treble = averageRange(smoothedLevels, 32..<smoothedLevels.count)
        let isActive = average > Constants.idleAudioThreshold

        silent = average < 0.00001 && samples.allSatisfy { $0 == 0 }
        let resultSpectrum = silent ? .silent : AudioSpectrum(
            levels: smoothedLevels,
            waveform: smoothedWaveform,
            averageLevel: average,
            bassLevel: bass,
            midLevel: mid,
            trebleLevel: treble,
            isActive: isActive
        )
        Task { @MainActor [publish] in publish?(resultSpectrum) }
    }

    private func averageRange(_ values: [Float], _ range: Range<Int>) -> Float {
        let slice = values[range]
        guard !slice.isEmpty else { return 0 }
        return slice.reduce(0, +) / Float(slice.count)
    }
}

enum AudioSampleExtractor {
    static func extractFloatSamples(from buffer: CMSampleBuffer) -> [Float]? {
        guard let format = buffer.formatDescription,
              let pcm = CMAudioFormatDescriptionGetStreamBasicDescription(format)?.pointee,
              pcm.mFormatID == kAudioFormatLinearPCM, buffer.numSamples > 0 else { return nil }
        let float = pcm.mFormatFlags & kAudioFormatFlagIsFloat != 0 && pcm.mBitsPerChannel == 32
        let signed = pcm.mFormatFlags & kAudioFormatFlagIsSignedInteger != 0 && pcm.mBitsPerChannel == 16
        guard float || signed else { return nil }
        let frames = min(buffer.numSamples, Constants.fftSize)
        return try? buffer.withAudioBufferList { buffers, _ -> [Float]? in
            var samples = [Float](repeating: 0, count: frames)
            var channels = 0
            // Each plane may contain one or more interleaved channels.
            for plane in buffers {
                let count = Int(plane.mNumberChannels)
                let bytes = float ? 4 : 2
                guard let data = plane.mData, count > 0,
                      frames * count * bytes <= Int(plane.mDataByteSize) else { return nil }
                channels += count
                for frame in samples.indices {
                    for channel in 0..<count {
                        let offset = (frame * count + channel) * bytes
                        let value = float
                            ? data.loadUnaligned(fromByteOffset: offset, as: Float.self)
                            : Float(data.loadUnaligned(fromByteOffset: offset, as: Int16.self)) / 32768
                        samples[frame] += value.isFinite ? value : 0
                    }
                }
            }
            guard channels > 0 else { return nil }
            for index in samples.indices { samples[index] /= Float(channels) }
            return samples
        }
    }
}
