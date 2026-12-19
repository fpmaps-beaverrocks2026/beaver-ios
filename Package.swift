// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "BeaverComponents",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "IndoorMapComponents", targets: ["IndoorMapComponents"]),
        .library(name: "BottomSheetComponents", targets: ["BottomSheetComponents"]),
        .library(name: "BeaverDesignSystem", targets: ["BeaverDesignSystem"]),
    ],
    targets: [
        .target(
            name: "IndoorMapComponents",
            dependencies: ["BeaverDesignSystem"],
            resources: [
                .copy("Resources/SETEC.bundle"),
                .process("Resources/PrivacyInfo.xcprivacy"),
            ]
        ),
        .target(name: "BottomSheetComponents"),
        .target(name: "BeaverDesignSystem"),
    ]
)
