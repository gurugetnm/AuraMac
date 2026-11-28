// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "AuraMac", platforms: [.macOS(.v14)],
    products: [.executable(name: "auramac-cli", targets: ["AuraCLI"]), .executable(name: "AuraMac", targets: ["AuraApp"])],
    targets: [
        .target(name: "AuraCore"),
        .target(name: "AuraHID", dependencies: ["AuraCore"], linkerSettings: [.linkedFramework("IOKit")]),
        .executableTarget(name: "AuraCLI", dependencies: ["AuraCore", "AuraHID"]),
        .executableTarget(name: "AuraApp", dependencies: ["AuraCore", "AuraHID"]),
        .testTarget(name: "AuraCoreTests", dependencies: ["AuraCore"])
    ])
