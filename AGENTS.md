---
type: project
---

# AGENTS.md

Universal project documentation for AI agents. Agent-specific files: [CLAUDE.md](CLAUDE.md), [GEMINI.md](GEMINI.md).

**Version**: 3.5.0-dev | **Swift**: 6.2 | **Platforms**: macOS 27+, iOS 27+

---

## What Is This?

SwiftEchada generates on-device custom voices from text prompts for the cast in a screenplay project's CAST.md, and writes them into each character's record (`characters/<NAME>.dossier/voice/`, dossier-format). Since 3.0.0 it doesn't discover cast members: CAST.md comes from `personaje cast-discover` (SwiftPersonaje).

**Ownership split (v2.0.0)**: `PROJECT.md` is [SwiftProyecto](https://github.com/intrusive-memory/SwiftProyecto)'s config file (project identity, episode discovery, `tts` config). `CAST.md` is [SwiftReparto](https://github.com/intrusive-memory/SwiftReparto)'s config file (cast roster, voice prompts, voice pointers). SwiftEchada is a consumer of both: it creates voice assets and records where they went — in `CAST.md`. An older `PROJECT.md` that still holds a `cast:` block is migrated automatically the first time any generate stage opens it: the roster moves into `CAST.md`, every character is checked, the original is saved as `PROJECT.md.bak`, and the `cast:` block is removed and `schemaVersion: 5` stamped.

- **Library** (`SwiftEchada`): Pure data types -- `CharacterProfile`. Depends only on SwiftReparto (a leaf package: `CastMember`, `Gender`, `CastDocument`, `CastMarkdownParser`, `canonicalName`). No ML.
- **Voice library** (`EchadaVoice`): what an app links (Personaje Part B). `VoiceBuilder` (build both model sizes in one call, audition + lock, samples to `.m4a`, progress, cancellation), `VoiceLocation` (EC-23/EC-24: where a `.vox` goes and its canonical file name), the batch `CastVoiceGenerator` the CLI uses, and (UD40) the ElevenLabs workflow: `ElevenLabsVoiceService` (caller-supplied key, injectable `URLSession`: account status, design, pick, delete, validate, samples), `ElevenLabsVoices` (credit estimates, `.vox` location, `assigning`), `ElevenLabsVoiceSlots`, `ElevenLabsCandidateIndex`, `ElevenLabsVoice`, `ElevenLabsSampleRequest`, `ElevenLabsPickResult.updating(_:switchProvider:)`; `pick(_:for:castDirectory:voxPath:voiceName:)` writes only a caller-named `.vox` (an existing file there becomes `<voxPath>.bak`, reported as `backupURL`), so an app never touches the production `.vox`. The CLI's `voices design`/`--pick`/`assign`/`sample --provider elevenlabs` run on these through `package`-access seams (`ElevenLabsVoiceService.design(using:…)`/`save(_:using:…)`). Depends on SwiftVoxAlta, MLX, vox-format, SwiftReparto, SwiftHablare, SwiftHablareOnce, SwiftOnce. **No ArgumentParser, no PROJECT.md reader** — `EchadaVoiceTests` depends on it alone to keep it that way. Writes `.vox`/`.m4a` files only, never CAST.md or `manifest.json`.
- **CLI** (`echada` / `EchadaCLICore`): commands on top of `EchadaVoice`. Keeps SwiftProyecto for project-level `PROJECT.md` fields (`title`, `episodesDir`, `filePattern`, `tts.model`), reads `personaje.charactersDir` with Yams, and SwiftLlavero for `--llm` / `echada auth`.

## Build and Test (30-second version)

```bash
make build   # Debug build
make test    # Unit tests (SwiftEchadaTests + EchadaVoiceTests)
make clean   # Clean artifacts
make test-live  # Gated live ElevenLabs test (needs ELEVENLABS_API_KEY; one design + <=60 TTS chars; not part of make test)
```

**Never use `swift build` or `swift test`** -- Metal shaders require xcodebuild. The Makefile handles everything.

Full details: [Docs/build-and-test.md](Docs/build-and-test.md)

## CLI Commands

| Command | Description |
|---------|-------------|
| `echada` (no subcommand) | Prints help. There is **no** default subcommand — invoke a command explicitly. |
| `echada cast` | Voice pipeline: bootstrap PROJECT.md and CAST.md (if absent) → `generate prompt` → `generate vox`. Idempotent; single cascading `--force`. Stops on an empty roster (build it with `personaje cast-discover`). |
| `echada generate prompt` | Examine the screenplay source material and write a `voicePrompt` for each cast member in CAST.md, with the model chosen by `--llm` (on-device default) |
| `echada generate vox` | Generate `.vox` voice identities from each member's `voicePrompt`, into the character record (EC-23) |
| `echada sample <CHARACTER>` | Export playable `voice/sample-<variant>[-<model>].m4a` files beside the `.vox` (EC-28) |
| `echada sample <CHARACTER> --provider elevenlabs [--variant V] [--text T] [--instruct I] [--elevenlabs-model M] [--dry-run \| --from-design-preview] [--json]` | The secondary ElevenLabs sample set: resolves `voices.elevenlabs` (`.vox` with `voice_id`, bare id, or `elevenlabs://<id>`), synthesizes via the ElevenLabs plugin (default `eleven_v4`; `instruct` → audio tag) and writes 24 kHz mono `voice/sample-<variant>-elevenlabs.m4a`. Prints the credit cost first; `--dry-run` stops there (no API call). `--from-design-preview` exports the design preview stored in the `.vox` as `sample-neutral-elevenlabs.m4a` (no API, 0 credits; error for a stock voice). `--json` gives path/provider/model/voiceId/text/instruct/variant/creditsUsed for the manifest writer. Default provider `voxalta` is unchanged. Code: `SampleElevenLabs.swift` (backend seam `ElevenLabsSampleBackend`, tests inject a fake) |
| `echada migrate voices [--apply]` | Move existing `.vox` files into the character record, dry run by default (EC-26) |
| `echada voices design --candidates-dir DIR [CHARACTER…]` | ElevenLabs step 1: design previews from each `voicePrompt` (needs `ELEVENLABS_API_KEY`); writes WAVs + `index.json`, spends no voice slot. Refuses when designs exceed free slots |
| `echada voices design --candidates-dir DIR --pick <generated_voice_id>` | ElevenLabs step 2, after a person has listened: saves the voice into the character's `.vox` and adds `voices.elevenlabs`. Additive: `provider:` and `voices.voxalta` are untouched unless `--switch` (sets `provider: elevenlabs`). With no names it selects `provider: elevenlabs` members; `--all` selects every member with a `voicePrompt` |
| `echada voices assign CHARACTER --provider elevenlabs --voice-id <id>` | Validate a premade/library voice via `GET /v1/voices/{id}` (404 is an error), then write the bare id under `voices.elevenlabs` (`elevenlabs://<id>` is normalized). Additive like `--pick`; `--switch` also sets `provider: elevenlabs` |
| `echada auth` | LLM credentials (SwiftLlavero) |
| `echada voice <prompt>` | Generate a single `.vox` from a text description (no PROJECT.md/CAST.md required) |
| `echada test-voice` (hidden) | Integration test helper — fixed NARRATOR profile |

All `cast`-touching commands take `--cast <filename>` (default `CAST.md`) — a
bare filename resolved beside `--project`, never a path.

Typical flow: `personaje cast-discover` (scripts → CAST.md roster), then
`echada cast`, or each stage standalone — `echada generate prompt` (roster →
voice briefs) → `echada generate vox` (briefs → `.vox` in the character
record) → `echada sample` (playable samples). A PROJECT.md `cast:` block
migrates to CAST.md on first contact; `echada migrate voices` moves pre-3.0
`voices/*.vox` files into the character records.

**Breaking change (v3.0.0):** `echada generate cast` was removed and `echada
cast` no longer discovers characters; new `.vox` files go into
`characters/<NAME>.dossier/voice/<NAME>.vox` with the exact canonical name.

**Breaking change (v2.0.0):** `echada verify cast` and `echada prune cast` were
removed. Migration off a legacy `PROJECT.md` `cast:` block is now automatic.

**Breaking change (v0.16.0):** the old standalone `echada prompt` was removed
(use `echada generate prompt`); the old `.vox`-only `echada cast` is now
`echada generate vox`; `echada cast` is repurposed to run the full pipeline.
No back-compat alias — see [CHANGELOG.md](CHANGELOG.md). Bare `echada` (no
subcommand) prints help rather than running a command.

Full CLI reference: [Docs/api.md](Docs/api.md#cli-echada)

## Architecture at a Glance

```
Library:  SwiftEchada --> SwiftReparto (CAST.md schema; pure data types, no ML)
Voice:    EchadaVoice --> SwiftEchada + SwiftReparto + SwiftVoxAlta + MLX + vox-format + SwiftHablareOnce + SwiftOnce (no ArgumentParser)
CLI:      echada --> EchadaCLICore --> EchadaVoice + SwiftProyecto + SwiftLlavero + Yams + ArgumentParser
```

SwiftReparto is a leaf (no `intrusive-memory` deps) and is the **only** writer
of `CAST.md` — consumers mutate a `CastDocument` and hand it back. SwiftProyecto
appears only in `EchadaCLICore`, for project-level `PROJECT.md` fields.

Voice generation uses a **two-phase pipeline** to avoid GPU OOM:
1. **Phase A**: VoiceDesign 1.7B generates candidate WAVs
2. **Phase B**: Base model creates voice locks and exports .vox bundles

Full architecture: [Docs/architecture.md](Docs/architecture.md)
| .vox pipeline detail: [Docs/vox-pipeline.md](Docs/vox-pipeline.md)

## Queryable Codemap

A prebuilt [graphify](https://pypi.org/project/graphifyy/) knowledge graph of this
codebase lives in [`graphify-out/`](graphify-out/) — 1667 nodes · 3414 edges across 95
communities, mapping how the library, CLI, tests, and fixtures connect. **Prefer
querying it before grepping** when answering architecture or "what connects to what"
questions:

```bash
graphify query "How does cast voice generation flow from CLI to .vox?"
graphify path "CastCommand" "VoxFile"      # shortest path between two nodes
graphify explain "decideVoxGeneration"     # plain-language node explanation
```

- Human-readable summary (god nodes, communities, surprising edges): [`graphify-out/GRAPH_REPORT.md`](graphify-out/GRAPH_REPORT.md)
- Interactive visualization: `graphify-out/graph.html` · GraphRAG JSON: `graphify-out/graph.json`
- Rebuild after significant changes: `graphify . --update`

## Deep Dives

| Document | Contents |
|----------|----------|
| [Docs/architecture.md](Docs/architecture.md) | Module graph, source layout, data flow diagrams |
| [Docs/vox-pipeline.md](Docs/vox-pipeline.md) | Step-by-step .vox creation process |
| [Docs/api.md](Docs/api.md) | Complete public API with Swift type signatures |
| [Docs/build-and-test.md](Docs/build-and-test.md) | Makefile, testing, CI/CD, release process |
| [Docs/dependencies.md](Docs/dependencies.md) | All packages, pins, key types from each |
| [Docs/gotchas.md](Docs/gotchas.md) | Sharp edges that will trip you up |

## Critical Rules (All Agents)

1. **Use the Makefile** -- `make build`, `make test`, never `swift build`/`swift test`
2. **Test scheme is `SwiftEchada-Package`** -- not `SwiftEchada`
3. **Targeted imports in CLI** -- `import struct SwiftEchada.CharacterProfile` (module/type name collision); fully qualify `SwiftReparto.CastMember` in files that also import SwiftProyecto (see [Docs/gotchas.md](Docs/gotchas.md))
4. **Library depends only on SwiftReparto, no ML deps** -- all voice generation is CLI-only; SwiftProyecto is CLI-only too
5. **CAST.md is the cast roster** -- generate stages read/write CAST.md; an older PROJECT.md's `cast:` block is migrated into CAST.md automatically (see `ProjectMigration`)
6. **No default subcommand** -- bare `echada` prints help; run `echada cast` for the full pipeline. `extract` and `download` were removed

More: [Docs/gotchas.md](Docs/gotchas.md)
