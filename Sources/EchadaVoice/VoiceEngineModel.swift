import Foundation
import SwiftVoxAlta

/// A Qwen3-TTS model a ``VoiceBuilder`` call loads.
///
/// An app checks these against its models directory before it offers an
/// action, without importing SwiftVoxAlta (see
/// ``VoiceBuilder/requiredModels(for:)`` and
/// ``VoiceBuilder/missingModels(for:in:)``).
public enum VoiceEngineModel: String, CaseIterable, Codable, Sendable {
  /// Designs candidate voices from a text prompt (``VoiceBuilder/audition(for:language:accent:count:progress:)``).
  case voiceDesign1_7B = "mlx-community/Qwen3-TTS-12Hz-1.7B-VoiceDesign-bf16"
  /// Locks and speaks a 1.7B voice (``VoiceModelSize/large``).
  case base1_7B = "mlx-community/Qwen3-TTS-12Hz-1.7B-Base-bf16"
  /// Locks and speaks a 0.6B voice (``VoiceModelSize/small``).
  case base0_6B = "mlx-community/Qwen3-TTS-12Hz-0.6B-Base-bf16"

  /// The model's repository ID, as SwiftAcervo names it.
  public var repoID: String { rawValue }

  /// A name a person can read, such as "VoiceDesign 1.7B (bf16)".
  public var displayName: String { repo.displayName }

  var repo: Qwen3TTSModelRepo {
    switch self {
    case .voiceDesign1_7B: .voiceDesign1_7B
    case .base1_7B: .base1_7B
    case .base0_6B: .base0_6B
    }
  }
}

extension VoiceModelSize {
  /// The Base model that locks and speaks a voice of this size.
  public var engineModel: VoiceEngineModel {
    switch self {
    case .large: .base1_7B
    case .small: .base0_6B
    }
  }
}

/// A ``VoiceBuilder`` call, described by the arguments that decide which
/// models it loads.
public enum VoiceOperation: Hashable, Sendable {
  /// ``VoiceBuilder/audition(for:language:accent:count:progress:)``.
  case audition
  /// ``VoiceBuilder/lock(_:for:voxPath:models:progress:)`` with these sizes.
  case lock(models: [VoiceModelSize])
  /// ``VoiceBuilder/buildVoice(for:language:accent:models:progress:)`` with these sizes.
  case buildVoice(models: [VoiceModelSize])
  /// ``VoiceBuilder/renderSample(for:voxPath:variant:text:model:language:sampleLine:instruct:progress:)``
  /// with these arguments.
  case renderSample(variant: String, text: String?, model: VoiceModelSize)
}

extension VoiceBuilder {

  /// The models `operation` loads, in the order it loads them. Empty when it
  /// loads none: a `neutral` sample with no `text` copies the audio already
  /// in the `.vox`.
  public static func requiredModels(for operation: VoiceOperation) -> [VoiceEngineModel] {
    switch operation {
    case .audition:
      return [.voiceDesign1_7B]
    case .lock(let models):
      return unique(models.map(\.engineModel))
    case .buildVoice(let models):
      return unique([.voiceDesign1_7B] + models.map(\.engineModel))
    case .renderSample(let variant, let text, let model):
      return sampleSynthesizes(variant: variant, text: text) ? [model.engineModel] : []
    }
  }

  /// Whether every file of `model` is in `modelsDirectory`, so a builder
  /// made with `allowsDownload: false` can load it. Never downloads, never
  /// touches the network, never traps.
  ///
  /// - Parameter modelsDirectory: The models root, holding one
  ///   `{org}_{repo}` folder per model: SwiftAcervo's shared directory
  ///   (`Acervo.resolvedSharedModelsDirectory`), for example.
  public static func isModelOnDisk(_ model: VoiceEngineModel, in modelsDirectory: URL) -> Bool {
    VoxAltaModelManager.isModelOnDisk(model.repo, in: modelsDirectory)
  }

  /// The models `operation` needs that aren't in `modelsDirectory`. Empty
  /// means a builder made with `allowsDownload: false` can run it.
  public static func missingModels(
    for operation: VoiceOperation, in modelsDirectory: URL
  ) -> [VoiceEngineModel] {
    requiredModels(for: operation).filter { !isModelOnDisk($0, in: modelsDirectory) }
  }

  /// Whether a sample is spoken by a model (`true`) or copied from the
  /// `.vox` (`false`). ``renderSample(for:voxPath:variant:text:model:language:sampleLine:instruct:progress:)``
  /// branches on this too, so the two can't disagree.
  static func sampleSynthesizes(variant: String, text: String?) -> Bool {
    !(variant == "neutral" && text == nil)
  }

  private static func unique(_ models: [VoiceEngineModel]) -> [VoiceEngineModel] {
    var seen: Set<VoiceEngineModel> = []
    return models.filter { seen.insert($0).inserted }
  }
}
