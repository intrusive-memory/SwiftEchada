import EchadaVoice
import Foundation
import SwiftReparto
import Testing

/// `VoiceLocation.resolve(requested:...)`: a caller-chosen `.vox` path, used by
/// `VoiceBuilder.lock(_:for:voxPath:)` to lock a replacement voice beside the
/// production one. Offline.
@Suite("Voice location — caller-chosen .vox path (offline)")
struct RequestedVoxPathTests {

  private func makeCastDirectory() throws -> URL {
    let dir = FileManager.default.temporaryDirectory
      .appendingPathComponent("requested-vox-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
  }

  /// A member whose manifest would otherwise force `voice/SHANE.vox`.
  private var manifestMember: CastMember {
    var member = CastMember(character: "SHANE")
    member.manifest = "characters/SHANE.dossier/manifest.json"
    member.voices = ["voxalta": ["characters/SHANE.dossier/voice/SHANE.vox"]]
    return member
  }

  @Test("A requested path outranks the manifest and the existing pointer")
  func requestedPathWins() throws {
    let dir = try makeCastDirectory()
    defer { try? FileManager.default.removeItem(at: dir) }
    let wanted = "characters/SHANE.dossier/voice/SHANE-2026-12-01.vox"

    let location = try VoiceLocation.resolve(
      requested: wanted, for: manifestMember, castDirectory: dir)
    #expect(location.rule == .requested)
    #expect(location.relativePath == wanted)
    #expect(location.url == dir.standardizedFileURL.appending(path: wanted).standardizedFileURL)
  }

  @Test("VoiceBuilder.location(for:voxPath:) uses the path when given, EC-23 when nil")
  func builderLocation() throws {
    let dir = try makeCastDirectory()
    defer { try? FileManager.default.removeItem(at: dir) }
    let builder = VoiceBuilder(castDirectory: dir, allowsDownload: false)

    let requested = try builder.location(for: manifestMember, voxPath: "voices/SHANE-new.vox")
    #expect(requested.rule == .requested)
    #expect(requested.relativePath == "voices/SHANE-new.vox")

    let ec23 = try builder.location(for: manifestMember, voxPath: nil)
    #expect(ec23 == (try builder.location(for: manifestMember)))
    #expect(ec23.rule == .manifest)
  }

  @Test("An absolute path inside the CAST.md directory is made relative")
  func absoluteInsideIsRelativized() throws {
    let dir = try makeCastDirectory()
    defer { try? FileManager.default.removeItem(at: dir) }
    let absolute = dir.appending(path: "voices/SHANE-new.vox").path

    let location = try VoiceLocation.resolve(
      requested: absolute, for: manifestMember, castDirectory: dir)
    #expect(location.relativePath == "voices/SHANE-new.vox")
  }

  @Test(
    "A path leaving the CAST.md directory is refused",
    arguments: ["../SHANE.vox", "voices/../../SHANE.vox", "/tmp/SHANE.vox"])
  func outsideIsRefused(_ path: String) throws {
    let dir = try makeCastDirectory()
    defer { try? FileManager.default.removeItem(at: dir) }
    #expect(throws: VoiceLocationError.outsideCastDirectory(character: "SHANE", path: path)) {
      _ = try VoiceLocation.resolve(requested: path, for: manifestMember, castDirectory: dir)
    }
  }

  @Test(
    "A path that isn't a .vox file is refused",
    arguments: ["", "  ", "voices/SHANE.m4a", "voices/", "voices/.vox"])
  func nonVoxIsRefused(_ path: String) throws {
    let dir = try makeCastDirectory()
    defer { try? FileManager.default.removeItem(at: dir) }
    #expect(throws: VoiceLocationError.invalidRequestedPath(character: "SHANE", path: path)) {
      _ = try VoiceLocation.resolve(requested: path, for: manifestMember, castDirectory: dir)
    }
  }

  @Test("A folder that differs only by case is refused")
  func caseCollisionIsRefused() throws {
    let dir = try makeCastDirectory()
    defer { try? FileManager.default.removeItem(at: dir) }
    try FileManager.default.createDirectory(
      at: dir.appending(path: "Voices"), withIntermediateDirectories: true)
    #expect(
      throws: VoiceLocationError.caseCollision(
        character: "SHANE", existing: "Voices", wanted: "voices")
    ) {
      _ = try VoiceLocation.resolve(
        requested: "voices/SHANE.vox", for: manifestMember, castDirectory: dir)
    }
  }
}
