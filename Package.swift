// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "AuraMac", platforms: [.macOS("14.2")],
    products: [.executable(name: "auramac-cli", targets: ["AuraCLI"]), .executable(name: "AuraMac", targets: ["AuraApp"])],
    targets: [
        .target(name: "AuraCore"),
        .target(name: "AuraHID", dependencies: ["AuraCore"], linkerSettings: [.linkedFramework("IOKit")]),
        .target(name: "AuraAudioBridge", linkerSettings: [.linkedFramework("CoreAudio")]),
        .target(name: "AuraAudio", dependencies: ["AuraCore", "AuraAudioBridge"], linkerSettings: [.linkedFramework("Accelerate"), .linkedFramework("CoreAudio"), .linkedFramework("AVFoundation")]),
        .executableTarget(name: "AuraCLI", dependencies: ["AuraCore", "AuraHID"]),
        .executableTarget(name: "AuraApp", dependencies: ["AuraCore", "AuraHID", "AuraAudio"]),
        .testTarget(name: "AuraCoreTests", dependencies: ["AuraCore", "AuraAudio"])
    ])
