// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "lab07",
    products: [.executable(name: "lab07", targets: ["Lab07CLI"])],
    targets: [
        .target(name: "Algorithms", path: "code/Algorithms"),
        .executableTarget(name: "Lab07CLI", dependencies: ["Algorithms"], path: "code/CLI"),
        .testTarget(name: "TestsLab07", dependencies: ["Algorithms"], path: "code/Test"),
    ]
)
