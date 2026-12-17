// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DewSpace",
    platforms: [.macOS(.v26)],
    dependencies: [
        .package(url: "https://github.com/Alamofire/Alamofire.git", exact: "5.12.2"),
        .package(url: "https://github.com/sparkle-project/Sparkle.git", exact: "2.10.1")
    ],
    targets: [
        .target(name: "LauncherCore"),
        .executableTarget(
            name: "DewSpace",
            dependencies: ["LauncherCore", "Alamofire", .product(name: "Sparkle", package: "Sparkle")],
            linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])]
        ),
        .testTarget(name: "LauncherCoreTests", dependencies: ["LauncherCore", "DewSpace", "Alamofire"])
    ]
)
