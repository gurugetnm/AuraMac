// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import AuraCore

struct LiveFrame {
    var features = AudioFeatures()
    var hex: String?
    var status = "Audio capture is off"
}

/// Frame updates invalidate only meters and preview, never every picker and sidebar button.
@MainActor final class LiveLighting: ObservableObject {
    @Published var frame = LiveFrame()
}

struct LiveMousePreview: View {
    @ObservedObject var live: LiveLighting
    var fallback: Color
    var brightness: Double = 1
    var off = false
    var body: some View {
        MousePreview(color: live.frame.hex.map { Color(hex: $0) } ?? fallback,
                     brightness: brightness, off: live.frame.hex == "000000" || (live.frame.hex == nil && off))
    }
}

struct LiveAudioStatus: View {
    @ObservedObject var live: LiveLighting
    var body: some View { Text(live.frame.status).font(.caption).foregroundStyle(.secondary) }
}

struct LiveOutputLabel: View {
    @ObservedObject var live: LiveLighting
    let fallback: String
    var body: some View { Text("#" + (live.frame.hex ?? fallback)).monospaced() }
}
