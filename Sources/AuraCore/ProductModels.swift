// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public extension RGB {
    var hex: String { String(format: "%02X%02X%02X", red, green, blue) }
    init(red: UInt8, green: UInt8, blue: UInt8) {
        self = try! RGB(hex: String(format: "%02X%02X%02X", red, green, blue))
    }
}

public enum StudioEffect: String, Codable, CaseIterable, Sendable {
    case staticColor = "Static", breathing = "Breathing", colourCycle = "Colour Cycle"
    case rainbow = "Rainbow", pulse = "Pulse", gradient = "Gradient Cycle"
    case random = "Random Colour", audio = "Audio Reactive", off = "Off"
    public var requiresStreaming: Bool { self != .staticColor && self != .off }
    public var symbol: String {
        switch self {
        case .staticColor: "circle.fill"
        case .breathing: "wind"
        case .colourCycle: "arrow.triangle.2.circlepath"
        case .rainbow: "rainbow"
        case .pulse: "waveform.path"
        case .gradient: "circle.lefthalf.filled"
        case .random: "shuffle"
        case .audio: "waveform"
        case .off: "power"
        }
    }
}

public struct LightingPreset: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var palette: [String]
    public var effect: StudioEffect
    public var brightness: Int
    public var speed: Double
    public var favorite: Bool
    public var builtIn: Bool
    public init(id: UUID = UUID(), name: String, palette: [String], effect: StudioEffect = .staticColor,
                brightness: Int = 4, speed: Double = 1, favorite: Bool = false, builtIn: Bool = false) {
        self.id = id; self.name = name; self.palette = palette; self.effect = effect
        self.brightness = brightness; self.speed = speed; self.favorite = favorite; self.builtIn = builtIn
    }
    public func validated() throws -> Self {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, name.count <= 80,
              (1...12).contains(palette.count), (0...4).contains(brightness),
              speed.isFinite, (0.1...5).contains(speed) else { throw ProfileError.invalid }
        var copy = self
        copy.palette = try palette.map { try RGB(hex: $0).hex }
        return copy
    }
    public static var builtIns: [Self] {
        let values: [(String, [String], StudioEffect)] = [
            ("Cyberpunk", ["F43DFF", "36E5FF", "FFD341"], .staticColor),
            ("Aurora", ["6BE7BD", "8B6CFF", "41C9F1"], .staticColor),
            ("Ocean", ["259CFF", "31D6CE", "0A2854"], .staticColor),
            ("Sunset", ["FF795E", "F4B85F", "A84BBA"], .staticColor),
            ("Midnight", ["6366F1", "25234E"], .staticColor),
            ("Neon", ["A4FF4F", "E9FF67"], .staticColor),
            ("Fire", ["FF592D", "FFB14A"], .staticColor),
            ("Ice", ["80E8FF", "D8F9FF"], .staticColor),
            ("Monochrome", ["FFFFFF", "777777"], .staticColor),
            ("Music Reactive", ["A58AFF", "45DDCA"], .audio)
        ]
        return values.enumerated().map { index, value in
            Self(id: UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", index + 1))!,
                 name: value.0, palette: value.1, effect: value.2, favorite: index < 3, builtIn: true)
        }
    }
}

public enum ProfileError: Error, CustomStringConvertible {
    case invalid, tooLarge, version
    public var description: String {
        switch self {
        case .invalid: "The profile contains invalid colours or settings."
        case .tooLarge: "Profiles must be smaller than 1 MB and contain at most 200 presets."
        case .version: "This profile version is not supported."
        }
    }
}

public struct ProfileDocument: Codable, Sendable {
    public var version = 1
    public var presets: [LightingPreset]
    public init(presets: [LightingPreset]) { self.presets = presets }
    public func encoded() throws -> Data {
        guard presets.count <= 200 else { throw ProfileError.tooLarge }
        let valid = try presets.map { try $0.validated() }
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(ProfileDocument(presets: valid))
        guard data.count <= 1_048_576 else { throw ProfileError.tooLarge }
        return data
    }
    public static func decode(_ data: Data) throws -> Self {
        guard data.count <= 1_048_576 else { throw ProfileError.tooLarge }
        var document = try JSONDecoder().decode(Self.self, from: data)
        guard document.version == 1 else { throw ProfileError.version }
        guard document.presets.count <= 200 else { throw ProfileError.tooLarge }
        document.presets = try document.presets.map { try $0.validated() }
        guard Set(document.presets.map(\.id)).count == document.presets.count else { throw ProfileError.invalid }
        return document
    }
}

/// Files contain preferences and palettes only, never audio or hardware reports.
public struct ProfileStore {
    public let url: URL
    public init(url: URL) { self.url = url }
    public func load() throws -> [LightingPreset]? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= 1_048_576 else { throw ProfileError.tooLarge }
        return try ProfileDocument.decode(Data(contentsOf: url)).presets
    }
    public func save(_ presets: [LightingPreset]) throws {
        let data = try ProfileDocument(presets: presets).encoded()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}
