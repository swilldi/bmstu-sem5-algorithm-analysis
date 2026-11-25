// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "lab03",
    targets: [
        .executableTarget(name: "lab03", dependencies: ["Algorithms"], path: "code/lab03"),
        .target(name: "Algorithms", path: "code/Algorithms"),
        .testTarget(name: "TestsLab03", dependencies: ["Algorithms"], path: "test")
    ]
)
