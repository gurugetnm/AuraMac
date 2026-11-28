// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import AuraCore
import AuraAudio

enum AudioRegressionChecks {
    struct Failure: Error { let message: String }
    static func run() throws -> Int {
        var count = 0
        func check(_ condition: Bool, _ message: String) throws { if !condition { throw Failure(message: message) }; count += 1 }
        func signal(_ hz: Double, amplitude: Double = 0.5) -> [Float] {
            (0..<2048).map { Float(amplitude * sin(2 * .pi * hz * Double($0) / 48000)) }
        }
        var settings = AudioSettings(); settings.smoothing = 0
        for (hz, band) in [(100.0, 0), (1000.0, 1), (8000.0, 2)] {
            let analyzer = AudioAnalyzer()
            let result = analyzer.analyze(signal(hz), sampleRate: 48000, settings: settings, time: 1)
            try check(abs(result.dominantFrequency - hz) < 25, "FFT dominant frequency \(hz)")
            let energies = [result.bass, result.mids, result.treble]
            try check(energies[band] == energies.max(), "Correct frequency band \(hz)")
            try check(abs(result.rms - 0.3535) < 0.02, "RMS amplitude")
            let expectedPeak = signal(hz).map { abs(Double($0)) }.max()!
            try check(abs(result.peak - expectedPeak) < 0.0001, "Sampled peak amplitude")
        }
        let silence = [Float](repeating: 0, count: 2048)
        let analyzer = AudioAnalyzer()
        _ = analyzer.analyze(silence, sampleRate: 48000, settings: settings, time: 0)
        _ = analyzer.analyze(silence, sampleRate: 48000, settings: settings, time: 0.1)
        let silent = analyzer.analyze(silence, sampleRate: 48000, settings: settings, time: 0.2)
        try check(silent.silent && silent.level == 0 && !silent.beat, "Silence detection")
        let onset = analyzer.analyze(signal(100), sampleRate: 48000, settings: settings, time: 1)
        try check(onset.beat, "Bass onset beat")
        let refractory = analyzer.analyze(signal(100), sampleRate: 48000, settings: settings, time: 1.1)
        try check(!refractory.beat, "Beat refractory period")
        var low = settings; low.sensitivity = 0.2
        let quiet = AudioAnalyzer().analyze(signal(1000, amplitude: 0.02), sampleRate: 48000, settings: low, time: 1)
        let loud = AudioAnalyzer().analyze(signal(1000, amplitude: 0.02), sampleRate: 48000, settings: settings, time: 1)
        try check(loud.level > quiet.level, "Sensitivity")
        var slow = settings; slow.smoothing = 1
        let smoothed = AudioAnalyzer().analyze(signal(1000), sampleRate: 48000, settings: slow, time: 1)
        let fast = AudioAnalyzer().analyze(signal(1000), sampleRate: 48000, settings: settings, time: 1)
        try check(smoothed.level < fast.level, "Attack smoothing")
        try check(fast.bass < 0.05 && fast.mids < 0.95, "Headroom prevents constant full brightness: bass=\(fast.bass), mids=\(fast.mids), rms=\(fast.rms)")
        let dynamics = AudioAnalyzer()
        _ = dynamics.analyze(signal(1000, amplitude: 0.5), sampleRate: 48000, settings: settings, time: 0)
        let softPassage = dynamics.analyze(signal(1000, amplitude: 0.05), sampleRate: 48000, settings: settings, time: 1)
        let strongPassage = dynamics.analyze(signal(1000, amplitude: 0.4), sampleRate: 48000, settings: settings, time: 2)
        try check(strongPassage.level - softPassage.level > 0.2, "Visible musical dynamic range")
        let gated = AudioAnalyzer().analyze(signal(100, amplitude: 0.001), sampleRate: 48000, settings: settings, time: 1)
        try check(gated.level == 0 && !gated.beat, "Noise gate")
        var features = AudioFeatures(); features.silent = false; features.level = 1; features.bass = 1; features.mids = 0; features.treble = 0
        settings.effect = .spectrum
        let previous = RGB(red: 12, green: 34, blue: 56)
        try check(EffectRenderer.audio(features, settings: settings, time: 0, previous: previous).hex == "FF0000", "Bass maps to red")
        settings.silence = .hold
        try check(EffectRenderer.audio(silent, settings: settings, time: 0, previous: previous) == previous, "Hold during silence")
        settings.silence = .off
        try check(EffectRenderer.audio(silent, settings: settings, time: 0, previous: previous).hex == "000000", "Off during silence")
        for effect in StudioEffect.allCases {
            let preset = LightingPreset(name: "Synthetic", palette: ["FF0000", "0000FF"], effect: effect)
            for time in [0.0, 0.1, 1.0, 5.5, 100.0] {
                let color = EffectRenderer.color(preset: preset, time: time)
                try check(color.hex.count == 6, "Valid effect RGB")
            }
        }
        var gate = LightingFrameGate()
        gate.offer([1]); try check(gate.next(at: 0) == [1], "Initial frame")
        gate.offer([2]); try check(gate.next(at: 0.05) == nil, "Rate cap")
        gate.offer([3]); try check(gate.next(at: 0.101) == [3], "Latest frame coalesces older value")
        gate.offer([3]); try check(gate.next(at: 1) == nil, "Duplicate suppression")
        gate.offer([4]); try check(gate.next(at: 1, maximumHz: 1000) == [4], "Clamp configured rate")
        gate.offer([5]); try check(gate.next(at: 1.05, maximumHz: 1000) == nil, "Cannot exceed 10 Hz")
        try check(gate.next(at: 5) == [5] && gate.next(at: 5) == nil, "No catch-up burst")
        return count
    }
}
