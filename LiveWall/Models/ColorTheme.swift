import simd
import SwiftUI

/// Dynamic color palette extracted from album art or audio spectrum.
struct ColorTheme: Equatable, Codable {
    var primary: SIMD4<Float>
    var secondary: SIMD4<Float>
    var accent: SIMD4<Float>
    var background: SIMD4<Float>

    static let defaultDark = ColorTheme(
        primary: SIMD4(0.35, 0.55, 0.95, 1.0),
        secondary: SIMD4(0.55, 0.35, 0.85, 1.0),
        accent: SIMD4(0.25, 0.75, 0.85, 1.0),
        background: SIMD4(0.04, 0.05, 0.09, 1.0)
    )

    static let defaultLight = ColorTheme(
        primary: SIMD4(0.45, 0.65, 0.95, 1.0),
        secondary: SIMD4(0.75, 0.55, 0.90, 1.0),
        accent: SIMD4(0.35, 0.80, 0.90, 1.0),
        background: SIMD4(0.92, 0.93, 0.96, 1.0)
    )

    var swiftUIPrimary: Color {
        Color(red: Double(primary.x), green: Double(primary.y), blue: Double(primary.z))
    }

    var swiftUISecondary: Color {
        Color(red: Double(secondary.x), green: Double(secondary.y), blue: Double(secondary.z))
    }

    var swiftUIAccent: Color {
        Color(red: Double(accent.x), green: Double(accent.y), blue: Double(accent.z))
    }

    /// Smoothly interpolate toward a target theme.
    func interpolated(toward target: ColorTheme, factor: Float) -> ColorTheme {
        let t = min(max(factor, 0), 1)
        return ColorTheme(
            primary: mix(primary, target.primary, t: t),
            secondary: mix(secondary, target.secondary, t: t),
            accent: mix(accent, target.accent, t: t),
            background: mix(background, target.background, t: t)
        )
    }

    private func mix(_ a: SIMD4<Float>, _ b: SIMD4<Float>, t: Float) -> SIMD4<Float> {
        a + (b - a) * t
    }
}
