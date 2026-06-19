import AppKit
import simd
import SwiftUI

extension NSImage {
    /// Resize image for efficient color extraction and GPU upload.
    func resized(to size: NSSize) -> NSImage {
        let image = NSImage(size: size)
        image.lockFocus()
        defer { image.unlockFocus() }
        draw(in: NSRect(origin: .zero, size: size),
             from: NSRect(origin: .zero, size: self.size),
             operation: .copy,
             fraction: 1.0)
        return image
    }

    /// Convert to CGImage for pixel sampling.
    var cgImage: CGImage? {
        var rect = CGRect(origin: .zero, size: size)
        return cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }
}

extension SIMD4 where Scalar == Float {
    init(_ color: NSColor) {
        let rgb = color.usingColorSpace(.sRGB) ?? color
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        rgb.getRed(&r, green: &g, blue: &b, alpha: &a)
        self.init(Float(r), Float(g), Float(b), Float(a))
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
