// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DewSpace",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "LauncherCore"),
        .executableTarget(name: "DewSpace", dependencies: ["LauncherCore"]),
        .testTarget(name: "LauncherCoreTests", dependencies: ["LauncherCore", "DewSpace"])
    ]
)
