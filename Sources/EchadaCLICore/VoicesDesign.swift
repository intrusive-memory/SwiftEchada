import EchadaVoice
import Foundation
import SwiftHablare
import SwiftProyecto
import SwiftReparto

/// Typed failures of `echada voices design` (EL-4.2, EL-4.3, EL-4.6).
enum VoicesDesignError: LocalizedError, Equatable {
  case noCharacters(String)
  case unknownCharacter(String, available: [String])
  case missingVoicePrompt(character: String)
  case noSampleText(character: String)
  case invalidSampleText(character: String, count: Int)
  case slotShortfall(needed: Int, free: Int, limit: Int, used: Int, characters: [String])
  case slotsUnavailable
  case designRejected(character: String, reason: String)
  case candidatesDirRequired
  case pickNeedsCandidatesDir
  case pickNotFound(id: String, dir: String)
  case pickAmbiguousCharacter(id: String, characters: [String])
  case pickNeedsFreeSlot(character: String)
  case previewMissing(path: String)
  case oldVoiceNotDeleted(character: String, voiceId: String, reason: String)

  var errorDescription: String? {
    switch self {
    case .noCharacters(let why):
      return "No characters to design: \(why)"
    case .unknownCharacter(let name, let available):
      return
        "Character '\(name)' not found in CAST.md. Available: \(available.joined(separator: ", "))"
    case .missingVoicePrompt(let character):
      return "\(character): no voicePrompt in CAST.md; run `echada generate prompt` first."
    case .noSampleText(let character):
      return
        "\(character): no dialogue line of 100-1,000 characters found in the project's episodes, "
        + "and no --sample-text was given. echada never invents sample text."
    case .invalidSampleText(let character, let count):
      return
        "\(character): ElevenLabs needs sample text of 100-1,000 characters; --sample-text has \(count)."
    case .slotShortfall(let needed, let free, let limit, let used, let characters):
      let short = needed - free
      return """
        Refusing to design \(needed) voice(s): only \(free) free voice slot(s) \
        (voice_limit \(limit) - voice_slots_used \(used)); short by \(short).
        Characters: \(characters.joined(separator: ", "))
        Cheapest fixes:
          - leave minor roles on VoxAlta (omit them, or use --role to narrow the set)
          - delete unused voices in your ElevenLabs account to free \(short) slot(s)
        """
    case .slotsUnavailable:
      return "ElevenLabs did not report voice slot usage for this account."
    case .designRejected(let character, let reason):
      return "\(character): ElevenLabs rejected the voice design: \(reason)"
    case .candidatesDirRequired:
      return
        "--candidates-dir <dir> is required: previews are written there so a person can listen "
        + "before `--pick <generated_voice_id>` spends a voice slot."
    case .pickNeedsCandidatesDir:
      return "--pick needs --candidates-dir to find the persisted preview."
    case .pickNotFound(let id, let dir):
      return "No candidate with generated_voice_id '\(id)' in \(dir)/index.json."
    case .pickAmbiguousCharacter(let id, let characters):
      return
        "generated_voice_id '\(id)' appears for several characters (\(characters.joined(separator: ", "))); name the CHARACTER."
    case .pickNeedsFreeSlot(let character):
      return
        "\(character): no free voice slot to save the new voice (the old voice is deleted only "
        + "after the new one is saved). Delete an unused voice in your ElevenLabs account first."
    case .previewMissing(let path):
      return "Persisted preview not found: \(path)"
    case .oldVoiceNotDeleted(let character, let voiceId, let reason):
      return
        "\(character): the new voice was saved and CAST.md updated, but the previous ElevenLabs "
        + "voice \(voiceId) could not be deleted (\(reason)); delete it by hand to free the slot."
    }
  }
}

/// The index `--candidates-dir` writes next to the preview WAVs (public in EchadaVoice).
typealias VoiceCandidateIndex = ElevenLabsCandidateIndex

/// The work of `echada voices design`, with the ElevenLabs seam injected so tests run offline.
struct VoicesDesignRunner {
  var projectURL: URL
  var castName: String
  var characters: [String]
  var roles: [String]
  var sampleTextOverride: String?
  var designModel: String
  var candidatesDir: String?
  var pick: String?
  /// `--all`: with no names, select every cast member that has a `voicePrompt`.
  var all: Bool = false
  /// `--switch`: also set `provider: elevenlabs` on `--pick`. Default is additive (voices only).
  var switchProvider: Bool = false
  var backend: any ElevenLabsBackend
  var log: @Sendable (String) -> Void = { print($0) }

  /// Outcome of a design run: characters whose design failed (the run continued past them).
  struct Outcome: Equatable {
    var designed: [String] = []
    var failures: [VoicesDesignError] = []
  }

  struct Context {
    var projectDir: URL
    var castURL: URL
    var title: String
    var frontMatter: ProjectFrontMatter
    var roster: [CastMember]
    var charactersDir: String
  }

  // MARK: - Entry

  @discardableResult
  func run() async throws -> Outcome {
    let context = try loadContext()
    if let pick {
      try await runPick(pick, context: context)
      return Outcome()
    }
    return try await runDesign(context: context)
  }

  private func loadContext() throws -> Context {
    let projectDir = projectURL.deletingLastPathComponent()
    let castURL = try CastFile.resolve(named: castName, in: projectDir)
    guard FileManager.default.fileExists(atPath: castURL.path) else {
      throw VoicesDesignError.noCharacters("cast file not found: \(castURL.path)")
    }
    let (frontMatter, _) = try ProjectMarkdownParser().parse(fileURL: projectURL)
    let document = try CastMarkdownParser().parse(fileURL: castURL)
    let charactersDir = try PersonajeSettings.read(fileURL: projectURL).resolvedCharactersDir
    return Context(
      projectDir: projectDir, castURL: castURL, title: frontMatter.title,
      frontMatter: frontMatter, roster: document.cast, charactersDir: charactersDir)
  }

  // MARK: - Selection (EL-4.2)

  static func provider(of member: CastMember) -> String? {
    ElevenLabsVoices.provider(of: member)
  }

  private func select(from roster: [CastMember]) throws -> [CastMember] {
    var selected: [CastMember]
    if !characters.isEmpty {
      selected = []
      for name in characters {
        guard
          let member = roster.first(where: {
            $0.character.localizedCaseInsensitiveCompare(name) == .orderedSame
          })
        else {
          throw VoicesDesignError.unknownCharacter(name, available: roster.map(\.character))
        }
        if !selected.contains(where: { $0.character == member.character }) {
          selected.append(member)
        }
      }
    } else if all {
      selected = roster.filter {
        !($0.voicePrompt?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
      }
    } else {
      selected = roster.filter { Self.provider(of: $0) == ElevenLabsProviderID.value }
    }
    if !roles.isEmpty {
      let wanted = Set(roles.map { $0.trimmingCharacters(in: .whitespaces).lowercased() })
      selected = selected.filter { member in
        member.role.map { wanted.contains($0.rawValue) } ?? false
      }
    }
    guard !selected.isEmpty else {
      throw VoicesDesignError.noCharacters(
        characters.isEmpty
          ? (all
            ? "no cast member has a voicePrompt"
            : "no cast member has `provider: elevenlabs`")
            + (roles.isEmpty ? "" : " with role \(roles.joined(separator: ","))")
            + (all
              ? ""
              : "; name the characters to design, or pass --all to design every cast member that has a voicePrompt")
          : "none of the named characters match the --role filter")
    }
    return selected
  }

  // MARK: - Sample text (EL-4.3)

  /// The character's first dialogue line of 100-1,000 characters from the episodes, else
  /// `--sample-text`. Never invented.
  func sampleText(for member: CastMember, context: Context) throws -> String {
    let range = ElevenLabsSampleText.range
    for file in SourceMaterialLocator.episodeFiles(
      projectDirectory: context.projectDir, frontMatter: context.frontMatter)
    {
      guard let text = try? String(contentsOf: file, encoding: .utf8) else { continue }
      let evidence = DialogueExtractor.evidence(for: member.character, in: text)
      if let line = evidence.dialogue.first(where: { range.contains($0.count) }) { return line }
    }
    if let override = sampleTextOverride {
      guard range.contains(override.count) else {
        throw VoicesDesignError.invalidSampleText(
          character: member.character, count: override.count)
      }
      return override
    }
    throw VoicesDesignError.noSampleText(character: member.character)
  }

  // MARK: - Design (step 1)

  private func runDesign(context: Context) async throws -> Outcome {
    guard let candidatesDir else { throw VoicesDesignError.candidatesDirRequired }
    let selected = try select(from: context.roster)

    // Resolve every prompt and sample before spending anything.
    struct Job {
      var member: CastMember
      var prompt: String
      var sample: String
    }
    var jobs: [Job] = []
    var outcome = Outcome()
    for member in selected {
      guard let prompt = member.voicePrompt?.trimmingCharacters(in: .whitespacesAndNewlines),
        !prompt.isEmpty
      else {
        outcome.failures.append(.missingVoicePrompt(character: member.character))
        continue
      }
      do {
        jobs.append(
          Job(member: member, prompt: prompt, sample: try sampleText(for: member, context: context))
        )
      } catch let error as VoicesDesignError {
        outcome.failures.append(error)
      }
    }

    // EL-4.2: refuse when designs exceed free slots.
    let slots = try await backend.slots()
    do {
      try slots.require(jobs.count)
    } catch ElevenLabsVoiceError.slotShortfall(let needed, let free, let limit, let used) {
      throw VoicesDesignError.slotShortfall(
        needed: needed, free: free, limit: limit, used: used,
        characters: jobs.map(\.member.character))
    }

    // EL-4.6: cost before the calls.
    let cost = jobs.reduce(0) { $0 + backend.estimateDesignCost(characters: $1.sample.count) }
    let remaining = await backend.remainingCredits()
    log(
      "Designing \(jobs.count) voice(s) with \(designModel): estimated \(cost) credits"
        + (remaining.map { " (\($0) remaining)" } ?? "")
        + "; \(slots.free) of \(slots.limit) voice slots free. Previews do not use a slot.")

    let dir = URL(fileURLWithPath: candidatesDir, isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    var index =
      try VoiceCandidateIndex.load(from: dir)
      ?? VoiceCandidateIndex(project: context.title, candidates: [])
    index.project = context.title

    for job in jobs {
      let character = job.member.character
      let designer = backend.designer(
        voiceName: Self.voiceName(project: context.title, character: character),
        designModel: designModel)
      let candidates: [ElevenLabsVoiceCandidate]
      do {
        candidates = try await ElevenLabsVoiceService.design(
          using: designer, prompt: job.prompt, sampleText: job.sample, designModel: designModel)
      } catch {
        let failure = VoicesDesignError.designRejected(
          character: character, reason: Self.describe(error))
        log("  ✗ \(failure.localizedDescription)")
        outcome.failures.append(failure)
        continue
      }
      for entry in try index.record(candidates, for: character, in: dir) {
        log("  \(character): \(entry.generatedVoiceId)  \(entry.previewFile)")
      }
      outcome.designed.append(character)
    }
    try index.write(to: dir)
    log(
      "Wrote \(index.candidates.count) candidate(s) and \(VoiceCandidateIndex.fileName) to \(dir.path)"
    )
    log(
      "Listen, then: echada voices design --candidates-dir \(candidatesDir) --pick <generated_voice_id>"
    )
    return outcome
  }

  // MARK: - Pick (step 2, EL-4.4/4.5)

  private func runPick(_ id: String, context: Context) async throws {
    guard let candidatesDir else { throw VoicesDesignError.pickNeedsCandidatesDir }
    let dir = URL(fileURLWithPath: candidatesDir, isDirectory: true)
    guard let index = try VoiceCandidateIndex.load(from: dir) else {
      throw VoicesDesignError.pickNotFound(id: id, dir: candidatesDir)
    }
    let entry: VoiceCandidateIndex.Entry
    do {
      entry = try index.entry(generatedVoiceId: id, characters: characters)
    } catch ElevenLabsVoiceError.ambiguousCandidate(_, let names) {
      throw VoicesDesignError.pickAmbiguousCharacter(id: id, characters: names)
    } catch ElevenLabsVoiceError.candidateNotFound {
      throw VoicesDesignError.pickNotFound(id: id, dir: candidatesDir)
    }
    guard let member = context.roster.first(where: { $0.character == entry.character }) else {
      throw VoicesDesignError.unknownCharacter(
        entry.character, available: context.roster.map(\.character))
    }
    let character = member.character

    // The free-slot check comes before anything is read or saved.
    let slots = try await backend.slots()
    guard slots.free >= 1 else { throw VoicesDesignError.pickNeedsFreeSlot(character: character) }

    let stored: ElevenLabsVoiceCandidate
    do {
      stored = try index.candidate(for: entry, in: dir)
    } catch ElevenLabsVoiceError.previewMissing(let path) {
      throw VoicesDesignError.previewMissing(path: path)
    }
    let candidate = try backend.candidate(
      generatedVoiceId: stored.generatedVoiceId, previewWAV: stored.previewWAV,
      designModel: stored.designModel, sampleText: stored.sampleText,
      description: stored.promptSent)

    // Open the character's existing .vox so the qwen3-tts entries survive; create one if none.
    let location = try ElevenLabsVoices.voxLocation(
      for: member, castDirectory: context.castURL.deletingLastPathComponent(),
      charactersDir: context.charactersDir)
    let voiceName = Self.voiceName(project: context.title, character: character)
    let designer = backend.designer(voiceName: voiceName, designModel: entry.designModel)
    let result = try await ElevenLabsVoiceService.save(
      candidate, using: designer, member: member, location: location, voiceName: voiceName,
      description: entry.promptSent)

    // CAST.md: parse → mutate one member → write.
    let castParser = CastMarkdownParser()
    var document = try castParser.parse(fileURL: context.castURL)
    guard let at = document.cast.firstIndex(where: { $0.character == character }) else {
      throw VoicesDesignError.unknownCharacter(character, available: document.cast.map(\.character))
    }
    document.cast[at] = result.updating(document.cast[at], switchProvider: switchProvider)
    try castParser.write(document: document, to: context.castURL)
    log(
      "\(character): saved \(voiceName) (\(result.voiceId ?? "?")) → \(location.relativePath)")

    // EL-4.5: the previous voice goes only after the new one is saved.
    if let oldVoiceId = result.replacedVoiceId {
      do {
        try await designer.delete(
          .catalog(pluginId: ElevenLabsProviderID.value, voiceId: oldVoiceId))
        log("\(character): deleted previous voice \(oldVoiceId)")
      } catch {
        throw VoicesDesignError.oldVoiceNotDeleted(
          character: character, voiceId: oldVoiceId, reason: Self.describe(error))
      }
    }
  }

  // MARK: - Helpers

  static func voiceName(project: String, character: String) -> String {
    ElevenLabsVoices.voiceName(project: project, character: character)
  }

  static func describe(_ error: Error) -> String {
    (error as? LocalizedError)?.errorDescription ?? String(describing: error)
  }
}

enum ElevenLabsProviderID {
  static let value = ElevenLabsVoices.providerID
}

enum ElevenLabsSampleText {
  /// ElevenLabs requires the preview line to be 100-1,000 characters.
  static let range = ElevenLabsVoices.sampleTextLengthRange
}
