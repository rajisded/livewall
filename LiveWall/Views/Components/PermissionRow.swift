import SwiftUI

/// Reusable permission status row for settings and onboarding.
struct PermissionRow: View {
    let title: String
    let subtitle: String
    let isGranted: Bool
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        HStack {
            Image(systemName: isGranted ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(isGranted ? .green : .secondary)
                .font(.title3)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if !isGranted {
                Button(actionTitle, action: action)
                    .controlSize(.small)
            }
        }
    }
}

/// Live theme color preview swatches.
struct ThemePreviewRow: View {
    let theme: ColorTheme

    var body: some View {
        HStack(spacing: 8) {
            ColorSwatch(color: Color(simd: theme.primary), label: "Primary")
            ColorSwatch(color: Color(simd: theme.secondary), label: "Secondary")
            ColorSwatch(color: Color(simd: theme.accent), label: "Accent")
            ColorSwatch(color: Color(simd: theme.background), label: "Background")
        }
    }
}

private struct ColorSwatch: View {
    let color: Color
    let label: String

    var body: some View {
        VStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 6)
                .fill(color)
                .frame(height: 32)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}
