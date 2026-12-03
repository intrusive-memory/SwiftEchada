import EchadaVoice
import Foundation
import SwiftHablare
import SwiftHablareOnce
import SwiftOnce
import SwiftReparto

/// Typed failures of `echada sample --provider elevenlabs`.
enum SampleElevenLabsError: LocalizedError, Equatable {
  case unknownCharacter(String, available: [String])
  case noElevenLabsVoice(character: String)
  case voxMissing(character: String, path: String)
  case voxHasNoVoiceId(path: String)
  case emptyVoiceId(character: String)
  case notADesignedVoice(character: String, voiceId: String)
  case noDesignPreview(path: String)

  var errorDescription: String? {
    switch self {
    case .unknownCharacter(let name, let available):
      return "'\(name)' isn't in CAST.md. Available: \(available.joined(separator: ", "))"
    case .noElevenLabsVoice(let character):
      return
        "\(character) has no ElevenLabs voice (no `voices.elevenlabs` in CAST.md). "
        + "Design one with `echada voices design`, or assign a premade voice with "
        + "`echada voices assign \(character) --provider elevenlabs --voice-id <id>`."
    case .voxMissing(let character, let path):
      return "\(character): voices.elevenlabs points at \(path), which doesn't exist."
    case .voxHasNoVoiceId(let path):
      return "\(path) has no extensions.elevenlabs.voice_id; it isn't a designed ElevenLabs voice."
    case .emptyVoiceId(let character):
      return "\(character): voices.elevenlabs is empty."
    case .notADesignedVoice(let character, let voiceId):
      return
        "\(character) uses the stock ElevenLabs voice \(voiceId), which has no .vox and so no "
        + "stored design preview. Drop --from-design-preview to synthesize a sample instead."
    case .noDesignPreview(let path):
      return "\(path) holds no stored ElevenLabs design preview audio."
    }
  }
}

/// What ElevenLabs sampling needs from the network, behind one seam so tests inject a
/// fake and never reach ElevenLabs.
protocol ElevenLabsSampleBackend: Sendable {
  /// Estimated credits for `request` (audio tag included), without calling the API.
  func estimateCredits(_ request: SpeechRequest) -> Int?
  /// Remaining credits when the account reports them (one subscription call).
  func remainingCredits() async -> Int?
  /// WAV audio for `request`.
  func synthesize(_ request: SpeechRequest) async throws -> Data
}

/// The live backend: EchadaVoice's `ElevenLabsVoiceService` (SwiftHablareOnce's
/// `ElevenLabsPlugin` synthesizer, the same path `produciesta generate --provider elevenlabs`
/// uses), with the CLI's key sources.
struct LiveElevenLabsSampleBackend: ElevenLabsSampleBackend {
  private let service: ElevenLabsVoiceService

  init() async throws {
    self.service = try await ElevenLabsVoiceService(
      keys: ChainedAPIKeyStore.default, legacyKeychain: SystemLegacyKeychain())
  }

  func estimateCredits(_ request: SpeechRequest) -> Int? { service.estimateCredits(request) }

  func remainingCredits() async -> Int? { await service.remainingCredits() }

  func synthesize(_ request: SpeechRequest) async throws -> Data {
    try await service.synthesize(request)
  }
}

/// The machine-readable result of `echada sample --provider elevenlabs`, for the
/// dossier manifest writer.
struct ElevenLabsSampleResult: Codable, Equatable {
  var provider = ElevenLabsProviderID.value
  var variant: String
  var model: String
  var voiceId: String
  var text: String
  var sampleText: String
  var instruct: String?
  /// Absolute path of the `.m4a` (written, or that would be written under `--dry-run`).
  var path: String
  /// Relative to the CAST.md directory.
  var relativePath: String
  /// The designed voice's `.vox`, relative to the CAST.md directory (nil for a stock voice).
  var voxPath: String?
  /// Credits spent: 0 for a design preview or a dry run.
  var creditsUsed: Int
  /// What the synthesis costs (or would cost); 0 for a design preview.
  var creditsEstimated: Int
  var fromDesignPreview: Bool
  var dryRun: Bool
}

/// The work of `echada sample --provider elevenlabs`, with the backend injected.
struct ElevenLabsSampleRunner {
  var projectURL: URL
  var castName: String
  var character: String
  var variant: String
  var text: String?
  var instruct: String?
  var model: String
  var fromDesignPreview: Bool
  var dryRun: Bool
  var output: String?
  /// Created only when the API is actually needed (never for a preview or a missing voice).
  var makeBackend: @Sendable () async throws -> any ElevenLabsSampleBackend
  var log: @Sendable (String) -> Void = { print($0) }

  func run() async throws -> ElevenLabsSampleResult {
    let castURL = try CastFile.resolve(named: castName, in: projectURL.deletingLastPathComponent())
    let roster = try CastMarkdownParser().parse(fileURL: castURL).cast
    guard
      let member = roster.first(where: {
        $0.character.localizedCaseInsensitiveCompare(character) == .orderedSame
      })
    else {
      throw SampleElevenLabsError.unknownCharacter(character, available: roster.map(\.character))
    }
    let castDir = castURL.deletingLastPathComponent()
    let voice = try Self.resolveVoice(for: member, castDirectory: castDir)

    let standard = try ElevenLabsSampleRequest.sampleLocation(
      for: member, variant: variant, castDirectory: castDir,
      charactersDir: try PersonajeSettings.read(fileURL: projectURL).resolvedCharactersDir)
    let characterDirectory = standard.url.deletingLastPathComponent().deletingLastPathComponent()
    let outputURL = output.map { URL(fileURLWithPath: $0) } ?? standard.url
    let relative = Self.relativePath(of: outputURL, from: castDir)

    if fromDesignPreview { return try exportPreview(voice, to: outputURL, relative: relative) }

    let spoken =
      text ?? SampleCommand.sampleLine(characterDirectory: characterDirectory)
      ?? VoiceBuilder.defaultSampleLine
    let sample = ElevenLabsSampleRequest(
      variant: variant, text: spoken, voice: voice, member: member, instruct: instruct,
      model: model)
    let tag = sample.instruct
    let request = sample.speechRequest

    let backend = try await makeBackend()
    let estimate = backend.estimateCredits(request) ?? 0
    var result = ElevenLabsSampleResult(
      variant: variant, model: model, voiceId: voice.voiceId, text: spoken, sampleText: spoken,
      instruct: tag, path: outputURL.path, relativePath: relative,
      voxPath: voice.voxRelativePath, creditsUsed: 0, creditsEstimated: estimate,
      fromDesignPreview: false, dryRun: dryRun)

    if dryRun {
      log(
        "\(character) \(variant): \(estimate) credits estimated (\(spoken.count) characters, "
          + "\(model)); dry run, nothing synthesized.")
      return result
    }
    let remaining = await backend.remainingCredits()
    log(
      "\(character) \(variant): synthesizing with \(model), estimated \(estimate) credits"
        + (remaining.map { " (\($0) remaining)" } ?? "") + ".")
    let wav = try await backend.synthesize(request)
    try VoiceBuilder.writeM4AMono(wav: wav, to: outputURL)
    result.creditsUsed = estimate
    log("\(relative)  \"\(spoken)\"")
    return result
  }

  // MARK: - Design preview

  private func exportPreview(
    _ voice: ElevenLabsVoice, to outputURL: URL, relative: String
  ) throws -> ElevenLabsSampleResult {
    let preview: ElevenLabsDesignPreview
    do {
      preview = try voice.designPreview(character: character)
    } catch ElevenLabsVoiceError.notADesignedVoice(let character, let voiceId) {
      throw SampleElevenLabsError.notADesignedVoice(character: character, voiceId: voiceId)
    } catch ElevenLabsVoiceError.noDesignPreview(let path) {
      throw SampleElevenLabsError.noDesignPreview(path: path)
    }
    let spoken = preview.sampleText
    let designModel = preview.designModel
    try VoiceBuilder.writeM4AMono(wav: preview.wav, to: outputURL)
    log("\(relative)  design preview, no credits used")
    return ElevenLabsSampleResult(
      variant: variant, model: designModel, voiceId: voice.voiceId, text: spoken,
      sampleText: spoken, instruct: nil, path: outputURL.path, relativePath: relative,
      voxPath: voice.voxRelativePath, creditsUsed: 0, creditsEstimated: 0,
      fromDesignPreview: true, dryRun: false)
  }

  // MARK: - Voice resolution

  /// `voices.elevenlabs` is a `.vox` path (a designed voice), `elevenlabs://<id>`, or a bare id.
  static func resolveVoice(for member: CastMember, castDirectory: URL) throws -> ElevenLabsVoice {
    do {
      return try ElevenLabsVoice.resolve(for: member, castDirectory: castDirectory)
    } catch let error as ElevenLabsVoiceError {
      switch error {
      case .noElevenLabsVoice(let character):
        throw SampleElevenLabsError.noElevenLabsVoice(character: character)
      case .voxMissing(let character, let path):
        throw SampleElevenLabsError.voxMissing(character: character, path: path)
      case .voxHasNoVoiceId(let path):
        throw SampleElevenLabsError.voxHasNoVoiceId(path: path)
      case .emptyVoiceId:
        throw SampleElevenLabsError.emptyVoiceId(character: member.character)
      default:
        throw error
      }
    }
  }

  static func relativePath(of url: URL, from base: URL) -> String {
    let full = url.standardizedFileURL.path
    let prefix = base.standardizedFileURL.path + "/"
    return full.hasPrefix(prefix) ? String(full.dropFirst(prefix.count)) : full
  }
}
