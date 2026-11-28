// SPDX-License-Identifier: GPL-3.0-or-later
// Shared by XCTest and the CLT-only harness. All transport operations are mocks.
import Foundation
import AuraCore

enum ProductRegressionChecks {
    struct Failure: Error { let description: String }
    static func run() throws -> Int {
        var count = 0
        func check(_ condition: Bool, _ description: String) throws {
            guard condition else { throw Failure(description: description) }; count += 1
        }
        func rejects(_ description: String, _ operation: () throws -> Void) throws {
            do { try operation() } catch { count += 1; return }
            throw Failure(description: description)
        }
        let presets = LightingPreset.builtIns
        try check(presets.count == 10 && Set(presets.map(\.id)).count == 10, "Built-in preset identities")
        let data = try ProfileDocument(presets: presets).encoded()
        try check(try ProfileDocument.decode(data).presets == presets, "Profile round trip")
        try check(try RGB(hex: "#aAbB00").hex == "AABB00", "Canonical hex")
        try check(RGB(red: 255, green: 128, blue: 0).hex == "FF8000", "RGB channels")
        for hex in ["", "12345", "GG0000", "FF000000", " 000000", "１２３４５６"] {
            try rejects("Invalid profile colour \(hex)") { _ = try LightingPreset(name: "Bad", palette: [hex]).validated() }
        }
        for brightness in [-1, 5] {
            try rejects("Invalid brightness") { _ = try LightingPreset(name: "Bad", palette: ["FFFFFF"], brightness: brightness).validated() }
        }
        try rejects("Empty palette") { _ = try LightingPreset(name: "Bad", palette: []).validated() }
        try rejects("Empty name") { _ = try LightingPreset(name: " ", palette: ["FFFFFF"]).validated() }
        try rejects("Nonfinite speed") { _ = try LightingPreset(name: "Bad", palette: ["FFFFFF"], speed: .nan).validated() }
        try rejects("Oversized document") { _ = try ProfileDocument.decode(Data(repeating: 0, count: 1_048_577)) }
        try rejects("Duplicate identities") { _ = try ProfileDocument.decode(ProfileDocument(presets: [presets[0], presets[0]]).encoded()) }
        var wrongVersion = ProfileDocument(presets: presets); wrongVersion.version = 2
        try rejects("Unknown schema version") { _ = try ProfileDocument.decode(JSONEncoder().encode(wrongVersion)) }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = ProfileStore(url: directory.appendingPathComponent("presets.json"))
        try check(try store.load() == nil, "Absent store")
        try store.save(presets)
        try check(try store.load() == presets, "Atomic persistence round trip")
        try Data("broken".utf8).write(to: store.url)
        try rejects("Corrupt store") { _ = try store.load() }
        try check(try Data(contentsOf: store.url) == Data("broken".utf8), "Corrupt data preserved")

        let clock = TestClock()
        let transport = RecordingTransport(clock: clock)
        let sent = try RepeatedLightingValidation.run(transport: transport, restore: nil, now: { clock.time }, wait: { clock.time += $0 + 0.000001 })
        try check(sent == 59 && transport.packets.count == 59, "Two duplicate boundary colours suppressed")
        try check(transport.times.count == 59 && zip(transport.times, transport.times.dropFirst()).allSatisfy { $1 - $0 >= 0.1 }, "At most 10 Hz")
        try check(clock.time >= 6 && clock.time < 6.01, "Finite sweep duration")
        try check(transport.packets.allSatisfy { $0.count == 64 && $0[0...4] == [0x51, 0x28, 0, 0, 0] && $0[9...].allSatisfy { $0 == 0 } }, "Static packets only")
        try check(transport.packets.last == [0x51, 0x28] + Array(repeating: 0, count: 62), "Explicit off restoration")
        let custom = try RepeatedLightingValidation.packets(restore: RGB(hex: "123456"))
        try check(custom.last == P303Protocol.packet(color: RGB(hex: "123456")), "Explicit colour restoration")

        let failingClock = TestClock()
        let failing = RecordingTransport(clock: failingClock); failing.failAt = 3
        try rejects("Transport error must terminate") {
            try RepeatedLightingValidation.run(transport: failing, restore: nil, now: { failingClock.time }, wait: { failingClock.time += $0 + 0.000001 })
        }
        try check(failing.attempts == 3 && failing.packets.count == 2, "No retry or restore after failure")
        let interrupted = RecordingTransport(clock: TestClock())
        try rejects("Interrupted sleep") {
            try RepeatedLightingValidation.run(transport: interrupted, restore: nil, now: { 0 }, wait: { _ in })
        }
        try check(interrupted.attempts == 1, "No early second report")
        return count
    }
}

private final class TestClock { var time: TimeInterval = 0 }
private final class RecordingTransport: HIDTransport {
    let clock: TestClock
    var packets: [[UInt8]] = []
    var times: [TimeInterval] = []
    var attempts = 0
    var failAt: Int?
    init(clock: TestClock) { self.clock = clock }
    func sendLightingReport(_ bytes: [UInt8]) throws {
        attempts += 1
        if attempts == failAt { throw AuraError.disconnected }
        packets.append(bytes); times.append(clock.time)
    }
}
