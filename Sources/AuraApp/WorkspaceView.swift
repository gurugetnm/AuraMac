// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import AuraCore

struct WorkspaceView: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        NavigationSplitView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 10) {
                    Image(systemName: "circle.hexagongrid.fill").font(.title2).foregroundStyle(model.accent)
                    Text("AuraMac").font(.title3.weight(.bold))
                }.padding(.horizontal, 18).padding(.top, 22)
                VStack(spacing: 5) {
                    ForEach(Destination.allCases) { destination in
                        Button { model.destination = destination } label: {
                            Label(destination.rawValue, systemImage: destination.symbol)
                                .font(.system(size: 13, weight: model.destination == destination ? .semibold : .regular))
                                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 11)
                                .background(model.destination == destination ? model.accent.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 9))
                                .foregroundStyle(model.destination == destination ? model.accent : .primary)
                        }.buttonStyle(.plain).accessibilityAddTraits(model.destination == destination ? .isSelected : [])
                    }
                }.padding(.horizontal, 10)
                Spacer()
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: "computermouse").font(.title2).foregroundStyle(.secondary)
                    Text("ROG Strix Impact").font(.caption.weight(.semibold))
                    Label(model.connection.connected ? "Connected" : "Disconnected", systemImage: "circle.fill")
                        .font(.system(size: 10)).foregroundStyle(model.connection.connected ? .green : .secondary)
                    Text("AuraMac V2 · Development").font(.system(size: 10)).foregroundStyle(.tertiary)
                }.padding(18)
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 196, max: 230)
        } detail: {
            VStack(spacing: 0) {
                ScrollView {
                    Group {
                        switch model.destination {
                        case .overview: OverviewPage()
                        case .studio: LightingStudioPage()
                        case .audio: AudioSyncPage()
                        case .presets: PresetsPage()
                        case .settings: SettingsPage()
                        }
                    }.padding(28).frame(maxWidth: 1120)
                        .frame(maxWidth: .infinity)
                }
                Divider()
                HStack(spacing: 9) {
                    if model.busy { ProgressView().controlSize(.small) }
                    else { Image(systemName: model.failed ? "exclamationmark.circle" : "info.circle").foregroundStyle(model.failed ? .orange : .secondary) }
                    Text(model.message).font(.caption).lineLimit(2).textSelection(.enabled)
                    Spacer(minLength: 4)
                    if model.lastSent != nil && !model.visualConfirmed && model.connection.connected {
                        Button("Looks correct") { model.visualConfirmed = true; model.message = "You confirmed the current logo lighting." }
                            .font(.caption).help("Only click after checking the physical mouse logo.")
                    }
                }.padding(.horizontal, 22).padding(.vertical, 12).background(.bar)
            }.background(Color(nsColor: .windowBackgroundColor))
        }
        .frame(minWidth: 860, minHeight: 640)
    }
}

private struct OverviewPage: View {
    @EnvironmentObject private var model: AppModel
    private let quickColors = ["A58AFF", "45DDCA", "F786B6", "FF795E", "6BB5FF", "FFFFFF"]
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                PageHeading(title: "Make it yours.", subtitle: "A little light. A workspace that feels like you.")
                StatusPill(text: model.connection.connected ? "Connected" : "Disconnected", active: model.connection.connected)
            }
            StudioCard(title: "") {
                HStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("YOUR DEVICE").font(.system(size: 10, weight: .semibold)).tracking(2).foregroundStyle(model.accent)
                        Text("ROG Strix\nImpact").font(.system(size: 33, weight: .bold, design: .rounded))
                        Text("One logo. Your signature colour.").font(.callout).foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 8) {
                            Label(model.effect.rawValue + " preview", systemImage: model.effect.symbol)
                            HStack { Circle().fill(model.color).frame(width: 11, height: 11); Text("#" + model.hex).monospaced(); Text("· " + model.selectedName).foregroundStyle(.secondary) }
                        }.font(.caption)
                        HStack {
                            Button("Apply lighting") { Task { await model.apply() } }.buttonStyle(.borderedProminent).disabled(!model.canApply)
                            Button { Task { await model.apply(off: true) } } label: { Image(systemName: "power") }
                                .disabled(!model.connection.connected || model.busy).help("Turn logo lighting off")
                        }.controlSize(.large)
                        Text(model.hardwareLabel).font(.caption2).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    VStack(spacing: 4) {
                        LiveMousePreview(live: model.live, fallback: model.color, brightness: Double(model.brightness) / 4, off: model.effect == .off || model.brightness == 0).frame(height: 280)
                        Text("COLOUR PREVIEW").font(.system(size: 9, weight: .medium)).tracking(1.7).foregroundStyle(.tertiary)
                    }.frame(maxWidth: .infinity)
                }.padding(4)
            }
            if !model.connection.connected {
                Label("Connect the mouse with its USB cable. AuraMac checks automatically; your normal mouse controls remain available.", systemImage: "cable.connector")
                    .font(.callout).foregroundStyle(.secondary)
            }
            HStack(alignment: .top, spacing: 16) {
                StudioCard(title: "A change of colour", subtitle: "Choose a swatch, then apply when you're ready.") {
                    SwatchRow(colors: quickColors, selected: model.hex, choose: model.choose)
                    Button("Open Lighting Studio", systemImage: "arrow.up.right") { model.destination = .studio }.buttonStyle(.plain).foregroundStyle(model.accent).font(.caption.weight(.medium))
                }
                StudioCard(title: "Your sound. Your light.", subtitle: "Native system audio · Local processing") {
                    HStack(spacing: 12) {
                        Image(systemName: "waveform").font(.system(size: 30)).foregroundStyle(model.accent)
                        Text("System audio will drive the single logo zone. No recordings. No cloud.").font(.caption).foregroundStyle(.secondary)
                    }
                    Button("View Audio Sync", systemImage: "arrow.up.right") { model.destination = .audio }.buttonStyle(.plain).foregroundStyle(model.accent).font(.caption.weight(.medium))
                }
            }
            if !model.recentPresets.isEmpty {
                Text("Recently used").font(.headline)
                HStack {
                    ForEach(model.recentPresets.compactMap { id in model.presets.first { $0.id == id } }) { preset in
                        Button(preset.name) { model.select(preset); model.destination = .studio }.buttonStyle(.bordered)
                    }
                }
            }
        }
    }
}

struct LightingStudioPage: View {
    @EnvironmentObject private var model: AppModel
    @ViewState private var editing: LightingPreset?
    private let curated = ["A58AFF", "F786B6", "FF795E", "FFC66B", "B6E76E", "45DDCA", "6BB5FF", "FFFFFF"]
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                PageHeading(title: "Lighting Studio", subtitle: "Find your colour. Fine-tune the feeling.")
                Button("Save preset", systemImage: "plus") { var value = model.selection; value.id = UUID(); value.name = "My lighting"; editing = value }.disabled(!model.validHex)
            }
            HStack(alignment: .top, spacing: 18) {
                VStack(spacing: 16) {
                    StudioCard(title: "Logo preview", subtitle: "One combined RGB zone") {
                        LiveMousePreview(live: model.live, fallback: model.color, brightness: Double(model.brightness) / 4, off: model.effect == .off || model.brightness == 0).frame(height: 290)
                        Text("Preview only · Changes apply when you choose.").font(.caption2).foregroundStyle(.secondary)
                    }
                    StudioCard(title: "Palette", subtitle: "Save up to 12 colours with your preset.") {
                        SwatchRow(colors: model.palette, selected: model.hex, choose: { model.hex = $0 })
                        HStack {
                            Button("Add colour", systemImage: "plus") { if let hex = try? RGB(hex: model.hex).hex { model.palette.append(hex) } }.disabled(!model.validHex || model.palette.count >= 12)
                            Button("Remove", systemImage: "minus") { if let index = model.palette.firstIndex(of: model.hex), model.palette.count > 1 { model.palette.remove(at: index) } }
                                .disabled(model.palette.count <= 1 || !model.palette.contains(model.hex))
                        }.font(.caption)
                    }
                }.frame(maxWidth: .infinity)
                VStack(spacing: 16) {
                    StudioCard(title: "Colour", subtitle: "Use the native colour wheel or enter exact values.") {
                        HStack {
                            ColorPicker("Colour wheel", selection: Binding(get: { model.color }, set: model.setColor), supportsOpacity: false)
                            Button { model.toggleFavoriteColor() } label: { Image(systemName: model.favoriteColors.contains(model.hex) ? "heart.fill" : "heart") }
                                .buttonStyle(.plain).foregroundStyle(model.accent).help("Toggle favourite colour")
                        }
                        HStack {
                            Text("HEX").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                            TextField("RRGGBB", text: $model.hex).font(.body.monospaced()).textFieldStyle(.roundedBorder).accessibilityLabel("Hex colour")
                        }
                        HStack {
                            channel("R", keyPath: \.red); channel("G", keyPath: \.green); channel("B", keyPath: \.blue)
                        }
                        if !model.validHex { Text("Enter exactly six hex digits.").font(.caption).foregroundStyle(.red) }
                        SwatchRow(colors: curated, selected: model.hex, choose: model.choose)
                        if !model.favoriteColors.isEmpty {
                            Text("FAVOURITES").font(.system(size: 9, weight: .semibold)).tracking(1).foregroundStyle(.secondary)
                            SwatchRow(colors: model.favoriteColors, selected: model.hex, choose: model.choose)
                        }
                        if !model.recentColors.isEmpty {
                            Text("RECENT").font(.system(size: 9, weight: .semibold)).tracking(1).foregroundStyle(.secondary)
                            SwatchRow(colors: model.recentColors, selected: model.hex, choose: model.choose)
                        }
                    }
                    StudioCard(title: "Brightness") {
                        HStack {
                            Image(systemName: "sun.min")
                            Slider(value: Binding(get: { Double(model.brightness) }, set: { model.brightness = Int($0) }), in: 0...4, step: 1).accessibilityLabel("Brightness")
                            Text("\(model.brightness * 25)%").font(.caption.monospacedDigit()).frame(width: 38)
                        }
                        Text("Five device levels. Intermediate levels await visual verification.").font(.caption2).foregroundStyle(.secondary)
                    }
                    HStack {
                        Button("Apply lighting") { Task { await model.apply() } }.buttonStyle(.borderedProminent).disabled(!model.canApply)
                        Button("Turn off") { Task { await model.apply(off: true) } }.disabled(!model.connection.connected || model.busy)
                    }.controlSize(.large).frame(maxWidth: .infinity, alignment: .trailing)
                }.frame(maxWidth: .infinity)
            }
            StudioCard(title: "Effects", subtitle: "Single-zone lighting. Repeated RGB updates verified at 10 Hz.") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 125))], spacing: 10) {
                    ForEach(StudioEffect.allCases, id: \.self) { effect in
                        Button { model.effect = effect } label: {
                            HStack { Image(systemName: effect.symbol); Text(effect.rawValue).font(.caption); Spacer();  }
                                .padding(12).background(model.effect == effect ? model.accent.opacity(0.13) : .primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 9))
                        }.buttonStyle(.plain)
                    }
                }
                HStack { Text("Effect speed").font(.caption); Slider(value: $model.speed, in: 0.1...5); Text(String(format: "%.1f×", model.speed)).font(.caption.monospacedDigit()) }.disabled(!model.effect.requiresStreaming || model.effect == .audio)
                if model.effectsRunning { Button("Stop effect and restore static") { Task { await model.stopEffects() } } }
            }
        }
        .sheet(item: $editing) { preset in PresetEditor(preset: preset) }
    }
    private func channel(_ name: String, keyPath: KeyPath<RGB, UInt8>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(name).font(.caption2).foregroundStyle(.secondary)
            TextField(name, value: Binding(get: { Int((try? RGB(hex: model.hex)[keyPath: keyPath]) ?? 0) }, set: { value in
                guard (0...255).contains(value), let current = try? RGB(hex: model.hex) else { return }
                let byte = UInt8(value)
                model.hex = RGB(red: name == "R" ? byte : current.red, green: name == "G" ? byte : current.green, blue: name == "B" ? byte : current.blue).hex
            }), format: .number).textFieldStyle(.roundedBorder).accessibilityLabel("\(name) channel from 0 to 255")
        }
    }
}

