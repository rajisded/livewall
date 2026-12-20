import AppKit
import simd
import SwiftUI

extension NSImage {
    /// Convert to CGImage for pixel sampling.
    var cgImage: CGImage? {
        var rect = CGRect(origin: .zero, size: size)
        return cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }
}

extension Color {
    init(simd color: SIMD4<Float>) {
        self.init(red: Double(color.x), green: Double(color.y), blue: Double(color.z), opacity: Double(color.w))
    }
}

extension Float {
    /// Exponential smoothing for audio/visual values.
    func smoothed(toward target: Float, factor: Float) -> Float {
        self + (target - self) * factor
    }
}

extension Array where Element == Float {
    mutating func smooth(toward target: [Float], factor: Float) {
        let count = Swift.min(count, target.count)
        for index in 0..<count {
            self[index] = self[index].smoothed(toward: target[index], factor: factor)
        }
    }
}
