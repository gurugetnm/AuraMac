// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import AuraCore
import AuraAudio

enum CaptureRegressionChecks {
    struct Failure: Error {}
    static func run() async throws -> Int {
        var count = 0
        func check(_ value: Bool) throws { if !value { throw Failure() }; count += 1 }
        let mock = MockAudioSource()
        let session = CaptureSession(source: mock)
        await mock.configure(failStart: true)
        do { try await session.start(source: "System audio"); throw Failure() } catch is AuraError { count += 1 }
        try check(await mock.stopCount >= 2)
        do { _ = try await session.read(settings: AudioSettings()); throw Failure() } catch is AuraError { count += 1 }
        await mock.configure(failStart: false)
        try await session.start(source: "System audio")
        _ = try await session.read(settings: AudioSettings())
        try check(await mock.active)
        await mock.setReadFailure()
        do { _ = try await session.read(settings: AudioSettings()); throw Failure() } catch is AuraError { count += 1 }
        try check(await !mock.active)
        try await session.start(source: "Microphone")
        try check(await mock.lastSource == "Microphone")
        await session.stop() // same path used for mouse disconnect, disable, sleep and shutdown
        try check(await !mock.active)
        await session.stop()
        try check(await !mock.active)
        let route = AudioRouteSignature(device: 1, sampleRate: 48000, channels: 2)
        try check(route != AudioRouteSignature(device: 2, sampleRate: 48000, channels: 2))
        try check(route != AudioRouteSignature(device: 1, sampleRate: 44100, channels: 2))
        try check(route != AudioRouteSignature(device: 1, sampleRate: 48000, channels: 1))
        try check(route == AudioRouteSignature(device: 1, sampleRate: 48000, channels: 2))
        return count
    }
}

private actor MockAudioSource: AudioCaptureSource {
    var failStart = false
    var failRead = false
    var active = false
    var stopCount = 0
    var lastSource = ""
    func configure(failStart: Bool) { self.failStart = failStart; failRead = false }
    func setReadFailure() { failRead = true }
    func start(source: String) throws {
        if failStart { throw AuraError.hid("Simulated audio permission denial") }
        lastSource = source; active = true; failRead = false
    }
    func read(settings: AudioSettings) throws -> CaptureSnapshot {
        if failRead { throw AuraError.hid("Simulated removed audio device") }
        return CaptureSnapshot(features: AudioFeatures(), route: lastSource, receivedSamples: true)
    }
    func stop() { active = false; stopCount += 1 }
}
