// swift-tools-version: 5.10

import PackageDescription

let ghosttyVTPrefix = Context.environment["TNT_GHOSTTY_VT_PREFIX"]
let ghosttyVTIsEnabled = ghosttyVTPrefix?.isEmpty == false

let ghosttyBridgeCSettings: [CSetting] = {
    guard let ghosttyVTPrefix, !ghosttyVTPrefix.isEmpty else {
        return [
            .define("TNT_ALLOW_TEMPORARY_MOCK_BACKEND", to: "1")
        ]
    }
    return [
        .define("TNT_GHOSTTY_VT_ENABLED", to: "1"),
        .unsafeFlags(["-I\(ghosttyVTPrefix)/include"])
    ]
}()

let ghosttyBridgeLinkerSettings: [LinkerSetting] = {
    guard let ghosttyVTPrefix, !ghosttyVTPrefix.isEmpty else {
        return []
    }
    return [
        .unsafeFlags([
            "-L\(ghosttyVTPrefix)/lib",
            "-lghostty-vt",
            "-Xlinker", "-rpath",
            "-Xlinker", "\(ghosttyVTPrefix)/lib"
        ])
    ]
}()

let package = Package(
    name: "TNT",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "tnt-app", targets: ["TNTApp"]),
        .executable(name: "tnt", targets: ["TNTCLI"])
    ],
    targets: [
        .executableTarget(
            name: "TNTApp",
            dependencies: [
                "TNTCore",
                "TNTRenderer",
                "TNTConfig",
                "TNTACP",
                "TNTSafety"
            ]
        ),
        .target(
            name: "TNTCore",
            dependencies: [
                "TNTGhosttyBridge",
                "TNTConfig"
            ]
        ),
        .target(
            name: "TNTGhosttyBridge",
            path: "Sources/TNTGhosttyBridge",
            publicHeadersPath: "include",
            cSettings: ghosttyBridgeCSettings,
            linkerSettings: ghosttyBridgeLinkerSettings
        ),
        .target(name: "TNTRenderer", dependencies: ["TNTCore"]),
        .target(name: "TNTACP", dependencies: ["TNTConfig", "TNTSafety"]),
        .target(name: "TNTConfig"),
        .target(name: "TNTSafety", dependencies: ["TNTConfig"]),
        .executableTarget(name: "TNTCLI", dependencies: ["TNTConfig", "TNTSafety"]),
        .testTarget(name: "TNTGhosttyBridgeTests", dependencies: ["TNTGhosttyBridge", "TNTCore"]),
        .testTarget(name: "TNTCoreTests", dependencies: ["TNTCore"]),
        .testTarget(name: "TNTRendererTests", dependencies: ["TNTRenderer"]),
        .testTarget(name: "TNTACPTests", dependencies: ["TNTACP"]),
        .testTarget(name: "TNTConfigTests", dependencies: ["TNTConfig"]),
        .testTarget(name: "TNTSafetyTests", dependencies: ["TNTSafety"]),
        .testTarget(name: "TNTAppSourceTests", dependencies: [])
    ]
)
