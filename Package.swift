// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "CatMode",
    platforms: [.macOS(.v13)],
    targets: [
        // Pure logic (double-tap chord detection), no AppKit, unit-tested.
        .target(name: "CatModeCore"),
        // The menu bar app: event tap, overlay, status item.
        .executableTarget(
            name: "CatMode",
            dependencies: ["CatModeCore"]
        ),
        .testTarget(
            name: "CatModeCoreTests",
            dependencies: ["CatModeCore"]
        ),
    ]
)
