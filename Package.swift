// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Aera",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "Aera", targets: ["Aera"])
    ],
    targets: [
        .target(
            name: "CMultitouch",
            path: "Sources/CMultitouch",
            publicHeadersPath: "include"
        ),
        .executableTarget(
            name: "Aera",
            dependencies: ["CMultitouch"],
            path: "Sources/Aera",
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
