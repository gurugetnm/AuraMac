// SPDX-License-Identifier: GPL-3.0-or-later
import AuraCore

public protocol AudioCaptureSource: Sendable {
    func start(source: String) async throws
    func read(settings: AudioSettings) async throws -> CaptureSnapshot
    func stop() async
}

extension AudioCapture: AudioCaptureSource {}

/// Testable lifecycle boundary. Every failed start/read releases native resources.
public actor CaptureSession {
    private let source: any AudioCaptureSource
    private var active = false
    private var generation = 0
    public init(source: any AudioCaptureSource) { self.source = source }
    public func start(source name: String) async throws {
        generation += 1
        let token = generation
        await source.stop()
        do {
            try await source.start(source: name)
            guard token == generation else { await source.stop(); return }
            active = true
        } catch { active = false; await source.stop(); throw error }
    }
    public func read(settings: AudioSettings) async throws -> CaptureSnapshot {
        guard active else { throw AuraError.hid("Audio capture is inactive.") }
        do { return try await source.read(settings: settings) }
        catch { active = false; await source.stop(); throw error }
    }
    public func stop() async { generation += 1; active = false; await source.stop() }
}

public struct AudioRouteSignature: Equatable, Sendable {
    public let device: UInt32
    public let sampleRate: Double
    public let channels: UInt32
    public init(device: UInt32, sampleRate: Double, channels: UInt32) {
        self.device = device; self.sampleRate = sampleRate; self.channels = channels
    }
}
