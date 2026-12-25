// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "lab04",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "lab04", dependencies: ["Algorithms"], path: "code/lab04"),
        .target(name: "Algorithms", path: "code/Algorithms"),
        .testTarget(name: "TestsLab04", dependencies: ["Algorithms"], path: "code/Test")
    ]
)
