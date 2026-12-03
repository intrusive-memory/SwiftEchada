# Graph Report - .  (2026-12-03)

## Corpus Check
- cluster-only mode — file stats not available

## Summary
- 1667 nodes · 3414 edges · 95 communities (81 shown, 14 thin omitted)
- Extraction: 93% EXTRACTED · 7% INFERRED · 0% AMBIGUOUS · INFERRED: 246 edges (avg confidence: 0.79)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `0d92b509`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- [[_COMMUNITY_Cast Voice Generation|Cast Voice Generation]]
- [[_COMMUNITY_CLI Command Layer|CLI Command Layer]]
- [[_COMMUNITY_Character Types & Voice Design|Character Types & Voice Design]]
- [[_COMMUNITY_Project Documentation|Project Documentation]]
- [[_COMMUNITY_Character Info & Fixtures|Character Info & Fixtures]]
- [[_COMMUNITY_Screenplay Characters|Screenplay Characters]]
- [[_COMMUNITY_Vox File Integration Tests|Vox File Integration Tests]]
- [[_COMMUNITY_Dependencies & Distribution|Dependencies & Distribution]]
- [[_COMMUNITY_Vox Generation Decisions|Vox Generation Decisions]]
- [[_COMMUNITY_Accent Option Tests|Accent Option Tests]]
- [[_COMMUNITY_Foundation Model Sentence|Foundation Model Sentence]]
- [[_COMMUNITY_Reference Audio Generation|Reference Audio Generation]]
- [[_COMMUNITY_Cover Artwork|Cover Artwork]]
- [[_COMMUNITY_Cast Command Tests|Cast Command Tests]]
- [[_COMMUNITY_App Icon Artwork|App Icon Artwork]]
- [[_COMMUNITY_Accent Tower Mission|Accent Tower Mission]]
- [[_COMMUNITY_Per-Language Voice Casting|Per-Language Voice Casting]]
- [[_COMMUNITY_CLI Core Extraction|CLI Core Extraction]]
- [[_COMMUNITY_Vox System Integrations|Vox System Integrations]]
- [[_COMMUNITY_Local Settings|Local Settings]]
- [[_COMMUNITY_Outline Fixture|Outline Fixture]]
- [[_COMMUNITY_Package Manifest|Package Manifest]]
- [[_COMMUNITY_CharacterProfile Type|CharacterProfile Type]]
- [[_COMMUNITY_BPE Tokenization Note|BPE Tokenization Note]]
- [[_COMMUNITY_Community 24|Community 24]]
- [[_COMMUNITY_Community 25|Community 25]]
- [[_COMMUNITY_Community 26|Community 26]]
- [[_COMMUNITY_Community 27|Community 27]]
- [[_COMMUNITY_Community 28|Community 28]]
- [[_COMMUNITY_Community 29|Community 29]]
- [[_COMMUNITY_Community 30|Community 30]]
- [[_COMMUNITY_Community 31|Community 31]]
- [[_COMMUNITY_Community 33|Community 33]]
- [[_COMMUNITY_Community 34|Community 34]]
- [[_COMMUNITY_Community 35|Community 35]]
- [[_COMMUNITY_Community 36|Community 36]]
- [[_COMMUNITY_Community 37|Community 37]]
- [[_COMMUNITY_Community 38|Community 38]]
- [[_COMMUNITY_Community 39|Community 39]]
- [[_COMMUNITY_Community 40|Community 40]]
- [[_COMMUNITY_Community 41|Community 41]]
- [[_COMMUNITY_Community 42|Community 42]]
- [[_COMMUNITY_Community 43|Community 43]]
- [[_COMMUNITY_Community 44|Community 44]]
- [[_COMMUNITY_Community 45|Community 45]]
- [[_COMMUNITY_Community 46|Community 46]]
- [[_COMMUNITY_Community 47|Community 47]]
- [[_COMMUNITY_Community 48|Community 48]]
- [[_COMMUNITY_Community 49|Community 49]]
- [[_COMMUNITY_Community 50|Community 50]]
- [[_COMMUNITY_Community 51|Community 51]]
- [[_COMMUNITY_Community 52|Community 52]]
- [[_COMMUNITY_Community 53|Community 53]]
- [[_COMMUNITY_Community 54|Community 54]]
- [[_COMMUNITY_Community 55|Community 55]]
- [[_COMMUNITY_Community 56|Community 56]]
- [[_COMMUNITY_Community 57|Community 57]]
- [[_COMMUNITY_Community 58|Community 58]]
- [[_COMMUNITY_Community 59|Community 59]]
- [[_COMMUNITY_Community 60|Community 60]]
- [[_COMMUNITY_Community 61|Community 61]]
- [[_COMMUNITY_Community 62|Community 62]]
- [[_COMMUNITY_Community 63|Community 63]]
- [[_COMMUNITY_Community 64|Community 64]]
- [[_COMMUNITY_Community 65|Community 65]]
- [[_COMMUNITY_Community 66|Community 66]]
- [[_COMMUNITY_Community 67|Community 67]]
- [[_COMMUNITY_Community 68|Community 68]]
- [[_COMMUNITY_Community 69|Community 69]]
- [[_COMMUNITY_Community 70|Community 70]]
- [[_COMMUNITY_Community 71|Community 71]]
- [[_COMMUNITY_Community 72|Community 72]]
- [[_COMMUNITY_Community 73|Community 73]]
- [[_COMMUNITY_Community 74|Community 74]]
- [[_COMMUNITY_Community 75|Community 75]]
- [[_COMMUNITY_Community 76|Community 76]]
- [[_COMMUNITY_Community 77|Community 77]]
- [[_COMMUNITY_Community 78|Community 78]]
- [[_COMMUNITY_Community 79|Community 79]]
- [[_COMMUNITY_Community 80|Community 80]]
- [[_COMMUNITY_Community 81|Community 81]]
- [[_COMMUNITY_Community 82|Community 82]]
- [[_COMMUNITY_Community 83|Community 83]]
- [[_COMMUNITY_Community 84|Community 84]]
- [[_COMMUNITY_Community 85|Community 85]]
- [[_COMMUNITY_Community 86|Community 86]]
- [[_COMMUNITY_Community 87|Community 87]]
- [[_COMMUNITY_Community 88|Community 88]]
- [[_COMMUNITY_Community 89|Community 89]]
- [[_COMMUNITY_Community 91|Community 91]]
- [[_COMMUNITY_Community 92|Community 92]]
- [[_COMMUNITY_Community 93|Community 93]]
- [[_COMMUNITY_Community 95|Community 95]]

## God Nodes (most connected - your core abstractions)
1. `FakeElevenLabsBackend` - 34 edges
2. `CastVoiceGenerator struct` - 33 edges
3. `VoiceBuilder` - 28 edges
4. `String` - 27 edges
5. `VoiceBuilder` - 25 edges
6. `EchadaVoice Library` - 24 edges
7. `ProjectMigration` - 23 edges
8. `ElevenLabsVoiceService` - 22 edges
9. `PerLanguagePromptTests` - 21 edges
10. `VoxFile` - 21 edges

## Surprising Connections (you probably didn't know these)
- `Dependencies Doc` --semantically_similar_to--> `API Reference`  [AMBIGUOUS] [semantically similar]
  Docs/dependencies.md → Docs/api.md
- `SwiftEchada README` --semantically_similar_to--> `SwiftEchada (library + CLI)`  [INFERRED] [semantically similar]
  README.md → AGENTS.md
- `QwenVoiceDesigner (renamed from VoiceDesigner)` --conceptually_related_to--> `Two-phase voice generation pipeline`  [INFERRED]
  CHANGELOG.md → AGENTS.md
- `Claude-specific rules` --semantically_similar_to--> `Critical Rules (All Agents)`  [INFERRED] [semantically similar]
  CLAUDE.md → AGENTS.md
- `Gemini-specific rules` --semantically_similar_to--> `Claude-specific rules`  [INFERRED] [semantically similar]
  GEMINI.md → CLAUDE.md

## Import Cycles
- None detected.

## Communities (95 total, 14 thin omitted)

### Community 0 - "Cast Voice Generation"
Cohesion: 0.05
Nodes (30): CharacterProfile, CustomStringConvertible, TestVoiceCommand, VoiceCommand, QwenVoiceDesigner, VoiceDesigner, VoiceDesignerError, modelCastFailed (+22 more)

### Community 1 - "CLI Command Layer"
Cohesion: 0.05
Nodes (26): FilePattern, ProjectFrontMatter, CastBodyPreservationTests, CastCommandBootstrapTests, CastFileTests, CastPipelineTests, LegacyProjectFixture, SwiftReparto.CastMember (+18 more)

### Community 2 - "Character Types & Voice Design"
Cohesion: 0.11
Nodes (18): ElevenLabsBackend, FakeDesigner, FakeElevenLabsBackend, VoicesDesignTests, Bool, CastMember, Data, Int (+10 more)

### Community 3 - "Project Documentation"
Cohesion: 0.08
Nodes (39): CodingKeys, character, designModel, generatedVoiceId, previewFile, promptSent, sampleText, Context (+31 more)

### Community 4 - "Character Info & Fixtures"
Cohesion: 0.09
Nodes (25): APIKeyStoring, CallerKeyStore, ElevenLabsVoiceCandidate, ElevenLabsVoiceService, NoLegacyKeychain, ElevenLabsAccountStatus, ElevenLabsPickResult, ElevenLabsPlugin (+17 more)

### Community 5 - "Screenplay Characters"
Cohesion: 0.06
Nodes (18): CharacterDialogueEvidence, GeneratePromptCommand, VoicePromptSynthesizer, VoicePromptSynthesizerError, appleIntelligenceUnavailable, generationFailed, modelUnavailable, Gender (+10 more)

### Community 6 - "Vox File Integration Tests"
Cohesion: 0.07
Nodes (51): echada cast, PROJECT.md / CAST.md Ownership Split, personaje cast-discover (SwiftPersonaje), PROJECT.md Project Config, ProjectMigration (cast: block → CAST.md), SwiftPersonaje (personaje cast-discover), SwiftProyecto dependency, --cast flag (bare filename) (+43 more)

### Community 7 - "Dependencies & Distribution"
Cohesion: 0.12
Nodes (15): Any, ElevenLabsStub, ElevenLabsVoiceServiceTests, Recorded, Handler, Bool, CastMember, Data (+7 more)

### Community 8 - "Vox Generation Decisions"
Cohesion: 0.10
Nodes (28): ElevenLabsSampleBackend, ElevenLabsSampleResult, ElevenLabsSampleRunner, ElevenLabsVoice, LiveElevenLabsSampleBackend, SampleElevenLabsError, emptyVoiceId, noDesignPreview (+20 more)

### Community 9 - "Accent Option Tests"
Cohesion: 0.08
Nodes (43): CastDocument, CastMember, CastVoiceGenerator, Character record (characters/<NAME>.dossier/voice/), CharacterProfile, Critical Rules (All Agents), EchadaVoice Library, Queryable graphify codemap (+35 more)

### Community 10 - "Foundation Model Sentence"
Cohesion: 0.10
Nodes (36): echada voice, echada CLI executable, echada generate vox, SwiftVoxAlta dependency, Two-phase voice generation pipeline, CastVoiceGenerator struct, EchadaCLICore, ReferenceAudioGenerator enum (+28 more)

### Community 11 - "Reference Audio Generation"
Cohesion: 0.13
Nodes (32): echada voices design / --pick, CastMember (SwiftReparto), ElevenLabsAccountStatus, ElevenLabsCandidateIndex (index.json), ElevenLabsPickResult, ElevenLabsSampleRequest, ElevenLabsVoice, ElevenLabsVoiceCandidate (+24 more)

### Community 12 - "Cover Artwork"
Cohesion: 0.16
Nodes (11): ElevenLabsSampleRunner, FakeSampleBackend, SampleElevenLabsTests, Bool, Data, Double, Int, SpeechRequest (+3 more)

### Community 13 - "Cast Command Tests"
Cohesion: 0.14
Nodes (23): CandidateResult, CastVoiceGenerator, CastVoiceGeneratorError, existingVoxUnreadable, unsupportedTTSModel, GenerateResult, logLanguageAudit(), VoiceDesignerError (+15 more)

### Community 14 - "App Icon Artwork"
Cohesion: 0.10
Nodes (25): CastDocument, CastMarkdownGenerator, PersonajeSettings (charactersDir), SampleCommand, One writer for CAST.md (prevents #44/#55 data loss), VoiceMigration, Yams, echada migrate voices (+17 more)

### Community 15 - "Accent Tower Mission"
Cohesion: 0.18
Nodes (10): Double, SyntheticVox, VoiceMigrationTests, VoiceSampleTests, CastMember, Data, Int, String (+2 more)

### Community 16 - "Per-Language Voice Casting"
Cohesion: 0.16
Nodes (18): Rule, existingPointer, manifest, newDossier, requested, VoiceLocation, VoiceLocationError, caseCollision (+10 more)

### Community 17 - "CLI Core Extraction"
Cohesion: 0.22
Nodes (15): Codable, VoiceBuilderError, modelMissing, noVoicePrompt, noVox, VoiceBuildResult, VoiceModelSize, large (+7 more)

### Community 18 - "Vox System Integrations"
Cohesion: 0.17
Nodes (12): Decodable, Envelope, PersonajeSettings, Job, SampleCommand, SampleSpec, String, URL (+4 more)

### Community 19 - "Local Settings"
Cohesion: 0.20
Nodes (19): Blocker, MigrationError, blocked, checksumMismatch, injected, pointerDoesNotResolve, Move, Plan (+11 more)

### Community 20 - "Outline Fixture"
Cohesion: 0.20
Nodes (11): ElevenLabsCandidateIndex, ElevenLabsSampleRequest, ElevenLabsVoice, ElevenLabsVoiceCandidate, previewMissing, Entry, Data, SpeechRequest (+3 more)

### Community 21 - "Package Manifest"
Cohesion: 0.11
Nodes (24): AuditionSentence, Docs/architecture.md, One writer for CAST.md (D8), Single writer for CAST.md decision, TestVoiceCommand, Two-phase vox pipeline (VoiceDesign → Base lock), VoiceCommand (echada voice), Rationale: deterministic audition text for reproducible .vox (+16 more)

### Community 22 - "CharacterProfile Type"
Cohesion: 0.14
Nodes (16): CaseIterable, VoiceBuilder, VoiceEngineModel, base0_6B, base1_7B, voiceDesign1_7B, VoiceModelSize, VoiceOperation (+8 more)

### Community 23 - "BPE Tokenization Note"
Cohesion: 0.11
Nodes (11): FoundationModelRetry, Error, Int, LanguageModel, String, Void, FoundationModelRetryTests, StubError (+3 more)

### Community 24 - "Community 24"
Cohesion: 0.16
Nodes (14): CastDivergence, CastRosterVerifier, Kind, danglingVoicePath, fieldMismatch, membership, DependencyVersions, Direct (+6 more)

### Community 25 - "Community 25"
Cohesion: 0.15
Nodes (4): castableLanguages(), localizedVoicePrompt(), PerLanguagePromptTests, String

### Community 26 - "Community 26"
Cohesion: 0.23
Nodes (12): decideVoxGeneration(), CastVoiceGeneratorDecisionTests, syntheticClonePrompt(), syntheticWAV(), tempVoxURL(), writeVoxOnDisk(), Data, Double (+4 more)

### Community 27 - "Community 27"
Cohesion: 0.13
Nodes (4): voxLanguageTag(), LanguageOptionTests, NonEnglishPassthroughTests, String

### Community 28 - "Community 28"
Cohesion: 0.11
Nodes (19): ElevenLabsDesignPreview, ElevenLabsVoiceError, ambiguousCandidate, candidateNotFound, emptyVoiceId, emptyVoicePrompt, invalidSampleText, noDesignPreview (+11 more)

### Community 29 - "Community 29"
Cohesion: 0.26
Nodes (13): ensureParent(), makeVoxFile(), syntheticClonePrompt(), syntheticWAV(), tempVoxURL(), VoxFileIntegrationTests, VoxPaths, Data (+5 more)

### Community 30 - "Community 30"
Cohesion: 0.11
Nodes (3): ParsableCommand, CLIWiringTests, String

### Community 31 - "Community 31"
Cohesion: 0.20
Nodes (19): echada auth, EchadaCLICore / echada CLI, echada generate prompt, SwiftLlavero (--llm, echada auth), DialogueExtractor, echada executable (@main shim), EchadaCLICore, FoundationModelRetry (+11 more)

### Community 33 - "Community 33"
Cohesion: 0.21
Nodes (7): CastCommand, ProjectAnalysis, Bool, Int, ModelReference, String, URL

### Community 34 - "Community 34"
Cohesion: 0.15
Nodes (10): ElevenLabsBackend, LiveElevenLabsBackend, VoiceSlots, Data, ElevenLabsPlugin, ElevenLabsVoiceService, Int, String (+2 more)

### Community 35 - "Community 35"
Cohesion: 0.20
Nodes (6): Substring, GenerateVoxWriteBackTests, CastMember, String, URL, Void

### Community 36 - "Community 36"
Cohesion: 0.21
Nodes (18): CAST.md Cast Roster, echada sample, ElevenLabs provider, SampleElevenLabs / ElevenLabsSampleBackend, SampleElevenLabs.swift / ElevenLabsSampleBackend, VoiceBuilder, echada voices assign, echada voices design (+10 more)

### Community 37 - "Community 37"
Cohesion: 0.21
Nodes (18): AGENTS.md — Project Documentation, API Reference, Architecture (referenced), Build, Test, and Release, CHANGELOG, CLAUDE.md — Claude Rules, Completed Work — SwiftEchada, Dependencies (+10 more)

### Community 38 - "Community 38"
Cohesion: 0.13
Nodes (5): CastCommand.resolvedAccent, CastCommand.resolvedLanguages, CastCommand.run, composeVoicePrompt(), AccentOptionTests

### Community 39 - "Community 39"
Cohesion: 0.22
Nodes (5): NoDownloadTests, String, URL, VoiceBuilder, VoiceEngineModel

### Community 40 - "Community 40"
Cohesion: 0.20
Nodes (5): GenerateVoxCommandTests, Bool, String, SwiftReparto, URL

### Community 41 - "Community 41"
Cohesion: 0.15
Nodes (3): AuditionSentenceTests, String, TTSLanguage

### Community 42 - "Community 42"
Cohesion: 0.16
Nodes (16): Architecture Doc, Two-phase vox pipeline avoids GPU OOM, Docs/build-and-test.md, Homebrew Distribution (intrusive-memory/tap), Homebrew distribution, Makefile targets, mlx-swift_Cmlx.bundle Metal bundle, release.yml Release Binary Workflow (+8 more)

### Community 43 - "Community 43"
Cohesion: 0.17
Nodes (13): VoicesAssignError, castNotFound, emptyVoiceId, unknownCharacter, unsupportedProvider, voiceNotFound, VoicesAssignRunner, Bool (+5 more)

### Community 44 - "Community 44"
Cohesion: 0.29
Nodes (7): FakeElevenLabsBackend, VoicesAssignTests, Bool, CastMember, String, URL, VoicesAssignRunner

### Community 45 - "Community 45"
Cohesion: 0.34
Nodes (4): ProjectMigrationTests, String, SwiftReparto, URL

### Community 46 - "Community 46"
Cohesion: 0.15
Nodes (15): Non-English .vox neutralize gotcha, SampleSentenceGenerator struct, VoiceLockManager.createLock, .vox bundle structure (zip archive), VoxExporter (addClonePrompt/addSampleAudio), VoxFile mutable container, .vox Automator Quick Action, .vox Quick Look plugin (+7 more)

### Community 47 - "Community 47"
Cohesion: 0.17
Nodes (8): AsyncParsableCommand, EchadaCLIEntry, GenerateCommand, VoicesAssignCommand, VoicesCommand, VoicesDesignCommand, Bool, String

### Community 48 - "Community 48"
Cohesion: 0.20
Nodes (3): VoiceLocationTests, String, URL

### Community 49 - "Community 49"
Cohesion: 0.19
Nodes (14): DependencyVersions.swift (generated), Legacy cast: block (NARRATOR, ESPECTRO FAMILIAR, THE PRACTITIONER), episodes_index appSection, confessions-PROJECT.md fixture, SwiftReparto, EXECUTION_PLAN.md (cast-md-extraction-01), HG-0: SwiftReparto 1.0.0 published, ProjectCastWriteBack (removed in 2.0.0) (+6 more)

### Community 50 - "Community 50"
Cohesion: 0.19
Nodes (14): Build, Test, and Release Doc, Release 0.16.0 (OPERATION GENERAL MUSTER), --cast <filename> flag, echada cast (full pipeline), echada generate vox, EC-30 Tests, CI slowness on xcode-27 (17m32s), generateVoxProducesMultiModelVox test (+6 more)

### Community 51 - "Community 51"
Cohesion: 0.23
Nodes (5): ElevenLabsPickResult, ElevenLabsVoices, Bool, CastMember, VoiceLocation

### Community 52 - "Community 52"
Cohesion: 0.26
Nodes (7): Data, VoiceAudition, encodingFailed, Int, Data, Double, Int

### Community 53 - "Community 53"
Cohesion: 0.32
Nodes (6): CharacterDialogueEvidence, Cue, DialogueExtractor, Bool, Int, String

### Community 54 - "Community 54"
Cohesion: 0.24
Nodes (12): castableLanguages pure function, composeVoicePrompt free function, Accent Tower eval matrix, Operation Accent Tower mission, Piece 1 --accent directive, Piece 2 per-language prompt selection, Accent Tower supervisor state, Accent Tower test cleanup report (+4 more)

### Community 55 - "Community 55"
Cohesion: 0.24
Nodes (6): GenerateVoxCommand, Bool, CastMember, Int, ProjectFrontMatter, String

### Community 56 - "Community 56"
Cohesion: 0.30
Nodes (6): SourceMaterialLocator, Set, Bool, ProjectFrontMatter, String, URL

### Community 57 - "Community 57"
Cohesion: 0.36
Nodes (3): MigrationSeedingTests, String, URL

### Community 58 - "Community 58"
Cohesion: 0.27
Nodes (4): RequestedVoxPathTests, CastMember, String, URL

### Community 59 - "Community 59"
Cohesion: 0.31
Nodes (5): Range, CastMigrationLosslessnessTests, Int, String, URL

### Community 61 - "Community 61"
Cohesion: 0.36
Nodes (7): Outcome, ProjectMigration, ProjectMigrationError, charactersMissingAfterTransfer, Bool, String, URL

### Community 62 - "Community 62"
Cohesion: 0.31
Nodes (7): ReferenceAudioError, conversionFailed, sayFailed, ReferenceAudioGenerator, Data, String, URL

### Community 63 - "Community 63"
Cohesion: 0.31
Nodes (3): GeneratePromptCommandTests, SwiftReparto, URL

### Community 64 - "Community 64"
Cohesion: 0.33
Nodes (3): VoxSampleTextTests, Data, VoxFile

### Community 65 - "Community 65"
Cohesion: 0.44
Nodes (5): AuditionSentence, AuditionSentenceError, unsupportedLanguage, Int, String

### Community 66 - "Community 66"
Cohesion: 0.31
Nodes (4): EchadaVoiceTests, ProgressLog, Bool, VoiceBuildProgress

### Community 67 - "Community 67"
Cohesion: 0.36
Nodes (8): main(), next_major(), next_minor(), parse_declared(), parse_resolved(), Map lowercased package identity -> resolved version (or short revision)., Extract (repo_name, requirement_description) for each direct dependency.      On, swift_string()

### Community 69 - "Community 69"
Cohesion: 0.25
Nodes (8): CodingKey, CodingKeys, character, designModel, generatedVoiceId, previewFile, promptSent, sampleText

### Community 70 - "Community 70"
Cohesion: 0.29
Nodes (5): LanguageModelResolver, Llavero, Bool, LanguageModel, ModelReference

### Community 71 - "Community 71"
Cohesion: 0.25
Nodes (4): MigrateCommand, MigrateVoicesCommand, Bool, String

### Community 73 - "Community 73"
Cohesion: 0.43
Nodes (5): VoiceBuilder, Bool, URL, VoxAltaModelManager, VoxAltaModelManager

### Community 74 - "Community 74"
Cohesion: 0.50
Nodes (4): VoxSampleText, Data, String, VoxFile

### Community 75 - "Community 75"
Cohesion: 0.57
Nodes (3): ElevenLabsAccountStatus, ElevenLabsVoiceSlots, Int

### Community 77 - "Community 77"
Cohesion: 0.40
Nodes (3): CastFile, String, URL

### Community 78 - "Community 78"
Cohesion: 0.33
Nodes (4): LegacyProjectCastReader, CastMember, String, URL

### Community 79 - "Community 79"
Cohesion: 0.40
Nodes (5): VoiceBuildProgress, designing, locking, renderingSample, writing

### Community 80 - "Community 80"
Cohesion: 0.60
Nodes (3): fetch(), prime_one(), acervo-ci-prime.sh script

### Community 82 - "Community 82"
Cohesion: 0.50
Nodes (4): Phase B: Voice Locking, VoiceLockManager, .vox Bundle, VoxExporter

### Community 84 - "Community 84"
Cohesion: 0.50
Nodes (4): VoxGenerationDecision, generate, skipExistingHasVariant, skipExistingUnreadable

### Community 85 - "Community 85"
Cohesion: 0.67
Nodes (3): CastCommand, VoiceCommand, Test Analysis Report

## Ambiguous Edges - Review These
- `CHANGELOG` → `SwiftEchada README`  [AMBIGUOUS]
  README.md · relation: conceptually_related_to
- `Tests Workflow` → `Execution Plan — GENERAL MUSTER`  [AMBIGUOUS]
  Docs/complete/general-muster-01/EXECUTION_PLAN.md · relation: references
- `API Reference` → `SwiftLlavero (--llm, echada auth)`  [AMBIGUOUS]
  Docs/api.md · relation: references
- `API Reference` → `Dependencies Doc`  [AMBIGUOUS]
  Docs/dependencies.md · relation: semantically_similar_to
- `Transition-window CastMember/Gender ambiguity` → `Release 2.0.0`  [AMBIGUOUS]
  Docs/gotchas.md · relation: conceptually_related_to
- `Transition-window CastMember/Gender ambiguity` → `verify cast / prune cast removed (2.0.0)`  [AMBIGUOUS]
  Docs/gotchas.md · relation: conceptually_related_to
- `Release Binary workflow` → `Homebrew distribution`  [AMBIGUOUS]
  Docs/build-and-test.md · relation: conceptually_related_to
- `generate-dependency-versions.py` → `Rule: always use Makefile, never swift build/test`  [AMBIGUOUS]
  CHANGELOG.md · relation: conceptually_related_to

## Knowledge Gaps
- **223 isolated node(s):** `generate-coverage-badge.sh script`, `setup-mlx.sh script`, `URL`, `Data`, `String` (+218 more)
  These have ≤1 connection - possible missing edges or undocumented components.
- **14 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **What is the exact relationship between `CHANGELOG` and `SwiftEchada README`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._
- **What is the exact relationship between `Tests Workflow` and `Execution Plan — GENERAL MUSTER`?**
  _Edge tagged AMBIGUOUS (relation: references) - confidence is low._
- **What is the exact relationship between `API Reference` and `SwiftLlavero (--llm, echada auth)`?**
  _Edge tagged AMBIGUOUS (relation: references) - confidence is low._
- **What is the exact relationship between `API Reference` and `Dependencies Doc`?**
  _Edge tagged AMBIGUOUS (relation: semantically_similar_to) - confidence is low._
- **What is the exact relationship between `Transition-window CastMember/Gender ambiguity` and `Release 2.0.0`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._
- **What is the exact relationship between `Transition-window CastMember/Gender ambiguity` and `verify cast / prune cast removed (2.0.0)`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._
- **What is the exact relationship between `Release Binary workflow` and `Homebrew distribution`?**
  _Edge tagged AMBIGUOUS (relation: conceptually_related_to) - confidence is low._