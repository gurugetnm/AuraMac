// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import CoreAudio
import AVFoundation
import AuraAudioBridge
import AuraCore

public struct CaptureSnapshot: Sendable {
    public var features: AudioFeatures
    public var route: String
    public var receivedSamples: Bool
    public init(features: AudioFeatures, route: String, receivedSamples: Bool) {
        self.features = features; self.route = route; self.receivedSamples = receivedSamples
    }
}

/// Actor isolates HAL lifecycle and DSP; the real-time callback only writes to a C SPSC ring.
@available(macOS 14.2, *)
public actor AudioCapture {
    private var tap: AudioObjectID = 0
    private var device: AudioObjectID = 0
    private var route: AudioObjectID = 0
    private var io: AudioDeviceIOProcID?
    private var ring: OpaquePointer?
    private var ownsDevice = false
    private var source = "System audio"
    private var sampleRate: Double = 48000
    private var format = AudioStreamBasicDescription()
    private var samples = [Float](repeating: 0, count: AudioAnalyzer.size)
    private var analyzer = AudioAnalyzer()
    private var started: Double = 0
    private var lastRead: Double = 0
    private var didReceive = false
    private var generation = 0
    public init() {}

    public func start(source: String) async throws {
        stop()
        let token = generation
        self.source = source
        if source == "Microphone" {
            let status = AVCaptureDevice.authorizationStatus(for: .audio)
            var allowed = status == .authorized
            if status == .notDetermined { allowed = await AVCaptureDevice.requestAccess(for: .audio) }
            guard generation == token else { throw CancellationError() }
            guard allowed else { throw AuraError.hid("Microphone access was denied. Enable it for AuraMac in System Settings → Privacy & Security.") }
        }
        do { try configure() } catch { stop(); throw error }
    }

    private func configure() throws {
        route = try defaultDevice()
        if source == "System audio" {
            let tapDescription = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
            tapDescription.name = "AuraMac local audio analysis"
            tapDescription.isPrivate = true
            tapDescription.muteBehavior = .unmuted
            try check(AudioHardwareCreateProcessTap(tapDescription, &tap), "Create system audio tap")
            format = try readFormat(object: tap, selector: kAudioTapPropertyFormat, scope: kAudioObjectPropertyScopeGlobal)
            let description: [String: Any] = [
                kAudioAggregateDeviceNameKey: "AuraMac Audio Analysis",
                kAudioAggregateDeviceUIDKey: UUID().uuidString,
                kAudioAggregateDeviceIsPrivateKey: true,
                kAudioAggregateDeviceTapAutoStartKey: true,
                kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: tapDescription.uuid.uuidString, kAudioSubTapDriftCompensationKey: true]]
            ]
            try check(AudioHardwareCreateAggregateDevice(description as CFDictionary, &device), "Create private audio input")
            ownsDevice = true
        } else {
            device = route
            format = try readFormat(object: device, selector: kAudioDevicePropertyStreamFormat, scope: kAudioDevicePropertyScopeInput)
        }
        guard format.mFormatID == kAudioFormatLinearPCM, format.mBitsPerChannel == 32,
              format.mFormatFlags & kAudioFormatFlagIsFloat != 0,
              format.mFormatFlags & kAudioFormatFlagIsBigEndian == 0,
              format.mSampleRate > 0 else { throw AuraError.hid("This audio device does not expose supported 32-bit float PCM. Choose another input.") }
        sampleRate = format.mSampleRate
        guard let allocated = AMAudioRingCreate() else { throw AuraError.hid("Could not allocate the audio analysis buffer.") }
        ring = allocated
        try check(AudioDeviceCreateIOProcID(device, AMAudioIOProc, UnsafeMutableRawPointer(allocated), &io), "Create audio callback")
        try check(AudioDeviceStart(device, io), "Start audio capture; check System Audio Recording permission")
        analyzer = AudioAnalyzer(); started = ProcessInfo.processInfo.systemUptime; lastRead = started; didReceive = false
    }

    public func read(settings: AudioSettings) throws -> CaptureSnapshot {
        guard let ring, device != 0 else { throw AuraError.hid("Audio capture is not active.") }
        // Route/format changes cause one deliberate rebuild, not retries of failed operations.
        let currentRoute = try defaultDevice()
        let currentFormat = try readFormat(object: tap != 0 ? tap : device, selector: tap != 0 ? kAudioTapPropertyFormat : kAudioDevicePropertyStreamFormat,
                                          scope: tap != 0 ? kAudioObjectPropertyScopeGlobal : kAudioDevicePropertyScopeInput)
        let previousRoute = AudioRouteSignature(device: route, sampleRate: format.mSampleRate, channels: format.mChannelsPerFrame)
        let nextRoute = AudioRouteSignature(device: currentRoute, sampleRate: currentFormat.mSampleRate, channels: currentFormat.mChannelsPerFrame)
        if previousRoute != nextRoute {
            stop()
            do { try configure() } catch { stop(); throw error }
            return CaptureSnapshot(features: AudioFeatures(), route: "Audio device changed; capture rebuilt", receivedSamples: false)
        }
        let count = samples.withUnsafeMutableBufferPointer { AMAudioReadLatest(ring, $0.baseAddress, UInt32($0.count)) }
        let now = ProcessInfo.processInfo.systemUptime
        if count == 0 {
            if now - lastRead > 5 { throw AuraError.hid("No audio samples received. Check System Settings → Privacy & Security → Screen & System Audio Recording, and the selected audio device.") }
            return CaptureSnapshot(features: AudioFeatures(), route: source, receivedSamples: didReceive)
        }
        let delta = max(0.01, min(0.5, now - lastRead)); lastRead = now; didReceive = true
        let features = analyzer.analyze(samples, sampleRate: sampleRate, settings: settings, time: now, delta: delta)
        return CaptureSnapshot(features: features, route: "\(source) · \(Int(sampleRate)) Hz", receivedSamples: true)
    }

    public func stop() {
        generation += 1
        if let io, device != 0 { AudioDeviceStop(device, io); AudioDeviceDestroyIOProcID(device, io) }
        io = nil
        if ownsDevice && device != 0 { AudioHardwareDestroyAggregateDevice(device) }
        device = 0; ownsDevice = false
        if tap != 0 { AudioHardwareDestroyProcessTap(tap) }; tap = 0
        if let ring { AMAudioRingDestroy(ring) }; ring = nil
        didReceive = false
    }
    private func defaultDevice() throws -> AudioObjectID {
        var property = AudioObjectPropertyAddress(mSelector: source == "Microphone" ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var id: AudioObjectID = 0; var size = UInt32(MemoryLayout<AudioObjectID>.size)
        try check(AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &property, 0, nil, &size, &id), "Read audio route")
        guard id != 0 else { throw AuraError.hid("No audio device is available.") }; return id
    }
    private func readFormat(object: AudioObjectID, selector: AudioObjectPropertySelector, scope: AudioObjectPropertyScope) throws -> AudioStreamBasicDescription {
        var address = AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
        var value = AudioStreamBasicDescription(); var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        try check(AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value), "Read audio format")
        return value
    }
    private func check(_ status: OSStatus, _ operation: String) throws {
        guard status == noErr else { throw AuraError.hid("\(operation) failed (Core Audio \(status)). No audio is saved or uploaded.") }
    }
}
