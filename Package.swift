// swift-tools-version: 6.2
import PackageDescription
let package = Package(
    name: "AssetWorkbench",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "AssetWorkbench", targets: ["AssetWorkbench"])],
    targets: [
        .executableTarget(name: "AssetWorkbench"),
        .testTarget(name: "AssetWorkbenchTests", dependencies: ["AssetWorkbench"])
    ]
)
