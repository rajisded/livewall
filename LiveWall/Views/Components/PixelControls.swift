import SwiftUI

// MARK: - Pixel Toggle (Ported from PixelToggle.tsx)

struct PixelToggle: View {
    @Binding var isOn: Bool
    var tint: Color = Color(red: 0.22, green: 0.84, blue: 0.48)

    @State private var isPressed = false
    @State private var isTravelling = false
    @State private var trailProgress: CGFloat = 0
    @State private var trailDirection: CGFloat = 1

    private let trackWidth: CGFloat = 52
    private let trackHeight: CGFloat = 28
    private let inset: CGFloat = 3

    private var knobBase: CGFloat { trackHeight - inset * 2 }
    private var knobWidth: CGFloat { (isPressed || isTravelling) ? knobBase + 6 : knobBase }
    private var knobX: CGFloat { isOn ? trackWidth - inset * 2 - knobWidth : 0 }

    var body: some View {
        Button {
            triggerToggle()
        } label: {
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(isOn ? tint : Color.primary.opacity(0.14))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(Color.white.opacity(isOn ? 0.22 : 0.10), lineWidth: 0.5)
                    )

                // Pixel afterglow trail behind the sliding knob
                Canvas { context, size in
                    guard trailProgress > 0.01 else { return }
                    let pitch: CGFloat = 3.5
                    let cell: CGFloat = 2.4
                    let cols = Int(size.width / pitch)
                    let rows = Int(size.height / pitch)
                    for row in 0..<rows {
                        for col in 0..<cols {
                            let fx = (CGFloat(col) + 0.5) / CGFloat(max(cols, 1))
                            let behind = trailDirection > 0 ? (0.78 - fx) : (fx - 0.22)
                            guard behind > 0 else { continue }
                            let hash = abs(sin(Double(col * 37 + row * 91) * 12.9898) * 43758.5453)
                            let rnd = hash - floor(hash)
                            let strength = max(0, (1.0 - behind * 1.45) * Double(trailProgress))
                            if rnd < strength * 1.1 {
                                let rect = CGRect(
                                    x: CGFloat(col) * pitch + (pitch - cell) * 0.5,
                                    y: CGFloat(row) * pitch + (pitch - cell) * 0.5,
                                    width: cell,
                                    height: cell
                                )
                                context.fill(
                                    Path(roundedRect: rect, cornerRadius: 0.6),
                                    with: .color(.white.opacity(0.35 + strength * 0.65))
                                )
                            }
                        }
                    }
                }
                .padding(inset)
                .allowsHitTesting(false)

                RoundedRectangle(cornerRadius: knobBase / 2, style: .continuous)
                    .fill(Color.white)
                    .shadow(color: .black.opacity(0.22), radius: 2, y: 1)
                    .frame(width: knobWidth, height: knobBase)
                    .offset(x: knobX)
                    .padding(inset)
            }
            .frame(width: trackWidth, height: trackHeight)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onLongPressGesture(minimumDuration: 0, pressing: { pressing in
            withAnimation(.spring(response: 0.22, dampingFraction: 0.72)) {
                isPressed = pressing
            }
        }, perform: {})
        .accessibilityLabel("Toggle")
        .accessibilityValue(isOn ? "On" : "Off")
    }

    private func triggerToggle() {
        let next = !isOn
        trailDirection = next ? 1 : -1
        isTravelling = true
        trailProgress = 1.0
        withAnimation(.spring(response: 0.30, dampingFraction: 0.70)) {
            isOn = next
        }
        withAnimation(.easeOut(duration: 0.38)) {
            trailProgress = 0
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(240))
            withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                isTravelling = false
            }
        }
    }
}

// MARK: - Pixel Slider (Ported from PixelSlider.tsx)

struct PixelSlider: View {
    @Binding var value: Double
    var range: ClosedRange<Double>
    var tickCount: Int = 33
    var accent: Color = .white
    var label: String = "Value"
    var readoutFormat: (Double) -> String = { String(format: "%.1f×", $0) }

    @State private var hoverIndex: Double?
    @State private var isDragging = false

    private var span: Double { max(range.upperBound - range.lowerBound, 0.0001) }
    private var normalized: Double { min(max((value - range.lowerBound) / span, 0), 1) }

    var body: some View {
        HStack(spacing: 12) {
            GeometryReader { geo in
                Canvas { context, size in
                    let count = max(2, tickCount)
                    let step = size.width / CGFloat(count - 1)
                    let tickWidth = max(2.0, min(2.8, step * 0.48))
                    let midY = size.height * 0.5
                    let thumb = normalized * Double(count - 1)
                    let focus = hoverIndex ?? (isDragging ? thumb : nil)

                    for i in 0..<count {
                        let dist = focus.map { abs(Double(i) - $0) } ?? 99.0
                        let lift = exp(-(dist * dist) / 9.5)
                        let lit = Double(i) <= thumb + 0.001
                        let isThumb = abs(Double(i) - round(thumb)) < 0.01

                        let baseH: CGFloat = 8
                        let riseH: CGFloat = 10
                        let height = baseH + CGFloat(lift) * riseH + (isThumb && isDragging ? 3 : 0)
                        let x = CGFloat(i) * step - tickWidth * 0.5
                        let rect = CGRect(x: x, y: midY - height * 0.5, width: tickWidth, height: height)

                        let near = exp(-pow(Double(i) - thumb, 2) / 16.0)
                        let glowAlpha = lit && (isDragging || isThumb) ? (0.35 + near * 0.45) : 0
                        if glowAlpha > 0.05 {
                            let glowRect = rect.insetBy(dx: -2.0, dy: -2.0)
                            context.fill(
                                Path(roundedRect: glowRect, cornerRadius: 2.0),
                                with: .color(accent.opacity(glowAlpha * 0.28))
                            )
                        }

                        let fillColor: Color
                        if lit {
                            fillColor = isThumb ? Color.white : accent.opacity(0.88)
                        } else {
                            fillColor = Color.primary.opacity(0.18 + lift * 0.22)
                        }
                        context.fill(
                            Path(roundedRect: rect, cornerRadius: tickWidth * 0.35),
                            with: .color(fillColor)
                        )
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { gesture in
                            isDragging = true
                            let frac = min(max(gesture.location.x / max(geo.size.width, 1), 0), 1)
                            hoverIndex = Double(frac) * Double(max(2, tickCount) - 1)
                            value = range.lowerBound + Double(frac) * span
                        }
                        .onEnded { _ in
                            isDragging = false
                        }
                )
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let location):
                        let frac = min(max(location.x / max(geo.size.width, 1), 0), 1)
                        hoverIndex = Double(frac) * Double(max(2, tickCount) - 1)
                    case .ended:
                        if !isDragging { hoverIndex = nil }
                    }
                }
            }
            .frame(height: 22)

            Text(readoutFormat(value))
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(.primary.opacity(0.85))
                .frame(minWidth: 38, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(readoutFormat(value))
    }
}

// MARK: - Pixel Mode Switch (Ported from PixelModeSwitch.tsx)

struct PixelModeSwitch<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let label: (Option) -> String
    var icon: ((Option) -> String)? = nil

    @Namespace private var thumbNS

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                        selection = option
                    }
                } label: {
                    HStack(spacing: 5) {
                        if let icon {
                            Image(systemName: icon(option))
                                .font(.system(size: 10, weight: .semibold))
                        }
                        Text(label(option))
                            .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .frame(maxWidth: .infinity)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Color.primary.opacity(0.14))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5)
                                )
                                .matchedGeometryEffect(id: "thumb", in: thumbNS)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.07))
        )
    }
}

// MARK: - Pixel Day/Night Switch (Ported from PixelDayNight.tsx)

struct PixelDayNightSwitch: View {
    @Binding var prefersDark: Bool

    private let moon = [
        "..#....",
        ".#.....",
        "##.....",
        "###....",
        "####..#",
        ".#####.",
        "..###.."
    ]

    private let sun = [
        "...#...",
        ".#...#.",
        "..###..",
        "#.###.#",
        "..###..",
        ".#...#.",
        "...#..."
    ]

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.36, dampingFraction: 0.70)) {
                prefersDark.toggle()
            }
        } label: {
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(Color.primary.opacity(0.10))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
                    )

                Circle()
                    .fill(prefersDark ? Color.white : Color(red: 0.09, green: 0.09, blue: 0.11))
                    .frame(width: 22, height: 22)
                    .overlay {
                        Canvas { context, size in
                            let pattern = prefersDark ? moon : sun
                            let cell = size.width / 7.0
                            let gap = cell * 0.22
                            let dotColor = prefersDark
                                ? Color(red: 0.08, green: 0.08, blue: 0.12)
                                : Color(red: 1.0, green: 0.82, blue: 0.24)
                            for (y, row) in pattern.enumerated() {
                                for (x, char) in row.enumerated() where char == "#" {
                                    let rect = CGRect(
                                        x: CGFloat(x) * cell + gap * 0.5,
                                        y: CGFloat(y) * cell + gap * 0.5,
                                        width: cell - gap,
                                        height: cell - gap
                                    )
                                    context.fill(
                                        Path(roundedRect: rect, cornerRadius: 0.5),
                                        with: .color(dotColor)
                                    )
                                }
                            }
                        }
                        .padding(4)
                    }
                    .offset(x: prefersDark ? 2 : 24)
            }
            .frame(width: 48, height: 26)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(prefersDark ? "Dark Appearance (click for Light)" : "Light Appearance (click for Dark)")
        .accessibilityLabel("Appearance")
        .accessibilityValue(prefersDark ? "Dark" : "Light")
    }
}

// MARK: - Pixel Status Lights Matrix (Ported from PixelThinkingLights.tsx)

struct PixelStatusLights: View {
    var isActive: Bool
    var isEnabled: Bool
    var accent: Color

    private let activePattern = [
        "..#.#..",
        ".##.##.",
        "#######",
        ".#####.",
        ".##.##.",
        "..#.#..",
        "...#..."
    ]

    private let idlePattern = [
        ".......",
        "...#...",
        "..###..",
        ".#.#.#.",
        "..###..",
        "...#...",
        "......."
    ]

    private let offPattern = [
        ".......",
        ".......",
        "..#.#..",
        "...#...",
        "..#.#..",
        ".......",
        "......."
    ]

    var body: some View {
        let color: Color = !isEnabled ? .secondary : (isActive ? accent : Color(red: 0.45, green: 0.55, blue: 0.95))
        let pattern = !isEnabled ? offPattern : (isActive ? activePattern : idlePattern)

        Canvas { context, size in
            let grid = 7
            let step = size.width / CGFloat(grid)
            let gap = step * 0.24
            let cellSize = step - gap

            for row in 0..<grid {
                let chars = Array(pattern[row])
                for col in 0..<grid {
                    let lit = chars[col] == "#"
                    let rect = CGRect(
                        x: CGFloat(col) * step + gap * 0.5,
                        y: CGFloat(row) * step + gap * 0.5,
                        width: cellSize,
                        height: cellSize
                    )
                    if lit && isEnabled {
                        context.fill(
                            Path(roundedRect: rect.insetBy(dx: -1.0, dy: -1.0), cornerRadius: 1.4),
                            with: .color(color.opacity(isActive ? 0.32 : 0.16))
                        )
                    }
                    let fillOpacity: Double = lit ? (isEnabled ? 1.0 : 0.45) : 0.10
                    let fillColor: Color = lit ? (isActive ? color : color.opacity(0.85)) : Color.white
                    context.fill(
                        Path(roundedRect: rect, cornerRadius: 1.0),
                        with: .color(fillColor.opacity(fillOpacity))
                    )
                }
            }
        }
        .frame(width: 34, height: 34)
        .padding(5)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(color.opacity(isEnabled ? 0.28 : 0.10), lineWidth: 0.75)
                )
        )
    }
}

// MARK: - Pixel Waveform Strip (Ported from PixelVoiceNote.tsx)

struct PixelWaveformStrip: View {
    var mode: VisualizerMode
    var primary: Color
    var secondary: Color
    var accent: Color
    var isActive: Bool

    var body: some View {
        Canvas { context, size in
            let cols = 21
            let rows = 9
            let mid = rows / 2
            let pitchX = size.width / CGFloat(cols)
            let pitchY = size.height / CGFloat(rows)
            let cell = min(pitchX, pitchY) * 0.72

            for col in stride(from: 0, to: cols, by: 2) {
                let t = Double(col) / Double(max(cols - 1, 1))
                let seed: Double
                switch mode {
                case .fluidWaveform: seed = sin(t * .pi * 2.2) * 0.65 + 0.35
                case .circularBars: seed = sin(t * .pi) * 0.85 + 0.15
                case .particleField: seed = 0.25 + 0.75 * abs(sin(t * 7.5))
                case .glowingOrbs: seed = 0.3 + 0.7 * pow(sin(t * .pi * 1.5), 2)
                case .flowingGradients: seed = 0.45 + 0.45 * sin(t * .pi * 1.8 + 0.4)
                case .ditherWaves: seed = 0.3 + 0.7 * abs(cos(t * .pi * 2.6))
                case .pixelSpectrum: seed = 0.25 + 0.75 * (1.0 - abs(t * 2.0 - 1.0) * 0.75)
                }
                let energy = isActive ? seed : (seed * 0.68)
                let half = max(0, Int(round(energy * Double(mid))))
                let baseColor = col < 7 ? primary : (col < 14 ? secondary : accent)

                for row in 0..<rows {
                    let dist = abs(row - mid)
                    let rect = CGRect(
                        x: CGFloat(col) * pitchX + (pitchX - cell) * 0.5,
                        y: CGFloat(row) * pitchY + (pitchY - cell) * 0.5,
                        width: cell,
                        height: cell
                    )
                    if dist <= half {
                        let isPeak = dist == half && half >= 2
                        let color = isPeak ? Color.white : baseColor
                        let alpha = isPeak ? 0.95 : (0.52 + 0.4 * (1.0 - Double(dist) / Double(max(half, 1))))
                        context.fill(Path(roundedRect: rect, cornerRadius: 0.9), with: .color(color.opacity(alpha)))
                    } else if row == mid {
                        context.fill(Path(roundedRect: rect, cornerRadius: 0.9), with: .color(Color.white.opacity(0.2)))
                    }
                }
            }
        }
    }
}

// MARK: - Pixel Mini Spectrum Preview (Ported from PixelBars.tsx)

struct PixelMiniSpectrum: View {
    var primary: Color
    var secondary: Color
    var accent: Color

    var body: some View {
        Canvas { context, size in
            let cols = 18
            let rows = 8
            let stepX = size.width / CGFloat(cols)
            let stepY = size.height / CGFloat(rows)
            let cellW = stepX * 0.72
            let cellH = stepY * 0.68

            for col in 0..<cols {
                let t = Double(col) / Double(max(cols - 1, 1))
                let heightVal = 0.25 + 0.75 * abs(sin(t * 4.7 + 0.4) * cos(t * 2.1 - 0.3))
                let litRows = max(1, Int(round(heightVal * Double(rows))))

                for row in 0..<rows {
                    let inverted = rows - 1 - row
                    let rect = CGRect(
                        x: CGFloat(col) * stepX + (stepX - cellW) * 0.5,
                        y: CGFloat(inverted) * stepY + (stepY - cellH) * 0.5,
                        width: cellW,
                        height: cellH
                    )
                    if row < litRows {
                        let band = Double(row) / Double(rows)
                        let base = band < 0.45 ? primary : (band < 0.75 ? secondary : accent)
                        let isTop = row == litRows - 1
                        let colFill = isTop ? Color.white : base
                        let opacity = isTop ? 0.95 : (0.4 + 0.6 * Double(row + 1) / Double(litRows))
                        context.fill(Path(roundedRect: rect, cornerRadius: 1.0), with: .color(colFill.opacity(opacity)))
                    } else {
                        context.fill(Path(roundedRect: rect, cornerRadius: 1.0), with: .color(Color.primary.opacity(0.06)))
                    }
                }
            }
        }
        .frame(height: 44)
    }
}
