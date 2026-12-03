import Foundation
import SwiftHablare
import SwiftHablareOnce
import SwiftReparto

// The ElevenLabs voice workflow (UD40), without the network: names, credit
// estimates, the voice-slot check, the candidate index, voice resolution and the
// CAST.md member updates. `ElevenLabsVoiceService` does the calls. Nothing here
// writes CAST.md; callers write the returned `CastMember` through SwiftReparto.

/// Constants and pure helpers for ElevenLabs voices.
public enum ElevenLabsVoices {
  /// The key under `voices:` (and the `provider:` value) in CAST.md.
  public static let providerID = "elevenlabs"

  /// ElevenLabs requires a design's sample text to be 100-1,000 characters.
  public static let sampleTextLengthRange = ElevenLabsDesigner.sampleTextLengthRange

  /// The default voice-design model.
  public static let defaultDesignModel = ElevenLabsDesigner.defaultDesignModel

  /// The design models ElevenLabs accepts.
  public static let designModels = ElevenLabsDesigner.designModels

  /// The default speech model for samples (`eleven_v4`).
  public static let defaultSpeechModel = ElevenLabsModels.defaultModelId

  /// The name a saved voice gets in the ElevenLabs account: `<project> — <CHARACTER>`.
  public static func voiceName(project: String, character: String) -> String {
    "\(project) — \(character)"
  }

  /// `elevenlabs://<id>[?query]` and bare ids both normalize to the bare id (EL-3.1).
  public static func normalizeVoiceId(_ input: String) -> String {
    var id = input.trimmingCharacters(in: .whitespacesAndNewlines)
    let scheme = "\(providerID)://"
    if id.lowercased().hasPrefix(scheme) { id = String(id.dropFirst(scheme.count)) }
    if let q = id.firstIndex(where: { $0 == "?" || $0 == "#" }) { id = String(id[..<q]) }
    return id.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
  }

  /// The member's `provider:` value, if any.
  public static func provider(of member: CastMember) -> String? {
    guard let value = member[extra: "provider"], !value.isNull else { return nil }
    return try? value.decode(String.self)
  }

  /// Estimated credits for one design call speaking `sampleText`. ElevenLabs
  /// bills a design by its sample text's characters.
  public static func estimateDesignCredits(sampleText: String) -> Int {
    ElevenLabsPlugin.estimateCost(characters: sampleText.count, model: defaultSpeechModel)
  }

  /// Estimated credits for a round of designs, one per sample text.
  public static func estimateDesignCredits(sampleTexts: [String]) -> Int {
    sampleTexts.reduce(0) { $0 + estimateDesignCredits(sampleText: $1) }
  }

  /// Where a member's ElevenLabs `.vox` goes: an existing `voices.elevenlabs`
  /// `.vox` pointer wins; otherwise the EC-23 location of the member's voice.
  ///
  /// - Parameters:
  ///   - member: The cast member.
  ///   - castDirectory: The directory holding CAST.md.
  ///   - charactersDir: PROJECT.md `personaje.charactersDir`, relative to the CAST.md directory.
  public static func voxLocation(
    for member: CastMember, castDirectory: URL,
    charactersDir: String = VoiceLocation.defaultCharactersDir
  ) throws -> VoiceLocation {
    if let existing = member.voices[providerID]?.first, existing.hasSuffix(".vox") {
      let url =
        existing.hasPrefix("/")
        ? URL(fileURLWithPath: existing).standardizedFileURL
        : castDirectory.appending(path: existing).standardizedFileURL
      return VoiceLocation(relativePath: existing, url: url, rule: .existingPointer)
    }
    return try VoiceLocation.resolve(
      for: member, castDirectory: castDirectory, charactersDir: charactersDir)
  }

  /// The member with `voices.elevenlabs` set to `pointer` (a bare voice id or a
  /// `.vox` path relative to the CAST.md directory). ElevenLabs voices are
  /// additive: `provider:` and `voices.voxalta` are untouched unless
  /// `switchProvider` is true, which also sets `provider: elevenlabs`.
  public static func assigning(
    _ pointer: String, to member: CastMember, switchProvider: Bool = false
  ) -> CastMember {
    var updated = member
    updated.voices[providerID] = [pointer]
    if switchProvider, let value = try? AnyCodable(providerID) {
      updated.setExtra(value, forKey: "provider")
    }
    return updated
  }
}

/// Why an ElevenLabs voice step can't go ahead.
public enum ElevenLabsVoiceError: LocalizedError, Equatable, Sendable {
  /// A round needs more voice slots than the account has free.
  case slotShortfall(needed: Int, free: Int, limit: Int, used: Int)
  /// A pick needs one free voice slot and there is none. Raised before any save call.
  case noFreeSlot(character: String)
  /// The account didn't report its voice-slot usage.
  case slotsUnavailable
  /// The design sample text isn't 100-1,000 characters.
  case invalidSampleText(count: Int)
  /// The voice prompt is empty.
  case emptyVoicePrompt
  /// `GET /v1/voices/{id}` answered 404.
  case voiceNotFound(id: String)
  /// The voice id is empty.
  case emptyVoiceId
  /// The member has no `voices.elevenlabs`.
  case noElevenLabsVoice(character: String)
  /// `voices.elevenlabs` points at a `.vox` that doesn't exist.
  case voxMissing(character: String, path: String)
  /// The `.vox` has no `extensions.elevenlabs.voice_id`.
  case voxHasNoVoiceId(path: String)
  /// The member's voice is a stock voice (no `.vox`), so it has no stored design preview.
  case notADesignedVoice(character: String, voiceId: String)
  /// The `.vox` holds no ElevenLabs design preview audio.
  case noDesignPreview(path: String)
  /// No candidate with this `generated_voice_id` in the index.
  case candidateNotFound(id: String)
  /// The `generated_voice_id` is indexed for more than one character.
  case ambiguousCandidate(id: String, characters: [String])
  /// A candidate's preview WAV is missing from the candidates directory.
  case previewMissing(path: String)
  /// ElevenLabs saved the voice but returned no voice id.
  case noVoiceIdSaved(character: String)

  public var errorDescription: String? {
    switch self {
    case .slotShortfall(let needed, let free, let limit, let used):
      return
        "Needs \(needed) voice slot(s); only \(free) free (voice_limit \(limit) - voice_slots_used \(used))."
    case .noFreeSlot(let character):
      return
        "\(character): no free voice slot to save the new voice. Delete an unused voice in "
        + "your ElevenLabs account first."
    case .slotsUnavailable:
      return "ElevenLabs did not report voice slot usage for this account."
    case .invalidSampleText(let count):
      return "ElevenLabs needs sample text of 100-1,000 characters; this has \(count)."
    case .emptyVoicePrompt:
      return "The voice prompt is empty."
    case .voiceNotFound(let id):
      return "ElevenLabs has no voice with id '\(id)' (GET /v1/voices/\(id) returned 404)."
    case .emptyVoiceId:
      return "The ElevenLabs voice id is empty."
    case .noElevenLabsVoice(let character):
      return "\(character) has no ElevenLabs voice (no `voices.elevenlabs` in CAST.md)."
    case .voxMissing(let character, let path):
      return "\(character): voices.elevenlabs points at \(path), which doesn't exist."
    case .voxHasNoVoiceId(let path):
      return "\(path) has no extensions.elevenlabs.voice_id; it isn't a designed ElevenLabs voice."
    case .notADesignedVoice(let character, let voiceId):
      return
        "\(character) uses the stock ElevenLabs voice \(voiceId), which has no .vox and so no "
        + "stored design preview."
    case .noDesignPreview(let path):
      return "\(path) holds no stored ElevenLabs design preview audio."
    case .candidateNotFound(let id):
      return "No candidate with generated_voice_id '\(id)'."
    case .ambiguousCandidate(let id, let characters):
      return
        "generated_voice_id '\(id)' appears for several characters (\(characters.joined(separator: ", ")))."
    case .previewMissing(let path):
      return "Persisted preview not found: \(path)"
    case .noVoiceIdSaved(let character):
      return "\(character): ElevenLabs saved the voice but returned no voice id."
    }
  }
}

/// An account's voice-slot counts, from `GET /v1/user/subscription`.
public struct ElevenLabsVoiceSlots: Equatable, Sendable {
  /// `voice_limit`.
  public var limit: Int
  /// `voice_slots_used`.
  public var used: Int
  /// Slots left for new voices.
  public var free: Int { limit - used }

  public init(limit: Int, used: Int) {
    self.limit = limit
    self.used = used
  }

  /// Throws ``ElevenLabsVoiceError/slotShortfall(needed:free:limit:used:)`` when
  /// `needed` voices don't fit in the free slots.
  public func require(_ needed: Int) throws {
    if needed > free {
      throw ElevenLabsVoiceError.slotShortfall(
        needed: needed, free: free, limit: limit, used: used)
    }
  }
}

/// What a Voice tab shows before a round: credits left and free voice slots.
public struct ElevenLabsAccountStatus: Equatable, Sendable {
  /// `character_limit - character_count`, when the account reports both.
  public var creditsRemaining: Int?
  /// The voice-slot counts.
  public var slots: ElevenLabsVoiceSlots

  public init(creditsRemaining: Int?, slots: ElevenLabsVoiceSlots) {
    self.creditsRemaining = creditsRemaining
    self.slots = slots
  }
}

/// One hosted audition: a design preview a person listens to before picking.
/// It spends no voice slot until it's picked.
public struct ElevenLabsVoiceCandidate: Codable, Equatable, Sendable {
  /// ElevenLabs' `generated_voice_id`; what a pick saves.
  public var generatedVoiceId: String
  /// The preview audio (WAV).
  public var previewWAV: Data
  /// The voice description sent to ElevenLabs.
  public var promptSent: String
  /// The design model that made it.
  public var designModel: String
  /// The line the preview speaks.
  public var sampleText: String

  public init(
    generatedVoiceId: String, previewWAV: Data, promptSent: String, designModel: String,
    sampleText: String
  ) {
    self.generatedVoiceId = generatedVoiceId
    self.previewWAV = previewWAV
    self.promptSent = promptSent
    self.designModel = designModel
    self.sampleText = sampleText
  }

  package init(_ candidate: VoiceCandidate, designModel: String, sampleText: String) {
    self.init(
      generatedVoiceId: candidate.handle.identifier, previewWAV: candidate.preview.data,
      promptSent: candidate.promptSent, designModel: designModel, sampleText: sampleText)
  }
}

/// The `index.json` a candidates directory keeps beside its preview WAVs, so a
/// pick can run in a later process (or app launch) than the design.
public struct ElevenLabsCandidateIndex: Codable, Equatable, Sendable {
  /// One preview on disk.
  public struct Entry: Codable, Equatable, Sendable {
    public var character: String
    public var generatedVoiceId: String
    /// The WAV's file name inside the candidates directory.
    public var previewFile: String
    public var promptSent: String
    public var designModel: String
    public var sampleText: String

    public init(
      character: String, generatedVoiceId: String, previewFile: String, promptSent: String,
      designModel: String, sampleText: String
    ) {
      self.character = character
      self.generatedVoiceId = generatedVoiceId
      self.previewFile = previewFile
      self.promptSent = promptSent
      self.designModel = designModel
      self.sampleText = sampleText
    }

    enum CodingKeys: String, CodingKey {
      case character
      case generatedVoiceId = "generated_voice_id"
      case previewFile = "preview_file"
      case promptSent = "prompt_sent"
      case designModel = "design_model"
      case sampleText = "sample_text"
    }
  }

  /// `index.json`.
  public static let fileName = "index.json"
  /// The project title.
  public var project: String
  public var candidates: [Entry]

  public init(project: String, candidates: [Entry] = []) {
    self.project = project
    self.candidates = candidates
  }

  /// The index in `directory`, or `nil` when there is none.
  public static func load(from directory: URL) throws -> ElevenLabsCandidateIndex? {
    let url = directory.appendingPathComponent(fileName)
    guard FileManager.default.fileExists(atPath: url.path) else { return nil }
    return try JSONDecoder().decode(ElevenLabsCandidateIndex.self, from: Data(contentsOf: url))
  }

  /// Writes `index.json` into `directory`.
  public func write(to directory: URL) throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try encoder.encode(self).write(
      to: directory.appendingPathComponent(Self.fileName), options: .atomic)
  }

  /// `<NAME>-<n>-<generated_voice_id>.wav`, with the id made file-safe.
  public static func previewFileName(
    character: String, number: Int, generatedVoiceId: String
  ) throws -> String {
    let safe = try VoiceLocation.fileName(for: character)
    let id = String(
      generatedVoiceId.map { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" ? $0 : "_" })
    return "\(safe)-\(number)-\(id).wav"
  }

  /// Writes each candidate's preview WAV into `directory` and replaces the
  /// character's entries with them. Call ``write(to:)`` afterwards.
  ///
  /// - Returns: The new entries, in the candidates' order.
  @discardableResult
  public mutating func record(
    _ candidates: [ElevenLabsVoiceCandidate], for character: String, in directory: URL
  ) throws -> [Entry] {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    var entries: [Entry] = []
    for (offset, candidate) in candidates.enumerated() {
      let file = try Self.previewFileName(
        character: character, number: offset + 1, generatedVoiceId: candidate.generatedVoiceId)
      try candidate.previewWAV.write(to: directory.appendingPathComponent(file), options: .atomic)
      entries.append(
        Entry(
          character: character, generatedVoiceId: candidate.generatedVoiceId, previewFile: file,
          promptSent: candidate.promptSent, designModel: candidate.designModel,
          sampleText: candidate.sampleText))
    }
    self.candidates.removeAll { $0.character == character }
    self.candidates.append(contentsOf: entries)
    return entries
  }

  /// The entries for `character` (exact name).
  public func entries(for character: String) -> [Entry] {
    candidates.filter { $0.character == character }
  }

  /// The single entry for `generatedVoiceId`, narrowed to `characters` when
  /// given (case-insensitive).
  public func entry(generatedVoiceId: String, characters: [String] = []) throws -> Entry {
    var matches = candidates.filter { $0.generatedVoiceId == generatedVoiceId }
    if !characters.isEmpty {
      matches = matches.filter { entry in
        characters.contains { $0.localizedCaseInsensitiveCompare(entry.character) == .orderedSame }
      }
    }
    guard let first = matches.first else {
      throw ElevenLabsVoiceError.candidateNotFound(id: generatedVoiceId)
    }
    guard Set(matches.map(\.character)).count == 1 else {
      throw ElevenLabsVoiceError.ambiguousCandidate(
        id: generatedVoiceId, characters: matches.map(\.character))
    }
    return first
  }

  /// The candidate for `entry`, with its preview read from `directory`.
  public func candidate(for entry: Entry, in directory: URL) throws -> ElevenLabsVoiceCandidate {
    let url = directory.appendingPathComponent(entry.previewFile)
    guard let wav = try? Data(contentsOf: url) else {
      throw ElevenLabsVoiceError.previewMissing(path: url.path)
    }
    return ElevenLabsVoiceCandidate(
      generatedVoiceId: entry.generatedVoiceId, previewWAV: wav, promptSent: entry.promptSent,
      designModel: entry.designModel, sampleText: entry.sampleText)
  }
}

/// A member's resolved ElevenLabs voice.
public struct ElevenLabsVoice: Equatable, Sendable {
  /// The ElevenLabs voice id.
  public var voiceId: String
  /// The `.vox` a designed voice lives in; `nil` for a stock voice.
  public var voxURL: URL?
  /// The pointer as written in CAST.md, relative to the CAST.md directory.
  public var voxRelativePath: String?

  public init(voiceId: String, voxURL: URL? = nil, voxRelativePath: String? = nil) {
    self.voiceId = voiceId
    self.voxURL = voxURL
    self.voxRelativePath = voxRelativePath
  }

  /// `voices.elevenlabs` is a `.vox` path (a designed voice), `elevenlabs://<id>`, or a bare id.
  public static func resolve(for member: CastMember, castDirectory: URL) throws -> ElevenLabsVoice {
    let provider = ElevenLabsVoices.providerID
    guard let raw = member.voices[provider]?.first else {
      throw ElevenLabsVoiceError.noElevenLabsVoice(character: member.character)
    }
    let pointer = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !pointer.isEmpty else {
      throw ElevenLabsVoiceError.noElevenLabsVoice(character: member.character)
    }
    if pointer.hasSuffix(".vox") {
      let url =
        pointer.hasPrefix("/")
        ? URL(fileURLWithPath: pointer).standardizedFileURL
        : castDirectory.appending(path: pointer).standardizedFileURL
      guard FileManager.default.fileExists(atPath: url.path) else {
        throw ElevenLabsVoiceError.voxMissing(character: member.character, path: pointer)
      }
      let asset = try VoiceAsset(contentsOf: url)
      guard
        let id = asset.extensionFields(forEngine: provider)?["voice_id"] as? String, !id.isEmpty
      else { throw ElevenLabsVoiceError.voxHasNoVoiceId(path: pointer) }
      return ElevenLabsVoice(voiceId: id, voxURL: url, voxRelativePath: pointer)
    }
    let id = ElevenLabsVoices.normalizeVoiceId(pointer)
    guard !id.isEmpty else { throw ElevenLabsVoiceError.emptyVoiceId }
    return ElevenLabsVoice(voiceId: id)
  }

  /// The design preview stored in a designed voice's `.vox` (WAV), and the
  /// text and design model recorded with it. Costs no credits.
  ///
  /// - Parameter character: Named in the error for a stock voice.
  public func designPreview(character: String) throws -> ElevenLabsDesignPreview {
    guard let voxURL else {
      throw ElevenLabsVoiceError.notADesignedVoice(character: character, voiceId: voiceId)
    }
    let asset = try VoiceAsset(contentsOf: voxURL)
    guard let wav = Self.designPreview(in: asset) else {
      throw ElevenLabsVoiceError.noDesignPreview(path: voxURL.path)
    }
    let fields = asset.extensionFields(forEngine: ElevenLabsVoices.providerID) ?? [:]
    return ElevenLabsDesignPreview(
      wav: wav, sampleText: (fields["sample_text"] as? String) ?? "",
      designModel: (fields["design_model"] as? String) ?? "")
  }

  /// The picked design preview `ElevenLabsDesigner.save` stored as the `.vox`'s ElevenLabs
  /// sample audio.
  package static func designPreview(in asset: VoiceAsset) -> Data? {
    let provider = ElevenLabsVoices.providerID
    let stored = asset.sources.first {
      $0.engine == provider && $0.kind == .referenceAudio && $0.path != nil
    }
    if let path = stored?.path, let data = asset.entryData(at: path) { return data }
    if let path = asset.entryPaths.first(where: {
      $0.hasPrefix("embeddings/\(provider)/") && $0.hasSuffix("sample-audio.wav")
    }) {
      return asset.entryData(at: path)
    }
    return nil
  }
}

/// The design preview a designed voice's `.vox` keeps.
public struct ElevenLabsDesignPreview: Equatable, Sendable {
  /// WAV audio.
  public var wav: Data
  /// The line it speaks (empty when the `.vox` didn't record it).
  public var sampleText: String
  /// The design model that made it (empty when not recorded).
  public var designModel: String
}

/// The outcome of picking a candidate: the voice is saved in the account and
/// in the member's `.vox`. CAST.md isn't touched; write ``updating(_:switchProvider:)``
/// back through SwiftReparto, then delete ``replacedVoiceId`` if there is one.
public struct ElevenLabsPickResult: Equatable, Sendable {
  /// The character the voice belongs to.
  public let character: String
  /// The `.vox` that now holds the ElevenLabs voice.
  public let location: VoiceLocation
  /// The saved voice's ElevenLabs id.
  public let voiceId: String?
  /// The name the voice was saved under.
  public let voiceName: String
  /// The voice this `.vox` held before, which echada designed. Delete it with
  /// ``ElevenLabsVoiceService/deleteVoice(id:)`` after CAST.md is written, to
  /// free its slot. `nil` when there was none or it's the same voice.
  public let replacedVoiceId: String?
  /// Where the file that was at ``location`` went (`<path>.bak`) when
  /// ``ElevenLabsVoiceService/pick(_:for:castDirectory:voxPath:voiceName:)``
  /// replaced it. `nil` when there was no file, and always for the
  /// `charactersDir` pick, which adds to the `.vox` in place.
  public let backupURL: URL?

  public init(
    character: String, location: VoiceLocation, voiceId: String?, voiceName: String,
    replacedVoiceId: String?, backupURL: URL? = nil
  ) {
    self.character = character
    self.location = location
    self.voiceId = voiceId
    self.voiceName = voiceName
    self.replacedVoiceId = replacedVoiceId
    self.backupURL = backupURL
  }

  /// The backup a `voxPath` pick makes of the file it replaces: `<path>.bak`.
  public static func backupURL(for voxURL: URL) -> URL {
    URL(fileURLWithPath: voxURL.path + ".bak")
  }

  /// The member with `voices.elevenlabs` pointing at the `.vox` (Use in
  /// production): ``location``, which is the `voxPath` a pick was given.
  /// `switchProvider` also sets `provider: elevenlabs`.
  public func updating(_ member: CastMember, switchProvider: Bool = false) -> CastMember {
    ElevenLabsVoices.assigning(location.relativePath, to: member, switchProvider: switchProvider)
  }
}

/// One hosted sample to synthesize.
public struct ElevenLabsSampleRequest: Equatable, Sendable {
  /// The words spoken.
  public var text: String
  /// The ElevenLabs voice id.
  public var voiceId: String
  /// BCP-47 language, lowercased; `nil` lets ElevenLabs detect it.
  public var languageCode: String?
  /// The delivery instruction, sent as an audio tag on models that take one.
  public var instruct: String?
  /// The speech model (default `eleven_v4`).
  public var model: String

  public init(
    text: String, voiceId: String, languageCode: String? = nil, instruct: String? = nil,
    model: String = ElevenLabsVoices.defaultSpeechModel
  ) {
    self.text = text
    self.voiceId = voiceId
    self.languageCode = languageCode
    self.instruct = instruct
    self.model = model
  }

  /// The request for `variant` of `member`'s voice: `instruct` defaults to the
  /// variant name, except for `neutral`, which has no instruction. The language
  /// is the member's.
  public init(
    variant: String, text: String, voice: ElevenLabsVoice, member: CastMember,
    instruct: String? = nil, model: String = ElevenLabsVoices.defaultSpeechModel
  ) {
    self.init(
      text: text, voiceId: voice.voiceId,
      languageCode: member.language?.trimmingCharacters(in: .whitespaces).lowercased(),
      instruct: instruct ?? (variant == "neutral" ? nil : variant), model: model)
  }

  /// `voice/sample-<variant>-elevenlabs.m4a` beside the member's VoxAlta voice,
  /// relative to the CAST.md directory, and its URL.
  public static func sampleLocation(
    for member: CastMember, variant: String, castDirectory: URL,
    charactersDir: String = VoiceLocation.defaultCharactersDir
  ) throws -> (relativePath: String, url: URL) {
    let builder = VoiceBuilder(castDirectory: castDirectory, charactersDir: charactersDir)
    let voxalta = try builder.location(for: member)
    let url = voxalta.url.deletingLastPathComponent().appending(
      path: VoiceBuilder.elevenLabsSampleFileName(variant: variant))
    let full = url.standardizedFileURL.path
    let prefix = castDirectory.standardizedFileURL.path + "/"
    let relative = full.hasPrefix(prefix) ? String(full.dropFirst(prefix.count)) : full
    return (relative, url)
  }

  /// The SwiftHablare request this becomes.
  package var speechRequest: SpeechRequest {
    var settings = VoiceSettings()
    settings[ElevenLabsModels.SettingKey.model] = .string(model)
    return SpeechRequest(
      text: text, voice: .catalog(pluginId: ElevenLabsVoices.providerID, voiceId: voiceId),
      languageCode: languageCode, instruct: instruct, settings: settings)
  }
}
