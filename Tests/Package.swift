// swift-tools-version: 6.3

import PackageDescription

let package = Package(
    name: "SurfaceTests",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .executable(
            name: "t_surface",
            targets: [
                "SurfaceTests",
            ]
        ),
    ],
    dependencies: [
        .package(
            url: "https://github.com/swift-tooling/Testing.git",
            branch: "master"
        ),
        .package(path: ".."),
    ],
    targets: [
        .executableTarget(
            name: "SurfaceTests",
            dependencies: [
                .product(name: "Surface", package: "Surface"),
                .product(name: "SurfaceText", package: "Surface"),
                .product(name: "SurfaceSwiftUI", package: "Surface"),
                .product(name: "Testing", package: "Testing"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)
