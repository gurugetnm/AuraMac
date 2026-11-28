// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public enum ReactiveEffect: String, Codable, CaseIterable, Sendable {
    case bass = "Bass Pulse", beat = "Beat Flash", spectrum = "Frequency Spectrum"
    case rainbow = "Rainbow Pulse", volume = "Volume Reactive", custom = "Custom Colour Pulse"
}
public enum SilenceBehavior: String, Codable, CaseIterable, Sendable { case off = "Turn off", minimum = "Minimum brightness", hold = "Hold last colour" }
public struct AudioSettings: Codable, Sendable {
    public var source = "System audio"
    public var effect = ReactiveEffect.bass
    public var sensitivity: Double = 1.5
    public var smoothing: Double = 0.5
    public var minimumBrightness: Double = 0
    public var maximumBrightness: Double = 1
    public var beatSensitivity: Double = 1.5
    public var noiseGate: Double = 0.008
    public var silence = SilenceBehavior.off
    public var color = "A58AFF"
    public init() {}
    public func sanitized() -> Self {
        var s = self
        func clamp(_ x: Double, _ range: ClosedRange<Double>, _ fallback: Double) -> Double { x.isFinite ? min(range.upperBound, max(range.lowerBound, x)) : fallback }
        s.sensitivity = clamp(sensitivity, 0.2...5, 1.5)
        s.smoothing = clamp(smoothing, 0...1, 0.5)
        s.minimumBrightness = clamp(minimumBrightness, 0...1, 0)
        s.maximumBrightness = max(s.minimumBrightness, clamp(maximumBrightness, 0...1, 1))
        s.beatSensitivity = clamp(beatSensitivity, 1.05...3, 1.5)
        s.noiseGate = clamp(noiseGate, 0...0.1, 0.008)
        s.color = (try? RGB(hex: color).hex) ?? "A58AFF"
        if source != "Microphone" { s.source = "System audio" }
        return s
    }
}

public struct AudioFeatures: Sendable {
    public var rms: Double = 0
    public var peak: Double = 0
    public var bass: Double = 0
    public var mids: Double = 0
    public var treble: Double = 0
    public var level: Double = 0
    public var beat = false
    public var silent = true
    public var dominantFrequency: Double = 0
    public var spectrum = [Double](repeating: 0, count: 32)
    public var waveform = [Double](repeating: 0, count: 64)
    public init() {}
}

public enum EffectRenderer {
    public static func mix(_ a: RGB, _ b: RGB, _ amount: Double) -> RGB {
        let t = min(1, max(0, amount))
        func channel(_ x: UInt8, _ y: UInt8) -> UInt8 { UInt8((Double(x) * (1 - t) + Double(y) * t).rounded()) }
        return RGB(red: channel(a.red,b.red), green: channel(a.green,b.green), blue: channel(a.blue,b.blue))
    }
    public static func scale(_ color: RGB, _ value: Double) -> RGB {
        mix(RGB(red: 0, green: 0, blue: 0), color, value)
    }
    public static func hue(_ value: Double) -> RGB {
        let h = (value - floor(value)) * 6
        let x = 1 - abs(h.truncatingRemainder(dividingBy: 2) - 1)
        let channels: (Double, Double, Double)
        switch Int(h) { case 0: channels = (1,x,0); case 1: channels = (x,1,0); case 2: channels = (0,1,x); case 3: channels = (0,x,1); case 4: channels = (x,0,1); default: channels = (1,0,x) }
        return RGB(red: UInt8(channels.0 * 255), green: UInt8(channels.1 * 255), blue: UInt8(channels.2 * 255))
    }
    public static func color(preset: LightingPreset, time: Double) -> RGB {
        let colors = preset.palette.compactMap { try? RGB(hex: $0) }
        let base = colors.first ?? RGB(red: 0, green: 0, blue: 0)
        let t = max(0, time) * max(0.1, min(5, preset.speed))
        switch preset.effect {
        case .off: return RGB(red: 0, green: 0, blue: 0)
        case .staticColor, .audio: return base
        case .breathing: return scale(base, (sin(t * .pi / 2 - .pi / 2) + 1) / 2)
        case .pulse: return scale(base, pow(max(0, sin(t * .pi)), 3))
        case .rainbow: return hue(t / 6)
        case .random: return hue(sin(floor(t / 2) * 127.1 + 311.7) * 43758.5453)
        case .colourCycle, .gradient:
            guard colors.count > 1 else { return base }
            let position = t / 2
            let index = Int(position) % colors.count
            return mix(colors[index], colors[(index + 1) % colors.count], position - floor(position))
        }
    }
    public static func audio(_ features: AudioFeatures, settings: AudioSettings, time: Double, previous: RGB) -> RGB {
        let s = settings.sanitized()
        let base = (try? RGB(hex: s.color)) ?? RGB(red: 165, green: 138, blue: 255)
        if features.silent {
            switch s.silence { case .off: return RGB(red: 0,green: 0,blue: 0); case .hold: return previous; case .minimum: return scale(base, s.minimumBrightness) }
        }
        let intensity: Double
        let color: RGB
        switch s.effect {
        case .bass: intensity = features.beat ? 1 : features.bass; color = base
        case .beat: intensity = features.beat ? 1 : features.level * 0.15; color = hue(floor(time * 2) * 0.17)
        case .spectrum:
            color = RGB(red: UInt8(min(1,max(0,features.bass)) * 255), green: UInt8(min(1,max(0,features.mids)) * 255), blue: UInt8(min(1,max(0,features.treble)) * 255)); intensity = 1
        case .rainbow: intensity = features.level; color = hue(time / 8 + features.level * 0.1)
        case .volume, .custom: intensity = features.level; color = base
        }
        return scale(color, s.minimumBrightness + min(1,max(0,intensity)) * (s.maximumBrightness - s.minimumBrightness))
    }
}
