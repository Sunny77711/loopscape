// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Loopscape",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "Loopscape", targets: ["Loopscape"])],
    targets: [
        .executableTarget(name: "Loopscape"),
        .testTarget(name: "LoopscapeTests", dependencies: ["Loopscape"])
    ]
)
