// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import IOKit.hid
import AuraCore

public struct HIDEntry {
    let device: IOHIDDevice
    public let identity: DeviceIdentity
    public let name: String
    public let inputSize, outputSize, featureSize: Int
    public var summary: String {
        String(format: "%@ VID=%04X PID=%04X page=%04X usage=%04X transport=%@ input=%d output=%d feature=%d compatible=%@", name, identity.vendor, identity.product, identity.page, identity.usage, identity.transport, inputSize, outputSize, featureSize, identity.compatible ? "yes" : "no (never opened)")
    }
}
public final class HIDDiscovery {
    private let manager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
    public init() {
        // Enumeration only: do not open or schedule the manager or its input devices.
        IOHIDManagerSetDeviceMatching(manager, [kIOHIDVendorIDKey: 0x0B05, kIOHIDProductIDKey: 0x1847] as CFDictionary)
    }
    public func devices() -> [HIDEntry] {
        guard let devices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> else { return [] }
        return devices.map { device in
            func number(_ key: String) -> Int { (IOHIDDeviceGetProperty(device, key as CFString) as? NSNumber)?.intValue ?? -1 }
            func string(_ key: String) -> String { IOHIDDeviceGetProperty(device, key as CFString) as? String ?? "unknown" }
            return HIDEntry(device: device, identity: DeviceIdentity(vendor: number(kIOHIDVendorIDKey), product: number(kIOHIDProductIDKey), page: number(kIOHIDPrimaryUsagePageKey), usage: number(kIOHIDPrimaryUsageKey), transport: string(kIOHIDTransportKey)), name: string(kIOHIDProductKey), inputSize: number(kIOHIDMaxInputReportSizeKey), outputSize: number(kIOHIDMaxOutputReportSizeKey), featureSize: number(kIOHIDMaxFeatureReportSizeKey))
        }.sorted { $0.identity.page == $1.identity.page ? $0.identity.usage < $1.identity.usage : $0.identity.page < $1.identity.page }
    }
}
public final class NativeHIDTransport: HIDTransport {
    public enum Cadence { case staticControl, realtime }
    private let entry: HIDEntry
    private let interval: TimeInterval
    private var lastWrite: TimeInterval?
    private let lock = NSLock()
    public init(entry: HIDEntry, cadence: Cadence = .staticControl) throws {
        guard entry.identity.compatible, entry.outputSize == 64 else { throw AuraError.unsupported }
        self.entry = entry
        interval = cadence == .realtime ? 0.1 : 0.5
    }
    public func sendLightingReport(_ bytes: [UInt8]) throws {
        lock.lock(); defer { lock.unlock() }
        try validate(bytes)
        if let lastWrite, ProcessInfo.processInfo.systemUptime - lastWrite < interval { throw AuraError.hid("Rate limited; no report sent.") }
        try OutputGate.perform(cooldown: interval) { try writeOnce(bytes) }
    }

    /// Only this finite diagnostic can use 10 Hz. The ordinary app/CLI keep their 500 ms guard.
    /// Holds the cross-process gate for the entire test, but closes HID after every report.
    public func validateRepeatedUpdates(restore: RGB?) throws -> Int {
        lock.lock(); defer { lock.unlock() }
        var sent = 0
        try OutputGate.perform {
            let transport = ValidationTransport { bytes in
                try self.validate(bytes)
                try self.writeOnce(bytes)
            }
            sent = try RepeatedLightingValidation.run(transport: transport, restore: restore)
        }
        return sent
    }

    private func validate(_ bytes: [UInt8]) throws {
        // Constrain this transport to the researched logo lighting command.
        guard bytes.count == 64, bytes[0] == 0x51, bytes[1] == 0x28,
              bytes[2] == 0, bytes[3] == 0, [0,1,2,4].contains(bytes[4]), bytes[5] <= 4,
              bytes[9...].allSatisfy({ $0 == 0 }) else { throw AuraError.unsupported }
    }

    private func writeOnce(_ bytes: [UInt8]) throws {
        let device = entry.device
        let opened = IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone))
        guard opened == kIOReturnSuccess else { throw failure("Open", opened) }
        defer { IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone)) }
        lastWrite = ProcessInfo.processInfo.systemUptime
        let result = bytes.withUnsafeBufferPointer { IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, 0, $0.baseAddress!, $0.count) }
        guard result == kIOReturnSuccess else { throw failure("Output report", result) }
        // No invented acknowledgement parser. OpenRGB ignores the response contents.
        // This one-shot transport closes immediately; success means OS write acceptance only.
    }
    private func failure(_ operation: String, _ status: IOReturn) -> AuraError {
        .hid(String(format: "%@ failed: IOReturn 0x%08X. Check connection and permissions; no automatic retry was made.", operation, UInt32(bitPattern: status)))
    }
}

private struct ValidationTransport: HIDTransport {
    let write: ([UInt8]) throws -> Void
    func sendLightingReport(_ bytes: [UInt8]) throws { try write(bytes) }
}
