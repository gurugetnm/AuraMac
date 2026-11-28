// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Latest-value mailbox: no backlog, no catch-up burst, and no duplicate reports.
public struct LightingFrameGate: Sendable {
    private var pending: [UInt8]?
    private var previous: [UInt8]?
    private var lastAttempt: TimeInterval = -.infinity
    public init() {}
    public mutating func offer(_ packet: [UInt8]) { pending = packet }
    public mutating func next(at time: TimeInterval, maximumHz: Double = 10) -> [UInt8]? {
        guard time.isFinite, let packet = pending else { return nil }
        if packet == previous { pending = nil; return nil }
        let hz = maximumHz.isFinite ? max(1, min(10, maximumHz)) : 10
        guard time - lastAttempt >= 1 / hz else { return nil }
        lastAttempt = time; previous = packet; pending = nil
        return packet
    }
}
