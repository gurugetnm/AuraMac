// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import AuraCore

struct AudioSyncPage: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                PageHeading(title: "Sound, in colour.", subtitle: "Audio Sync · Real sound. Local processing. Your rhythm.")
                Toggle("Audio Sync", isOn: Binding(get: { model.audioEnabled }, set: { enabled in
                    Task { if enabled { await model.startAudio() } else { await model.stopEffects() } }
                })).toggleStyle(.switch).disabled(!model.connection.connected || model.busy)
            }
            HStack(alignment: .top, spacing: 18) {
                StudioCard(title: "Listening space") {
                    LiveAudioStatus(live: model.live)
                    HStack {
                        Picker("Source", selection: Binding(get: { model.audioSettings.source }, set: { value in Task { await model.changeAudioSource(value) } })) {
                            Text("System audio").tag("System audio"); Text("Microphone").tag("Microphone")
                        }.disabled(model.busy)
                        StatusPill(text: model.audioEnabled ? "Live" : "Off", active: model.audioEnabled)
                    }
                    AudioMeters(live: model.live, accent: model.accent)
                    Text(model.audioEnabled ? "Spectrum and waveform show captured samples. Silence can also mean protected content or denied access." : "Enable Audio Sync to capture audio. The visualiser stays empty until actual samples arrive.")
                        .font(.caption2).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity)
                StudioCard(title: "Logo preview", subtitle: "Software output · Check the physical mouse") {
                    LiveMousePreview(live: model.live, fallback: model.color).frame(height: 255)
                    HStack {
                        Text(model.audioSettings.effect.rawValue)
                        Spacer()
                        LiveOutputLabel(live: model.live, fallback: model.audioSettings.color)
                    }.font(.caption).foregroundStyle(.secondary)
                }.frame(width: 225)
            }
            StudioCard(title: "Find your rhythm") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 160))], spacing: 10) {
                    ForEach(ReactiveEffect.allCases, id: \.self) { effect in
                        Button { model.audioSettings.effect = effect } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Image(systemName: effect == .beat ? "bolt.fill" : effect == .spectrum ? "chart.bar.fill" : "waveform").foregroundStyle(model.accent)
                                Text(effect.rawValue).font(.caption.weight(.medium))
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(12)
                                .background(model.audioSettings.effect == effect ? model.accent.opacity(0.15) : .primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 10))
                        }.buttonStyle(.plain)
                    }
                }
            }
            HStack(alignment: .top, spacing: 18) {
                StudioCard(title: "Response") {
                    parameter("Sensitivity", value: $model.audioSettings.sensitivity, range: 0.2...5)
                    parameter("Smoothing", value: $model.audioSettings.smoothing, range: 0...1)
                    parameter("Beat threshold", value: $model.audioSettings.beatSensitivity, range: 1.05...3)
                    parameter("Noise gate", value: $model.audioSettings.noiseGate, range: 0...0.1)
                }
                StudioCard(title: "Light and silence") {
                    parameter("Minimum brightness", value: Binding(get: { model.audioSettings.minimumBrightness }, set: { model.audioSettings.minimumBrightness = min($0, model.audioSettings.maximumBrightness) }), range: 0...1)
                    parameter("Maximum brightness", value: Binding(get: { model.audioSettings.maximumBrightness }, set: { model.audioSettings.maximumBrightness = max($0, model.audioSettings.minimumBrightness) }), range: 0...1)
                    ColorPicker("Pulse colour", selection: Binding(get: { Color(hex: model.audioSettings.color) }, set: { value in
                        guard let c = NSColor(value).usingColorSpace(.sRGB) else { return }
                        model.audioSettings.color = RGB(red: UInt8(min(255,max(0,c.redComponent * 255))), green: UInt8(min(255,max(0,c.greenComponent * 255))), blue: UInt8(min(255,max(0,c.blueComponent * 255)))).hex
                    }), supportsOpacity: false)
                    SwatchRow(colors: model.palette, selected: model.audioSettings.color, choose: { model.audioSettings.color = $0 })
                    Picker("When silent", selection: $model.audioSettings.silence) { ForEach(SilenceBehavior.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                }
            }
            Label("Audio never leaves this Mac. Disabling Audio Sync stops capture and restores the last static state sent by this app; if none is known, the logo turns off.", systemImage: "lock.shield")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
    private func parameter(_ title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading, spacing: 6) { HStack { Text(title); Spacer(); Text(String(format: "%.2f", value.wrappedValue)).monospacedDigit().foregroundStyle(.secondary) }.font(.caption); Slider(value: value, in: range).accessibilityLabel(title) }
    }
}

private struct SpectrumView: View {
    let values: [Double]
    let color: Color
    var body: some View {
        Canvas { context, size in
            let step = size.width / CGFloat(max(1,values.count))
            for (index, value) in values.enumerated() {
                let height = max(2, CGFloat(min(1,max(0,value))) * size.height)
                let rect = CGRect(x: CGFloat(index) * step, y: size.height-height, width: max(1,step-3), height: height)
                context.fill(Path(roundedRect: rect, cornerRadius: 2), with: .linearGradient(Gradient(colors: [color.opacity(0.35), color]), startPoint: CGPoint(x: 0,y: size.height), endPoint: .zero))
            }
        }.accessibilityLabel("Live frequency spectrum from captured audio")
    }
}
private struct WaveformView: View {
    let values: [Double]
    let color: Color
    var body: some View {
        Canvas { context, size in
            var path = Path()
            for (index, value) in values.enumerated() {
                let point = CGPoint(x: CGFloat(index) / CGFloat(max(1, values.count-1)) * size.width, y: size.height/2 - CGFloat(min(1,max(-1,value))) * size.height/2)
                if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            context.stroke(path, with: .color(color.opacity(0.7)), lineWidth: 1.5)
        }.accessibilityLabel("Live waveform from captured audio")
    }
}

private struct AudioMeters: View {
    @ObservedObject var live: LiveLighting
    let accent: Color
    var body: some View {
        VStack(spacing: 14) {
            SpectrumView(values: live.frame.features.spectrum, color: accent).frame(height: 115)
            HStack { Text("BASS"); Spacer(); Text("MIDS"); Spacer(); Text("TREBLE") }
                .font(.system(size: 9, weight: .medium)).tracking(1).foregroundStyle(.secondary)
            WaveformView(values: live.frame.features.waveform, color: accent).frame(height: 48)
            HStack {
                Image(systemName: "speaker.wave.2").foregroundStyle(.secondary)
                ProgressView(value: min(1, live.frame.features.rms * 3)).tint(accent)
                Text(String(format: "%.0f dB", 20 * log10(max(0.00001, live.frame.features.rms)))).font(.caption.monospacedDigit()).frame(width: 55)
                Circle().fill(live.frame.features.beat ? accent : .secondary.opacity(0.2)).frame(width: 9,height: 9).help("Detected beat")
            }
        }
    }
}
