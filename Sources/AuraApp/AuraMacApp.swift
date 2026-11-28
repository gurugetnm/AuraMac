// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import AppKit
import AuraCore
import AuraHID

private struct ConnectionStatus: Sendable {
    let available: Bool
    let description: String
}

/// IOKit objects stay inside this actor and live only for one operation.
private actor MouseService {
    func inspect() -> ConnectionStatus {
        let matches = HIDDiscovery().devices().filter { $0.identity.compatible && $0.outputSize == 64 }
        switch matches.count {
        case 0: return ConnectionStatus(available: false, description: "Connect your wired ASUS P303")
        case 1: return ConnectionStatus(available: true, description: "ROG Strix Impact · Connected by USB")
        default: return ConnectionStatus(available: false, description: "Multiple P303 mice connected — keep only one connected")
        }
    }

    func apply(hex: String, off: Bool) throws {
        let color = try RGB(hex: off ? "000000" : hex)
        let discovery = HIDDiscovery()
        let matches = discovery.devices().filter { $0.identity.compatible }
        guard !matches.isEmpty else { throw AuraError.disconnected }
        guard matches.count == 1 else { throw AuraError.ambiguous }
        let transport = try NativeHIDTransport(entry: matches[0])
        try LightingController(transport: transport, connected: true)
            .set(color: color, brightness: off ? 0 : 4)
    }
}

@MainActor
private final class LightingModel: ObservableObject {
    @Published var hex = "FF0000"
    @Published var color = Color(.sRGB, red: 1, green: 0, blue: 0)
    @Published var available = false
    @Published var busy = false
    @Published var connection = "Checking connection…"
    @Published var message = "Choose a colour, then Apply. Changes are never applied automatically."
    @Published var failed = false
    private let service = MouseService()

    var validHex: Bool { (try? RGB(hex: hex)) != nil }

    func refresh() async {
        let result = await service.inspect()
        available = result.available
        connection = result.description
    }

    func choose(_ value: Color) {
        guard let rgb = NSColor(value).usingColorSpace(.sRGB) else { return }
        func byte(_ component: CGFloat) -> Int { Int((min(1, max(0, component)) * 255).rounded()) }
        hex = String(format: "%02X%02X%02X", byte(rgb.redComponent), byte(rgb.greenComponent), byte(rgb.blueComponent))
    }

    func apply(off: Bool = false) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        let requested = hex
        do {
            try await service.apply(hex: requested, off: off)
            failed = false
            message = off ? "Off report accepted. Check that the logo is dark." : "Colour report accepted. Check the logo to verify the result."
        } catch {
            failed = true
            message = String(describing: error)
        }
        await refresh()
    }
}

private struct LightingView: View {
    @StateObject private var model = LightingModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 6) {
                Text("AuraMac").font(.largeTitle.bold())
                Label(model.connection, systemImage: model.available ? "checkmark.circle.fill" : "cable.connector")
                    .foregroundStyle(model.available ? .green : .secondary)
            }
            GroupBox {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Logo lighting").font(.headline)
                    ColorPicker("Static colour", selection: $model.color, supportsOpacity: false)
                        .onChange(of: model.color) { _, value in model.choose(value) }
                    HStack {
                        Text("Hex colour")
                        TextField("RRGGBB", text: $model.hex)
                            .textFieldStyle(.roundedBorder).font(.body.monospaced())
                            .accessibilityLabel("Six digit hex colour")
                            .onChange(of: model.hex) { _, value in
                                if let rgb = try? RGB(hex: value) {
                                    model.color = Color(.sRGB, red: Double(rgb.red) / 255,
                                                        green: Double(rgb.green) / 255, blue: Double(rgb.blue) / 255)
                                }
                            }
                    }
                    if !model.validHex {
                        Text("Enter six hexadecimal digits, such as FF0000.").font(.caption).foregroundStyle(.red)
                    }
                    HStack(spacing: 12) {
                        Button("Apply colour") { Task { await model.apply() } }
                            .buttonStyle(.borderedProminent)
                            .disabled(!model.available || model.busy || !model.validHex)
                        Button("Turn off") { Task { await model.apply(off: true) } }
                            .disabled(!model.available || model.busy)
                        if model.busy { ProgressView().controlSize(.small) }
                    }
                }.padding(12)
            }
            Text(model.message)
                .font(.callout).foregroundStyle(model.failed ? .red : .secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel("Status: \(model.message)")
            Text("Static colour and off verified on this mouse. Settings are not saved to onboard memory.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(28)
        .frame(width: 460)
        .task {
            // Read-only polling. Reconnection never reapplies a colour or opens a handle.
            while !Task.isCancelled {
                await model.refresh()
                do { try await Task.sleep(for: .seconds(2)) } catch { break }
            }
        }
    }
}

@main
struct AuraMacApp: App {
    var body: some Scene {
        Window("AuraMac", id: "lighting") { LightingView() }
            .windowResizability(.contentSize)
    }
}
