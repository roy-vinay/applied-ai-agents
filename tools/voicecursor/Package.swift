// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "VoiceCursor",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "VoiceCursor", targets: ["VoiceCursorApp"]),
        .library(name: "VoiceCursorCore", targets: ["VoiceCursorCore"]),
    ],
    targets: [
        // No UI: the locked-fact check, Literal cleanup, app categories, writing style and prompts.
        .target(name: "VoiceCursorCore"),
        // The Mac app: push-to-talk hotkey, listening, drafting, the preview panel and insertion.
        .executableTarget(
            name: "VoiceCursorApp",
            dependencies: ["VoiceCursorCore"],
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("Speech"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("ApplicationServices"),
                // Apple's on-device model only exists on macOS 26; weak-link it so the app still opens on 14 and 15.
                .unsafeFlags(["-Xlinker", "-weak_framework", "-Xlinker", "FoundationModels"]),
            ]
        ),
        .testTarget(name: "VoiceCursorCoreTests", dependencies: ["VoiceCursorCore"]),
    ]
)
