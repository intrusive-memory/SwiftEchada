// swift-tools-version: 6.2

import PackageDescription

let package = Package(
  name: "SwiftEchada",
  platforms: [
    // FoundationModels' LanguageModel protocol (SwiftLlavero, every cloud
    // provider, Private Cloud Compute) requires the 27 SDKs.
    .iOS("27.0"),
    .macOS("27.0"),
  ],
  products: [
    .library(
      name: "SwiftEchada",
      targets: ["SwiftEchada"]
    ),
    .library(
      name: "EchadaVoice",
      targets: ["EchadaVoice"]
    ),
    .library(
      name: "EchadaCLICore",
      targets: ["EchadaCLICore"]
    ),
    .executable(
      name: "echada",
      targets: ["echada"]
    ),
  ],
  dependencies: [
    .package(
      url: "https://github.com/intrusive-memory/SwiftProyecto.git", .upToNextMajor(from: "5.5.2")),
    // 0.2.0: role, manifest, canonicalName (EC-23, EC-24).
    .package(
      url: "https://github.com/intrusive-memory/SwiftReparto.git", .upToNextMajor(from: "0.4.0")),
    // 0.16.0: VoxAltaModelManager(allowsDownload:) and isModelOnDisk(_:in:).
    .package(
      url: "https://github.com/intrusive-memory/SwiftVoxAlta.git", .upToNextMajor(from: "0.16.0")),
    // 7.1.0: VoiceAsset, VoiceDesignRequest, VoiceCandidate (`echada voices design`, EL-4).
    .package(
      url: "https://github.com/intrusive-memory/SwiftHablare.git", .upToNextMajor(from: "7.1.0")),
    // 0.2.0: ElevenLabsPlugin + ElevenLabsDesigner.
    .package(
      url: "https://github.com/intrusive-memory/SwiftHablareOnce.git",
      .upToNextMajor(from: "0.2.0")),
    // Voice-slot counts (`subscription()`); SwiftHablareOnce keeps its client internal.
    .package(
      url: "https://github.com/intrusive-memory/SwiftOnce.git", .upToNextMajor(from: "1.1.1")),
    .package(
      url: "https://github.com/intrusive-memory/SwiftLlavero.git",
      .upToNextMajor(from: "0.1.0-beta.2")),
    .package(url: "https://github.com/apple/swift-argument-parser", .upToNextMajor(from: "1.7.1")),
    // Reads PROJECT.md's `personaje:` block, which SwiftProyecto doesn't model.
    .package(url: "https://github.com/jpsim/Yams.git", .upToNextMajor(from: "6.2.2")),
    // mlx-audio-swift 0.10.1 requires mlx-swift 0.33.0 and mlx-swift-lm 3.33.0.
    .package(url: "https://github.com/ml-explore/mlx-swift", .upToNextMajor(from: "0.33.0")),
    .package(url: "https://github.com/ml-explore/mlx-swift-lm", .upToNextMajor(from: "3.33.0")),
    // Aligned with SwiftVoxAlta 0.16.0, which depends on mlx-audio-swift
    // 0.10.1 (the first release that builds against mlx-swift-lm 3.33.0). Keep
    // these in lockstep: bump both together when SwiftVoxAlta moves on.
    .package(
      url: "https://github.com/intrusive-memory/mlx-audio-swift.git", .upToNextMajor(from: "0.10.1")
    ),
    .package(
      url: "https://github.com/intrusive-memory/vox-format.git", .upToNextMajor(from: "0.4.1")),
  ],
  targets: [
    .target(
      name: "SwiftEchada",
      dependencies: [
        .product(name: "SwiftReparto", package: "SwiftReparto")
      ],
      swiftSettings: [
        .enableUpcomingFeature("StrictConcurrency")
      ]
    ),
    // The voice builder an app can link (Personaje Part B, EC-P5): .vox
    // generation, auditions, and samples with no ArgumentParser and no
    // PROJECT.md reader in its dependency closure.
    .target(
      name: "EchadaVoice",
      dependencies: [
        "SwiftEchada",
        .product(name: "SwiftReparto", package: "SwiftReparto"),
        .product(name: "SwiftVoxAlta", package: "SwiftVoxAlta"),
        .product(name: "MLX", package: "mlx-swift"),
        .product(name: "MLXAudioTTS", package: "mlx-audio-swift"),
        .product(name: "MLXLMCommon", package: "mlx-swift-lm"),
        .product(name: "VoxFormat", package: "vox-format"),
        // The ElevenLabs voice workflow (UD40): design, pick, samples, slots and credits.
        .product(name: "SwiftHablare", package: "SwiftHablare"),
        .product(name: "SwiftHablareOnce", package: "SwiftHablareOnce"),
        .product(name: "SwiftOnce", package: "SwiftOnce"),
      ],
      swiftSettings: [
        .enableUpcomingFeature("StrictConcurrency")
      ]
    ),
    .target(
      name: "EchadaCLICore",
      dependencies: [
        "SwiftEchada",
        "EchadaVoice",
        .product(name: "SwiftProyecto", package: "SwiftProyecto"),
        .product(name: "SwiftReparto", package: "SwiftReparto"),
        .product(name: "SwiftVoxAlta", package: "SwiftVoxAlta"),
        .product(name: "SwiftLlavero", package: "SwiftLlavero"),
        .product(name: "LlaveroCLI", package: "SwiftLlavero"),
        .product(name: "SwiftHablare", package: "SwiftHablare"),
        .product(name: "SwiftHablareOnce", package: "SwiftHablareOnce"),
        .product(name: "SwiftOnce", package: "SwiftOnce"),
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
        .product(name: "MLX", package: "mlx-swift"),
        .product(name: "MLXAudioTTS", package: "mlx-audio-swift"),
        .product(name: "MLXLMCommon", package: "mlx-swift-lm"),
        .product(name: "VoxFormat", package: "vox-format"),
        .product(name: "Yams", package: "Yams"),
      ],
      swiftSettings: [
        .enableUpcomingFeature("StrictConcurrency")
      ]
    ),
    .executableTarget(
      name: "echada",
      dependencies: [
        "EchadaCLICore",
        "SwiftEchada",
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
      ],
      swiftSettings: [
        .enableUpcomingFeature("StrictConcurrency")
      ]
    ),
    .testTarget(
      name: "SwiftEchadaTests",
      dependencies: [
        "SwiftEchada",
        "EchadaVoice",
        "EchadaCLICore",
        .product(name: "SwiftReparto", package: "SwiftReparto"),
        .product(name: "VoxFormat", package: "vox-format"),
        .product(name: "SwiftVoxAlta", package: "SwiftVoxAlta"),
        .product(name: "SwiftHablare", package: "SwiftHablare"),
      ],
      resources: [
        .copy("Fixtures")
      ],
      swiftSettings: [
        .enableUpcomingFeature("StrictConcurrency")
      ]
    ),
    // Real ElevenLabs calls (EL-4.7). Kept out of `make test` (which names its targets) and
    // gated on ELEVENLABS_API_KEY and GITHUB_ACTIONS != "true". Run with `make test-live`.
    .testTarget(
      name: "SwiftEchadaLiveTests",
      dependencies: [
        "EchadaCLICore",
        .product(name: "SwiftReparto", package: "SwiftReparto"),
        .product(name: "SwiftHablare", package: "SwiftHablare"),
        .product(name: "SwiftHablareOnce", package: "SwiftHablareOnce"),
        .product(name: "SwiftOnce", package: "SwiftOnce"),
      ],
      swiftSettings: [
        .enableUpcomingFeature("StrictConcurrency")
      ]
    ),
    // Depends on EchadaVoice only: proves the library links without
    // ArgumentParser (EC-P5).
    .testTarget(
      name: "EchadaVoiceTests",
      dependencies: [
        "EchadaVoice",
        .product(name: "SwiftReparto", package: "SwiftReparto"),
        // For the no-download tests, which build a model manager on an empty
        // models directory. Still no ArgumentParser in the closure.
        .product(name: "SwiftVoxAlta", package: "SwiftVoxAlta"),
        .product(name: "VoxFormat", package: "vox-format"),
      ],
      swiftSettings: [
        .enableUpcomingFeature("StrictConcurrency")
      ]
    ),
  ],
  swiftLanguageModes: [.v6]
)
