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
final class AudioCaptureManager: ObservableObject {
    @Published private(set) var spectrum: AudioSpectrum = .silent
    @Published private(set) var isCapturing = false
    @Published private(set) var lastError: String?

    private let analyzer = SpectrumAnalyzer()
    private let processingQueue = DispatchQueue(label: "com.livewall.audio.process", qos: .userInteractive)
    private var stream: SCStream?
    private var smoothedLevels = Array(repeating: Float(0), count: Constants.spectrumBarCount)
    private var smoothedWaveform = Array(repeating: Float(0), count: Constants.waveformSampleCount)
    private var sensitivity: Float = 1.0

    func updateSensitivity(_ value: Double) {
        sensitivity = Float(value)
    }

    func startCapture() async {
        guard !isCapturing else { return }
        lastError = nil

        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
            guard let display = content.displays.first else {
                lastError = "No display available for audio capture."
                return
            }

            let filter = SCContentFilter(display: display, excludingWindows: [], exceptingApps: [])
            let configuration = SCStreamConfiguration()
            configuration.capturesAudio = true
            configuration.sampleRate = 48_000
            configuration.channelCount = 2
            configuration.excludesCurrentProcessAudio = true
            configuration.width = 2
            configuration.height = 2
            configuration.minimumFrameInterval = CMTime(value: 1, timescale: 1)
            configuration.queueDepth = 3

            let stream = SCStream(filter: filter, configuration: configuration, delegate: nil)
            try stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: processingQueue)

            try await stream.startCapture()
            self.stream = stream
            isCapturing = true
        } catch {
            lastError = "Failed to start audio capture: \(error.localizedDescription). Grant Screen Recording permission in System Settings."
            isCapturing = false
        }
    }

    func stopCapture() async {
        if let stream {
            do {
                try await stream.stopCapture()
            } catch {
                lastError = error.localizedDescription
            }
        }
        stream = nil
        isCapturing = false
        spectrum = .silent
        smoothedLevels = Array(repeating: 0, count: Constants.spectrumBarCount)
        smoothedWaveform = Array(repeating: 0, count: Constants.waveformSampleCount)
    }

    fileprivate func processSamples(_ samples: [Float]) {
        let result = analyzer.analyze(samples: samples, sensitivity: sensitivity)

        smoothedLevels.smooth(toward: result.levels, factor: Constants.audioSmoothingFactor)
        smoothedWaveform.smooth(toward: result.waveform, factor: Constants.audioSmoothingFactor)

        let average = smoothedLevels.reduce(0, +) / Float(smoothedLevels.count)
        let bass = averageRange(smoothedLevels, 0..<8)
        let mid = averageRange(smoothedLevels, 8..<32)
        let treble = averageRange(smoothedLevels, 32..<smoothedLevels.count)
        let isActive = average > Constants.idleAudioThreshold

        spectrum = AudioSpectrum(
            levels: smoothedLevels,
            waveform: smoothedWaveform,
            averageLevel: average,
            bassLevel: bass,
            midLevel: mid,
            trebleLevel: treble,
            isActive: isActive
        )
    }

    private func averageRange(_ values: [Float], _ range: Range<Int>) -> Float {
        let slice = values[range]
        guard !slice.isEmpty else { return 0 }
        return slice.reduce(0, +) / Float(slice.count)
    }
}

// MARK: - SCStreamOutput

extension AudioCaptureManager: SCStreamOutput {
    nonisolated func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio else { return }
        guard let samples = AudioSampleExtractor.extractFloatSamples(from: sampleBuffer), !samples.isEmpty else { return }

        Task { @MainActor [weak self] in
            self?.processSamples(samples)
        }
    }
}

/// Extracts normalized float PCM samples from a ScreenCaptureKit audio buffer.
enum AudioSampleExtractor {
    static func extractFloatSamples(from sampleBuffer: CMSampleBuffer) -> [Float]? {
        guard let formatDescription = CMSampleBufferGetFormatDescription(sampleBuffer),
              let streamDescription = CMAudioFormatDescriptionGetStreamBasicDescription(formatDescription) else {
            return nil
        }

        let asbd = streamDescription.pointee
        guard let dataBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) else { return nil }

        var length = 0
        var dataPointer: UnsafeMutablePointer<Int8>?
        guard CMBlockBufferGetDataPointer(
            dataBuffer,
            atOffset: 0,
            lengthAtOffsetOut: nil,
            totalLengthOut: &length,
            dataPointerOut: &dataPointer
        ) == noErr, let dataPointer else {
            return nil
        }

        let channels = Int(asbd.mChannelsPerFrame)
        let isFloat = (asbd.mFormatFlags & kAudioFormatFlagIsFloat) != 0
        let bitsPerChannel = Int(asbd.mBitsPerChannel)
        let bytesPerFrame = max(Int(asbd.mBytesPerFrame), 1)
        let frameCount = length / bytesPerFrame

        var samples = [Float]()
        samples.reserveCapacity(min(frameCount, Constants.fftSize))

        if isFloat && bitsPerChannel == 32 {
            dataPointer.withMemoryRebound(to: Float.self, capacity: frameCount * channels) { floatPtr in
                for frame in 0..<min(frameCount, Constants.fftSize) {
                    var sum: Float = 0
                    for channel in 0..<channels {
                        sum += floatPtr[frame * channels + channel]
                    }
                    samples.append(sum / Float(channels))
                }
            }
        } else if bitsPerChannel == 16 {
            dataPointer.withMemoryRebound(to: Int16.self, capacity: frameCount * channels) { intPtr in
                for frame in 0..<min(frameCount, Constants.fftSize) {
                    var sum: Float = 0
                    for channel in 0..<channels {
                        sum += Float(intPtr[frame * channels + channel]) / Float(Int16.max)
                    }
                    samples.append(sum / Float(channels))
                }
            }
        }

        return samples.isEmpty ? nil : samples
    }
}
