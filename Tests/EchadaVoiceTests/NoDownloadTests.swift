import Foundation
import SwiftReparto
import Testing

@testable import EchadaVoice
@testable import SwiftVoxAlta

/// A builder that must never download (a sandboxed app). Every test runs on an
/// empty temporary models directory: no network, no weights, nothing loaded.
@Suite("EchadaVoice — no-download builder")
struct NoDownloadTests {

  /// An empty models directory, removed by the caller.
  static func emptyModelsDirectory() throws -> URL {
    let dir = FileManager.default.temporaryDirectory
      .appendingPathComponent("echada-no-models-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
  }

  /// A builder whose model manager refuses downloads and looks for models in
  /// `modelsDirectory` only.
  static func offlineBuilder(castDirectory: URL, modelsDirectory: URL) -> VoiceBuilder {
    VoiceBuilder(
      castDirectory: castDirectory, allowsDownload: false,
      makeModelManager: {
        VoxAltaModelManager(allowsDownload: false, offlineModelsDirectory: { modelsDirectory })
      })
  }

  /// The message `VoxAltaError.modelNotAvailable` carries, or `nil` for any other error.
  static func notAvailableMessage(_ error: any Error) -> String? {
    guard case VoxAltaError.modelNotAvailable(let message) = error else { return nil }
    return message
  }

  @Test("The public init keeps downloads on unless told otherwise")
  func defaultAllowsDownload() {
    let dir = FileManager.default.temporaryDirectory
    #expect(VoiceBuilder(castDirectory: dir).allowsDownload)
    #expect(!VoiceBuilder(castDirectory: dir, allowsDownload: false).allowsDownload)
  }

  @Test("audition with no VoiceDesign model on disk throws the not-downloaded error naming it")
  func auditionRefusesMissingModel() async throws {
    let models = try Self.emptyModelsDirectory()
    defer { try? FileManager.default.removeItem(at: models) }
    let builder = Self.offlineBuilder(
      castDirectory: FileManager.default.temporaryDirectory, modelsDirectory: models)
    let member = CastMember(
      character: "SHANE", language: "en", voicePrompt: "A calm, warm narrator.")

    let error = await #expect(throws: VoxAltaError.self) {
      _ = try await builder.audition(for: member, count: 1)
    }
    let message = try #require(error.flatMap { Self.notAvailableMessage($0) })
    #expect(message.contains(VoiceEngineModel.voiceDesign1_7B.repoID))
    #expect(message.contains(VoiceEngineModel.voiceDesign1_7B.displayName))
    #expect(message.contains("isn't downloaded"))
  }

  @Test("lock with no Base model on disk throws naming it and writes no .vox")
  func lockRefusesMissingModel() async throws {
    let models = try Self.emptyModelsDirectory()
    let cast = try Self.emptyModelsDirectory()
    defer {
      try? FileManager.default.removeItem(at: models)
      try? FileManager.default.removeItem(at: cast)
    }
    let builder = Self.offlineBuilder(castDirectory: cast, modelsDirectory: models)
    let member = CastMember(character: "SHANE", language: "en", voicePrompt: "A calm narrator.")
    let audition = VoiceAudition(
      voicePrompt: "A calm narrator.", sampleText: "Hello there.", language: "en", wav: Data())

    let error = await #expect(throws: VoxAltaError.self) {
      _ = try await builder.lock(audition, for: member, models: [.small])
    }
    let message = try #require(error.flatMap { Self.notAvailableMessage($0) })
    #expect(message.contains(VoiceEngineModel.base0_6B.repoID))
    #expect(message.contains("isn't downloaded"))
    let location = try builder.location(for: member)
    #expect(!FileManager.default.fileExists(atPath: location.url.path))
  }

  @Test("No model is on disk in an empty models directory", arguments: VoiceEngineModel.allCases)
  func emptyDirectoryHasNoModel(_ model: VoiceEngineModel) throws {
    let models = try Self.emptyModelsDirectory()
    defer { try? FileManager.default.removeItem(at: models) }
    #expect(!VoiceBuilder.isModelOnDisk(model, in: models))
  }

  @Test("Each operation names the models it loads")
  func requiredModelsPerOperation() {
    #expect(VoiceBuilder.requiredModels(for: .audition) == [.voiceDesign1_7B])
    #expect(
      VoiceBuilder.requiredModels(for: .lock(models: VoiceModelSize.allCases))
        == [.base1_7B, .base0_6B])
    #expect(VoiceBuilder.requiredModels(for: .lock(models: [.small])) == [.base0_6B])
    #expect(
      VoiceBuilder.requiredModels(for: .buildVoice(models: VoiceModelSize.allCases))
        == [.voiceDesign1_7B, .base1_7B, .base0_6B])
    // A neutral sample with no text copies the audio in the .vox: no model.
    #expect(
      VoiceBuilder.requiredModels(
        for: .renderSample(variant: "neutral", text: nil, model: .large)
      ).isEmpty)
    #expect(
      VoiceBuilder.requiredModels(
        for: .renderSample(variant: "neutral", text: "Hi.", model: .large)) == [.base1_7B])
    #expect(
      VoiceBuilder.requiredModels(
        for: .renderSample(variant: "angry", text: nil, model: .small)) == [.base0_6B])
  }

  @Test("Everything an operation needs is missing from an empty models directory")
  func missingModelsInEmptyDirectory() throws {
    let models = try Self.emptyModelsDirectory()
    defer { try? FileManager.default.removeItem(at: models) }
    let build = VoiceOperation.buildVoice(models: VoiceModelSize.allCases)
    #expect(
      VoiceBuilder.missingModels(for: build, in: models) == VoiceBuilder.requiredModels(for: build))
    #expect(
      VoiceBuilder.missingModels(
        for: .renderSample(variant: "neutral", text: nil, model: .large), in: models
      ).isEmpty)
  }

  @Test("lock with a bad voxPath fails before any model loads and writes nothing")
  func lockRejectsBadVoxPathFirst() async throws {
    let models = try Self.emptyModelsDirectory()
    let cast = try Self.emptyModelsDirectory()
    defer {
      try? FileManager.default.removeItem(at: models)
      try? FileManager.default.removeItem(at: cast)
    }
    let builder = Self.offlineBuilder(castDirectory: cast, modelsDirectory: models)
    let member = CastMember(character: "SHANE", language: "en", voicePrompt: "A calm narrator.")
    let audition = VoiceAudition(
      voicePrompt: "A calm narrator.", sampleText: "Hello there.", language: "en", wav: Data())

    // The models directory is empty, so a path check that ran after loading
    // would surface VoxAltaError instead.
    await #expect(
      throws: VoiceLocationError.outsideCastDirectory(character: "SHANE", path: "../SHANE.vox")
    ) {
      _ = try await builder.lock(audition, for: member, voxPath: "../SHANE.vox", models: [.small])
    }
  }

  @Test("lock with a voxPath and no Base model writes neither the new nor the EC-23 .vox")
  func lockWithVoxPathRefusesMissingModel() async throws {
    let models = try Self.emptyModelsDirectory()
    let cast = try Self.emptyModelsDirectory()
    defer {
      try? FileManager.default.removeItem(at: models)
      try? FileManager.default.removeItem(at: cast)
    }
    let builder = Self.offlineBuilder(castDirectory: cast, modelsDirectory: models)
    let member = CastMember(character: "SHANE", language: "en", voicePrompt: "A calm narrator.")
    let audition = VoiceAudition(
      voicePrompt: "A calm narrator.", sampleText: "Hello there.", language: "en", wav: Data())

    await #expect(throws: VoxAltaError.self) {
      _ = try await builder.lock(
        audition, for: member, voxPath: "voices/SHANE-new.vox", models: [.small])
    }
    #expect(
      !FileManager.default.fileExists(atPath: cast.appending(path: "voices/SHANE-new.vox").path))
    #expect(!FileManager.default.fileExists(atPath: try builder.location(for: member).url.path))
  }

  @Test("renderSample reads the .vox at voxPath, not the EC-23 location")
  func renderSampleUsesVoxPath() async throws {
    let cast = try Self.emptyModelsDirectory()
    defer { try? FileManager.default.removeItem(at: cast) }
    let builder = VoiceBuilder(castDirectory: cast, allowsDownload: false)
    let member = CastMember(character: "SHANE", language: "en", voicePrompt: "A calm narrator.")

    let error = await #expect(throws: VoiceBuilderError.self) {
      _ = try await builder.renderSample(for: member, voxPath: "voices/SHANE-new.vox")
    }
    guard case .noVox(let character, let path) = try #require(error) else {
      Issue.record("expected noVox, got \(String(describing: error))")
      return
    }
    #expect(character == "SHANE")
    #expect(path == "voices/SHANE-new.vox")
  }
}
