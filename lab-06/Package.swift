// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "lab06",
    products: [.executable(name: "lab06", targets: ["Lab06CLI"])],
    targets: [
        .target(name: "Algorithms", path: "code/Algorithms"),
        .executableTarget(name: "Lab06CLI", dependencies: ["Algorithms"], path: "code/CLI"),
        .testTarget(name: "TestsLab06", dependencies: ["Algorithms"], path: "code/Test"),
    ]
)
