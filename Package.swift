// swift-tools-version: 6.4

import PackageDescription

/// Pure Swift 6 with strict memory safety and zero unsafe code.
let safe: [SwiftSetting] = [
    .swiftLanguageMode(.v6),
    .strictMemorySafety(),
    .enableExperimentalFeature("Lifetimes"),
    .enableUpcomingFeature("InternalImportsByDefault"),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
]

let uiSettings = safe + [.defaultIsolation(MainActor.self)]

let package = Package(
    name: "LinearLab",
    platforms: [.iOS("27.0"), .macOS("27.0")],
    products: [
        .library(name: "LinearAlgebraEngine", targets: ["LinearAlgebraEngine"]),
        .library(name: "LinearLabUI", targets: ["LinearLabUI"]),
        .executable(name: "LinearLab", targets: ["LinearLabApp"]),
        .executable(name: "LinearLabEmbedded", targets: ["LinearLabEmbedded"]),
    ],
    // Strictly local workspace libraries only — zero external packages, zero Apple frameworks.
    dependencies: [
        .package(path: "../loom"),
        .package(path: "../swift-simd"),
        .package(path: "../swift-curves"),
        .package(path: "../swift-color"),
        .package(path: "../swift-symbols"),
        .package(path: "../swift-locale"),
        .package(path: "../swift-font"),
        .package(path: "../swift-ca"),
        .package(path: "../swift-cg"),
        .package(path: "../swift-gpu"),
        .package(path: "../swift-media"),
        .package(path: "../swift-parallel"),
    ],
    targets: [
        .target(
            name: "LinearAlgebraEngine",
            dependencies: [
                .product(name: "SIMDKit", package: "swift-simd"),
                .product(name: "MatrixKit", package: "swift-simd"),
                .product(name: "CurveKit", package: "swift-curves"),
            ],
            swiftSettings: safe
        ),
        .target(
            name: "LinearLabUI",
            dependencies: [
                "LinearAlgebraEngine",
                .product(name: "Loom", package: "loom"),
                .product(name: "LoomFoundation", package: "loom"),
                .product(name: "LoomFlow", package: "loom"),
                .product(name: "LoomLight", package: "loom"),
                .product(name: "LoomViews", package: "loom"),
                .product(name: "LoomCharts", package: "loom"),
                .product(name: "LoomDocuments", package: "loom"),
                .product(name: "SIMDKit", package: "swift-simd"),
                .product(name: "MatrixKit", package: "swift-simd"),
                .product(name: "CurveKit", package: "swift-curves"),
                .product(name: "ColorKit", package: "swift-color"),
                .product(name: "VectorSymbols", package: "swift-symbols"),
                .product(name: "LocaleKit", package: "swift-locale"),
                .product(name: "Raster", package: "swift-cg"),
            ],
            swiftSettings: uiSettings
        ),
        .executableTarget(
            name: "LinearLabApp",
            dependencies: [
                "LinearLabUI",
                .product(name: "Loom", package: "loom"),
                .product(name: "LoomApple", package: "loom"),
                .product(name: "LoomViews", package: "loom"),
            ],
            swiftSettings: uiSettings
        ),
        .executableTarget(
            name: "LinearLabEmbedded",
            dependencies: [
                "LinearAlgebraEngine",
                "LinearLabUI",
                .product(name: "FontLayout", package: "swift-font"),
                .product(name: "Loom", package: "loom"),
                .product(name: "LoomAgents", package: "loom"),
                .product(name: "LoomFlow", package: "loom"),
                .product(name: "LoomFoundation", package: "loom"),
                .product(name: "LoomSystem", package: "loom"),
                .product(name: "LoomViews", package: "loom"),
            ],
            swiftSettings: uiSettings
        ),
    ]
)
