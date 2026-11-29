// swift-tools-version: 6.3

import PackageDescription

let package = Package(
    name: "Surface",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .library(
            name: "Surface",
            targets: [
                "Surface",
            ]
        ),
        .library(
            name: "SurfaceText",
            targets: [
                "SurfaceText",
            ]
        ),
        .library(
            name: "SurfaceSwiftUI",
            targets: [
                "SurfaceSwiftUI",
            ]
        ),
    ],
    dependencies: [
        .package(
            url: "https://github.com/swift-lco/Schema.git",
            branch: "master"
        ),
    ],
    targets: [
        .target(
            name: "Surface",
            dependencies: [
                .product(
                    name: "Schema",
                    package: "Schema"
                ),
            ]
        ),
        .target(
            name: "SurfaceText",
            dependencies: [
                "Surface",
            ]
        ),
        .target(
            name: "SurfaceSwiftUI",
            dependencies: [
                "Surface",
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)
