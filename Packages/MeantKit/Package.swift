// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "MeantKit",
    platforms: [.macOS("26.0")],
    products: [
        .library(name: "MeantCore", targets: ["MeantCore"]),
        .library(name: "MeantSpeech", targets: ["MeantSpeech"]),
        .executable(name: "meant-cli", targets: ["meant-cli"]),
    ],
    targets: [
        .binaryTarget(name: "whisper", path: "../../Vendor/whisper.xcframework"),
        .binaryTarget(name: "CTranscribe", path: "../../Vendor/CTranscribe.xcframework"),
        .target(name: "MeantCore"),
        .target(name: "MeantSpeech", dependencies: ["whisper", "CTranscribe", "MeantCore"]),
        .executableTarget(name: "meant-cli", dependencies: ["MeantCore", "MeantSpeech"]),
        .testTarget(name: "MeantCoreTests", dependencies: ["MeantCore"]),
        .testTarget(name: "MeantSpeechTests", dependencies: ["MeantSpeech", "MeantCore"]),
    ],
    swiftLanguageModes: [.v6]
)
