// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "FloatingShelf",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "ShelfCore"),
        .executableTarget(name: "FloatingShelf", dependencies: ["ShelfCore"]),
        .testTarget(name: "ShelfCoreTests", dependencies: ["ShelfCore"]),
    ]
)
