// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LynxStudio",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(name: "LynxStudio", resources: [.copy("Syntax/language.json")]),
        .testTarget(name: "LynxStudioTests", dependencies: ["LynxStudio"]),
    ]
)
