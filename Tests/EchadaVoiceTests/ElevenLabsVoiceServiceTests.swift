import EchadaVoice
import Foundation
import SwiftReparto
import Testing

/// Answers ElevenLabs requests from a handler and records every request. No
/// network: the service's session registers only this protocol.
final class ElevenLabsStub: URLProtocol, @unchecked Sendable {
  struct Recorded: Sendable {
    var method: String
    var path: String
    var query: String?
    var body: Data
    var json: [String: Any]? {
      (try? JSONSerialization.jsonObject(with: body)) as? [String: Any]
    }
  }

  typealias Handler = @Sendable (Recorded) -> (status: Int, body: Data)

  nonisolated(unsafe) private static var handler: Handler = { _ in (500, Data()) }
  nonisolated(unsafe) private static var recorded: [Recorded] = []
  private static let lock = NSLock()

  static func reset(_ handler: @escaping Handler) {
    lock.withLock {
      self.handler = handler
      recorded = []
    }
  }

  static var requests: [Recorded] { lock.withLock { recorded } }

  static func session() -> URLSession {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [ElevenLabsStub.self]
    return URLSession(configuration: configuration)
  }

  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

  override func startLoading() {
    var body = request.httpBody ?? Data()
    if body.isEmpty, let stream = request.httpBodyStream {
      stream.open()
      var buffer = [UInt8](repeating: 0, count: 4096)
      while stream.hasBytesAvailable {
        let n = stream.read(&buffer, maxLength: buffer.count)
        if n <= 0 { break }
        body.append(buffer, count: n)
      }
      stream.close()
    }
    let url = request.url!
    let entry = Recorded(
      method: request.httpMethod ?? "GET", path: url.path, query: url.query, body: body)
    let handler = Self.lock.withLock {
      Self.recorded.append(entry)
      return Self.handler
    }
    let (status, data) = handler(entry)
    let response = HTTPURLResponse(
      url: url, statusCode: status, httpVersion: "HTTP/1.1",
      headerFields: ["Content-Type": "application/json"])!
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: data)
    client?.urlProtocolDidFinishLoading(self)
  }

  override func stopLoading() {}
}

@Suite("EchadaVoice — ElevenLabs workflow, stubbed HTTP", .serialized)
struct ElevenLabsVoiceServiceTests {

  static let key = "test-key-not-real"
  static let sampleText =
    "The server room hummed with the patient sound of a thousand small decisions being made "
    + "somewhere far below the floor, and nobody noticed."

  static func json(_ object: Any) -> Data {
    try! JSONSerialization.data(withJSONObject: object)
  }

  static func subscription(limit: Int, used: Int) -> Data {
    json([
      "character_count": 1_000, "character_limit": 10_000, "voice_limit": limit,
      "voice_slots_used": used,
    ])
  }

  /// 16-bit mono PCM at 24 kHz.
  static func pcm(frames: Int = 2_400) -> Data {
    Data(repeating: 0, count: frames * 2)
  }

  /// A 16-bit mono WAV at 24 kHz.
  static func wav(frames: Int = 2_400) -> Data {
    let pcm = pcm(frames: frames)
    var header = Data()
    func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { header.append(contentsOf: $0) } }
    func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { header.append(contentsOf: $0) } }
    header.append(contentsOf: Array("RIFF".utf8))
    u32(UInt32(36 + pcm.count))
    header.append(contentsOf: Array("WAVEfmt ".utf8))
    u32(16)
    u16(1)
    u16(1)
    u32(24_000)
    u32(48_000)
    u16(2)
    u16(16)
    header.append(contentsOf: Array("data".utf8))
    u32(UInt32(pcm.count))
    return header + pcm
  }

  /// Routes by method and path; anything unexpected is a 500 the test sees.
  static func routes(limit: Int = 10, used: Int = 0) -> ElevenLabsStub.Handler {
    { request in
      switch (request.method, request.path) {
      case ("GET", "/v1/user/subscription"):
        return (200, subscription(limit: limit, used: used))
      case ("POST", "/v1/text-to-voice/design"):
        let previews = ["gen_a", "gen_b", "gen_c"].map {
          [
            "audio_base_64": pcm().base64EncodedString(), "generated_voice_id": $0,
            "media_type": "audio/pcm", "duration_secs": 0.1, "language": "en",
          ] as [String: Any]
        }
        return (200, json(["previews": previews, "text": sampleText]))
      case ("POST", "/v1/text-to-voice"):
        return (200, json(["voice_id": "voice_new", "name": "Show — HERO"]))
      case ("GET", "/v1/voices/missing"):
        return (404, json(["detail": ["status": "voice_not_found", "message": "not found"]]))
      case ("GET", let path) where path.hasPrefix("/v1/voices/"):
        return (200, json(["voice_id": String(path.dropFirst(11)), "name": "Rachel"]))
      case ("DELETE", _):
        return (200, json([:]))
      case ("POST", let path) where path.hasPrefix("/v1/text-to-speech/"):
        return (200, pcm())
      default:
        return (500, json(["detail": "unexpected \(request.method) \(request.path)"]))
      }
    }
  }

  static func service() async throws -> ElevenLabsVoiceService {
    try await ElevenLabsVoiceService(apiKey: key, session: ElevenLabsStub.session())
  }

  static func tempDir() throws -> URL {
    let dir = FileManager.default.temporaryDirectory
      .appendingPathComponent("echada-el-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
  }

  static var hero: CastMember {
    var member = CastMember(character: "HERO")
    member.voicePrompt = "Younger adult voice, natural and slightly uncertain."
    return member
  }

  // MARK: - Estimate and account

  @Test("Design credits are the sample text's characters at the default model's rate")
  func designEstimate() {
    let other = String(repeating: "a", count: 150)
    #expect(
      ElevenLabsVoices.estimateDesignCredits(sampleText: Self.sampleText) == Self.sampleText.count)
    #expect(
      ElevenLabsVoices.estimateDesignCredits(sampleTexts: [Self.sampleText, other])
        == Self.sampleText.count + 150)
  }

  @Test("A sample's credits are estimated without calling the API")
  func sampleEstimateIsOffline() async throws {
    ElevenLabsStub.reset(Self.routes())
    let service = try await Self.service()
    let request = ElevenLabsSampleRequest(text: "Hello there, friend.", voiceId: "voice_x")
    #expect(service.estimateCredits(request) == "Hello there, friend.".count)
    #expect(ElevenLabsStub.requests.isEmpty)
  }

  @Test("Account status reads credits and slots from one subscription call")
  func accountStatus() async throws {
    ElevenLabsStub.reset(Self.routes(limit: 30, used: 28))
    let status = try await Self.service().accountStatus()
    #expect(status.creditsRemaining == 9_000)
    #expect(status.slots == ElevenLabsVoiceSlots(limit: 30, used: 28))
    #expect(status.slots.free == 2)
    #expect(ElevenLabsStub.requests.map(\.path) == ["/v1/user/subscription"])
  }

  @Test("A round that needs more slots than are free is refused")
  func slotShortfall() throws {
    let slots = ElevenLabsVoiceSlots(limit: 10, used: 9)
    #expect(throws: Never.self) { try slots.require(1) }
    #expect(throws: ElevenLabsVoiceError.slotShortfall(needed: 2, free: 1, limit: 10, used: 9)) {
      try slots.require(2)
    }
  }

  // MARK: - Design

  @Test("Design sends the prompt and sample text and returns each preview as a candidate")
  func design() async throws {
    ElevenLabsStub.reset(Self.routes())
    let candidates = try await Self.service().design(
      prompt: Self.hero.voicePrompt!, sampleText: Self.sampleText)
    #expect(candidates.map(\.generatedVoiceId) == ["gen_a", "gen_b", "gen_c"])
    #expect(candidates.allSatisfy { $0.previewWAV.starts(with: Array("RIFF".utf8)) })
    #expect(candidates.allSatisfy { $0.designModel == ElevenLabsVoices.defaultDesignModel })
    #expect(candidates.allSatisfy { $0.sampleText == Self.sampleText })

    let call = try #require(ElevenLabsStub.requests.last)
    #expect(call.method == "POST" && call.path == "/v1/text-to-voice/design")
    #expect(call.json?["voice_description"] as? String == Self.hero.voicePrompt)
    #expect(call.json?["text"] as? String == Self.sampleText)
    #expect(call.json?["model_id"] as? String == ElevenLabsVoices.defaultDesignModel)
  }

  @Test("Sample text outside 100-1,000 characters is refused before any call")
  func designRefusesShortText() async throws {
    ElevenLabsStub.reset(Self.routes())
    await #expect(throws: ElevenLabsVoiceError.invalidSampleText(count: 5)) {
      try await Self.service().design(prompt: "A voice.", sampleText: "Short")
    }
    #expect(ElevenLabsStub.requests.isEmpty)
  }

  // MARK: - Candidate index

  @Test("The index records previews on disk, round-trips, and finds a pick")
  func candidateIndex() throws {
    let dir = try Self.tempDir()
    defer { try? FileManager.default.removeItem(at: dir) }
    func candidate(_ id: String) -> ElevenLabsVoiceCandidate {
      ElevenLabsVoiceCandidate(
        generatedVoiceId: id, previewWAV: Data(id.utf8), promptSent: "p",
        designModel: ElevenLabsVoices.defaultDesignModel, sampleText: Self.sampleText)
    }
    var index = ElevenLabsCandidateIndex(project: "Show")
    let entries = try index.record([candidate("gen/1"), candidate("gen_2")], for: "HERO", in: dir)
    #expect(entries.map(\.previewFile) == ["HERO-1-gen_1.wav", "HERO-2-gen_2.wav"])
    try index.record([candidate("gen_9")], for: "VILLAIN", in: dir)
    try index.write(to: dir)

    let loaded = try #require(try ElevenLabsCandidateIndex.load(from: dir))
    #expect(loaded == index)
    #expect(loaded.entries(for: "HERO").count == 2)

    let entry = try loaded.entry(generatedVoiceId: "gen_2")
    #expect(entry.character == "HERO")
    #expect(try loaded.candidate(for: entry, in: dir) == candidate("gen_2"))
    #expect(throws: ElevenLabsVoiceError.candidateNotFound(id: "gen_2")) {
      try loaded.entry(generatedVoiceId: "gen_2", characters: ["villain"])
    }

    // A new round for HERO replaces HERO's entries only.
    try index.record([candidate("gen_3")], for: "HERO", in: dir)
    #expect(index.entries(for: "HERO").map(\.generatedVoiceId) == ["gen_3"])
    #expect(index.entries(for: "VILLAIN").count == 1)

    index.candidates.append(index.entries(for: "VILLAIN")[0])
    index.candidates[index.candidates.count - 1].character = "HERO"
    #expect(
      throws: ElevenLabsVoiceError.ambiguousCandidate(id: "gen_9", characters: ["VILLAIN", "HERO"])
    ) {
      try index.entry(generatedVoiceId: "gen_9")
    }
  }

  // MARK: - Pick

  @Test("A pick with no free slot is refused before any design or save call")
  func pickNeedsFreeSlot() async throws {
    ElevenLabsStub.reset(Self.routes(limit: 10, used: 10))
    let dir = try Self.tempDir()
    defer { try? FileManager.default.removeItem(at: dir) }
    let candidate = ElevenLabsVoiceCandidate(
      generatedVoiceId: "gen_a", previewWAV: Self.wav(), promptSent: "p",
      designModel: ElevenLabsVoices.defaultDesignModel, sampleText: Self.sampleText)

    await #expect(throws: ElevenLabsVoiceError.noFreeSlot(character: "HERO")) {
      try await Self.service().pick(
        candidate, for: Self.hero, castDirectory: dir, voiceName: "Show — HERO")
    }
    #expect(ElevenLabsStub.requests.map(\.path) == ["/v1/user/subscription"])
    #expect(
      !FileManager.default.fileExists(
        atPath: dir.appending(path: "characters/HERO.dossier/voice/HERO.vox").path))
  }

  @Test("A pick saves the voice into the .vox and returns the member with voices.elevenlabs")
  func pick() async throws {
    ElevenLabsStub.reset(Self.routes(limit: 10, used: 3))
    let dir = try Self.tempDir()
    defer { try? FileManager.default.removeItem(at: dir) }
    let candidate = ElevenLabsVoiceCandidate(
      generatedVoiceId: "gen_a", previewWAV: Self.wav(), promptSent: "p",
      designModel: ElevenLabsVoices.defaultDesignModel, sampleText: Self.sampleText)

    let result = try await Self.service().pick(
      candidate, for: Self.hero, castDirectory: dir, voiceName: "Show — HERO")
    #expect(result.voiceId == "voice_new")
    #expect(result.replacedVoiceId == nil)
    #expect(result.location.relativePath == "characters/HERO.dossier/voice/HERO.vox")
    #expect(FileManager.default.fileExists(atPath: result.location.url.path))

    let save = try #require(ElevenLabsStub.requests.first { $0.path == "/v1/text-to-voice" })
    #expect(save.json?["generated_voice_id"] as? String == "gen_a")
    #expect(save.json?["voice_name"] as? String == "Show — HERO")
    #expect(!ElevenLabsStub.requests.contains { $0.path == "/v1/text-to-voice/design" })

    let updated = result.updating(Self.hero)
    #expect(updated.voices["elevenlabs"] == ["characters/HERO.dossier/voice/HERO.vox"])
    #expect(ElevenLabsVoices.provider(of: updated) == nil)
    let switched = result.updating(Self.hero, switchProvider: true)
    #expect(ElevenLabsVoices.provider(of: switched) == "elevenlabs")

    // The .vox now resolves to the saved voice, with its design preview.
    let voice = try ElevenLabsVoice.resolve(for: updated, castDirectory: dir)
    #expect(voice.voiceId == "voice_new")
    #expect(try voice.designPreview(character: "HERO").sampleText == Self.sampleText)
  }

  // MARK: - Pick into a caller-chosen .vox

  static var candidateA: ElevenLabsVoiceCandidate {
    ElevenLabsVoiceCandidate(
      generatedVoiceId: "gen_a", previewWAV: wav(), promptSent: "p",
      designModel: ElevenLabsVoices.defaultDesignModel, sampleText: sampleText)
  }

  static let productionPath = "characters/HERO.dossier/voice/HERO.vox"
  static let workingPath = "characters/HERO.dossier/voice/HERO-elevenlabs.vox"

  /// A lead whose production `.vox` exists (opaque bytes: nothing may open it).
  static func lead(in dir: URL) throws -> (member: CastMember, production: Data) {
    var member = hero
    member.voices["voxalta"] = [productionPath]
    let url = dir.appending(path: productionPath)
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let bytes = Data("production voxalta voice".utf8)
    try bytes.write(to: url)
    return (member, bytes)
  }

  static func files(in dir: URL) -> Set<String> {
    let root = dir.standardizedFileURL.path + "/"
    let paths = FileManager.default.enumerator(atPath: dir.path)?.allObjects as? [String] ?? []
    return Set(
      paths.filter { path in
        var isDir: ObjCBool = false
        FileManager.default.fileExists(atPath: root + path, isDirectory: &isDir)
        return !isDir.boolValue
      })
  }

  @Test(
    "A voxPath outside the CAST.md directory or not ending in .vox is refused before any request",
    arguments: ["../elsewhere/HERO.vox", "/tmp/HERO.vox", "characters/HERO.wav", "  "])
  func pickRefusesBadVoxPath(_ voxPath: String) async throws {
    ElevenLabsStub.reset(Self.routes())
    let dir = try Self.tempDir()
    defer { try? FileManager.default.removeItem(at: dir) }
    let (member, _) = try Self.lead(in: dir)
    let before = Self.files(in: dir)

    await #expect(throws: VoiceLocationError.self) {
      try await Self.service().pick(
        Self.candidateA, for: member, castDirectory: dir, voxPath: voxPath,
        voiceName: "Show — HERO")
    }
    #expect(ElevenLabsStub.requests.isEmpty)
    #expect(Self.files(in: dir) == before)
  }

  @Test("A voxPath pick writes only that .vox and leaves the production .vox's bytes alone")
  func pickWritesOnlyVoxPath() async throws {
    ElevenLabsStub.reset(Self.routes(limit: 10, used: 3))
    let dir = try Self.tempDir()
    defer { try? FileManager.default.removeItem(at: dir) }
    let (member, production) = try Self.lead(in: dir)
    let before = Self.files(in: dir)

    let result = try await Self.service().pick(
      Self.candidateA, for: member, castDirectory: dir, voxPath: Self.workingPath,
      voiceName: "Show — HERO")
    #expect(result.location.relativePath == Self.workingPath)
    #expect(result.location.rule == .requested)
    #expect(result.voiceId == "voice_new")
    #expect(result.backupURL == nil)
    #expect(result.replacedVoiceId == nil)

    #expect(Self.files(in: dir) == before.union([Self.workingPath]))
    #expect(try Data(contentsOf: dir.appending(path: Self.productionPath)) == production)

    let updated = result.updating(member)
    #expect(updated.voices["elevenlabs"] == [Self.workingPath])
    #expect(updated.voices["voxalta"] == [Self.productionPath])
    let voice = try ElevenLabsVoice.resolve(for: updated, castDirectory: dir)
    #expect(voice.voiceId == "voice_new")
  }

  @Test("A file already at voxPath becomes <voxPath>.bak, replacing an older .bak")
  func pickBacksUpExistingFile() async throws {
    ElevenLabsStub.reset(Self.routes(limit: 10, used: 3))
    let dir = try Self.tempDir()
    defer { try? FileManager.default.removeItem(at: dir) }
    let (member, production) = try Self.lead(in: dir)
    let working = dir.appending(path: Self.workingPath)
    let backup = dir.appending(path: Self.workingPath + ".bak")
    let previous = Data("previous elevenlabs pick".utf8)
    try previous.write(to: working)
    try Data("an older backup".utf8).write(to: backup)

    let result = try await Self.service().pick(
      Self.candidateA, for: member, castDirectory: dir, voxPath: Self.workingPath,
      voiceName: "Show — HERO")
    #expect(result.backupURL?.standardizedFileURL == backup.standardizedFileURL)
    #expect(
      ElevenLabsPickResult.backupURL(for: working).lastPathComponent == "HERO-elevenlabs.vox.bak")
    #expect(try Data(contentsOf: backup) == previous)
    #expect(try Data(contentsOf: working) != previous)
    #expect(try Data(contentsOf: dir.appending(path: Self.productionPath)) == production)
    #expect(
      Self.files(in: dir) == [Self.productionPath, Self.workingPath, Self.workingPath + ".bak"])
    #expect(
      try ElevenLabsVoice.resolve(for: result.updating(member), castDirectory: dir).voiceId
        == "voice_new")
  }

  @Test("A failed save leaves the file at voxPath untouched and makes no .bak")
  func failedPickKeepsExistingFile() async throws {
    let ok = Self.routes(limit: 10, used: 3)
    ElevenLabsStub.reset { request in
      request.method == "POST" && request.path == "/v1/text-to-voice"
        ? (400, Self.json(["detail": "bad request"])) : ok(request)
    }
    let dir = try Self.tempDir()
    defer { try? FileManager.default.removeItem(at: dir) }
    let (member, production) = try Self.lead(in: dir)
    let working = dir.appending(path: Self.workingPath)
    let previous = Data("previous elevenlabs pick".utf8)
    try previous.write(to: working)
    let before = Self.files(in: dir)

    await #expect(throws: (any Error).self) {
      try await Self.service().pick(
        Self.candidateA, for: member, castDirectory: dir, voxPath: Self.workingPath,
        voiceName: "Show — HERO")
    }
    #expect(ElevenLabsStub.requests.contains { $0.path == "/v1/text-to-voice" })
    #expect(try Data(contentsOf: working) == previous)
    #expect(try Data(contentsOf: dir.appending(path: Self.productionPath)) == production)
    #expect(Self.files(in: dir) == before)
  }

  @Test("A voxPath pick with no free slot writes nothing")
  func voxPathPickNeedsFreeSlot() async throws {
    ElevenLabsStub.reset(Self.routes(limit: 10, used: 10))
    let dir = try Self.tempDir()
    defer { try? FileManager.default.removeItem(at: dir) }
    let (member, _) = try Self.lead(in: dir)
    let before = Self.files(in: dir)
    await #expect(throws: ElevenLabsVoiceError.noFreeSlot(character: "HERO")) {
      try await Self.service().pick(
        Self.candidateA, for: member, castDirectory: dir, voxPath: Self.workingPath,
        voiceName: "Show — HERO")
    }
    #expect(ElevenLabsStub.requests.map(\.path) == ["/v1/user/subscription"])
    #expect(Self.files(in: dir) == before)
  }

  // MARK: - Premade voices

  @Test("A premade voice id is validated, and a 404 is voiceNotFound")
  func validateVoice() async throws {
    ElevenLabsStub.reset(Self.routes())
    let service = try await Self.service()
    try await service.validateVoice(id: "elevenlabs://rachel")
    #expect(ElevenLabsStub.requests.last?.path == "/v1/voices/rachel")
    await #expect(throws: ElevenLabsVoiceError.voiceNotFound(id: "missing")) {
      try await service.validateVoice(id: "missing")
    }
    let assigned = ElevenLabsVoices.assigning("rachel", to: Self.hero)
    #expect(assigned.voices["elevenlabs"] == ["rachel"])
    #expect(
      try ElevenLabsVoice.resolve(for: assigned, castDirectory: URL(fileURLWithPath: "/"))
        == ElevenLabsVoice(voiceId: "rachel"))
  }

  // MARK: - Samples

  @Test("A variant's instruction is the variant name, except neutral")
  func sampleRequestInstruct() {
    let voice = ElevenLabsVoice(voiceId: "voice_x")
    var member = Self.hero
    member.language = " ES "
    let neutral = ElevenLabsSampleRequest(
      variant: "neutral", text: "Hola.", voice: voice, member: member)
    #expect(neutral.instruct == nil)
    #expect(neutral.languageCode == "es")
    #expect(neutral.model == "eleven_v4")
    let angry = ElevenLabsSampleRequest(
      variant: "angry", text: "Hola.", voice: voice, member: member)
    #expect(angry.instruct == "angry")
  }

  @Test("A hosted sample posts the text to the voice's TTS endpoint and writes an .m4a")
  func renderSample() async throws {
    ElevenLabsStub.reset(Self.routes())
    let dir = try Self.tempDir()
    defer { try? FileManager.default.removeItem(at: dir) }
    let location = try ElevenLabsSampleRequest.sampleLocation(
      for: Self.hero, variant: "neutral", castDirectory: dir)
    #expect(location.relativePath == "characters/HERO.dossier/voice/sample-neutral-elevenlabs.m4a")

    let request = ElevenLabsSampleRequest(
      text: "A short neutral line to hear the voice.", voiceId: "voice_x", languageCode: "en")
    let credits = try await Self.service().renderSample(request, to: location.url)
    #expect(credits == request.text.count)
    #expect(FileManager.default.fileExists(atPath: location.url.path))

    let tts = try #require(
      ElevenLabsStub.requests.first { $0.path.hasPrefix("/v1/text-to-speech/") })
    #expect(tts.method == "POST")
    #expect(tts.path == "/v1/text-to-speech/voice_x")
    #expect(tts.query?.contains("output_format=pcm_24000") == true)
    #expect(tts.json?["text"] as? String == request.text)
    #expect(tts.json?["model_id"] as? String == "eleven_v4")
    #expect(tts.json?["language_code"] as? String == "en")
  }
}
