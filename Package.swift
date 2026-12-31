// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "menubar-chevron",
    platforms: [.macOS("27.0")],
    targets: [
        .executableTarget(name: "menubar-chevron"),
        .testTarget(name: "menubar-chevronTests", dependencies: ["menubar-chevron"]),
    ]
)
