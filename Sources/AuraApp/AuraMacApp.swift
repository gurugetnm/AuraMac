// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import AppKit

@MainActor
final class ApplicationDelegate: NSObject, NSApplicationDelegate {
    weak var model: AppModel?
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Task { await model?.shutdown(); sender.reply(toApplicationShouldTerminate: true) }
        return .terminateLater
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !(model?.keepInMenuBar ?? true)
    }
}

@main
struct AuraMacApp: App {
    @NSApplicationDelegateAdaptor(ApplicationDelegate.self) private var delegate
    @StateObject private var model = AppModel()
    var body: some Scene {
        Window("AuraMac", id: "lighting") {
            WorkspaceView().environmentObject(model)
                .tint(model.accent).preferredColorScheme(model.scheme)
                .onAppear { delegate.model = model; model.start() }
        }
        .defaultSize(width: 1000, height: 720)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Import Profiles…") { model.importProfiles() }.keyboardShortcut("i", modifiers: [.command, .shift])
                Button("Export Profiles…") { model.exportProfiles() }.keyboardShortcut("e", modifiers: [.command, .shift])
            }
        }
        MenuBarExtra("AuraMac", systemImage: "computermouse") {
            AuraMenu().environmentObject(model)
        }
    }
}

private struct AuraMenu: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        Text("ROG Strix Impact").font(.headline)
        Text(model.connection.label)
        Divider()
        Button("Apply Selected Colour") { Task { await model.apply() } }.disabled(!model.canApply)
        Button("Turn Lighting Off") { Task { await model.apply(off: true) } }.disabled(!model.connection.connected || model.busy)
        Menu("Favourite Colours") {
            ForEach(model.favoriteColors, id: \.self) { hex in
                Button("#\(hex)") { model.choose(hex); Task { await model.apply() } }
                    .disabled(!model.connection.connected || model.busy)
            }
        }
        Menu("Presets") {
            ForEach(model.presets.filter(\.favorite)) { preset in
                Button(preset.name) { model.select(preset); Task { await model.apply() } }
                    .disabled(!model.connection.connected || model.busy)
            }
        }
        Toggle("Audio Sync", isOn: Binding(get: { model.audioEnabled }, set: { enabled in Task { if enabled { await model.startAudio() } else { await model.stopEffects() } } })).disabled(!model.connection.connected || model.busy)
        Divider()
        Button("Open AuraMac") { openWindow(id: "lighting"); NSApp.activate(ignoringOtherApps: true) }.keyboardShortcut("o")
        Button("Quit AuraMac") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}
