import AppKit
import CoreImage
import simd

/// Extracts dominant colors from album artwork for dynamic theming.
enum ColorExtractor {
    /// Extract a cohesive palette from an image using area-weighted sampling.
    static func extractTheme(from image: NSImage, prefersDark: Bool) -> ColorTheme {
        guard let cgImage = image.cgImage else {
            return prefersDark ? .defaultDark : .defaultLight
        }

        let width = 48
        let height = 48
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ), let pixels = context.data?.assumingMemoryBound(to: UInt8.self) else {
            return prefersDark ? .defaultDark : .defaultLight
        }

        defer { withExtendedLifetime(context) {} }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var buckets: [SIMD3<Float>: Float] = [:]

        for y in stride(from: 0, to: height, by: 2) {
            for x in stride(from: 0, to: width, by: 2) {
                let offset = (y * width + x) * 4
                let r = Float(pixels[offset]) / 255.0
                let g = Float(pixels[offset + 1]) / 255.0
                let b = Float(pixels[offset + 2]) / 255.0

                // Quantize to reduce noise.
                let quantized = SIMD3(
                    (r * 8).rounded() / 8,
                    (g * 8).rounded() / 8,
                    (b * 8).rounded() / 8
                )

                let luminance = 0.299 * r + 0.587 * g + 0.114 * b
                let weight = 0.3 + luminance * 0.7
                buckets[quantized, default: 0] += weight
            }
        }

        let sorted = buckets.sorted { $0.value > $1.value }
        guard !sorted.isEmpty else {
            return prefersDark ? .defaultDark : .defaultLight
        }

        let primary = sorted[0].key
        let secondary = sorted.count > 1 ? sorted[1].key : rotateHue(primary, by: 0.15)
        let accent = sorted.count > 2 ? sorted[2].key : rotateHue(primary, by: -0.2)

        let background: SIMD3<Float>
        if prefersDark {
            background = primary * 0.12 + SIMD3(0.03, 0.04, 0.07)
        } else {
            background = primary * 0.08 + SIMD3(0.90, 0.91, 0.94)
        }

        return ColorTheme(
            primary: SIMD4(primary, 1.0),
            secondary: SIMD4(secondary, 1.0),
            accent: SIMD4(accent, 1.0),
            background: SIMD4(background, 1.0)
        )
    }

    /// Build a theme from audio spectrum energy when no artwork is available.
    static func extractTheme(fromSpectrum spectrum: [Float], prefersDark: Bool) -> ColorTheme {
        guard spectrum.count >= 32 else {
            return prefersDark ? .defaultDark : .defaultLight
        }

        let bass = average(spectrum, range: 0..<8)
        let mid = average(spectrum, range: 8..<32)
        let treble = average(spectrum, range: 32..<spectrum.count)

        let hue = 0.55 + bass * 0.25 - treble * 0.1
        let saturation = 0.45 + mid * 0.35
        let brightness = prefersDark ? 0.35 + treble * 0.25 : 0.55 + treble * 0.2

        let primary = hsvToRGB(h: hue, s: saturation, v: brightness)
        let secondary = hsvToRGB(h: hue + 0.12, s: saturation * 0.85, v: brightness * 1.1)
        let accent = hsvToRGB(h: hue - 0.18, s: min(saturation * 1.1, 1), v: min(brightness * 1.2, 1))
        let background = prefersDark
            ? SIMD3(0.04, 0.05, 0.09) + primary * 0.06
            : SIMD3(0.90, 0.91, 0.94) + primary * 0.04

        return ColorTheme(
            primary: SIMD4(primary, 1.0),
            secondary: SIMD4(secondary, 1.0),
            accent: SIMD4(accent, 1.0),
            background: SIMD4(background, 1.0)
        )
    }

    private static func average(_ values: [Float], range: Range<Int>) -> Float {
        let slice = values[range]
        guard !slice.isEmpty else { return 0 }
        return slice.reduce(0, +) / Float(slice.count)
    }

    private static func rotateHue(_ color: SIMD3<Float>, by amount: Float) -> SIMD3<Float> {
        var h: Float = 0, s: Float = 0, v: Float = 0
        rgbToHSV(color, h: &h, s: &s, v: &v)
        return hsvToRGB(h: h + amount, s: s, v: v)
    }

    private static func hsvToRGB(h: Float, s: Float, v: Float) -> SIMD3<Float> {
        let hue = h - floor(h)
        let i = Int(hue * 6)
        let f = hue * 6 - Float(i)
        let p = v * (1 - s)
        let q = v * (1 - f * s)
        let t = v * (1 - (1 - f) * s)

        switch i % 6 {
        case 0: return SIMD3(v, t, p)
        case 1: return SIMD3(q, v, p)
        case 2: return SIMD3(p, v, t)
        case 3: return SIMD3(p, q, v)
        case 4: return SIMD3(t, p, v)
        default: return SIMD3(v, p, q)
        }
    }

    private static func rgbToHSV(_ color: SIMD3<Float>, h: inout Float, s: inout Float, v: inout Float) {
        let maxC = max(color.x, color.y, color.z)
        let minC = min(color.x, color.y, color.z)
        let delta = maxC - minC

        v = maxC
        s = maxC == 0 ? 0 : delta / maxC

        if delta == 0 {
            h = 0
        } else if maxC == color.x {
            h = (color.y - color.z) / delta
        } else if maxC == color.y {
            h = 2 + (color.z - color.x) / delta
        } else {
            h = 4 + (color.x - color.y) / delta
        }
        h /= 6
        if h < 0 { h += 1 }
    }
}
