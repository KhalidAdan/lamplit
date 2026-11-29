// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Lamplit",
    platforms: [.iOS(.v17), .tvOS(.v17), .macCatalyst(.v17)],
    products: [
        .library(name: "Lamplit", targets: ["Lamplit"]),
    ],
    targets: [
        .target(
            name: "Lamplit",
            resources: [.copy("Textures")]
        ),
        .testTarget(name: "LamplitTests", dependencies: ["Lamplit"]),
    ]
)
