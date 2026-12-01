// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "OptionTab",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "OptionTab", path: "Sources/OptionTab")
    ]
)
