import AVFoundation
import Foundation
@preconcurrency import MLX
@preconcurrency import MLXAudioTTS
@preconcurrency import MLXLMCommon
import SwiftReparto
import SwiftVoxAlta
@preconcurrency import VoxFormat

import enum SwiftEchada.SwiftEchada

/// A Qwen3-TTS model size a `.vox` can hold an embedding for.
public enum VoiceModelSize: String, CaseIterable, Codable, Sendable {
  case large = "1.7b"
  case small = "0.6b"

  /// The size a `.vox` is played with when nothing asks for another one.
  public static let `default`: VoiceModelSize = .large

  var repo: Qwen3TTSModelRepo { engineModel.repo }
}

/// What a long-running ``VoiceBuilder`` call is doing, for a progress UI.
public enum VoiceBuildProgress: Equatable, Sendable {
  /// Rendering audition `index` of `count` with VoiceDesign.
  case designing(index: Int, count: Int)
  /// Locking the voice with the Base model of this size.
  case locking(VoiceModelSize)
  /// Writing the `.vox` to its EC-23 location.
  case writing(relativePath: String)
  /// Rendering a sample.
  case renderingSample(variant: String, model: VoiceModelSize)
}

/// One candidate voice: audio an app can play before choosing (EC-P7).
public struct VoiceAudition: Codable, Equatable, Sendable {
  /// The voice prompt it was designed from (accent included).
  public let voicePrompt: String
  /// The sentence it speaks.
  public let sampleText: String
  /// BCP-47 language.
  public let language: String
  /// WAV audio (24 kHz, 16-bit PCM, mono).
  public let wav: Data

  /// Rebuilds an audition an app saved earlier (for example after a
  /// relaunch), so it can be passed to ``VoiceBuilder/lock(_:for:voxPath:models:progress:)``.
  public init(voicePrompt: String, sampleText: String, language: String, wav: Data) {
    self.voicePrompt = voicePrompt
    self.sampleText = sampleText
    self.language = language
    self.wav = wav
  }
}

/// The outcome of writing a `.vox`.
public struct VoiceBuildResult: Sendable {
  /// Where it went and which EC-23 rule chose it.
  public let location: VoiceLocation
  /// The sizes it now holds an embedding for.
  public let models: [VoiceModelSize]
  /// The sentence its embedded samples speak.
  public let sampleText: String

  /// The member with `voices.voxalta` pointing at the file. echada never
  /// writes CAST.md from the library; write this back through SwiftReparto.
  public func updating(_ member: CastMember) -> CastMember {
    var updated = member
    updated.voices["voxalta"] = [location.relativePath]
    return updated
  }
}

/// A rendered sample file (EC-28, EC-P8).
public struct VoiceSample: Codable, Equatable, Sendable {
  public let variant: String
  public let model: VoiceModelSize
  public let language: String
  /// The words spoken, for the manifest's `sampleText`. Empty for a `neutral`
  /// sample whose `.vox` was made before #70 was fixed and never recorded its text.
  public let sampleText: String
  /// Relative to the CAST.md directory: `<character dir>/voice/sample-<variant>[-<model>].m4a`.
  public let relativePath: String
}

public enum VoiceBuilderError: LocalizedError, Sendable {
  case noVoicePrompt(character: String)
  case noVox(character: String, path: String)
  case modelMissing(character: String, model: String)
  case encodingFailed(String)

  public var errorDescription: String? {
    switch self {
    case .noVoicePrompt(let character):
      return "'\(character)' has no voicePrompt to design a voice from."
    case .noVox(let character, let path):
      return "'\(character)' has no voice at \(path). Build the voice first."
    case .modelMissing(let character, let model):
      return "The voice for '\(character)' has no \(model) embedding."
    case .encodingFailed(let reason):
      return "Couldn't encode the sample as .m4a: \(reason)"
    }
  }
}

/// Builds and renders character voices in-process, for an app (Personaje
/// Part B). It writes `.vox` and sample files into the character's record
/// (EC-23) and never writes CAST.md or `manifest.json`: the caller records the
/// results through SwiftReparto and SwiftDossier.
///
/// Every call loads the models it needs and unloads them before returning
/// (EC-P9), and checks for task cancellation between steps. Models come from
/// the shared SwiftAcervo directory (`group.intrusive-memory.models`), so the
/// host needs that App Group entitlement (EC-P10).
///
/// A builder made with `allowsDownload: false` never downloads a model or
/// touches the network: a call that needs a model that isn't on disk throws
/// SwiftVoxAlta's `VoxAltaError.modelNotAvailable`, naming the model, before
/// any SwiftAcervo call. Check first with ``missingModels(for:in:)``.
public struct VoiceBuilder: Sendable {

  public let castDirectory: URL
  public let charactersDir: String
  /// Whether a call may download a model it needs. `false` for a sandboxed
  /// app that must only use models already in the shared directory.
  public let allowsDownload: Bool

  /// Makes the model manager each call loads its models with.
  private let makeModelManager: @Sendable () -> VoxAltaModelManager

  /// - Parameters:
  ///   - castDirectory: The directory holding CAST.md; every path is relative to it.
  ///   - charactersDir: PROJECT.md `personaje.charactersDir`.
  ///   - allowsDownload: Pass `false` so no call downloads a model. Defaults
  ///     to `true`, which downloads a missing model on first use.
  public init(
    castDirectory: URL, charactersDir: String = VoiceLocation.defaultCharactersDir,
    allowsDownload: Bool = true
  ) {
    self.init(
      castDirectory: castDirectory, charactersDir: charactersDir, allowsDownload: allowsDownload,
      makeModelManager: { VoxAltaModelManager(allowsDownload: allowsDownload) })
  }

  /// Test seam: injects the model manager (for example one on an empty
  /// models directory).
  package init(
    castDirectory: URL, charactersDir: String = VoiceLocation.defaultCharactersDir,
    allowsDownload: Bool,
    makeModelManager: @escaping @Sendable () -> VoxAltaModelManager
  ) {
    self.castDirectory = castDirectory
    self.charactersDir = charactersDir
    self.allowsDownload = allowsDownload
    self.makeModelManager = makeModelManager
  }

  /// Where `member`'s `.vox` goes (EC-23).
  public func location(for member: CastMember) throws -> VoiceLocation {
    try VoiceLocation.resolve(
      for: member, castDirectory: castDirectory, charactersDir: charactersDir)
  }

  /// `voxPath` when given (`VoiceLocation.resolve(requested:for:castDirectory:)`),
  /// otherwise the EC-23 location.
  public func location(for member: CastMember, voxPath: String?) throws -> VoiceLocation {
    guard let voxPath else { return try location(for: member) }
    return try VoiceLocation.resolve(
      requested: voxPath, for: member, castDirectory: castDirectory)
  }

  // MARK: - Build (EC-P6)

  /// Designs a voice from the member's `voicePrompt` and writes one `.vox`
  /// holding an embedding for each of `models` (both sizes by default).
  public func buildVoice(
    for member: CastMember,
    language: String = "en",
    accent: String? = nil,
    models: [VoiceModelSize] = VoiceModelSize.allCases,
    progress: @escaping @Sendable (VoiceBuildProgress) -> Void = { _ in }
  ) async throws -> VoiceBuildResult {
    let candidates = try await audition(
      for: member, language: language, accent: accent, count: 1, progress: progress)
    return try await lock(candidates[0], for: member, models: models, progress: progress)
  }

  // MARK: - Audition (EC-P7)

  /// Renders `count` candidate voices for the member's prompt without locking
  /// any, so the app can play them and lock one.
  public func audition(
    for member: CastMember,
    language: String = "en",
    accent: String? = nil,
    count: Int = 3,
    progress: @escaping @Sendable (VoiceBuildProgress) -> Void = { _ in }
  ) async throws -> [VoiceAudition] {
    guard
      let base = localizedVoicePrompt(for: member, language: language) ?? member.voicePrompt,
      !base.isEmpty
    else { throw VoiceBuilderError.noVoicePrompt(character: member.character) }
    let voicePrompt = composeVoicePrompt(base: base, accent: accent)
    let sampleText = try AuditionSentence.auditionSentence(
      language: language, character: member.character, variant: nil)
    let ttsLanguage = try TTSLanguage(languageCode: language)

    let manager = makeModelManager()
    do {
      let model = try await manager.loadModel(.voiceDesign1_7B)
      guard let qwen = model as? Qwen3TTSModel else { throw VoiceDesignerError.modelCastFailed }

      var auditions: [VoiceAudition] = []
      for index in 0..<max(1, count) {
        try Task.checkCancellation()
        progress(.designing(index: index + 1, count: max(1, count)))
        let audio = try await qwen.generate(
          text: sampleText, voice: voicePrompt, language: ttsLanguage.modelName,
          generationParameters: GenerateParameters())
        Stream.defaultStream(.gpu).synchronize()
        Memory.clearCache()
        let wav = try AudioConversion.mlxArrayToWAVData(audio, sampleRate: qwen.sampleRate)
        auditions.append(
          VoiceAudition(
            voicePrompt: voicePrompt, sampleText: sampleText, language: language, wav: wav))
      }
      await manager.unloadModel()
      return auditions
    } catch {
      await manager.unloadModel()
      throw error
    }
  }

  // MARK: - Lock

  /// Locks `audition` with each Base model size and writes the `.vox`. An
  /// existing `.vox` at the location gains the new embeddings; its others stay.
  ///
  /// - Parameter voxPath: Where to write the `.vox`, relative to the CAST.md
  ///   directory, instead of the EC-23 location. Pass a new path to lock a
  ///   replacement voice without overwriting the production one. Must end in
  ///   `.vox` and stay inside the CAST.md directory; checked before any model
  ///   loads. `nil` (the default) uses `location(for:)`.
  public func lock(
    _ audition: VoiceAudition,
    for member: CastMember,
    voxPath: String? = nil,
    models: [VoiceModelSize] = VoiceModelSize.allCases,
    progress: @escaping @Sendable (VoiceBuildProgress) -> Void = { _ in }
  ) async throws -> VoiceBuildResult {
    let location = try location(for: member, voxPath: voxPath)
    let ttsLanguage = try TTSLanguage(languageCode: audition.language)
    let languageTag = voxLanguageTag(for: audition.language)

    let vox: VoxFile
    if FileManager.default.fileExists(atPath: location.url.path) {
      vox = try VoxFile(contentsOf: location.url)
    } else {
      vox = VoxFile(name: member.character, description: audition.voicePrompt)
      vox.manifest.provenance = VoxManifest.Provenance(
        method: "synthesized", engine: "qwen3-tts", license: "CC0-1.0",
        notes: "Voice generated from text prompt by EchadaVoice (echada \(SwiftEchada.version)).")
    }

    let manager = makeModelManager()
    do {
      for size in models {
        try Task.checkCancellation()
        progress(.locking(size))
        let voiceLock = try await VoiceLockManager.createLock(
          characterName: member.character, candidateAudio: audition.wav,
          designInstruction: audition.voicePrompt, modelManager: manager,
          sampleSentence: audition.sampleText, modelRepo: size.repo, language: ttsLanguage)
        try VoxExporter.addClonePrompt(
          to: vox, data: voiceLock.clonePromptData, modelRepo: size.repo, language: languageTag)
        try VoxExporter.addSampleAudio(
          to: vox, data: audition.wav, modelRepo: size.repo, language: languageTag)
        VoxSampleText.record(audition.sampleText, forSample: audition.wav, in: vox)
        await manager.unloadModel()
      }
    } catch {
      await manager.unloadModel()
      throw error
    }

    try Task.checkCancellation()
    progress(.writing(relativePath: location.relativePath))
    try FileManager.default.createDirectory(
      at: location.url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try vox.write(to: location.url)

    let held = VoiceModelSize.allCases.filter { vox.supportsModel($0.rawValue) }
    return VoiceBuildResult(location: location, models: held, sampleText: audition.sampleText)
  }

  // MARK: - Samples (EC-28, EC-P8)

  /// The fixed line used when a character has no `sampleLine`.
  public static let defaultSampleLine =
    "The quick brown fox jumps over the lazy dog, and then it rests a while."

  /// Writes `voice/sample-<variant>[-<model>].m4a` beside the member's `.vox`.
  ///
  /// `voxPath` reads the `.vox` at that path (as given to `lock`) instead of
  /// the EC-23 location, and writes the sample beside it, so a replacement
  /// voice can be heard before CAST.md points at it.
  ///
  /// `neutral` with no `text` exports the sample already embedded in the
  /// `.vox` (no synthesis). Any other variant, or explicit `text`, is spoken
  /// by the character's locked voice with `instruct` (default: the variant
  /// name) as the delivery instruction.
  public func renderSample(
    for member: CastMember,
    voxPath: String? = nil,
    variant: String = "neutral",
    text: String? = nil,
    model: VoiceModelSize = .default,
    language: String? = nil,
    sampleLine: String? = nil,
    instruct: String? = nil,
    progress: @escaping @Sendable (VoiceBuildProgress) -> Void = { _ in }
  ) async throws -> VoiceSample {
    let location = try location(for: member, voxPath: voxPath)
    guard FileManager.default.fileExists(atPath: location.url.path) else {
      throw VoiceBuilderError.noVox(character: member.character, path: location.relativePath)
    }
    let vox = try VoxFile(contentsOf: location.url)
    guard vox.supportsModel(model.rawValue) else {
      throw VoiceBuilderError.modelMissing(character: member.character, model: model.rawValue)
    }
    let language =
      language ?? member.language?.trimmingCharacters(in: .whitespaces).lowercased() ?? "en"
    progress(.renderingSample(variant: variant, model: model))

    let wav: Data
    let spoken: String
    if !Self.sampleSynthesizes(variant: variant, text: text) {
      guard
        let embedded = vox.sampleAudioData(
          for: model.rawValue, language: voxLanguageTag(for: language))
      else {
        throw VoiceBuilderError.modelMissing(character: member.character, model: model.rawValue)
      }
      wav = embedded
      // The text recorded when the sample was embedded (#70). Never recompute
      // it from today's audition pool: `--audition-variant`, echada < 2.0.0
      // and pool edits all make that guess wrong. Unknown means empty.
      spoken = VoxSampleText.text(forSample: embedded, in: vox) ?? ""
    } else {
      guard
        let clone = vox.clonePromptData(
          for: model.rawValue, language: voxLanguageTag(for: language))
      else {
        throw VoiceBuilderError.modelMissing(character: member.character, model: model.rawValue)
      }
      spoken = text ?? sampleLine ?? Self.defaultSampleLine
      let manager = makeModelManager()
      try Task.checkCancellation()
      wav = try await VoiceLockManager.generateAudio(
        text: spoken,
        voiceLock: VoiceLock(
          characterName: member.character, clonePromptData: clone,
          designInstruction: vox.manifest.voice.description),
        language: try TTSLanguage(languageCode: language),
        instruct: instruct ?? (variant == "neutral" ? nil : variant),
        modelManager: manager, modelRepo: model.repo)
      await manager.unloadModel()
    }

    let name = Self.sampleFileName(variant: variant, model: model)
    let relative = (location.relativePath as NSString).deletingLastPathComponent + "/" + name
    let output = castDirectory.appending(path: relative)
    try Self.writeM4A(wav: wav, to: output)
    return VoiceSample(
      variant: variant, model: model, language: language, sampleText: spoken,
      relativePath: relative)
  }

  /// The model sizes the `.vox` at `url` holds an embedding for.
  public static func modelSizes(inVoxAt url: URL) throws -> [VoiceModelSize] {
    let vox = try VoxFile(contentsOf: url)
    return VoiceModelSize.allCases.filter { vox.supportsModel($0.rawValue) }
  }

  /// `sample-<variant>.m4a`, with `-<model>` when the size isn't the default
  /// (dossier-format §4).
  public static func sampleFileName(variant: String, model: VoiceModelSize) -> String {
    model == .default ? "sample-\(variant).m4a" : "sample-\(variant)-\(model.rawValue).m4a"
  }

  /// `sample-<variant>-elevenlabs.m4a`: the ElevenLabs set, beside the VoxAlta samples.
  public static func elevenLabsSampleFileName(variant: String) -> String {
    "sample-\(variant)-elevenlabs.m4a"
  }

  /// Transcodes WAV data of any sample rate or channel count to an AAC `.m4a`
  /// at `sampleRate` Hz, mono: the encoding of the VoxAlta samples. Audio that
  /// already matches is encoded as it is; anything else is converted first.
  public static func writeM4AMono(wav: Data, to output: URL, sampleRate: Double = 24_000) throws {
    let scratch = FileManager.default.temporaryDirectory
      .appendingPathComponent("echada-sample-\(UUID().uuidString).wav")
    try wav.write(to: scratch)
    defer { try? FileManager.default.removeItem(at: scratch) }

    let input: AVAudioFile
    do { input = try AVAudioFile(forReading: scratch) } catch {
      throw VoiceBuilderError.encodingFailed(
        "not readable WAV audio: \(error.localizedDescription)")
    }
    let source = input.processingFormat
    guard
      let target = AVAudioFormat(
        commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 1, interleaved: false),
      let inBuffer = AVAudioPCMBuffer(
        pcmFormat: source, frameCapacity: AVAudioFrameCount(input.length))
    else { throw VoiceBuilderError.encodingFailed("couldn't allocate an audio buffer") }
    try input.read(into: inBuffer)

    var outBuffer = inBuffer
    if source.sampleRate != sampleRate || source.channelCount != 1 {
      guard let converter = AVAudioConverter(from: source, to: target) else {
        throw VoiceBuilderError.encodingFailed("can't convert audio to \(Int(sampleRate)) Hz mono")
      }
      let capacity =
        AVAudioFrameCount(
          (Double(inBuffer.frameLength) * sampleRate / source.sampleRate).rounded(.up)) + 1024
      guard let converted = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else {
        throw VoiceBuilderError.encodingFailed("couldn't allocate an audio buffer")
      }
      var fed = false
      var failure: NSError?
      let status = converter.convert(to: converted, error: &failure) { _, inputStatus in
        if fed {
          inputStatus.pointee = .endOfStream
          return nil
        }
        fed = true
        inputStatus.pointee = .haveData
        return inBuffer
      }
      if status == .error {
        throw VoiceBuilderError.encodingFailed(failure?.localizedDescription ?? "conversion failed")
      }
      outBuffer = converted
    }

    try FileManager.default.createDirectory(
      at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? FileManager.default.removeItem(at: output)
    let settings: [String: Any] = [
      AVFormatIDKey: kAudioFormatMPEG4AAC,
      AVSampleRateKey: sampleRate,
      AVNumberOfChannelsKey: 1,
      AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
    ]
    do {
      let file = try AVAudioFile(
        forWriting: output, settings: settings, commonFormat: outBuffer.format.commonFormat,
        interleaved: outBuffer.format.isInterleaved)
      try file.write(from: outBuffer)
    } catch {
      throw VoiceBuilderError.encodingFailed(error.localizedDescription)
    }
  }

  /// Transcodes WAV data to an AAC `.m4a` file with AVFoundation.
  static func writeM4A(wav: Data, to output: URL) throws {
    let scratch = FileManager.default.temporaryDirectory
      .appendingPathComponent("echada-sample-\(UUID().uuidString).wav")
    try wav.write(to: scratch)
    defer { try? FileManager.default.removeItem(at: scratch) }

    let input = try AVAudioFile(forReading: scratch)
    let format = input.processingFormat
    guard
      let buffer = AVAudioPCMBuffer(
        pcmFormat: format, frameCapacity: AVAudioFrameCount(input.length))
    else { throw VoiceBuilderError.encodingFailed("couldn't allocate an audio buffer") }
    try input.read(into: buffer)

    try FileManager.default.createDirectory(
      at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? FileManager.default.removeItem(at: output)
    let settings: [String: Any] = [
      AVFormatIDKey: kAudioFormatMPEG4AAC,
      AVSampleRateKey: format.sampleRate,
      AVNumberOfChannelsKey: format.channelCount,
      // A fixed bit rate can exceed what AAC allows at 24 kHz mono; let the
      // encoder pick one for the quality.
      AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
    ]
    do {
      let file = try AVAudioFile(
        forWriting: output, settings: settings, commonFormat: format.commonFormat,
        interleaved: format.isInterleaved)
      try file.write(from: buffer)
    } catch {
      throw VoiceBuilderError.encodingFailed(error.localizedDescription)
    }
  }
}
