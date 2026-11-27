// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SnapDrag",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "SnapDrag", targets: ["SnapDrag"])
    ],
    targets: [
        .target(
            name: "CMultitouch",
            path: "Sources/CMultitouch",
            publicHeadersPath: "include"
        ),
        .executableTarget(
            name: "SnapDrag",
            dependencies: ["CMultitouch"],
            path: "Sources/SnapDrag",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("IOKit"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("ServiceManagement")
            ]
        )
    ]
)
