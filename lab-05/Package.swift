// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "lab05",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "lab05", dependencies: ["Algorithms"], path: "code/lab05"),
        .target(name: "Algorithms", path: "code/Algorithms"),
        .testTarget(name: "TestsLab05", dependencies: ["Algorithms"], path: "code/Test")
    ]
)
