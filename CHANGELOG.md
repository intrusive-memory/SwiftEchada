---
type: doc
---

# Changelog

All notable changes to SwiftEchada will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]


## [3.6.0] - 2026-12-03

### Added

- `ElevenLabsVoiceService.pick(_:for:castDirectory:voxPath:voiceName:)`: saves the
  picked ElevenLabs voice into a `.vox` the caller names (relative to the CAST.md
  directory) instead of the member's existing `voices.elevenlabs` file or the EC-23
  location, which for a lead is the production VoxAlta `.vox`. No other `.vox` is
  opened for writing. `voxPath` goes through
  `VoiceLocation.resolve(requested:for:castDirectory:fileManager:)` (ends in `.vox`,
  stays inside the CAST.md directory, no case clash) before any request. The new
  `.vox` holds only the ElevenLabs voice; a file already at `voxPath` is moved to
  `<voxPath>.bak` (an older `.bak` is replaced), and only after ElevenLabs saved the
  voice, so a failed pick leaves it in place and makes no backup.
- `ElevenLabsPickResult.backupURL` (the `.bak` a `voxPath` pick made, else `nil`;
  the memberwise `init` takes it as a trailing `backupURL:` defaulting to `nil`) and
  `ElevenLabsPickResult.backupURL(for:)`.

The existing `pick(_:for:castDirectory:charactersDir:voiceName:)` and the CLI's
`voices design --pick` are unchanged.

## [3.5.0] - 2026-12-03

### Added

- The ElevenLabs voice workflow is public in `EchadaVoice` (UD40), so an app can run
  each step on its own with the API key it keeps (never read from the environment or
  files) and its own `URLSession`:
  - `ElevenLabsVoiceService(apiKey:session:)`: `accountStatus()` (credits left and
    voice slots, one subscription call), `voiceSlots()`, `remainingCredits()`,
    `design(prompt:sampleText:designModel:)` (hosted auditions),
    `pick(_:for:castDirectory:charactersDir:voiceName:)` (refused with
    `ElevenLabsVoiceError.noFreeSlot` before any save call), `deleteVoice(id:)`,
    `validateVoice(id:)`, `estimateCredits(_:)`, `synthesize(_:)` and
    `renderSample(_:to:)`.
  - `ElevenLabsVoices`: `estimateDesignCredits(sampleText:)` /
    `(sampleTexts:)`, `voxLocation(for:castDirectory:charactersDir:)`,
    `assigning(_:to:switchProvider:)`, `normalizeVoiceId(_:)`, `voiceName(project:character:)`,
    `provider(of:)` and the provider, model and sample-text constants.
  - `ElevenLabsVoiceSlots` (`require(_:)`), `ElevenLabsAccountStatus`,
    `ElevenLabsVoiceCandidate`, `ElevenLabsCandidateIndex` (the `index.json` of
    `--candidates-dir`: `record(_:for:in:)`, `entry(generatedVoiceId:characters:)`,
    `candidate(for:in:)`), `ElevenLabsVoice` (`resolve(for:castDirectory:)`,
    `designPreview(character:)`), `ElevenLabsSampleRequest`, `ElevenLabsPickResult`
    (`updating(_:switchProvider:)` sets `voices.elevenlabs`; like
    `VoiceBuildResult.updating(_:)`, the caller writes CAST.md through SwiftReparto)
    and `ElevenLabsVoiceError`.
- `EchadaVoice` now depends on SwiftHablare, SwiftHablareOnce and SwiftOnce (still no
  ArgumentParser).

### Changed

- `echada voices design` (and `--pick`), `echada voices assign` and
  `echada sample --provider elevenlabs` run on the `EchadaVoice` types. Their
  behaviour, messages and `index.json` format are unchanged.

## [3.4.0] - 2026-12-01

### Added

- `VoiceBuilder.lock(_:for:voxPath:models:progress:)`: `voxPath` writes the `.vox` to a
  path the caller chooses (relative to the CAST.md directory) instead of the EC-23
  location. An app can lock a replacement voice beside the production one rather than
  overwriting it, since a member with a `manifest:` always resolves to
  `voice/<NAME>.vox`. The path must end in `.vox`, stay inside the CAST.md directory and
  not clash by case with an existing folder; it's checked before any model loads.
- `VoiceBuilder.renderSample(for:voxPath:...)` reads the `.vox` at `voxPath` and writes
  the sample beside it, so the replacement can be heard before CAST.md points at it.
- `VoiceLocation.resolve(requested:for:castDirectory:fileManager:)`,
  `VoiceBuilder.location(for:voxPath:)`, `VoiceLocation.Rule.requested` and
  `VoiceLocationError.invalidRequestedPath`.

### Changed

- `VoiceLocation.Rule` and `VoiceLocationError` each gained a case. Code that switches
  over either exhaustively needs a new branch (nothing in SwiftEchada or Personaje does).

## [3.3.0] - 2026-11-29

### Added

- `VoiceAudition` is now `Codable` and `Equatable`, and has a public memberwise
  initializer `init(voicePrompt:sampleText:language:wav:)`. An app can save the
  audition it picked and rebuild it after a relaunch to pass to `VoiceBuilder.lock`.
- `VoiceBuilder(castDirectory:charactersDir:allowsDownload:)`: with `allowsDownload: false`,
  no `EchadaVoice` call downloads a model or touches the network, for a sandboxed app. A
  call whose model isn't on disk throws `VoxAltaError.modelNotAvailable` naming the model;
  a model that is on disk loads offline. The default (`true`) keeps today's behaviour, and
  the `echada` CLI keeps downloading.
- `VoiceBuilder.requiredModels(for:)`, `isModelOnDisk(_:in:)` and `missingModels(for:in:)`,
  with `VoiceEngineModel` and `VoiceOperation`, so an app can check which Qwen3-TTS models a
  call needs, and whether they're downloaded, without importing SwiftVoxAlta. `audition`
  loads VoiceDesign 1.7B; `lock` loads the Base model of each size; `buildVoice` loads
  both; `renderSample` loads the Base model of its size, or none for a `neutral` sample
  with no text.

### Changed

- Floors: SwiftVoxAlta 0.16.0 (was 0.15.0), mlx-audio-swift 0.10.1 (was 0.10.0),
  mlx-swift 0.33.0 (was 0.31.3) and mlx-swift-lm 3.33.0 (was 3.31.3), the versions
  mlx-audio-swift 0.10.1 requires. SwiftProyecto 5.5.2 (was 5.4.1) and SwiftReparto 0.4.0
  (was 0.2.1), the versions that already resolved.

### Fixed

- `echada sample` (`neutral`) now reports the text the embedded sample actually speaks
  ([#70](https://github.com/intrusive-memory/SwiftEchada/issues/70)). It used to recompute
  `sampleText` from the current audition pool, so the text was wrong for voices made with
  `--audition-variant`, by echada < 2.0.0, or before any pool edit. echada now records the
  text when it embeds a sample (`echada cast`, `generate vox`, `voice`, and
  `EchadaVoice`'s `VoiceBuilder`), under `extensions.echada.sample_text` in the `.vox`
  manifest, keyed by the SHA-256 of the sample audio. A `.vox` made before this fix has no
  recorded text: `sampleText` is empty (and the plain output says so) rather than a guess.
  Regenerate the voice, or pass `--text`, to get text that matches the audio.

## [3.2.0] - 2026-11-05

### Added

- `echada sample --provider elevenlabs` renders a secondary, ElevenLabs set of dossier
  samples beside the VoxAlta ones. It resolves the member's `voices.elevenlabs` (a designed
  voice's `.vox`, a bare voice id, or `elevenlabs://<id>`), synthesizes the variant/text with
  the ElevenLabs plugin (default model `eleven_v4`, `--elevenlabs-model`; `--instruct`
  becomes an audio tag as in `produciesta generate`) and writes 24 kHz mono
  `voice/sample-<variant>-elevenlabs.m4a`. The credit cost prints before synthesis;
  `--dry-run` prints it and exits without calling the API. A member with no
  `voices.elevenlabs` is a clear error. The default provider stays `voxalta`, unchanged.
- `--from-design-preview` (ElevenLabs only) exports the design preview stored in a designed
  voice's `.vox` as `sample-neutral-elevenlabs.m4a`, with no API call and no credits. An
  error for a stock voice.
- `--json` for the ElevenLabs path returns `path`, `relativePath`, `provider`, `model`,
  `voiceId`, `text`/`sampleText`, `instruct`, `variant`, `voxPath`, `creditsUsed` (0 for a
  design preview) and `creditsEstimated`, for the dossier manifest writer.
- `EchadaVoice`: `VoiceBuilder.writeM4AMono(wav:to:sampleRate:)` and
  `VoiceBuilder.elevenLabsSampleFileName(variant:)`.

## [3.1.1] - 2026-11-05

### Changed

- ElevenLabs voices are now additive. `echada voices design --pick` and `echada voices assign`
  add `voices.elevenlabs` only; they no longer write `provider: elevenlabs` and leave an
  existing `provider:` untouched, so the character can still render in VoxAlta. Pass the new
  `--switch` flag to either to also set `provider: elevenlabs` (the old behaviour).

### Added

- `echada voices design --all` selects every cast member that has a `voicePrompt`. With no
  names and no `provider: elevenlabs` members, the error now says to name characters or pass
  `--all`.

## [3.1.0] - 2026-11-04

### Added

- `echada voices design` (two-step ElevenLabs voice design: previews, then `--pick`) and
  `echada voices assign CHARACTER --provider elevenlabs --voice-id <id>` (validates via
  `GET /v1/voices/{id}`, writes the bare id under `voices.elevenlabs`).
- Gated live test target `SwiftEchadaLiveTests` and `make test-live`.
- New dependencies: SwiftHablare 7.x, SwiftHablareOnce, SwiftOnce.

### Changed

- SwiftVoxAlta floor is now 0.15.0.
- Internal rename `VoiceDesigner` to `QwenVoiceDesigner`.

## [3.0.0] - 2026-10-22

Voices move into the character record (`REQUIREMENTS.md`, EC-23..EC-30), and
echada narrows to voices for Personaje (`REQUIREMENTS-personaje.md`).

### Changed — Breaking

- **`echada generate cast` is removed, and `echada cast` no longer discovers
  cast members** (EC-P11). Build CAST.md from the screenplays with
  `personaje cast-discover` (SwiftPersonaje), or by hand. `echada cast` is now
  bootstrap → `generate prompt` → `generate vox`; an empty roster stops it with
  that advice. Migration off a legacy `cast:` block is unchanged.
- **`CharacterInfo` and `CharacterMerger` are removed** from the `SwiftEchada`
  product (EC-P12). Nothing used them outside their own tests.
- **New voices go into the character record** (EC-23): beside the member's
  `manifest:` (`<bundle>/voice/<NAME>.vox`), else at the path
  `voices.voxalta` already names (regenerated in place), else
  `characters/<NAME>.dossier/voice/<NAME>.vox` (PROJECT.md
  `personaje.charactersDir` overrides `characters`). Existing projects keep
  working: their pointers are respected until `echada migrate voices` moves
  them.
- **File names are the exact canonical character name** (EC-24):
  `THE PRACTITIONER.vox`, not `THE_PRACTITIONER.vox`. A name that isn't
  canonical yet fails that member and points at `reparto canonicalize`.
- Requires **SwiftReparto 0.2.0** (`role`, `manifest`, `canonicalName`).

### Added

- **`echada migrate voices [--apply]`** (EC-26): moves existing `.vox` files
  into the character record. Dry run by default; `--apply` copies and verifies,
  rewrites every pointer in one CAST.md write, and rolls back on any failure.
- **`echada sample <CHARACTER>`** (EC-28): playable
  `voice/sample-<variant>[-<model>].m4a` files for the dossier page, from the
  embedded sample or synthesized with a delivery instruction; `--all-variants`
  reads `voice/samples.yaml`; `--json` for the manifest writer.
- **`EchadaVoice`**, a library product an app can link (Personaje Part B,
  EC-P5..EC-P10): `VoiceBuilder` builds a `.vox` with both model sizes in one
  call, renders auditions to choose from, locks one, and renders samples to
  `.m4a`, with progress and cancellation. No ArgumentParser in its dependency
  closure. It writes files only; CAST.md and `manifest.json` stay with
  SwiftReparto and SwiftDossier.

## [2.1.0] - 2026-10-22

### Changed

- **macOS 27 / iOS 27 minimum** (was 26). Released as a minor version, but
  consumers still building on macOS 26 must stay on 2.0.x
  (`.upToNextMinor(from: "2.0.0")`), because 2.1.0 will not build there. FoundationModels' `LanguageModel`
  protocol, which every off-device model below goes through, needs the 27 SDKs,
  and SwiftPM applies the floor to the whole package, `EchadaCLICore` included.
  CI and releases move to GitHub's `xcode-27` runner image (macOS 27 + Xcode 27),
  which also needs the Metal Toolchain installed for MLX.

### Added

- **`--llm` on `echada generate prompt` and `echada cast`** picks the model that
  writes voice prompts: `on-device` (default, unchanged behavior), `pcc` (Apple
  Private Cloud Compute, no key), or any `account:model` configured through
  [SwiftLlavero](https://github.com/intrusive-memory/SwiftLlavero) —
  `anthropic:claude-sonnet-5-5`, `openai:gpt-5.6`, `gemini`, `ollama:llama3.3`.
  Off-device choices send the characters' dialogue to that provider, and the
  stage says so.
- **`echada auth login|logout|status|check`** (SwiftLlavero's
  `LlaveroAuthCommand`). Credentials live in the Keychain and are shared with
  every other tool that uses SwiftLlavero; environment variables
  (`ANTHROPIC_API_KEY`, `OPENAI_API_KEY`) work too.

### Fixed

- Every stage failed with `--cast resolves outside the project directory` when
  the project lived under `/private` (e.g. `/tmp`) and `CAST.md` did not exist
  yet: `standardizedFileURL` strips `/private` only from paths that exist.

## [2.0.0] - 2026-10-21

### Changed — Breaking

- **`echada verify cast` and `echada prune cast` are removed.** Migration off a
  legacy `PROJECT.md` `cast:` block is now automatic, so the manual gates have
  nothing left to do. Scripts that call them will fail with an unknown-command
  error. The `cast-voices` skill's capability probe looked for the `verify`
  verb and must be updated to match.
- **Older projects are migrated on first contact.** When `echada cast` or any
  `generate` stage opens a `PROJECT.md` that still holds a `cast:` block,
  echada copies the roster into `CAST.md` (an existing `CAST.md` keeps its
  values; missing members are added and conflicts printed), checks that every
  character arrived, saves the original as `PROJECT.md.bak` (or `.bak.N`), then
  removes only the `cast:` lines and stamps `schemaVersion: 5`. Every other
  byte of `PROJECT.md` is kept. `generate … --dry-run` describes the migration
  without writing; `echada cast --dry-run` runs offline steps for real and
  does migrate.
- **Produciesta compatibility.** Produciesta builds that still read cast from
  `PROJECT.md` (1.0.0 and earlier) find no voices in a migrated project, with
  no error. Render migrated projects with a `CAST.md`-aware Produciesta, or
  restore `PROJECT.md.bak` until one ships.
- **SwiftProyecto 5.3.2+** (was 4.8.1+). SwiftProyecto 5 drops its cast model;
  echada uses its `removingCastBlock(in:)` and `stampingSchemaVersion(in:)` for
  the migration rewrite. `ProjectCastWriteBack` is gone.
- **SwiftVoxAlta 0.14.2+** (was 0.14.1+).

### Changed

- **English audition text is now drawn from standard reading passages.** The
  `en` pool is six excerpts from *The North Wind and the Sun*, the *Rainbow
  Passage*, and *Please Call Stella*, 34-51 words each, replacing three
  single sentences. The longer reference gives the clone embedding more to
  lock onto.
- **Audition text rotates per character.** Cast generation picks a pool entry
  from a stable hash of the character name instead of always using the first
  entry. Each character's `.vox` is still reproducible, but **regenerating an
  existing cast with this release produces different voices**, in every
  language.

### Added

- `--audition-variant N` on `echada cast` and `echada generate vox` forces one
  audition-pool entry for every character, for A/B listening tests.

## [1.0.0] - 2026-08-03

### Changed — Breaking

- **Cast data moves out of PROJECT.md into its own file, CAST.md** (the CAST.md
  extraction). `PROJECT.md` is [SwiftProyecto](https://github.com/intrusive-memory/SwiftProyecto)'s
  config file — project identity, episode discovery (`episodesDir`,
  `filePattern`), and `tts` config. `CAST.md` is
  [SwiftReparto](https://github.com/intrusive-memory/SwiftReparto)'s config
  file — the cast roster (`character`, `actor`, `gender`, `language`,
  `voicePrompt`, `voices`) plus a free markdown body preserved byte-for-byte.
  All three `generate` stages (`cast`, `prompt`, `vox`) now read and write the
  roster in CAST.md; `.vox` output paths are recorded under `voices.voxalta`
  in CAST.md, relative to its directory. SwiftReparto is the single writer of
  CAST.md — `echada` mutates a `CastDocument` and hands it back, never
  building YAML or splicing text itself.

- **`PROJECT.md`'s `cast:` block is now read-only legacy.** It is consulted
  only through `LegacyProjectCastReader` — to seed a brand-new CAST.md
  verbatim (voice prompts, bios, and voice pointers included) and to power
  `verify cast`. Nothing writes it except `echada prune cast`'s excision. A
  PROJECT.md without a `cast:` key is the expected end state, not an error.
  The reader is deleted at SwiftProyecto 5.0, when `cast:` leaves the
  PROJECT.md schema entirely.

- **The library target depends only on SwiftReparto.** The
  `SwiftEchada → SwiftProyecto` dependency edge is gone: SwiftProyecto (4.8.1)
  survives on `EchadaCLICore` alone, for project-level PROJECT.md fields.
  SwiftReparto is a leaf with no `intrusive-memory` dependencies, so no
  package cycle around cast data is possible. `CharacterProfile.gender` and
  `CharacterMerger`'s rosters are now SwiftReparto's `Gender`/`CastMember`
  (previously SwiftProyecto's); the enum cases and YAML wire format are
  unchanged, but consumers that named the module in source must import
  SwiftReparto. `CastMember.voices` is now `[String: [String]]` (scalar wire
  form still decodes), the legacy `voiceDescription:` key still decodes into
  `voicePrompt`, and undeclared per-member keys (`bio:`, the reserved
  `appearance.portrait`) are preserved verbatim through `extraKeys`.

### Added

- **`echada verify cast`** — read-only migration gate. Compares the CAST.md
  roster against the legacy `cast:` block in PROJECT.md and reports
  membership divergences, per-field mismatches on matched characters, and
  `.vox` pointers that do not resolve on disk. Never writes either file;
  exits non-zero on any divergence so it can gate CI or a rollout loop.
- **`echada prune cast`** — explicit, gated removal of the migrated legacy
  `cast:` block from PROJECT.md. Requires CAST.md to exist beside PROJECT.md
  and the `verify cast` check to pass; excises only the `cast:` line span,
  preserving every other byte of the file. Idempotent, supports `--dry-run`,
  and is never invoked by any other command. Migration is therefore two-phase
  and non-destructive: `generate cast` (create/seed CAST.md) →
  `verify cast` (human gate) → `prune cast` (remove the legacy block).
- **`--cast <filename>` flag** on every roster-touching command
  (`cast`, `generate cast|prompt|vox`, `verify cast`, `prune cast`). Default
  `CAST.md`; a bare filename resolved beside `--project` — path separators
  are rejected.

## [0.17.0] - 2026-07-31

### Changed

- **Voice-audition sentences are now curated data instead of Foundation Model output**, removing Apple Intelligence from the `generate vox` path entirely. `FoundationModelSentence` is replaced by `AuditionSentence`, which supplies a deterministic, in-language sentence for every language the TTS model supports (zh, en, de, it, pt, es, ja, ko, fr, ru) — total coverage of what can actually be synthesized, so no language regressed.

  Generation was the wrong tool for this job on three counts. **Reliability:** the on-device model failed requests transiently and sometimes returned a fluent sentence in the *wrong* language; a bounded retry (added in 0.16.2) reduced but could not eliminate the failures, and they aborted real cast runs. **Reproducibility:** the audition audio *is* the voice-lock reference the `.vox` embedding derives from, so non-deterministic reference text meant the same `voicePrompt` produced a different embedding on every run, with no record of which text produced which voice. **Portability:** it made `echada generate vox` unavailable on CI and on any Mac without Apple Intelligence, despite the TTS pipeline itself having no such requirement.

  Consequences: `.vox` generation is now reproducible; `echada generate vox`, `echada voice`, and `echada test-voice` run without Apple Intelligence; and the model-backed `generate vox` CI test is gated on TTS-weight presence alone, so it now runs on hosted `macos-26` instead of silently skipping. Regional tags (`es-MX`, `pt-BR`) resolve to their base language; an uncurated language throws `AuditionSentenceError` naming the supported set.

  `generate prompt` still uses the on-device Foundation Model — writing a voice-design brief from a character's dialogue is genuine generative work, unlike a fixed reference sentence.

  The flaky `FoundationModelSentenceTests` (which asked the model for a sentence, then asserted `NLLanguageRecognizer` agreed on its language — doubly non-deterministic, and skipped on CI) is replaced by `AuditionSentenceTests`: pure data validation that runs identically everywhere, enforcing coverage, determinism, the TTS text contract, and length bounds.

- **`echada --version` output is now multi-line.** The first line is still the bare version string, so `echada --version | head -1` is unaffected, but the dependency table (below) follows it. Anything comparing the *entire* output against a fixed string needs updating. The Homebrew formula only invokes `echada --version` and checks the exit status, so it needs no change.

### Added

- **`echada --version` now reports the dependency versions compiled into the binary.** It lists every direct dependency from `Package.swift` alongside both its *declared* requirement (e.g. `4.6.1 ..< 5.0.0`) and the version SwiftPM actually *resolved and linked* (e.g. `4.6.1`), followed by the transitive graph. The table is generated at build time by `Scripts/generate-dependency-versions.py` and baked in via `make resolve` (which every build target already depends on); `make generate-deps` regenerates it on demand.

  This exists because `Package.resolved` is gitignored, so nothing in version control records what a given release links against. Diagnosing [#44](https://github.com/intrusive-memory/SwiftEchada/issues/44)/[#55](https://github.com/intrusive-memory/SwiftEchada/issues/55) required inferring the compiled-in SwiftProyecto version by running the shipped binary against a fixture and reading the behaviour. Now the binary just says. The generated Swift file is committed, so it doubles as the missing lockfile record.

### Fixed

- **PROJECT.md write-back no longer destroys or corrupts non-cast content** ([#44](https://github.com/intrusive-memory/SwiftEchada/issues/44), [#55](https://github.com/intrusive-memory/SwiftEchada/issues/55)). All three `generate` stages (`cast`, `prompt`, `vox`) re-serialized the entire YAML front matter from the typed model on every write-back, routing through the hand-rolled emitter in `ProjectMarkdownParser.generate`. That emitter deleted keys it did not know how to write (`introFile`/`outroFile`, #55) and, for unknown top-level keys captured into `appSections`, preserved the key name while destroying its structure — a nested list of maps such as `episodes_index` came back as an Objective-C `NSDictionary.description` dump inside a YAML string (#44). On a real 309-line project file this collapsed it to 103 lines, and because the mangled form still contained the original substrings, the existing regression tests passed while the data was being lost.

  All three stages now write through the new `ProjectCastWriteBack` helper, which splices only the `cast:` line span via `ProjectMarkdownParser.replacingCastBlock(in:with:)` and copies every other byte verbatim. Unknown keys, nested structure, key ordering, comments, and spacing are preserved by construction. Regression tests now assert structure after re-parsing and line-level equality outside the cast block, rather than substring presence.

  Requires SwiftProyecto 4.8.1, which fixes a splice bug the surgical write-back would otherwise have been exposed to: a blank line or column-0 comment inside the `cast:` block terminated the block scan early, leaving the entries below it unreplaced but still indented, so re-parsing read them back as **duplicate cast members**. Blank lines between cast entries are ordinary in hand-maintained project files — the same population that hit #44 and #55 — so this was reachable from a normal cast run.

- **`AuditionSentence` now accepts every language tag `TTSLanguage` does.** Its alias table normalized `_` to `-` *before* looking up aliases, which made the `beijing_dialect`/`sichuan_dialect` entries unreachable dead code, and it had no entry for `auto`, `beijing`, `beijingdialect`, `sichuan`, or `sichuandialect`. Because `CastVoiceGenerator` resolves the audition sentence outside its per-character `do`/`catch`, any of those tags aborted the **entire cast run** rather than skipping one character. Dialects now resolve to the language they are spoken in, and `auto` resolves to English (its historical default). A new test drives `TTSLanguage.allCases`, so adding a TTS language fails the suite until it has curated sentences.

### Internal

- **`make verify-deps` and a matching CI job** fail the build when the committed `DependencyVersions.swift` no longer matches what SwiftPM resolves. The unit-test workflow runs `xcodebuild` directly and never invokes `make`, so nothing previously regenerated the table in CI and `DependencyVersionsTests` validated whatever stale data happened to be committed — a confidently-wrong version table being worse than none. Note that direct dependencies use open `.upToNextMajor` ranges, so an unrelated upstream release can turn this job red; the fix is always `make resolve` plus committing the regenerated file.
- `make generate-deps` no longer breaks the build when `python3` is absent, since the version table is diagnostics rather than a build input. The generator also refuses to write an empty table instead of silently emptying it if manifest parsing regresses.

## [0.16.2] - 2026-07-21

### Fixed

- **Transient `FoundationModels` failures during casting are retried** ([#54](https://github.com/intrusive-memory/SwiftEchada/issues/54)). The on-device system model intermittently failed a single request (e.g. "Failed to deserialize a Generable type from model output"), which aborted an entire cast run. `FoundationModelRetry` retries with a fresh session so one flaky call no longer takes down the run.

  Superseded for audition sentences in 0.17.0, which removes the Foundation Model from that path altogether; the retry still covers `generate prompt`.

## [0.16.1] - 2026-07-12

### Fixed

- **Cast lists no longer include emphasis-wrapped scene markers** - Bumped the `SwiftProyecto` dependency floor to 4.3.3, which pulls in the upstream Fountain parser fix ([SwiftCompartido#71](https://github.com/intrusive-memory/SwiftCompartido/issues/71)). Emphasis-wrapped direction lines like `**END OF SCENE.**` are no longer mis-detected as characters by `echada generate cast`.

## [0.16.0] - 2026-07-04

### Changed — Breaking

**`echada cast` is repurposed into the full pipeline orchestrator** (OPERATION
GENERAL MUSTER). This is a hard-cut breaking change to the CLI surface — there
is no back-compat alias, and for the removed `echada prompt` command there is
no runtime breadcrumb pointing at the replacement (it fails with
ArgumentParser's generic "unknown subcommand" error). Update any scripts or CI
jobs that call `echada cast` or `echada prompt` directly.

All generative steps now live under a new `echada generate` namespace:

- `echada generate cast` — **(new)** heuristically discovers cast members from
  the screenplay source (no LLM/ML) and merges them into PROJECT.md's `cast:`
  list.
- `echada generate prompt` — **was `echada prompt`.** Same
  `VoicePromptSynthesizer`/`DialogueExtractor` logic, moved verbatim. Old
  invocations of `echada prompt ...` now fail with a generic argument error;
  use `echada generate prompt ...` instead.
- `echada generate vox` — **was `echada cast`'s old `.vox`-only behavior.**
  Same `CastVoiceGenerator` logic, moved verbatim (same flags: `--project`,
  `--force-regenerate`, `--dry-run`, `--verbose`, `--tts-model`, `--character`,
  `--language`, `--accent`). If you previously ran `echada cast ...` to
  generate `.vox` files from existing `voicePrompt`s, use
  `echada generate vox ...` instead — the exact same flags apply.

**`echada cast` (bare or explicit, still the default subcommand) now runs the
full production pipeline end to end**: bootstrap `PROJECT.md` (scaffolded
automatically, no LLM, when absent) → `generate cast` → `generate prompt` →
`generate vox`. Every stage is idempotent, so re-running only fills the gaps.
It takes a superset flag surface (`--project`, `--character`, `--tts-model`,
`--language`, `--accent`, `--dry-run`, `--verbose`) plus a single cascading
`--force` that fans out to each stage's own force flag; per-stage control
remains available via the standalone `echada generate <stage>` subcommands.

**Migration summary:**

| Old | New |
|-----|-----|
| `echada cast` (produced `.vox` only) | `echada generate vox` |
| `echada prompt` | `echada generate prompt` |
| — | `echada generate cast` (new) |
| `echada cast` (bare, one-shot pipeline) | `echada cast` now runs the **full pipeline** (bootstrap → cast → prompt → vox), not just `.vox` generation |
| `echada voice`, `echada test-voice` | Unchanged |

### Added
- `echada generate` command container (no default subcommand — `echada
  generate --help` lists `cast`/`prompt`/`vox`).
- CI: SwiftAcervo model-cache wiring in `tests.yml` so the Qwen3-TTS weights
  `generate vox` needs are cached across hosted-CI runs (see
  [Docs/build-and-test.md](Docs/build-and-test.md) for the important caveat
  that this caching does not by itself unlock `.vox` test coverage on hosted
  CI — those tests are also gated on Apple Intelligence availability, which
  hosted `macos-26` does not provide).

## [0.15.0] - 2026-06-26

### Changed
- Raised the `SwiftProyecto` dependency floor from `3.8.0` to `4.0.0`. SwiftProyecto
  4.x changes `CastMember.voices` from `[String: String]` to `[String: [String]]`
  (multiple voice IDs per provider). The voxalta voice-path writes now store
  single-element arrays and the `cast` voice-list display joins each provider's
  list. Reads via `CastMember.voice(for:)` are unchanged (it returns the first
  entry). The transitive chain SwiftVoxAlta → SwiftHablare 6.2.0 → SwiftProyecto
  4.x resolves with SwiftHablare 6.2.0 published.

## [0.14.1] - 2026-06-15

### Added
- `--verbose` language audit at the voice-designer generation boundary. When
  `--verbose` is passed to `cast`/`voice`, each TTS generation site emits one
  `[lang]` stderr line confirming the resolved `TTSLanguage` case and exact
  `modelName` handed to `Qwen3TTSModel.generate(language:)`, and validates it
  against the loaded model's real `codec_language_id` keys (via
  `recognizesLanguage`) — surfacing values that would silently produce
  un-conditioned audio. Ships in the signed release CLI (no longer `#if DEBUG`).

### Changed
- Bumped the mlx-audio-swift dependency floor `0.8.6` → `0.8.7` for the
  language-key accessors the audit relies on.

## [0.14.0] - 2026-06-15

### Changed
- Adopted SwiftVoxAlta's type-safe `TTSLanguage` enum at the generation boundary
  (`cast`, `voice`, and voice-lock creation), replacing the stringly-typed `"en"`
  literal. The model-aligned `language.modelName` now conditions the speaker
  encoder, fixing silent fall-through to un-conditioned generation.
- Bumped the SwiftVoxAlta dependency floor to `0.14.0` (the release that ships
  `TTSLanguage`) and vox-format to `0.4.1`. The prior floor (`0.13.1`) predated
  `TTSLanguage`, so the build only resolved against a local sibling checkout.

## [0.13.2] - 2026-06-14

### Changed
- `.vox` manifest provenance now records the generating echada utility version
  (e.g. "echada 0.13.2") in its `notes` field, across the `cast`, `voice`, and
  `test-voice` commands, for build traceability. The format-spec `voxVersion`
  field is unchanged (still owned by vox-format).

## [0.10.3] - 2026-03-27

### Changed
- All intrusive-memory dependencies now track main branch (previously development)
- Cleaned up development branch history (rebased onto main after squash merges)

## [0.10.1] - 2026-02-28

### Added
- VoxFile integration tests (5 tests verifying .vox creation, multi-model support, append workflow, gender mapping)
- VoxFormat added as test target dependency for end-to-end testing with synthetic data

### Changed
- CI workflow cleaned up: removed obsolete integration-tests job and `-skip-testing` flag
- Branch protection updated: only "Unit Tests" required (removed defunct "Integration Tests" check)
- Restructured documentation: AGENTS.md tightened to onboarding hub with links to Docs/
- Moved detailed reference docs to `Docs/` folder: architecture, vox-pipeline, api, build-and-test, dependencies, gotchas
- CLAUDE.md and GEMINI.md streamlined to agent-specific concerns with doc links
- API.md redirects to Docs/api.md

## [0.9.2] - 2026-02-21

### Added
- CharacterProfile for detailed voice profiling (gender, age range, voice traits)
- CharacterAnalyzer for building profiles from cast members via LLM
- SampleSentenceGenerator for TTS audition sentences
- ParentheticalMapper for screenplay parenthetical-to-TTS mapping
- VoiceDesigner for candidate WAV generation via Qwen3-TTS
- CastVoiceGenerator for orchestrating .vox pipeline
- ReferenceAudioGenerator (macOS `say` fallback)
- `echada cast` command for on-device voice generation

### Changed
- Library now depends only on SwiftProyecto (removed SwiftHablare dependency)
- Makefile uses xcodebuild exclusively (no more swift build/swift test)
- 54 tests across 7 suites (up from 31)

### Removed
- CastMatcher and `echada match` command (replaced by `echada cast`)
- ElevenLabs types and defaults export
- CastMember+Provider extension
- SwiftHablare dependency
- REQUIREMENTS.md

## [0.9.1] - 2026-02-14

### Added
- SwiftVoxAlta integration for on-device voice generation
- VoiceDescriptionEnricher for LLM-powered voice descriptions

### Changed
- Updated architecture documentation

## [0.6.0] - 2026-02-01

### Added
- AGENTS.md with comprehensive project documentation
- LICENSE (MIT)
- CONTRIBUTING.md
- CHANGELOG.md

### Changed
- CLAUDE.md now serves as a stub referencing AGENTS.md

## [0.5.0] - 2026-01-27

### Added
- Initial public release
- CharacterExtractor with LLM-powered character discovery
- CharacterMerger for deduplication across files
- CastMatcher for TTS voice assignment via LLM
- `echada` CLI with extract, match, and download commands
- Closure-based dependency injection for testability
- Scene-based chunking for large screenplay files
- Homebrew distribution support
