// swift-tools-version: 6.4
import PackageDescription

let strictSettings: [SwiftSetting] = [
    .swiftLanguageMode(.v6),
    .enableUpcomingFeature("StrictMemorySafety"),
    .enableUpcomingFeature("ExistentialAny"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("InternalImportsByDefault"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .treatAllWarnings(as: .error)
]

let package = Package(
    name: "TerminalKit",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "TerminalKitCore", targets: ["TerminalKitCore"]),
        .library(name: "TerminalKitTestSupport", targets: ["TerminalKitTestSupport"]),
        .library(name: "TerminalKitIO", targets: ["TerminalKitIO"]),
        .library(name: "TerminalKitText", targets: ["TerminalKitText"]),
        .library(name: "TerminalKitStyle", targets: ["TerminalKitStyle"]),
        .library(name: "TerminalKitCodecs", targets: ["TerminalKitCodecs"]),
        .library(name: "TerminalKitRender", targets: ["TerminalKitRender"]),
        .library(name: "TerminalKitInput", targets: ["TerminalKitInput"]),
        .library(name: "TerminalKitMarkdown", targets: ["TerminalKitMarkdown"]),
        .library(name: "TerminalKit", targets: ["TerminalKit"])
    ],
    dependencies: [
        .package(url: "https://github.com/g-cqd/Aemi.git", revision: "b86504c0479f3e566490e447febc8d70a621822b"),
        .package(url: "https://github.com/g-cqd/AemiMarkdown.git", revision: "300b1997f1386f7f2fc0eb0b0aedcbce46ee9623")
    ],
    targets: [
        .target(
            name: "CTerminalSignals",
            path: "Sources/CTerminalSignals"
        ),
        .target(name: "TerminalKitCore", path: "Sources/TerminalKitCore", swiftSettings: strictSettings),
        .target(
            name: "TerminalKitTestSupport",
            path: "Sources/TerminalKitTestSupport",
            swiftSettings: strictSettings
        ),
        .target(
            name: "TerminalKitStyle",
            path: "Sources/TerminalKitStyle",
            swiftSettings: strictSettings
        ),
        .target(
            name: "TerminalKitIO",
            path: "Sources/TerminalKitIO",
            swiftSettings: strictSettings
        ),
        .target(
            name: "TerminalKitCodecs",
            dependencies: [
                .product(name: "AemiColor", package: "Aemi"),
                .product(name: "AemiKernel", package: "Aemi"),
                "TerminalKitStyle",
                "TerminalKitIO"
            ],
            path: "Sources/TerminalKitCodecs",
            swiftSettings: strictSettings
        ),
        .target(
            name: "TerminalKitRender",
            dependencies: [
                "TerminalKitCodecs", "TerminalKitStyle", "TerminalKitIO", "TerminalKitText"
            ],
            path: "Sources/TerminalKitRender",
            swiftSettings: strictSettings
        ),
        .target(
            name: "TerminalKitInput",
            dependencies: [
                "TerminalKitCodecs", "TerminalKitIO", "TerminalKitCore", "CTerminalSignals",
                .product(name: "AemiKernel", package: "Aemi")
            ],
            path: "Sources/TerminalKitInput",
            swiftSettings: strictSettings
        ),
        .target(
            name: "TerminalKitText",
            dependencies: [
                .product(name: "AemiKernel", package: "Aemi"),
                .product(name: "AemiText", package: "Aemi")
            ],
            path: "Sources/TerminalKitText",
            swiftSettings: strictSettings
        ),
        .target(
            name: "TerminalKitMarkdown",
            dependencies: [
                "TerminalKitText", "TerminalKitStyle", .product(name: "AemiMarkdown", package: "AemiMarkdown")
            ],
            path: "Sources/TerminalKitMarkdown",
            swiftSettings: strictSettings
        ),
        .target(
            name: "TerminalKit",
            dependencies: ["TerminalKitCore"],
            path: "Sources/TerminalKit",
            swiftSettings: strictSettings
        ),
        .testTarget(
            name: "TerminalKitCoreTests",
            dependencies: ["TerminalKitCore", "TerminalKitTestSupport"],
            path: "Tests/TerminalKitCoreTests",
            swiftSettings: strictSettings
        ),
        .testTarget(
            name: "TerminalKitCodecsTests",
            dependencies: ["TerminalKitCodecs", .product(name: "AemiTestKit", package: "Aemi")],
            path: "Tests/TerminalKitCodecsTests",
            swiftSettings: strictSettings
        ),
        .testTarget(
            name: "TerminalKitIOTests",
            dependencies: ["TerminalKitIO"],
            path: "Tests/TerminalKitIOTests",
            swiftSettings: strictSettings
        ),
        .testTarget(
            name: "TerminalKitInputTests",
            dependencies: [
                "TerminalKitInput", "TerminalKitCodecs", "TerminalKitIO", "TerminalKitTestSupport",
                .product(name: "AemiTestKit", package: "Aemi")
            ],
            path: "Tests/TerminalKitInputTests",
            swiftSettings: strictSettings
        ),
        .testTarget(
            name: "TerminalKitRenderTests",
            dependencies: [
                "TerminalKitRender", "TerminalKitCodecs", "TerminalKitIO", "TerminalKitStyle",
                "TerminalKitText", .product(name: "AemiTestKit", package: "Aemi")
            ],
            path: "Tests/TerminalKitRenderTests",
            swiftSettings: strictSettings
        ),
        .testTarget(
            name: "TerminalKitTextTests",
            dependencies: ["TerminalKitText"],
            path: "Tests/TerminalKitTextTests",
            swiftSettings: strictSettings
        ),
        .testTarget(
            name: "TerminalKitMarkdownTests",
            dependencies: [
                "TerminalKitMarkdown", "TerminalKitStyle", "TerminalKitText",
                .product(name: "AemiMarkdown", package: "AemiMarkdown")
            ],
            path: "Tests/TerminalKitMarkdownTests",
            swiftSettings: strictSettings
        ),
        .testTarget(
            name: "TerminalKitTestSupportTests",
            dependencies: ["TerminalKitTestSupport"],
            path: "Tests/TerminalKitTestSupportTests",
            swiftSettings: strictSettings
        )
    ]
)
