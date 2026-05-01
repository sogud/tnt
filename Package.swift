// swift-tools-version: 5.10

import PackageDescription

// Placeholder manifest only. It reserves TNT's intended module boundaries
// without adding runnable app, CLI, terminal, renderer, ACP, or AI behavior.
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
            publicHeadersPath: "include"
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
        .testTarget(name: "TNTSafetyTests", dependencies: ["TNTSafety"])
    ]
)
