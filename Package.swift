// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "SnippingTool",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "SnippingTool",
            path: "Sources/SnippingTool"
        )
    ]
)
