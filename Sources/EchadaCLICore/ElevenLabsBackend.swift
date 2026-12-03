import EchadaVoice
import Foundation
import SwiftHablare
import SwiftHablareOnce

/// Voice-slot counts from `GET /v1/user/subscription` (public in EchadaVoice since UD40).
typealias VoiceSlots = ElevenLabsVoiceSlots

/// Everything `echada voices design` needs from ElevenLabs, behind one seam so
/// tests inject a fake and never touch the network (EL-4).
protocol ElevenLabsBackend: Sendable {
  /// The account's voice-slot usage.
  func slots() async throws -> VoiceSlots
  /// Throws `VoicesAssignError.voiceNotFound` when `GET /v1/voices/{id}` answers 404.
  func validateVoice(id: String) async throws
  /// Remaining credits, when the account reports them.
  func remainingCredits() async -> Int?
  /// Estimated credits for one design call whose sample text has `characters` characters.
  func estimateDesignCost(characters: Int) -> Int
  /// A designer whose `save` names the ElevenLabs voice `voiceName`.
  func designer(voiceName: String, designModel: String) -> any VoiceDesigner
  /// Rebuilds a candidate from persisted data so `save` runs in a later process than `design`.
  func candidate(
    generatedVoiceId: String, previewWAV: Data, designModel: String, sampleText: String,
    description: String
  ) throws -> VoiceCandidate
}

/// The live backend: EchadaVoice's `ElevenLabsVoiceService` with the CLI's key sources
/// (`ELEVENLABS_API_KEY`, then the Keychain, then the pre-7.0 Keychain item).
struct LiveElevenLabsBackend: ElevenLabsBackend {
  private let service: ElevenLabsVoiceService

  init() async throws {
    self.service = try await ElevenLabsVoiceService(
      keys: ChainedAPIKeyStore.default, legacyKeychain: SystemLegacyKeychain())
  }

  func slots() async throws -> VoiceSlots {
    do {
      return try await service.voiceSlots()
    } catch ElevenLabsVoiceError.slotsUnavailable {
      throw VoicesDesignError.slotsUnavailable
    }
  }

  func validateVoice(id: String) async throws {
    do {
      try await service.validateVoice(id: id)
    } catch ElevenLabsVoiceError.voiceNotFound(let id) {
      throw VoicesAssignError.voiceNotFound(id: id)
    }
  }

  func remainingCredits() async -> Int? { await service.remainingCredits() }

  func estimateDesignCost(characters: Int) -> Int {
    ElevenLabsPlugin.estimateCost(
      characters: characters, model: ElevenLabsVoices.defaultSpeechModel)
  }

  func designer(voiceName: String, designModel: String) -> any VoiceDesigner {
    service.designer(voiceName: voiceName, designModel: designModel)
  }

  func candidate(
    generatedVoiceId: String, previewWAV: Data, designModel: String, sampleText: String,
    description: String
  ) throws -> VoiceCandidate {
    try ElevenLabsVoiceCandidate(
      generatedVoiceId: generatedVoiceId, previewWAV: previewWAV, promptSent: description,
      designModel: designModel, sampleText: sampleText
    ).voiceCandidate()
  }
}
