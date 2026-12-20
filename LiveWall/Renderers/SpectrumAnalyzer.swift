import Accelerate
import Foundation

/// Performs real-time FFT analysis on audio samples for visualization.
final class SpectrumAnalyzer {
    private let fftSize: Int
    private let log2n: vDSP_Length
    private let fftSetup: FFTSetup
    private var windowed: [Float]
    private var dbValues: [Float]
    private var normalized: [Float]
    private var window: [Float]
    private var realBuffer: [Float]
    private var imagBuffer: [Float]
    private var magnitudes: [Float]

    init(fftSize: Int = Constants.fftSize) {
        precondition(fftSize.nonzeroBitCount == 1 && fftSize >= Constants.waveformSampleCount)
        windowed = Array(repeating: 0, count: fftSize)
        dbValues = Array(repeating: 0, count: fftSize / 2)
        normalized = dbValues
        self.fftSize = fftSize
        self.log2n = vDSP_Length(log2(Float(fftSize)))
        self.fftSetup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2))!
        self.window = [Float](repeating: 0, count: fftSize)
        self.realBuffer = [Float](repeating: 0, count: fftSize / 2)
        self.imagBuffer = [Float](repeating: 0, count: fftSize / 2)
        self.magnitudes = [Float](repeating: 0, count: fftSize / 2)

        vDSP_hann_window(&window, vDSP_Length(fftSize), Int32(vDSP_HANN_NORM))
    }

    deinit {
        vDSP_destroy_fftsetup(fftSetup)
    }

    struct AnalysisResult {
        var levels: [Float]
        var waveform: [Float]
    }

    func analyze(samples: [Float], sensitivity: Float) -> AnalysisResult {
        var input = samples
        if input.count < fftSize {
            input.append(contentsOf: Array(repeating: 0, count: fftSize - input.count))
        } else if input.count > fftSize {
            input = Array(input.prefix(fftSize))
        }

        vDSP_vmul(input, 1, window, 1, &windowed, 1, vDSP_Length(fftSize))

        realBuffer.withUnsafeMutableBufferPointer { realPtr in
            imagBuffer.withUnsafeMutableBufferPointer { imagPtr in
                var split = DSPSplitComplex(realp: realPtr.baseAddress!, imagp: imagPtr.baseAddress!)
                windowed.withUnsafeBufferPointer { ptr in
                    ptr.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: fftSize / 2) { complexPtr in
                        vDSP_ctoz(complexPtr, 2, &split, 1, vDSP_Length(fftSize / 2))
                    }
                }
                vDSP_fft_zrip(fftSetup, &split, 1, log2n, FFTDirection(FFT_FORWARD))
            }
        }

        var scale: Float = 1.0 / Float(fftSize)
        vDSP_vsmul(realBuffer, 1, &scale, &realBuffer, 1, vDSP_Length(fftSize / 2))
        vDSP_vsmul(imagBuffer, 1, &scale, &imagBuffer, 1, vDSP_Length(fftSize / 2))

        realBuffer.withUnsafeMutableBufferPointer { realPtr in
            imagBuffer.withUnsafeMutableBufferPointer { imagPtr in
                var split = DSPSplitComplex(realp: realPtr.baseAddress!, imagp: imagPtr.baseAddress!)
                vDSP_zvmags(&split, 1, &magnitudes, 1, vDSP_Length(fftSize / 2))
            }
        }

        var one: Float = 1.0
        vDSP_vdbcon(magnitudes, 1, &one, &dbValues, 1, vDSP_Length(fftSize / 2), 0)

        // Normalize dB range roughly -80...0 to 0...1
        var offset: Float = 80.0
        var divisor: Float = 80.0
        vDSP_vsadd(dbValues, 1, &offset, &normalized, 1, vDSP_Length(fftSize / 2))
        vDSP_vsdiv(normalized, 1, &divisor, &normalized, 1, vDSP_Length(fftSize / 2))

        for index in normalized.indices {
            normalized[index] = min(max(normalized[index] * sensitivity, 0), 1)
        }

        let barCount = Constants.spectrumBarCount
        var levels = [Float](repeating: 0, count: barCount)
        let binsPerBar = max(1, (fftSize / 2) / barCount)

        for bar in 0..<barCount {
            let start = bar * binsPerBar
            let end = min(start + binsPerBar, normalized.count)
            let slice = normalized[start..<end]
            levels[bar] = slice.reduce(0, +) / Float(slice.count)
        }

        // Logarithmic emphasis for perceptually pleasing response.
        for index in levels.indices {
            levels[index] = powf(levels[index], 0.75)
        }

        let waveformCount = Constants.waveformSampleCount
        var waveform = [Float](repeating: 0, count: waveformCount)
        let step = max(1, input.count / waveformCount)
        for index in 0..<waveformCount {
            let sample = input[index * step]
            waveform[index] = min(max(abs(sample) * sensitivity * 2.5, 0), 1)
        }

        return AnalysisResult(levels: levels, waveform: waveform)
    }
}
