// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import AuraCore

struct PresetsPage: View {
    @EnvironmentObject private var model: AppModel
    @ViewState private var editing: LightingPreset?
    @ViewState private var deleting: LightingPreset?
    @ViewState private var favoritesOnly = false
    @ViewState private var search = ""
    private var visible: [LightingPreset] {
        model.presets.filter { (!favoritesOnly || $0.favorite) && (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)) }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                PageHeading(title: "Your collection", subtitle: "A mood for every moment. Saved only on this Mac.")
                Button("New preset", systemImage: "plus") { editing = LightingPreset(name: "Untitled", palette: [model.validHex ? model.hex : "A58AFF"]) }.buttonStyle(.borderedProminent)
            }
            HStack {
                TextField("Find a preset", text: $search).textFieldStyle(.roundedBorder).frame(maxWidth: 230)
                Toggle("Favourites", isOn: $favoritesOnly).toggleStyle(.button)
                Spacer()
                Button("Import", systemImage: "square.and.arrow.down") { model.importProfiles() }
                Button("Export", systemImage: "square.and.arrow.up") { model.exportProfiles() }
            }
            if visible.isEmpty {
                ContentUnavailableView("No matching presets", systemImage: "square.stack.3d.up", description: Text("Try another search or create your own palette."))
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), alignment: .top)], spacing: 16) {
                ForEach(visible) { preset in
                    VStack(alignment: .leading, spacing: 14) {
                        ZStack(alignment: .topTrailing) {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(LinearGradient(colors: preset.palette.map { Color(hex: $0) }, startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(height: 95)
                                .overlay(alignment: .bottomLeading) {
                                    Image(systemName: preset.effect.symbol).font(.system(size: 25, weight: .light)).foregroundStyle(.white.opacity(0.9)).padding(14)
                                }
                            Button {
                                var changed = preset; changed.favorite.toggle(); model.savePreset(changed)
                            } label: {
                                Image(systemName: preset.favorite ? "heart.fill" : "heart").foregroundStyle(.white)
                                    .padding(9).background(.black.opacity(0.2), in: Circle())
                            }.buttonStyle(.plain).padding(8).help("Toggle favourite \(preset.name)")
                        }
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(preset.name).font(.headline)
                                Text("\(preset.effect.rawValue) · \(preset.palette.count) palette colours")
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            Menu {
                                Button("Edit / Rename") { editing = preset }
                                Button("Duplicate") { var copy = preset; copy.id = UUID(); copy.name += " Copy"; copy.builtIn = false; model.savePreset(copy) }
                                Button("Delete…", role: .destructive) { deleting = preset }
                            } label: { Image(systemName: "ellipsis") }.menuStyle(.borderlessButton).frame(width: 22)
                        }
                        Button(model.selectedPreset == preset.id ? "Selected in Studio" : "Open in Studio") { model.select(preset); model.destination = .studio }
                            .frame(maxWidth: .infinity).buttonStyle(.bordered)
                    }
                    .padding(14).background(.background, in: RoundedRectangle(cornerRadius: 17))
                    .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(.primary.opacity(0.07)))
                }
            }
        }
        .sheet(item: $editing) { preset in PresetEditor(preset: preset) }
        .alert("Delete preset?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })) {
            Button("Cancel", role: .cancel) { deleting = nil }
            Button("Delete", role: .destructive) { if let deleting { model.removePreset(deleting.id) }; deleting = nil }
        } message: { Text("This removes \(deleting?.name ?? "the preset") from your local collection. Export a copy first if you want to keep it.") }
    }
}

struct PresetEditor: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @ViewState var preset: LightingPreset
    @ViewState private var paletteText = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            PageHeading(title: "Make it personal", subtitle: "Edit your preset. Saving does not change the mouse.")
            Form {
                TextField("Name", text: $preset.name)
                Picker("Effect", selection: $preset.effect) {
                    ForEach(StudioEffect.allCases, id: \.self) { effect in Text(effect.rawValue).tag(effect) }
                }
                TextField("Palette", text: $paletteText, prompt: Text("A58AFF, 45DDCA, F786B6"))
                Text("Up to 12 colours, separated by commas. Software effects use a single combined logo colour.")
                    .font(.caption).foregroundStyle(.secondary)
                Stepper("Brightness: \(preset.brightness * 25)%", value: $preset.brightness, in: 0...4)
                Toggle("Favourite", isOn: $preset.favorite)
            }.formStyle(.grouped)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save preset") {
                    preset.palette = parsedColors; preset.builtIn = false
                    model.savePreset(preset)
                    if !model.failed { dismiss() }
                }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction).disabled(!valid)
            }
        }.padding(26).frame(width: 510)
            .onAppear { paletteText = preset.palette.joined(separator: ", ") }
    }
    private var parsedColors: [String] { paletteText.split(separator: ",", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) } }
    private var valid: Bool { var value = preset; value.palette = parsedColors; return (try? value.validated()) != nil }
}

struct SettingsPage: View {
    @EnvironmentObject private var model: AppModel
    @ViewState private var diagnostics = false
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            PageHeading(title: "Settle in.", subtitle: "Make AuraMac work the way you do.")
            StudioCard(title: "Appearance") {
                Picker("Appearance", selection: $model.appearance) { ForEach(["System", "Light", "Dark"], id: \.self) { Text($0) } }.pickerStyle(.segmented)
                HStack {
                    Text("Accent colour").font(.callout)
                    Spacer()
                    SwatchRow(colors: ["9275EE", "E776A8", "E98E57", "4DAE94", "5794D5"], selected: model.accentHex, choose: { model.accentHex = $0 }).frame(width: 210)
                }
            }
            StudioCard(title: "Everyday behaviour") {
                Toggle("Launch AuraMac at login", isOn: Binding(get: { model.loginEnabled }, set: model.setLogin))
                if !model.loginStatus.isEmpty { Text(model.loginStatus).font(.caption).foregroundStyle(.secondary) }
                Divider()
                Toggle("Keep running in the menu bar when the window closes", isOn: $model.keepInMenuBar)
                Divider()
                Toggle("Restore the last lighting selection on launch and reconnect", isOn: $model.restoreLast)
                Text("Off by default. When enabled, the last lighting selection resumes after connection. Audio capture always requires an explicit start. Errors are never retried.").font(.caption).foregroundStyle(.secondary)
                Divider()
                Toggle("Turn off lighting when this Mac sleeps", isOn: $model.offOnSleep)
                Text("Best effort before sleep. Enable restore above to reapply your selection after wake.").font(.caption).foregroundStyle(.secondary)
            }
            StudioCard(title: "Hardware and privacy") {
                LabeledContent("Lighting zones", value: "One logo zone")
                HStack { Text("Maximum update rate"); Slider(value: $model.maximumHz, in: 1...10, step: 1); Text("\(Int(model.maximumHz)) Hz").monospacedDigit() }
                LabeledContent("Audio capture", value: model.audioStatus)
                Text("AuraMac never saves lighting to onboard memory. Profiles stay on this Mac. Audio is processed locally and never saved or uploaded.").font(.caption).foregroundStyle(.secondary)
            }
            StudioCard(title: "Advanced") {
                DisclosureGroup("Device diagnostics", isExpanded: $diagnostics) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("ASUS P303 · 0B05:1847 · FF01:01 · USB\nOutput: 64 bytes · Report ID: 0\nStatic writes: 500 ms guard · No automatic retries")
                            .font(.caption.monospaced()).textSelection(.enabled)
                        ForEach(model.connection.diagnostics, id: \.self) { Text($0).font(.caption2.monospaced()).foregroundStyle(.secondary).textSelection(.enabled) }
                        Button("Refresh discovery") { Task { await model.refresh() } }
                        Text("Recent errors").font(.subheadline.weight(.semibold))
                        if model.errors.isEmpty { Text("No errors this session.").font(.caption).foregroundStyle(.secondary) }
                        ForEach(Array(model.errors.enumerated()), id: \.offset) { _, error in Text(error).font(.caption).textSelection(.enabled) }
                    }.padding(.top, 12)
                }
            }
            Text("AuraMac · GPL-3.0-or-later\nAn independent project. Not affiliated with ASUS.").font(.caption2).foregroundStyle(.tertiary)
        }
    }
}
