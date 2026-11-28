// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import AuraCore
import AuraHID

let args = Array(CommandLine.arguments.dropFirst())
do {
    guard let command = args.first else { throw AuraError.hid("Usage: auramac-cli devices | inspect | color RRGGBB [--dry-run] | off [--dry-run] | validate-stream --restore off|RRGGBB [--dry-run]") }
    switch command {
    case "devices", "inspect":
        guard args.count == 1 else { throw AuraError.hid("Unexpected arguments.") }
        let entries = HIDDiscovery().devices()
        if entries.isEmpty { print("No ASUS 0B05:1847 interfaces found.") }
        entries.forEach { print($0.summary) }
        print("Read-only enumeration: no devices opened and no reports sent.")
    case "validate-stream":
        let dryRun = args.last == "--dry-run"
        let values = dryRun ? Array(args.dropLast()) : args
        guard values.count == 3, values[1] == "--restore" else {
            throw AuraError.hid("Usage: validate-stream --restore off|RRGGBB [--dry-run]")
        }
        let restore = values[2] == "off" ? nil : try RGB(hex: values[2])
        let packets = try RepeatedLightingValidation.packets(restore: restore)
        print("Bounded validation: six-second RGB sweep, <=10 Hz, <=61 reports, restore=\(values[2]). No save commands or retries.")
        if dryRun {
            for packet in packets { print(packet.map { String(format: "%02X", $0) }.joined(separator: " ")) }
            print("Dry run: no hardware access.")
        } else {
            let discovery = HIDDiscovery()
            let matches = discovery.devices().filter { $0.identity.compatible }
            guard !matches.isEmpty else { throw AuraError.disconnected }
            guard matches.count == 1 else { throw AuraError.ambiguous }
            let transport = try NativeHIDTransport(entry: matches[0])
            let start = ProcessInfo.processInfo.systemUptime
            let sent = try transport.validateRepeatedUpdates(restore: restore)
            print(String(format: "macOS accepted %d reports in %.2f seconds; duplicate frames coalesced. Every HID handle closed. No save sent.", sent, ProcessInfo.processInfo.systemUptime - start))
            print("NOT physically verified: confirm the colour sweep, final restore state, and normal mouse movement/clicks before proceeding.")
        }
    case "color", "off":
        let dryRun = args.last == "--dry-run"
        let values = dryRun ? Array(args.dropLast()) : args
        guard values.count == (command == "color" ? 2 : 1) else { throw AuraError.hid("Usage: color RRGGBB [--dry-run] | off [--dry-run]") }
        let color = try RGB(hex: command == "off" ? "000000" : values[1])
        let brightness = command == "off" ? 0 : 4
        let packet = try P303Protocol.packet(color: color, brightness: brightness)
        print("Output report ID=0 length=64: " + packet.map { String(format: "%02X", $0) }.joined(separator: " "))
        if dryRun { print("Dry run: no hardware access.") } else {
            let discovery = HIDDiscovery()
            let matches = discovery.devices().filter { $0.identity.compatible }
            guard !matches.isEmpty else { throw AuraError.disconnected }
            guard matches.count == 1 else { throw AuraError.ambiguous }
            let transport = try NativeHIDTransport(entry: matches[0])
            try LightingController(transport: transport, connected: true).set(color: color, brightness: brightness)
            print("macOS accepted the output report. Lighting is NOT verified: visually inspect the logo and confirm the result. No save command sent.")
        }
    default: throw AuraError.hid("Unknown command: \(command)")
    }
} catch {
    FileHandle.standardError.write(Data("AuraMac: \(error)\n".utf8))
    exit(1)
}
