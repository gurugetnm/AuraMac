// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public enum AuraError: Error, CustomStringConvertible {
    case invalidHex, unsupported, disconnected, ambiguous, hid(String)
    public var description: String {
        switch self {
        case .invalidHex: "Expected exactly six hexadecimal digits, optionally prefixed with #."
        case .unsupported: "Unsupported device, interface or lighting capability."
        case .disconnected: "No compatible mouse is connected."
        case .ambiguous: "Multiple compatible mice found; disconnect all but the intended mouse."
        case .hid(let detail): detail
        }
    }
}
public struct RGB: Equatable, Sendable {
    public let red: UInt8
    public let green: UInt8
    public let blue: UInt8
    public init(hex: String) throws {
        let value = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard value.utf8.count == 6, value.utf8.allSatisfy({ (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0) }), let n = UInt32(value, radix: 16) else { throw AuraError.invalidHex }
        red = UInt8((n >> 16) & 255); green = UInt8((n >> 8) & 255); blue = UInt8(n & 255)
    }
}
public struct DeviceIdentity: Sendable {
    public let vendor, product, page, usage: Int
    public let transport: String
    public init(vendor: Int, product: Int, page: Int, usage: Int, transport: String) {
        self.vendor = vendor; self.product = product; self.page = page; self.usage = usage; self.transport = transport
    }
    public var compatible: Bool { vendor == 0x0B05 && product == 0x1847 && page == 0xFF01 && usage == 1 && transport == "USB" }
}
public enum LightingMode: UInt8, Sendable { case staticColor = 0, breathing = 1, spectrum = 2, reactive = 4 }
public enum P303Protocol {
    public static let brightnessRange = 0...4
    public static let supportsSpeed = false
    // Adapted from OpenRGB AuraMouseController::SendUpdate (Adam Honse,
    // GPL-2.0-or-later). Native IOHID buffer excludes HIDAPI's zero report-ID prefix.
    public static func packet(color: RGB, mode: LightingMode = .staticColor, brightness: Int = 4, speed: Int = 0) throws -> [UInt8] {
        guard brightnessRange.contains(brightness), speed == 0 else { throw AuraError.unsupported }
        var bytes = [UInt8](repeating: 0, count: 64)
        bytes[0] = 0x51; bytes[1] = 0x28; bytes[4] = mode.rawValue
        bytes[5] = UInt8(brightness); bytes[6] = color.red; bytes[7] = color.green; bytes[8] = color.blue
        return bytes
    }
}
public protocol HIDTransport {
    func sendLightingReport(_ bytes: [UInt8]) throws
}
public final class LightingController {
    private let transport: any HIDTransport
    public private(set) var connected: Bool
    public init(transport: any HIDTransport, connected: Bool) { self.transport = transport; self.connected = connected }
    public func connectionChanged(_ connected: Bool) { self.connected = connected }
    public func set(color: RGB, brightness: Int = 4) throws {
        guard connected else { throw AuraError.disconnected }
        try transport.sendLightingReport(P303Protocol.packet(color: color, brightness: brightness))
    }
}
