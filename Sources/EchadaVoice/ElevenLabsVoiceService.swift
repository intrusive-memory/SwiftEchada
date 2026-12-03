import Foundation
import SwiftHablare
import SwiftHablareOnce
import SwiftOnce
import SwiftReparto

/// The ElevenLabs calls of the voice workflow (UD40), one step at a time, so an
/// app can show the cost before each one:
///
/// 1. ``accountStatus()``: credits left and free voice slots;
///    ``ElevenLabsVoices/estimateDesignCredits(sampleTexts:)`` for the round.
/// 2. ``design(prompt:sampleText:designModel:)``: hosted auditions
///    (previews; no voice slot spent). Keep them with ``ElevenLabsCandidateIndex``.
/// 3. ``pick(_:for:castDirectory:charactersDir:voiceName:)``: saves the chosen
///    candidate as a voice and into the member's `.vox`. Refused with no free
///    slot before anything is saved. ``pick(_:for:castDirectory:voxPath:voiceName:)``
///    writes a `.vox` the caller names instead (backing up a file already there),
///    so the production `.vox` is never touched.
/// 4. ``estimateCredits(_:)`` then ``renderSample(_:to:)``: hosted samples.
/// 5. ``ElevenLabsPickResult/updating(_:switchProvider:)`` (or
///    ``ElevenLabsVoices/assigning(_:to:switchProvider:)`` for a premade voice
///    checked with ``validateVoice(id:)``): the member to write back to CAST.md
///    through SwiftReparto. EchadaVoice never writes CAST.md.
///
/// The caller supplies the API key (an app keeps it in the Keychain); the
/// service never reads environment variables or files for it, and never logs it.
public struct ElevenLabsVoiceService: Sendable {
  private let plugin: ElevenLabsPlugin
  private let keys: any APIKeyStoring
  private let legacy: any LegacyKeychainReading
  private let httpClient: (any HTTPClient)?

  /// - Parameters:
  ///   - apiKey: The ElevenLabs API key.
  ///   - session: The transport. Tests pass a session whose configuration
  ///     registers a `URLProtocol` stub.
  public init(apiKey: String, session: URLSession = .shared) async throws {
    try await self.init(
      keys: CallerKeyStore(key: apiKey), legacyKeychain: NoLegacyKeychain(), httpClient: session)
  }

  /// The CLI's entry: a key store (environment and Keychain) and the pre-7.0 Keychain item.
  package init(
    keys: any APIKeyStoring, legacyKeychain: any LegacyKeychainReading,
    httpClient: (any HTTPClient)? = nil
  ) async throws {
    self.keys = keys
    self.legacy = legacyKeychain
    self.httpClient = httpClient
    self.plugin = try await ElevenLabsPlugin(
      context: PluginContext(keys: keys, registry: PluginRegistry.default),
      legacyKeychain: legacyKeychain, httpClient: httpClient)
  }

  // MARK: - Account

  /// Credits left and voice-slot counts, from one `GET /v1/user/subscription`.
  public func accountStatus() async throws -> ElevenLabsAccountStatus {
    let subscription = try await client().subscription()
    return ElevenLabsAccountStatus(
      creditsRemaining: subscription.charactersRemaining, slots: try Self.slots(subscription))
  }

  /// The account's voice-slot counts.
  public func voiceSlots() async throws -> ElevenLabsVoiceSlots {
    try Self.slots(try await client().subscription())
  }

  /// Remaining credits, or `nil` when the account doesn't report them. Read once
  /// per service and cached.
  public func remainingCredits() async -> Int? { await plugin.remainingCredits() }

  /// Checks a premade or library voice with `GET /v1/voices/{id}`.
  ///
  /// - Throws: ``ElevenLabsVoiceError/voiceNotFound(id:)`` on a 404.
  public func validateVoice(id: String) async throws {
    let id = ElevenLabsVoices.normalizeVoiceId(id)
    guard !id.isEmpty else { throw ElevenLabsVoiceError.emptyVoiceId }
    do {
      _ = try await client().voice(id)
    } catch ElevenLabsError.voiceNotFound {
      throw ElevenLabsVoiceError.voiceNotFound(id: id)
    } catch ElevenLabsError.httpError(let status, _) where status == 404 {
      throw ElevenLabsVoiceError.voiceNotFound(id: id)
    }
  }

  // MARK: - Design and pick

  /// Hosted auditions: one `POST /v1/text-to-voice/design` from a voice prompt.
  /// ElevenLabs decides how many previews come back (currently three). Previews
  /// spend credits (see ``ElevenLabsVoices/estimateDesignCredits(sampleText:)``)
  /// but no voice slot.
  ///
  /// - Parameters:
  ///   - prompt: The voice prompt (the member's `voicePrompt`).
  ///   - sampleText: The line the previews speak: 100-1,000 characters.
  ///   - designModel: ``ElevenLabsVoices/defaultDesignModel`` or another of ``ElevenLabsVoices/designModels``.
  public func design(
    prompt: String, sampleText: String,
    designModel: String = ElevenLabsVoices.defaultDesignModel
  ) async throws -> [ElevenLabsVoiceCandidate] {
    let prompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !prompt.isEmpty else { throw ElevenLabsVoiceError.emptyVoicePrompt }
    guard ElevenLabsVoices.sampleTextLengthRange.contains(sampleText.count) else {
      throw ElevenLabsVoiceError.invalidSampleText(count: sampleText.count)
    }
    return try await Self.design(
      using: designer(voiceName: nil, designModel: designModel), prompt: prompt,
      sampleText: sampleText, designModel: designModel)
  }

  /// Saves `candidate` as a permanent ElevenLabs voice named `voiceName`, and
  /// into the member's `.vox` (``ElevenLabsVoices/voxLocation(for:castDirectory:charactersDir:)``;
  /// VoxAlta entries already there are kept). Uses one voice slot.
  ///
  /// The free-slot check runs first: with no free slot this throws
  /// ``ElevenLabsVoiceError/noFreeSlot(character:)`` and nothing is saved.
  /// The result's ``ElevenLabsPickResult/replacedVoiceId`` is the voice this
  /// replaced; delete it after writing CAST.md.
  public func pick(
    _ candidate: ElevenLabsVoiceCandidate, for member: CastMember, castDirectory: URL,
    charactersDir: String = VoiceLocation.defaultCharactersDir, voiceName: String
  ) async throws -> ElevenLabsPickResult {
    let slots = try await voiceSlots()
    guard slots.free >= 1 else {
      throw ElevenLabsVoiceError.noFreeSlot(character: member.character)
    }
    let location = try ElevenLabsVoices.voxLocation(
      for: member, castDirectory: castDirectory, charactersDir: charactersDir)
    return try await Self.save(
      try candidate.voiceCandidate(),
      using: designer(voiceName: voiceName, designModel: candidate.designModel), member: member,
      location: location, voiceName: voiceName, description: candidate.promptSent)
  }

  /// Saves `candidate` as a permanent ElevenLabs voice named `voiceName`, into
  /// the `.vox` at `voxPath` only: for example a working copy beside the
  /// production `.vox`, so a pick never touches the file production reads. No
  /// other `.vox` is opened for writing. Uses one voice slot.
  ///
  /// `voxPath` is checked first, before any request
  /// (``VoiceLocation/resolve(requested:for:castDirectory:fileManager:)``: it
  /// must end in `.vox`, stay inside the CAST.md directory and not clash by
  /// case with an existing folder). Then the free-slot check runs: with no free
  /// slot this throws ``ElevenLabsVoiceError/noFreeSlot(character:)`` and
  /// nothing is saved.
  ///
  /// The new `.vox` holds only the ElevenLabs voice. When a file already sits
  /// at `voxPath`, it is moved to `<voxPath>.bak` (replacing an older `.bak`:
  /// one backup is kept), and only after ElevenLabs saved the voice, so a
  /// failed pick leaves the existing file in place and makes no backup. The
  /// result's ``ElevenLabsPickResult/backupURL`` names the backup, its
  /// ``ElevenLabsPickResult/replacedVoiceId`` the voice the old file held
  /// (delete it after writing CAST.md), and
  /// ``ElevenLabsPickResult/updating(_:switchProvider:)`` points
  /// `voices.elevenlabs` at `voxPath`.
  ///
  /// - Parameter voxPath: Relative to the CAST.md directory (an absolute path
  ///   inside it is accepted), ending in `.vox`.
  public func pick(
    _ candidate: ElevenLabsVoiceCandidate, for member: CastMember, castDirectory: URL,
    voxPath: String, voiceName: String
  ) async throws -> ElevenLabsPickResult {
    let location = try VoiceLocation.resolve(
      requested: voxPath, for: member, castDirectory: castDirectory)
    let slots = try await voiceSlots()
    guard slots.free >= 1 else {
      throw ElevenLabsVoiceError.noFreeSlot(character: member.character)
    }
    return try await Self.saveReplacing(
      try candidate.voiceCandidate(),
      using: designer(voiceName: voiceName, designModel: candidate.designModel), member: member,
      location: location, voiceName: voiceName, description: candidate.promptSent)
  }

  /// `DELETE /v1/voices/{id}`, freeing its slot.
  public func deleteVoice(id: String) async throws {
    try await designer(voiceName: nil, designModel: ElevenLabsVoices.defaultDesignModel)
      .delete(.catalog(pluginId: ElevenLabsVoices.providerID, voiceId: id))
  }

  // MARK: - Samples

  /// Estimated credits for `request` (audio tag included), without calling the API.
  public func estimateCredits(_ request: ElevenLabsSampleRequest) -> Int {
    estimateCredits(request.speechRequest) ?? 0
  }

  /// WAV audio (24 kHz, 16-bit, mono) of `request`.
  public func synthesize(_ request: ElevenLabsSampleRequest) async throws -> Data {
    try await synthesize(request.speechRequest)
  }

  /// Synthesizes `request` and writes it to `output` as a 24 kHz mono `.m4a`.
  ///
  /// - Returns: The credits it cost (the estimate).
  @discardableResult
  public func renderSample(_ request: ElevenLabsSampleRequest, to output: URL) async throws -> Int {
    let estimate = estimateCredits(request)
    let wav = try await synthesize(request)
    try VoiceBuilder.writeM4AMono(wav: wav, to: output)
    return estimate
  }

  // MARK: - Package seams (the CLI's injectable backends)

  /// A designer whose `save` names the voice `voiceName`.
  package func designer(voiceName: String?, designModel: String) -> any VoiceDesigner {
    plugin.designer(voiceName: voiceName, designModel: designModel)
  }

  package func estimateCredits(_ request: SpeechRequest) -> Int? {
    plugin.synthesizer?.estimateCost(request).map { Int($0.quantity.rounded(.up)) }
  }

  package func synthesize(_ request: SpeechRequest) async throws -> Data {
    guard let synthesizer = plugin.synthesizer else {
      throw HablareError.invalidRequest(detail: "ElevenLabs plugin has no synthesizer")
    }
    return try await synthesizer.synthesize(request).data
  }

  /// One design call through `designer`.
  package static func design(
    using designer: any VoiceDesigner, prompt: String, sampleText: String, designModel: String
  ) async throws -> [ElevenLabsVoiceCandidate] {
    try await designer.design(VoiceDesignRequest(description: prompt, sampleText: sampleText))
      .map { ElevenLabsVoiceCandidate($0, designModel: designModel, sampleText: sampleText) }
  }

  /// Saves `candidate` through `designer` into the `.vox` at `location`, creating
  /// the `.vox` when there is none. Writes only the `.vox`.
  package static func save(
    _ candidate: VoiceCandidate, using designer: any VoiceDesigner, member: CastMember,
    location: VoiceLocation, voiceName: String, description: String
  ) async throws -> ElevenLabsPickResult {
    let provider = ElevenLabsVoices.providerID
    var asset: VoiceAsset
    if FileManager.default.fileExists(atPath: location.url.path) {
      asset = try VoiceAsset(contentsOf: location.url)
    } else {
      asset = VoiceAsset(name: voiceName, description: member.voicePrompt ?? description)
    }
    // Only a voice echada designed (recorded in the .vox) is ever replaced;
    // a bare library id in CAST.md belongs to the library.
    let oldVoiceId = asset.extensionFields(forEngine: provider)?["voice_id"] as? String
    try await designer.save(candidate, into: &asset)
    try FileManager.default.createDirectory(
      at: location.url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try asset.write(to: location.url)
    let newVoiceId = asset.extensionFields(forEngine: provider)?["voice_id"] as? String
    return ElevenLabsPickResult(
      character: member.character, location: location, voiceId: newVoiceId,
      voiceName: voiceName,
      replacedVoiceId: oldVoiceId.flatMap { $0 == newVoiceId ? nil : $0 })
  }

  /// Saves `candidate` through `designer` into a new `.vox` at `location`.
  /// After the save succeeds upstream, a file already at `location` becomes
  /// `<path>.bak` (an older `.bak` is replaced). The new file is written to a
  /// temporary name first, so a failed write changes nothing on disk.
  package static func saveReplacing(
    _ candidate: VoiceCandidate, using designer: any VoiceDesigner, member: CastMember,
    location: VoiceLocation, voiceName: String, description: String,
    fileManager: FileManager = .default
  ) async throws -> ElevenLabsPickResult {
    let provider = ElevenLabsVoices.providerID
    let url = location.url
    let existing = fileManager.fileExists(atPath: url.path)
    // The voice the old file held, if echada designed it (recorded in the .vox).
    let oldVoiceId =
      existing
      ? (try? VoiceAsset(contentsOf: url))?.extensionFields(forEngine: provider)?["voice_id"]
        as? String
      : nil
    var asset = VoiceAsset(name: voiceName, description: member.voicePrompt ?? description)
    try await designer.save(candidate, into: &asset)

    let directory = url.deletingLastPathComponent()
    try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
    let staged = directory.appending(path: ".echada-pick-\(UUID().uuidString).vox")
    do {
      try asset.write(to: staged)
    } catch {
      try? fileManager.removeItem(at: staged)
      throw error
    }
    var backupURL: URL?
    do {
      if existing {
        let backup = ElevenLabsPickResult.backupURL(for: url)
        if fileManager.fileExists(atPath: backup.path) {
          try fileManager.removeItem(at: backup)
        }
        try fileManager.moveItem(at: url, to: backup)
        backupURL = backup
      }
      try fileManager.moveItem(at: staged, to: url)
    } catch {
      // Put the old file back if it was moved, and drop the staged copy.
      if let backupURL, !fileManager.fileExists(atPath: url.path) {
        try? fileManager.moveItem(at: backupURL, to: url)
      }
      try? fileManager.removeItem(at: staged)
      throw error
    }
    let newVoiceId = asset.extensionFields(forEngine: provider)?["voice_id"] as? String
    return ElevenLabsPickResult(
      character: member.character, location: location, voiceId: newVoiceId,
      voiceName: voiceName,
      replacedVoiceId: oldVoiceId.flatMap { $0 == newVoiceId ? nil : $0 },
      backupURL: backupURL)
  }

  // MARK: - Helpers

  private static func slots(_ subscription: Subscription) throws -> ElevenLabsVoiceSlots {
    guard let limit = subscription.voiceLimit, let used = subscription.voiceSlotsUsed else {
      throw ElevenLabsVoiceError.slotsUnavailable
    }
    return ElevenLabsVoiceSlots(limit: limit, used: used)
  }

  /// A SwiftOnce client for the account calls the plugin keeps internal.
  private func client() throws -> SwiftOnce {
    SwiftOnce(apiKey: try apiKey(), httpClient: httpClient)
  }

  /// The key from the store, else (CLI only) the pre-7.0 Keychain item, copied into the store.
  private func apiKey() throws -> String {
    let account = CredentialRequirement.elevenLabs.keychainAccount
    if let key = keys.apiKey(for: account), !key.isEmpty { return key }
    if let key = legacy.legacyAPIKey(), !key.isEmpty {
      try? keys.setAPIKey(key, for: account)
      return key
    }
    throw HablareError.missingCredential(
      pluginId: ElevenLabsPlugin.id,
      environmentVariable: CredentialRequirement.elevenLabs.primaryEnvironmentVariable)
  }
}

extension ElevenLabsVoiceCandidate {
  /// Rebuilds SwiftHablare's candidate so `save` can run in a later process than `design`.
  package func voiceCandidate() throws -> VoiceCandidate {
    try ElevenLabsDesigner.candidate(
      generatedVoiceId: generatedVoiceId, previewWAV: previewWAV, designModel: designModel,
      sampleText: sampleText, description: promptSent)
  }
}

/// Holds the caller's key and nothing else: no environment, no Keychain.
private struct CallerKeyStore: APIKeyStoring {
  let key: String

  func apiKey(for pluginId: String) -> String? {
    pluginId == CredentialRequirement.elevenLabs.keychainAccount && !key.isEmpty ? key : nil
  }
  func setAPIKey(_ key: String, for pluginId: String) throws {}
  func removeAPIKey(for pluginId: String) throws {}
  func keySource(for pluginId: String) -> String? { apiKey(for: pluginId) == nil ? nil : "caller" }
}

/// No pre-7.0 Keychain item: an app's key comes only from the caller.
private struct NoLegacyKeychain: LegacyKeychainReading {
  func legacyAPIKey() -> String? { nil }
}
