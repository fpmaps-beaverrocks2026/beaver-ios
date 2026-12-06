// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "BeaverComponents",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "IndoorMapComponents", targets: ["IndoorMapComponents"]),
        .library(name: "BottomSheetComponents", targets: ["BottomSheetComponents"]),
        .library(name: "BeaverDesignSystem", targets: ["BeaverDesignSystem"]),
        .library(name: "HomeFeature", targets: ["HomeFeature"]),
    ],
    targets: [
        .target(
            name: "IndoorMapComponents",
            resources: [
                .copy("Resources/SETEC.bundle"),
                .process("Resources/PrivacyInfo.xcprivacy"),
            ]
        ),
        .target(name: "BottomSheetComponents"),
        .target(name: "BeaverDesignSystem"),
        .target(
            name: "HomeFeature",
            dependencies: ["IndoorMapComponents", "BottomSheetComponents", "BeaverDesignSystem"],
            resources: [.process("Resources")]
        ),
    ]
)
