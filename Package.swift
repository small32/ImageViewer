// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ImageViewer",
    platforms: [.macOS(.v12)],
    products: [
        .executable(name: "ImageViewer", targets: ["ImageViewer"])
    ],
    targets: [
        .executableTarget(name: "ImageViewer", path: "Sources")
    ]
)
