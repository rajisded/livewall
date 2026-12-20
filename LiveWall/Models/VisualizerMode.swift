import Foundation

/// Available visualizer rendering modes.
enum VisualizerMode: String, CaseIterable, Identifiable, Codable {
    case fluidWaveform
    case circularBars
    case particleField
    case glowingOrbs
    case flowingGradients
    case ditherWaves
    case pixelSpectrum

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .fluidWaveform: return "Fluid Waveform"
        case .circularBars: return "Circular Bars"
        case .particleField: return "Particle Field"
        case .glowingOrbs: return "Glowing Orbs"
        case .flowingGradients: return "Flowing Gradients"
        case .ditherWaves: return "Dither Waves"
        case .pixelSpectrum: return "Pixel Spectrum"
        }
    }

    var iconName: String {
        switch self {
        case .fluidWaveform: return "waveform.path"
        case .circularBars: return "circle.grid.cross"
        case .particleField: return "sparkles"
        case .glowingOrbs: return "circle.hexagongrid.fill"
        case .flowingGradients: return "paintbrush.pointed.fill"
        case .ditherWaves: return "dot.radiowaves.left.and.right"
        case .pixelSpectrum: return "chart.bar.fill"
        }
    }

    var description: String {
        switch self {
        case .fluidWaveform:
            return "Symmetric LED waveform with silk ribbons and hot peaks."
        case .circularBars:
            return "Radial segmented pixel halo pulsing with the beat."
        case .particleField:
            return "Crisp stardust motes drifting over a dithered lattice."
        case .glowingOrbs:
            return "Luminous orbs rendered through a fine pixel matrix."
        case .flowingGradients:
            return "Domain-warped liquid gradients with Bayer dithering."
        case .ditherWaves:
            return "Jewel-toned dithered light waves radiating from the beat."
        case .pixelSpectrum:
            return "Stacked LED frequency columns with glowing peak caps."
        }
    }
}
