# Changelog

All notable changes to Context Synapse are recorded here. The format loosely
follows [Keep a Changelog](https://keepachangelog.com/). The project is pre-1.0
and the API is not frozen — breaking changes are possible between minor versions.

This file supersedes the earlier `IMPROVEMENTS.md` and `REVIEW.md` snapshots,
whose still-accurate content has been folded in below.

## [Unreleased]

### Fixed
- `SynapticPrior.widenUncertainty` keeps the mean and raises the variance. It
  used to add to beta alone, which lowered the mean (ADR-007).
- `backwardPass`: only synapses observed in that pass widen their neighbors. An old
  error is no longer replayed on later passes (ADR-007).

### Added
- `overconfidenceDecayMultiplier`: only overprediction speeds decay (ADR-007,
  proposed). Not yet consumed by the weights.

## [v0.4.0] — 2026-12-21

### Breaking
- `SynapseCore.init(folderName:user:baseOverride:)` and
  `SynapseCore.switchUser(to:folderName:)` now throw. Callers that pass an
  explicit user must add `try`; `SynapseCore()` is unchanged (#40).

### Added
- Explicit **Shadow Context forks, return and promotion** with anchor-specific
  histories (#53).
- **Session-diff CLI** comparing two saved run-log decay snapshots without
  writing state (`--session-diff`) (#52). Endpoints only — no reconstructed
  trajectory.
- **Codegraph tools**: deterministic code-graph generation, git-history fold,
  and Obsidian vault review (#59).
- **Reprocheck harness** pinning the output of four synthetic
  `--session-diff` cases against a baseline build (#64), so the Swift 6
  cutover in v0.5.0 can't silently drift that command's output. It does
  not cover stateful verbs or concurrency behaviour — see
  `scripts/equivalence/run_cli.py`'s `limits` block for the exact
  perimeter.
- **Landing site** served from `contextsynapse.mazzeleczzare.com` via
  Cloudflare Workers static assets (#45).
- Claude Code GitHub Action workflow for PR automation (#41).
- Study-protocol sign-off: run-1 closed, run-2 pre-registered under the
  directed-work sign-off rule (#55).

### Changed
- User-state preservation and identifier validation without lossy aliases
  (#40).
- AI clients: hand-rolled `JSONSerialization` paths replaced with `Codable`
  wire types (#62).
- `AppViewModel` isolated to `@MainActor` so GUI-owned state can only be
  touched from the main actor (#63).
- All ISO-8601 timestamps routed through a single `ISO8601Timestamp` helper
  so format choices are declared once (#65).
- Release notes, roadmap, and inference-boundary documentation reconciled
  against shipped code (#51).

### CI & tooling
- Semgrep moved to a GitHub-hosted runner with a 15-minute timeout (#61,
  `f7fc088`).
- Routine `actions-dependencies` group bumps (#46, #47, #48, #49, #56, #58,
  #60) and `claude-code-action` bump.

### Fixed
- Study collection restored for `jj` workflows (#50).
- Instrument observer post-commit firing verified under real hook execution.

### Notes
- Swift 6 language-mode adoption is intentionally **not** in this tag; it
  is queued as the v0.5.0 cutover (PRs #67, #68).

## [v0.3.0] — 2026-09-21

### Added
- **Decay layer** (`SynapseWeightState`): per-synapse decay math, rot scoring,
  lighthouse floor, and cauterization.
- **`InteractionRecord` / `InteractionEventType`**: timestamped event
  classification with success-weight mapping. `SynapseContent` and the
  `DecayConstants` single-source-of-truth live in the same file.
- **`SemanticDistanceStrategy`** protocol with the shipped
  `StructuralHeuristicDistance` (Jaccard overlap over file/function references,
  whitespace-token fallback).
- **Referee layer** (`SynapseReferee`): `FunctionalReferee` (default, silent) and
  opt-in `AbrasiveReferee`, plus `ContextIntervention` and `RefereeConfig`.
- **Edgar** (`RavenRenderer`): an ANSI raven state machine that renders the
  system's rot state on every CLI query, with a four-choice cauterize intervention.
- **Bedrock circuit** (`SynapticCircuit` actor): Beta-distributed `SynapticPrior`,
  bidirectional prediction-error propagation, earned lighthouse floor, and the
  `FaultInjectionSuite` calibration harness. (#12)

- Session coordinator (`SynapseManager`), persistent session state, circuit
  observation passes, and RSA epoch rendering (`--rsa`).
- On-device opt-in `FoundationModelsClient` and local provenance/benchmark records.
- Typed run-log decay snapshots, persisted lighthouse migration and breadcrumbs,
  dedicated `referee.json`, and the append-only observation ledger/CLI.

### Fixed
- Bounded prior evidence growth, GUI persistence error surface, and stderr drift
  telemetry. See ADR-005 for the GUI verification perimeter.
- CLI export prints a `Successfully exported state to: <file>` confirmation again,
  restoring symmetry with import and fixing the
  `testExportAndImportAcceptUserFlagBeforeCommandFlag` integration test. (#14)

## [v0.2.0] — Bayesian Scaffold

### Added
- Bayesian feedback with Beta priors for intents/tones/domains. Priors persist in
  `Weights.priors` and map to numeric weights in the range `[0.1, 3.0]`.
- Contextual **trigger system** (active app, time-of-day, focus mode) applying
  multiplicative boosts.
- Intentional **fault injection** (`faultProbability`, `maybeInjectFaults`) for
  resilience testing.
- Cosine similarity tolerant of mismatched vector lengths (shared-prefix fallback).
- Export / import of full state as a versioned `ExportBundle`.
- Multi-user profile support.
- CLI (`contextsynapse`) and SwiftUI app (`ContextSynapseApp`).

### Security & hardening
- User-ID sanitization at the `SynapseCore` init boundary (strips `/`, `\`, `:`,
  `.`) to prevent directory-traversal attacks.
- Empty-string validation for intent/tone/domain feedback parameters.
- HTTP 200 validation and a configured `URLSession` (30s timeout, no response
  caching) in the optional `OpenAIClient` / `AnthropicClient` adapters.
- Removed force-unwraps in prior updates in favor of safe optional handling.
- Shared HTTP logic extracted into a single `BaseHTTPAIClient`.
- Disk writes use atomic options; failures are logged to stderr via `logError`
  rather than failing silently.

[Unreleased]: https://github.com/mazze93/context-synapse/commits/main

[v0.4.0]: https://github.com/mazze93/context-synapse/releases/tag/v0.4.0

[v0.3.0]: https://github.com/mazze93/context-synapse/releases/tag/v0.3.0
