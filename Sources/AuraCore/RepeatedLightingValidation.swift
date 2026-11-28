// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// A fixed, finite physical validation sequence, not an audio engine or a general streaming API.
public enum RepeatedLightingValidation {
    public static let minimumInterval: TimeInterval = 0.1
    public static let maximumReportCount = 61

    /// Smooth red → green → blue → red sweep, followed by the explicitly selected restore state.
    /// Uses only the already researched static logo command; never emits an onboard save.
    public static func packets(restore: RGB?) throws -> [[UInt8]] {
        var result: [[UInt8]] = []
        let anchors = [[255, 0, 0], [0, 255, 0], [0, 0, 255], [255, 0, 0]]
        for frame in 0..<60 {
            let segment = frame / 20
            let fraction = Double(frame % 20) / 19
            let channels = zip(anchors[segment], anchors[segment + 1]).map {
                Int((Double($0) + Double($1 - $0) * fraction).rounded())
            }
            let hex = channels.map { String(format: "%02X", $0) }.joined()
            result.append(try P303Protocol.packet(color: RGB(hex: hex)))
        }
        result.append(try P303Protocol.packet(color: restore ?? RGB(hex: "000000"), brightness: restore == nil ? 0 : 4))
        return result
    }

    /// Clock and wait are injected for hardware-free tests. No retries, catch-up bursts or
    /// restore write after failure. Each transport invocation must close its device handle.
    @discardableResult
    public static func run(
        transport: any HIDTransport,
        restore: RGB?,
        now: () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
        wait: (TimeInterval) -> Void = { Thread.sleep(forTimeInterval: $0) }
    ) throws -> Int {
        var previous: [UInt8]?
        var lastCompletion: TimeInterval?
        var sent = 0
        for packet in try packets(restore: restore) {
            // Wait even for duplicates to preserve the test's six-second duration.
            if let lastCompletion {
                let remaining = minimumInterval - (now() - lastCompletion)
                if remaining > 0 { wait(remaining) }
                // Recheck the clock: an interrupted sleep must never permit a fast write.
                guard now() - lastCompletion >= minimumInterval else {
                    throw AuraError.hid("Validation timing interrupted; stopped without retry.")
                }
            }
            if previous != packet {
                try transport.sendLightingReport(packet)
                previous = packet
                sent += 1
            }
            lastCompletion = now()
        }
        return sent
    }
}
