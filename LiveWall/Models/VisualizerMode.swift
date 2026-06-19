import Foundation

/// Available visualizer rendering modes.
enum VisualizerMode: String, CaseIterable, Identifiable, Codable {
    case fluidWaveform
    case circularBars
    case particleField
    case glowingOrbs
    case flowingGradients

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .fluidWaveform: return "Fluid Waveform"
        case .circularBars: return "Circular Bars"
        case .particleField: return "Particle Field"
        case .glowingOrbs: return "Glowing Orbs"
        case .flowingGradients: return "Flowing Gradients"
        }
    }

    var iconName: String {
        switch self {
        case .fluidWaveform: return "waveform.path"
        case .circularBars: return "circle.grid.cross"
        case .particleField: return "sparkles"
        case .glowingOrbs: return "circle.hexagongrid.fill"
        case .flowingGradients: return "paintbrush.pointed.fill"
        }
    }

    var description: String {
        switch self {
        case .fluidWaveform:
            return "Smooth, cinematic waveform ribbons with soft glow."
        case .circularBars:
            return "Symmetric radial bars pulsing with the beat."
        case .particleField:
            return "Reactive particles drifting through depth."
        case .glowingOrbs:
            return "Luminous orbs that breathe with the music."
        case .flowingGradients:
            return "Abstract color fields flowing like liquid light."
        }
    }
}
