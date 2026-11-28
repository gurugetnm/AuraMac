// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import AppKit
import Combine
import ServiceManagement
import UniformTypeIdentifiers
import AuraCore
import AuraHID
import AuraAudio

enum Destination: String, CaseIterable, Identifiable {
    case overview = "Overview", studio = "Lighting Studio", audio = "Audio Sync", presets = "Presets", settings = "Settings"
    var id: String { rawValue }
    var symbol: String {
        switch self { case .overview: "square.grid.2x2"; case .studio: "slider.horizontal.3"; case .audio: "waveform"; case .presets: "square.stack.3d.up"; case .settings: "gearshape" }
    }
}

struct DeviceSnapshot: Sendable {
    var connected: Bool
    var label: String
    var diagnostics: [String]
}

actor MouseService {
    func realtime(color: RGB, brightness: Int) throws {
        let discovery = HIDDiscovery()
        let matches = discovery.devices().filter { $0.identity.compatible }
        guard !matches.isEmpty else { throw AuraError.disconnected }
        guard matches.count == 1 else { throw AuraError.ambiguous }
        let transport = try NativeHIDTransport(entry: matches[0], cadence: .realtime)
        try transport.sendLightingReport(P303Protocol.packet(color: color, brightness: brightness))
    }
    func inspect() -> DeviceSnapshot {
        let entries = HIDDiscovery().devices()
        let matches = entries.filter { $0.identity.compatible && $0.outputSize == 64 }
        return DeviceSnapshot(connected: matches.count == 1,
            label: matches.count == 1 ? "Connected · Wired USB" : matches.isEmpty ? "Mouse disconnected" : "Connect only one P303",
            diagnostics: entries.map(\.summary))
    }
    func apply(_ preset: LightingPreset) throws {
        let preset = try preset.validated()
        guard !preset.effect.requiresStreaming else { throw AuraError.hid("Repeated RGB updates need physical validation first.") }
        let discovery = HIDDiscovery()
        let matches = discovery.devices().filter { $0.identity.compatible }
        guard !matches.isEmpty else { throw AuraError.disconnected }
        guard matches.count == 1 else { throw AuraError.ambiguous }
        let transport = try NativeHIDTransport(entry: matches[0])
        let off = preset.effect == .off
        try LightingController(transport: transport, connected: true)
            .set(color: RGB(hex: off ? "000000" : preset.palette[0]), brightness: off ? 0 : preset.brightness)
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published var destination: Destination = .overview
    @Published var hex = "A58AFF"
    @Published var brightness = 4
    @Published var effect: StudioEffect = .staticColor
    @Published var speed: Double = 1
    @Published var effectsRunning = false
    @Published var audioEnabled = false
    let live = LiveLighting()
    var audioFeatures: AudioFeatures { get { live.frame.features } set { live.frame.features = newValue } }
    var audioStatus: String { get { live.frame.status } set { live.frame.status = newValue } }
    var streamingHex: String? { get { live.frame.hex } set { live.frame.hex = newValue } }
    @Published var audioSettings = AudioSettings() {
        didSet { if let data = try? JSONEncoder().encode(audioSettings.sanitized()) { defaults.set(data, forKey: "audioSettings") } }
    }
    @Published var maximumHz: Double = 10 { didSet { defaults.set(maximumHz, forKey: "maximumHz") } }
    @Published var palette = ["A58AFF", "45DDCA", "F786B6"]
    @Published var presets: [LightingPreset] = []
    @Published var selectedPreset: UUID?
    @Published var favoriteColors: [String] = []
    @Published var recentColors: [String] = []
    @Published var recentPresets: [UUID] = []
    @Published var connection = DeviceSnapshot(connected: false, label: "Looking for your mouse…", diagnostics: [])
    @Published var busy = false
    @Published var message = "Your workspace is ready. Choose a colour to preview."
    @Published var failed = false
    @Published var errors: [String] = []
    @Published var lastSent: LightingPreset?
    @Published var visualConfirmed = false
    @Published var sleeping = false
    @Published var appearance: String { didSet { defaults.set(appearance, forKey: "appearance") } }
    @Published var accentHex: String { didSet { defaults.set(accentHex, forKey: "accent") } }
    @Published var restoreLast: Bool { didSet { defaults.set(restoreLast, forKey: "restoreLast") } }
    @Published var offOnSleep: Bool { didSet { defaults.set(offOnSleep, forKey: "offOnSleep") } }
    @Published var keepInMenuBar: Bool { didSet { defaults.set(keepInMenuBar, forKey: "keepInMenuBar") } }
    @Published var loginEnabled = SMAppService.mainApp.status == .enabled
    @Published var loginStatus = ""
    private let defaults: UserDefaults
    private let store: ProfileStore
    private let service = MouseService()
    private var poll: Task<Void, Never>?
    private var subscriptions = Set<AnyCancellable>()
    private var canSaveProfiles = true
    private var didInspect = false
    private let capture = CaptureSession(source: AudioCapture())
    private var streamTask: Task<Void, Never>?
    private var streamGeneration = 0
    private var restoreState: LightingPreset?
    private var savedStaticState: LightingPreset?
    private var previousStreamColor = RGB(red: 0, green: 0, blue: 0)
    private var frameGate = LightingFrameGate()
    private var streamStarted: Double = 0

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        appearance = defaults.string(forKey: "appearance") ?? "System"
        accentHex = defaults.string(forKey: "accent") ?? "9275EE"
        restoreLast = defaults.bool(forKey: "restoreLast")
        offOnSleep = defaults.bool(forKey: "offOnSleep")
        keepInMenuBar = defaults.object(forKey: "keepInMenuBar") as? Bool ?? true
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AuraMac", isDirectory: true)
        store = ProfileStore(url: root.appendingPathComponent("presets.json"))
        do { presets = try store.load() ?? LightingPreset.builtIns }
        catch { presets = LightingPreset.builtIns; canSaveProfiles = false; fail("Could not read presets; existing file preserved. \(error)") }
        favoriteColors = (defaults.stringArray(forKey: "favoriteColors") ?? ["A58AFF", "45DDCA", "F786B6"]).filter { (try? RGB(hex: $0)) != nil }
        recentColors = (defaults.stringArray(forKey: "recentColors") ?? []).filter { (try? RGB(hex: $0)) != nil }
        recentPresets = (defaults.stringArray(forKey: "recentPresets") ?? []).compactMap(UUID.init(uuidString:))
        if let data = defaults.data(forKey: "audioSettings"), let settings = try? JSONDecoder().decode(AudioSettings.self, from: data) { audioSettings = settings.sanitized() }
        let hz = defaults.double(forKey: "maximumHz"); maximumHz = hz.isFinite && hz >= 1 ? min(10, hz) : 10
        if let data = defaults.data(forKey: "lastSelection"), let value = try? ProfileDocument.decode(data).presets.first {
            select(value)
            if !value.effect.requiresStreaming { savedStaticState = value }
        }
        if let data = defaults.data(forKey: "lastStaticState"), let value = try? ProfileDocument.decode(data).presets.first, !value.effect.requiresStreaming {
            savedStaticState = value
        }
        let notifications = NSWorkspace.shared.notificationCenter
        notifications.publisher(for: NSWorkspace.willSleepNotification).receive(on: RunLoop.main).sink { [weak self] _ in
            MainActor.assumeIsolated { self?.willSleep() }
        }.store(in: &subscriptions)
        notifications.publisher(for: NSWorkspace.didWakeNotification).receive(on: RunLoop.main).sink { [weak self] _ in
            MainActor.assumeIsolated { self?.didWake() }
        }.store(in: &subscriptions)
    }

    var color: Color { Color(hex: hex) }
    var accent: Color { Color(hex: accentHex) }
    var validHex: Bool { (try? RGB(hex: hex)) != nil }
    var canApply: Bool { connection.connected && !busy && !sleeping && validHex }
    var displayColor: Color { Color(hex: streamingHex ?? hex) }
    var selectedName: String { presets.first { $0.id == selectedPreset }?.name ?? "Custom lighting" }
    var selection: LightingPreset {
        LightingPreset(id: selectedPreset ?? UUID(), name: selectedName,
                       palette: Array(([hex] + palette.filter { $0 != hex }).prefix(12)), effect: effect, brightness: brightness, speed: speed)
    }
    var scheme: ColorScheme? { appearance == "Dark" ? .dark : appearance == "Light" ? .light : nil }
    var hardwareLabel: String {
        guard connection.connected else { return "Reconnect to control lighting" }
        if effectsRunning { return audioEnabled ? "Audio Sync active · Live output preview" : "Software effect active · Live output preview" }
        guard let lastSent else { return "No lighting change sent this session" }
        let value = lastSent.effect == .off ? "Off" : "#\(lastSent.palette[0])"
        return visualConfirmed ? "Visually confirmed · \(value)" : "Last sent · \(value) · Awaiting visual check"
    }

    func start() {
        guard poll == nil else { return }
        poll = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                do { try await Task.sleep(for: .seconds(2)) } catch { break }
            }
        }
    }

    func refresh() async {
        guard !sleeping else { return }
        let previous = connection.connected
        connection = await service.inspect()
        if previous && !connection.connected {
            await stopEffects(restore: false)
            visualConfirmed = false; lastSent = nil
            message = "Mouse disconnected. Reconnect its USB cable to resume control."
        }
        let shouldRestore = connection.connected && !previous && restoreLast && effect != .audio && !busy
        let first = !didInspect
        didInspect = true
        if shouldRestore && (!first || defaults.data(forKey: "lastSelection") != nil) { await apply() }
    }

    func setColor(_ value: Color) {
        guard let rgb = NSColor(value).usingColorSpace(.sRGB) else { return }
        hex = RGB(red: UInt8((min(1, max(0, rgb.redComponent)) * 255).rounded()),
                  green: UInt8((min(1, max(0, rgb.greenComponent)) * 255).rounded()),
                  blue: UInt8((min(1, max(0, rgb.blueComponent)) * 255).rounded())).hex
    }
    func choose(_ value: String) { hex = value; effect = .staticColor; selectedPreset = nil }
    func select(_ preset: LightingPreset) {
        selectedPreset = preset.id; hex = preset.palette.first ?? "FFFFFF"
        palette = preset.palette; effect = preset.effect; brightness = preset.brightness; speed = preset.speed
    }
    func apply(off: Bool = false) async {
        guard !busy, connection.connected, (!sleeping || off) else { return }
        if !off && effect.requiresStreaming {
            if effect == .audio { await startAudio() } else { await startEffects() }
            return
        }
        busy = true
        defer { busy = false }
        await stopEffects(restore: false)
        var requested = selection
        if off { requested.effect = .off; requested.palette = ["000000"]; requested.brightness = 0 }
        let isSleepOperation = sleeping
        do {
            try await service.apply(requested)
            lastSent = requested; visualConfirmed = false; failed = false
            message = off ? "Off command sent. Check that the logo is dark." : "Lighting sent. Check the logo to confirm the result."
            if !off {
                recentColors = Array(([hex] + recentColors.filter { $0 != hex }).prefix(8))
                defaults.set(recentColors, forKey: "recentColors")
                if let selectedPreset {
                    recentPresets = Array(([selectedPreset] + recentPresets.filter { $0 != selectedPreset }).prefix(4))
                    defaults.set(recentPresets.map(\.uuidString), forKey: "recentPresets")
                }
            }
            // Turning off is also a user-selected last state. Sleep-off must not overwrite it.
            if !isSleepOperation {
                savedStaticState = requested
                defaults.set(try ProfileDocument(presets: [requested]).encoded(), forKey: "lastSelection")
                defaults.set(try ProfileDocument(presets: [requested]).encoded(), forKey: "lastStaticState")
            }
        } catch { fail(String(describing: error)) }
    }
    func toggleFavoriteColor() {
        guard let value = try? RGB(hex: hex).hex else { return }
        if favoriteColors.contains(value) { favoriteColors.removeAll { $0 == value } }
        else { favoriteColors = Array((favoriteColors + [value]).suffix(16)) }
        defaults.set(favoriteColors, forKey: "favoriteColors")
    }
    func savePreset(_ preset: LightingPreset) {
        do {
            let valid = try preset.validated()
            guard canSaveProfiles else { throw AuraError.hid("Presets could not be loaded. Export your current collection before repairing the existing file.") }
            var next = presets
            if let index = next.firstIndex(where: { $0.id == valid.id }) { next[index] = valid }
            else { next.append(valid) }
            try store.save(next); presets = next; message = "Saved \(valid.name) locally."; failed = false
        } catch { fail(String(describing: error)) }
    }
    func removePreset(_ id: UUID) {
        guard canSaveProfiles else { return }
        do {
            let next = presets.filter { $0.id != id }
            try store.save(next); presets = next
            if selectedPreset == id { selectedPreset = nil }
        } catch { fail(String(describing: error)) }
    }
    func exportProfiles() {
        let panel = NSSavePanel(); panel.allowedContentTypes = [.json]; panel.nameFieldStringValue = "AuraMac Profiles.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try ProfileDocument(presets: presets).encoded().write(to: url, options: .atomic); message = "Profiles exported."; failed = false }
        catch { fail(String(describing: error)) }
    }
    func importProfiles() {
        let panel = NSOpenPanel(); panel.allowedContentTypes = [.json]; panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            guard canSaveProfiles else { throw AuraError.hid("Repair the existing profile file before importing.") }
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= 1_048_576 else { throw ProfileError.tooLarge }
            let imported = try ProfileDocument.decode(Data(contentsOf: url)).presets.map { original in
                var value = original; value.id = UUID(); value.builtIn = false; return value
            }
            let next = presets + imported
            try store.save(next); presets = next; message = "Imported \(imported.count) presets. No lighting was changed."; failed = false
        } catch { fail(String(describing: error)) }
    }
    func setLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginEnabled = SMAppService.mainApp.status == .enabled
            loginStatus = SMAppService.mainApp.status == .requiresApproval ? "Approve AuraMac in System Settings → Login Items." : ""
        } catch { loginEnabled = SMAppService.mainApp.status == .enabled; fail("Launch at login: \(error)") }
    }
    func fail(_ text: String) {
        failed = true; message = text
        errors = Array((["\(Date().formatted(date: .omitted, time: .standard)) · \(text)"] + errors).prefix(20))
    }
    private func willSleep() {
        sleeping = true
        Task { await stopEffects(restore: !offOnSleep); if offOnSleep && connection.connected { await apply(off: true) } }
    }
    private func didWake() {
        sleeping = false
        connection.connected = false
        Task { await refresh() }
    }

    func startEffects() async {
        guard !busy, connection.connected, !sleeping else { return }
        busy = true
        defer { busy = false }
        await stopEffects(restore: false)
        restoreState = lastSent.flatMap { $0.effect.requiresStreaming ? nil : $0 } ?? savedStaticState
        effectsRunning = true; streamStarted = ProcessInfo.processInfo.systemUptime
        frameGate = LightingFrameGate(); visualConfirmed = false
        defaults.set(try? ProfileDocument(presets: [selection]).encoded(), forKey: "lastSelection")
        launchStream()
        message = "Software effect running at up to \(Int(maximumHz)) Hz. Check the physical logo."; failed = false
    }
    func startAudio() async {
        guard !busy, connection.connected, !sleeping else { return }
        busy = true
        defer { busy = false }
        await stopEffects(restore: false)
        restoreState = lastSent.flatMap { $0.effect.requiresStreaming ? nil : $0 } ?? savedStaticState
        let generation = streamGeneration
        do {
            audioStatus = "Starting capture; macOS may request permission…"
            try await capture.start(source: audioSettings.source)
            guard generation == streamGeneration, connection.connected, !sleeping else { await capture.stop(); return }
            audioEnabled = true; effectsRunning = true
            streamStarted = ProcessInfo.processInfo.systemUptime; frameGate = LightingFrameGate()
            visualConfirmed = false; failed = false; launchStream()
            message = "Audio Sync is capturing locally. Play music to verify physical response."
        } catch { audioStatus = "Capture stopped"; fail(String(describing: error)); await capture.stop() }
    }
    func changeAudioSource(_ source: String) async {
        let restart = audioEnabled
        await stopEffects()
        audioSettings.source = source
        if restart { await startAudio() }
    }
    func stopEffects(restore: Bool = true) async {
        let wasRunning = effectsRunning || audioEnabled
        streamGeneration += 1; streamTask?.cancel(); streamTask = nil
        effectsRunning = false; audioEnabled = false; streamingHex = nil
        await capture.stop(); audioFeatures = AudioFeatures(); audioStatus = "Audio capture is off"
        let state = restoreState; restoreState = nil; frameGate = LightingFrameGate()
        if restore && wasRunning && connection.connected {
            // No protocol readback exists: restore the last static state this process actually sent.
            var fallback = LightingPreset(name: "Off", palette: ["000000"], effect: .off, brightness: 0)
            if let state { fallback = state }
            do { try await service.apply(fallback); lastSent = fallback; visualConfirmed = false; message = "Effect stopped; previous app-owned static state restored." }
            catch { fail("Restore failed: \(error)") }
        }
    }
    func shutdown() async { poll?.cancel(); poll = nil; await stopEffects() }
    private func launchStream() {
        let generation = streamGeneration
        streamTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled && self.effectsRunning && generation == self.streamGeneration {
                let start = ProcessInfo.processInfo.systemUptime
                do {
                    try await self.streamTick(generation: generation)
                    let interval = 1 / max(1, min(10, self.maximumHz))
                    let remaining = interval - (ProcessInfo.processInfo.systemUptime - start)
                    if remaining > 0 { try await Task.sleep(for: .seconds(remaining)) }
                } catch is CancellationError { break }
                catch {
                    guard generation == self.streamGeneration else { break }
                    await self.stopEffects(restore: false)
                    self.fail("Effect stopped: \(error)")
                    break
                }
            }
        }
    }
    private func streamTick(generation: Int) async throws {
        guard generation == streamGeneration && connection.connected && !sleeping else { throw CancellationError() }
        let now = ProcessInfo.processInfo.systemUptime
        let color: RGB
        let level: Int
        var frame = live.frame
        if audioEnabled {
            let snapshot = try await capture.read(settings: audioSettings)
            guard generation == streamGeneration else { throw CancellationError() }
            frame.features = snapshot.features
            frame.status = snapshot.route + (snapshot.features.silent ? " · Silence / protected content" : " · Receiving audio")
            color = EffectRenderer.audio(snapshot.features, settings: audioSettings, time: now - streamStarted, previous: previousStreamColor)
            level = 4
        } else {
            color = EffectRenderer.color(preset: selection, time: now - streamStarted); level = brightness
        }
        previousStreamColor = color; frame.hex = color.hex; live.frame = frame
        let packet = try P303Protocol.packet(color: color, brightness: level)
        frameGate.offer(packet)
        guard frameGate.next(at: now, maximumHz: maximumHz) != nil else { return }
        guard generation == streamGeneration else { throw CancellationError() }
        try await service.realtime(color: color, brightness: level)
        guard generation == streamGeneration else { return }
    }
}

extension Color {
    init(hex: String) {
        let rgb = (try? RGB(hex: hex)) ?? RGB(red: 165, green: 138, blue: 255)
        self.init(.sRGB, red: Double(rgb.red) / 255, green: Double(rgb.green) / 255, blue: Double(rgb.blue) / 255)
    }
}
