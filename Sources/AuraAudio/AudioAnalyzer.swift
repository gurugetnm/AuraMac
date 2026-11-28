// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Accelerate
import AuraCore

/// Confined to the capture actor. All transform buffers and FFT setup are reused.
public final class AudioAnalyzer {
    public static let size = 2048
    private let setup: FFTSetup
    private var real = [Float](repeating: 0, count: size)
    private var imaginary = [Float](repeating: 0, count: size)
    private var window = [Float](repeating: 0, count: size)
    private var powers = [Float](repeating: 0, count: size)
    private var averageEnergy = 0.01
    private var gainReference = 0.1
    private var smoothed = [Double](repeating: 0, count: 4)
    private var lastBeat: Double = -.infinity
    private var silentDuration: Double = 0
    public init() {
        setup = vDSP_create_fftsetup(11, FFTRadix(kFFTRadix2))!
        vDSP_hann_window(&window, vDSP_Length(Self.size), Int32(vDSP_HANN_NORM))
    }
    deinit { vDSP_destroy_fftsetup(setup) }

    public func analyze(_ samples: [Float], sampleRate: Double, settings: AudioSettings, time: Double, delta: Double = 0.1) -> AudioFeatures {
        guard samples.count == Self.size, sampleRate > 0 else { return AudioFeatures() }
        let s = settings.sanitized(), n = Self.size
        var rms: Float = 0, peak: Float = 0
        vDSP_rmsqv(samples, 1, &rms, vDSP_Length(n))
        vDSP_maxmgv(samples, 1, &peak, vDSP_Length(n))
        vDSP_vmul(samples, 1, window, 1, &real, 1, vDSP_Length(n))
        vDSP_vclr(&imaginary, 1, vDSP_Length(n))
        real.withUnsafeMutableBufferPointer { r in imaginary.withUnsafeMutableBufferPointer { i in
            var split = DSPSplitComplex(realp: r.baseAddress!, imagp: i.baseAddress!)
            vDSP_fft_zip(setup, &split, 1, 11, FFTDirection(FFT_FORWARD))
            vDSP_zvmags(&split, 1, &powers, 1, vDSP_Length(n))
        } }
        var result = AudioFeatures()
        result.rms = Double(rms); result.peak = Double(peak)
        var band = [Double](repeating: 0, count: 3)
        var dominant = 1
        for index in 1..<n/2 {
            let hz = Double(index) * sampleRate / Double(n)
            let power = Double(powers[index]) / Double(n * n)
            if hz >= 20 && hz < 250 { band[0] += power }
            else if hz < 4000 { band[1] += power }
            else if hz < min(20000, sampleRate / 2) { band[2] += power }
            if powers[index] > powers[dominant] { dominant = index }
            let bucket = min(31, max(0, Int(log2(max(20, hz) / 20) / log2(1000) * 32)))
            result.spectrum[bucket] = max(result.spectrum[bucket], sqrt(power) * 8)
        }
        result.dominantFrequency = Double(dominant) * sampleRate / Double(n)
        let gated = Double(rms) <= s.noiseGate
        silentDuration = gated ? silentDuration + delta : 0
        result.silent = silentDuration >= 0.25
        gainReference = max(0.03, max(Double(rms), gainReference * exp(-delta / 2)))
        let gain = s.sensitivity / gainReference
        // Leave headroom instead of clipping most mastered music to full brightness.
        // A perceptual contrast curve makes quiet passages visibly dimmer.
        let raw = band.map { pow(min(1, sqrt($0) * gain * 0.65), 1.8) }
            + [pow(min(1, Double(rms) * gain * 0.65), 1.8)]
        for i in 0..<4 {
            let target = gated ? 0 : raw[i]
            let tau = target > smoothed[i] ? 0.01 + s.smoothing * 0.06 : 0.04 + s.smoothing * 0.25
            smoothed[i] += (target - smoothed[i]) * (1 - exp(-delta / tau))
        }
        result.bass = smoothed[0]; result.mids = smoothed[1]; result.treble = smoothed[2]; result.level = smoothed[3]
        let energy = sqrt(band[0])
        result.beat = !gated && energy > max(0.008, averageEnergy * s.beatSensitivity) && time - lastBeat >= 0.22
        if result.beat { lastBeat = time }
        averageEnergy += (energy - averageEnergy) * (1 - exp(-delta / 0.8))
        result.spectrum = result.spectrum.map { min(1, $0 * s.sensitivity) }
        for i in 0..<64 { result.waveform[i] = Double(samples[i * n / 64]) }
        return result
    }
}
