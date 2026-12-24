# Decisions — append-only

- 2026-07-22 · Discarded the local GitButler branch state; `main` reset to
  `origin/main` (`2b70c48`) · **Salvage audit first — nothing was thrown away
  unexamined.** GitButler had left this repo on `gitbutler/workspace`, 13
  commits ahead of `origin/main` and 3 behind, with unresolved conflict markers
  **committed into history** across 5 files (its `<<<<<<< New base:` /
  `Common ancestor` / `Current commit:` rebase format) and commit messages with
  words run together and dropped (e.g. `fix(docs): …docsRemove leftover markers
  CLAUDE and docs/j/CHECKPOINT.md,`).
  Audit method and result: the merge base was `d25ace4` — the **squash-merge of
  PR #22 itself** — meaning the 7 "clean-looking" commits were the sweep's work
  *re-applied on top of its own squashed merge*, which is what generated the
  conflicts. `git diff origin/main HEAD` showed **141 insertions / 631
  deletions**; filtering conflict markers and blank lines out of the additions
  left only (a) stale journal prose describing PR #22 as still open, and (b) one
  `CLAUDE.md` "Local-first" bullet that `origin/main` already carries in a
  strictly longer form (main's adds the `FoundationModelsClient` on-device
  clause). **Zero unique source or test code.** `ml-branch-2` was audited
  separately (its head `e41e70e` was not among the 13) and contained the same
  stale prose and nothing else.
  Meanwhile local was *missing* four files that exist on main —
  `Sources/SynapseCore/{AIProvenance,FoundationModelsClient}.swift` and their
  tests — from merged PR #24. The local branch was strictly worse than main.
  Verified after reset: no conflict markers in HEAD, all four files restored,
  `swift build` clean, `swift test --parallel` exit 0 with 216 tests and zero
  errors.
  **Untouched by this:** `chore/v0.3-cleanup-and-doc-sync` (PR #20, still open,
  22 commits) and `claude/v0.3-ci-repair-and-p1` both survive intact.
  Reverse: `git reset --hard backup/gitbutler-workspace-2026-07-22` (and
  `backup/ml-branch-2-2026-07-22` for the other head) — both annotated tags
  preserve the exact pre-reset commits.
- 2026-07-15 · Fix SynapticCircuitTests by renaming `Prior` → `SynapticPrior`
  in the test file (not a typealias shadow) · CLAUDE.md declares the two types
  intentionally separate; a typealias would re-blur exactly the ambiguity the
  rename removed · Reverse: sed the name back.
- 2026-07-15 · Untrack `.vscode/settings.json` rather than allowlist it in CI ·
  Workspace v2 retired VS Code config; the guardrail is correct, the tracked
  file is the bug · Reverse: `git checkout main -- .vscode/settings.json`.
- 2026-07-15 · `minutesInDrift` computed from `LighthouseRecord.setAt` (was
  hardcoded 15) · The record now travels to the CLI via LighthouseStore, so the
  known-issue fix costs two lines here · Reverse: restore literal 15.
- 2026-07-15 · BreadcrumbWriter writes one file per run (`breadcrumb-<iso>.txt`,
  atomic) rather than appending a single growing log · matches the `logRun`
  per-run pattern; CLAUDE.md said "append" but a shared append file breaks the
  single-writer assumption already flagged in Known Issues · Reverse: switch to
  FileHandle append on one path.
- 2026-07-15 · Landing page second color is amber (#f0b445) = the lighthouse
  beam; cyan stays Edgar/system · the two voices of the scene are the two
  voices of the palette · Reverse: collapse to cyan-only.
- 2026-07-15 · Breadcrumb prints to stdout before the prompt · CLAUDE.md P1
  spec says "emit a re-sync line before the prompt"; RavenRenderer already uses
  stdout, so the machine-readable-stdout rule is already scoped to the prompt
  line itself · Reverse: route through stderr.
- 2026-07-18 · Resolved PR #20 (`chore/v0.3-cleanup-and-doc-sync`) merge
  conflicts entirely in favor of `main`, including removing 5 non-conflicting
  files (`DecayConstants.swift`, `SynapseContent.swift`,
  `SynapseWeightStateTests.swift`, `SynapseRefereeTests.swift`,
  `SemanticDistanceTests.swift`) that git's auto-merge had silently added ·
  Verified by content, not commit messages, that the branch diverged before
  v0.3 bedrock/v0.4 landed and its unique changes were an abandoned file split
  that never shipped — keeping it would duplicate types already defined
  inline in `main`'s `InteractionRecord.swift`, the same failure class as the
  `Prior`/`SynapticPrior` incident · Reverse: `git revert` commit `5120f97` on
  `chore/v0.3-cleanup-and-doc-sync` (not yet merged into `main`).

---

## Sprint — known-issues cleanup sweep (2026-07-18)

- 2026-07-18 · Cap unbounded prior growth by **mean-preserving
  renormalization** (scale alpha & beta down proportionally when their sum
  exceeds a cap) rather than clamping alpha/beta independently · preserving the
  ratio keeps `probability()` and the mapped weight stable while bounding
  evidence weight — independent clamps would silently shift the mean · Reverse:
  remove the cap check in `applyFeedbackUpdate`'s `bump`.
- 2026-07-18 · touchstone pass on the prior-growth cap: HELD · probed
  composition (is `applyFeedbackUpdate` the only unbounded accumulator? — yes;
  circuit `SynapticPrior` already self-caps via `isOssified`, import merge
  averages) and spec (does `mapPriorToWeight` depend only on the ratio? — yes,
  `probability()` only, so renorm leaves weights unchanged) · perimeter: GUI
  error banner not driven against a real disk failure (no GUI test target);
  cap=200 is policy not correctness.
- 2026-07-18 · Silent GUI write failures: `saveWeights`/`saveRegions`/`logRun`
  now `@discardableResult -> Bool` (CLI discards, unaffected); `AppViewModel`
  gains `@Published lastError`, set on failure and shown as a dismissable
  banner in `ContentView` · disk-I/O errors previously only reached stderr,
  invisible in the GUI · Reverse: restore `Void` returns and drop `lastError`.
- 2026-07-18 · `emitDriftEvent` no longer prints to stdout · new
  `CircuitDriftEvent` Sendable type + `SynapticCircuit.init(driftSink:)`
  injection point; default `stderrDriftSink` keeps the signal but off the
  machine-readable stdout channel (Coding Conventions) · touchstone perimeter:
  the `drift > 0.1` branch is unreachable via public backwardPass under shipped
  `etaBase = 0.1` (max single-pass mean movement ≈ 0.024), so end-to-end firing
  is untested — pre-existing property, not introduced here · Reverse: restore
  the `print(...)` in emitDriftEvent and drop the sink parameter.
- 2026-07-18 · Multi-process write collision resolved as DOCUMENTATION, not a
  lock · README gains a prominent single-writer note + the `saveWeights` doc
  comment states the contract; actual file-locking enforcement stays v1.0 · the
  Known Issue text explicitly asked for the assumption to be "documented
  prominently"; a lock is a larger, separate change · Reverse: delete the note
  and doc comment.
- 2026-07-18 · Close the GUI-write-failure test perimeter (Link 1 only) via a
  `baseOverride: URL?` DI seam on `SynapseCore.init` + `PersistenceFailureTests`
  (read-only temp dir → real EACCES → `save*` return false), guarded against
  root · ADR-005 records the full strategy: Link 2 (ViewModel reflection)
  deferred until `AppViewModel` moves to a library target, Link 3 (SwiftUI
  banner render) accepted as inherent perimeter (needs XCUITest, near-zero
  marginal value) · added to PR #22 since it closes that PR's own documented
  perimeter · Reverse: drop `baseOverride` + delete the test; prod path
  unchanged.

---

## Sprint — on-device AI client + provenance (2026-07-21, PR #24, merged 4a1f65c)

- 2026-07-21 · FoundationModels API surface confirmed by SDK type-check probes
  (`SystemLanguageModel.default.availability`, `LanguageModelSession().respond`,
  `supportedLanguages`) before writing any client code · getting symbol names
  wrong = won't compile; the API is macOS 26+ and undocumented in our training ·
  Reverse: n/a (evidence step).
- 2026-07-21 · `FoundationModelsClient` double-guarded `#if
  canImport(FoundationModels)` + `@available(macOS 26)` · framework ships only
  in the macOS 26+ SDK, but CI runs macos-15 and the package deploys to macOS
  13 — canImport compiles the file out on CI (still builds), @available gates
  runtime use · **consequence: CI never compiles this code; only local macOS
  26+ does** — verified end-to-end locally instead · Reverse: delete the file.
- 2026-07-21 · AI provenance/benchmark records persist **on-device only**
  (`SynapseCore.recordAIBenchmark` → Application Support), never stdout · records
  carry a host fingerprint (chip/model/memory/OS); stdout is a CI-log leak
  channel and CI logs are public · enforced by
  `AIProvenanceTests.testBenchmarkRecordsStayOnDeviceNotInRepo` (portable) +
  `.gitignore` defense-in-depth; full benchmark JSON deliberately kept out of
  the PR body too · Reverse: remove `recordAIBenchmark` + the containment test.

---

## Pivot — GitButler → jujutsu (2026-08-18)

- 2026-08-18 · Adopt jujutsu (jj) as the VCS porcelain for context-synapse,
  colocated over the existing git repo · GitButler blocked raw commits (managed
  pre-commit hook) and a stacked rebase wrote conflict markers into tracked
  files that broke the build (see 2026-07-22 salvage audit); jj makes conflicts
  first-class / non-blocking, gives `jj undo` + stable change IDs, and is
  terminal-native (fits Zed + shell). Global `~/.config/jj/config.toml` already
  supplies the fleet-wide "just works" layer GitButler lacked · Reverse:
  `rm -rf .jj` — colocated, so `.git` is untouched; instantly back to plain git.
- 2026-08-18 · Colocate (`jj git init --colocate`) rather than a jj-native
  clone · keeps `.git` authoritative so `github-mcp-gateway`, GitHub Actions,
  and `gh` keep working unchanged; every jj command syncs the git view ·
  Reverse: same as above.
- 2026-08-18 · Scope the pivot to this one repo, not all of `~/Projects` · jj is
  per-repo and pre-1.0 (churn — e.g. branches→bookmarks rename); A/B on the
  active repo where the conflict pain actually occurred, leave siblings on plain
  git, decide later · Reverse: n/a (non-adoption is the default elsewhere).

## Reclaim audit — Fable landing page + branch cleanup (2026-08-18)

- 2026-08-18 · The "Edgar flying toward the lighthouse" landing-page scene is
  UNRECOVERABLE from git · exhaustive search — main, all branches, backup tags
  (no `site/` at all), git stash (empty), on-disk untracked (none), and all 89
  GitButler oplog unreachable commits — every `site/public/index.html` that ever
  existed is byte-identical blob `77cf458` (23KB, keyframes blink/caret/drift
  only, static raven + static lighthouse glow). The animated flight scene was
  never committed (matches the global CLAUDE.md "lighthouse scene was lost"
  note) · Reverse: n/a (nothing to reverse; rebuild fresh is the only path).
- 2026-08-18 · No branch carries unique content worth reclaiming; main already
  has everything · proven via jj: `repo-docs-value-trust-dLqaj` and
  `feature/v0.3-circuit-wiring` have 0 commits vs trunk(); `chore/v0.3-cleanup-
  and-doc-sync` adds only the deliberately-abandoned DecayConstants/SynapseContent
  split (0 source added to main); PR #27 `claude/v0.3-ci-repair-and-p1`'s landing
  page is identical to main and its `fix(review)` 5c8e369 cherry-picks EMPTY onto
  main (`jj duplicate` → empty ⇒ content already on main; confirmed at
  LighthouseStore.swift:80) · Reverse: branches/tags not yet deleted — retire
  decision deferred to user (irreversible remote-branch deletion + open-PR close).

## Sprint — journal made enforceable, bounded, distilled (2026-08-18)

- 2026-08-18 · Reconcile append-only with resource cost via ROTATE + DISTILL,
  not truncation · unbounded growth of a per-session-loaded log is itself a cost
  ("a tumor on resource-constrained ops"); but deleting entries loses the
  lessons. Resolution: `DECISIONS.md` stays append-only; older sprints MOVE
  verbatim to `docs/journal/archive/`; generalized takeaways distill into
  `LESSONS.md` (portable, survives project end) · Reverse: delete LESSONS.md +
  archive/, flatten back to one growing file.
- 2026-08-18 · Enforce append-only with `scripts/ops/check_journal_append.sh`
  (pre-commit + CI, mirrors the rot_check.sh pattern) · discipline alone already
  failed silently once (salvage audit discarded branches asserting "stale
  prose"); the guard fails if any dated entry at the baseline is absent from the
  active+archive union, so rotation passes and deletion/edit fails · guard bug
  found + fixed during build: entries must terminate on blank lines and any
  `#`-header (not just `## ` / next bullet), else concatenated files bleed prose
  into an entry — verified with a 4-case matrix (clean/delete/rotate/edit) ·
  Reverse: drop the CI step + script.
- 2026-08-18 · Distinguish CHECKPOINT.md (disposable state pointer, rewritten by
  design) from DECISIONS.md (append-only log) explicitly in CLAUDE.md · the two
  were conflated, making the log look "swept" when audit proved it never lost an
  entry (0 unique-off-main entries across 15 blobs incl. all 89 oplog snapshots)
  · Reverse: remove the Journal Discipline section.
- 2026-08-18 · Edgar storm-flight landing scene is a fresh REBUILD, spec captured
  in `docs/design/edgar-lighthouse-scene-brief.md` · the original is
  unrecoverable (exhaustive search); the brief maps each beat to a real system
  mechanic (rot gauge → storm, drift → lightning, lighthouse floor → constant
  beam) so the hero animation is the product thesis, not decoration · Reverse:
  delete the brief; leave the static scene.
- 2026-09-02 · Pinned the remaining GitHub Actions in `ci.yml`, `codeql.yml`,
  `release.yml` to full commit SHAs (`0008a9c` on `feat/site-deploy-release-sync`):
  `actions/checkout` → `3d3c42e5` (v7.0.1), `actions/upload-artifact` → `043fb46d`
  (v7.0.1), `actions/download-artifact` → `3e5f45b2` (v8.0.1),
  `github/codeql-action/{init,analyze}` → `cdf488f5` (v4.37.9) · completes the
  hardening started in `3a0dd08` (which pinned only the credentialed
  wrangler/checkout in the deploy + cut-release workflows); `codeql-action/analyze`
  runs with `security-events: write` and `release.yml`'s publish job with
  `contents: write`, so a moved tag there is privileged. SHAs resolved live via
  the github-mcp-gateway against each version tag; Dependabot's `github-actions`
  ecosystem bumps pin + trailing `# vX.Y.Z` comment together · Reverse: restore
  the `@vN` major-tag refs on those eight `uses:` lines.
- 2026-09-02 · The review comment that triggered the above (on `deploy-site.yml`
  line 80) was already satisfied by `3a0dd08` at session start — reported as
  needing no fix, not re-done. Recorded because a reader diffing the PR against
  the comment will otherwise expect a deploy-site.yml change and find none ·
  Reverse: n/a (observation).
- 2026-09-02 · jj recovery incident during the pinning delivery. Adding a commit
  to `feat/site-deploy-release-sync` while `@` sat on `fix/journal-append-guard-p1`
  (PR #33) meant repeated `@` moves; a mid-flow `jj git fetch` pulled an upstream
  `Merge main` onto the PR branch (`87529d69`, pushed by another client) and
  turned a benign ahead/behind into a bookmark conflict + `urnvkywp` divergence,
  and the untracked `docs/context-synapse-deep-distillation.html` scratch file was
  snapshotted-then-dropped 3×. Recovered via `jj op restore <session-start op>`
  → re-`jj git fetch` → `jj bookmark set fix/journal-append-guard-p1 -r 87529d69
  --allow-backwards` (origin verified strictly ahead + complete) → `jj abandon`
  the orphaned dup. No work lost; `fix/journal-append-guard-p1` local now matches
  origin. Pre-existing unrelated divergence `512a286c`/`7972a44f` ("scaffold
  known-issues cleanup sweep", an earlier Opus 4.8 session) left untouched ·
  Lesson captured in global memory: in this colocated repo use `jj new
  <bookmark>`, never `git checkout`, and park untracked scratch files outside the
  repo before moving `@` · Reverse: n/a (incident record).
- 2026-09-27 · Signed off `docs/DATA-CLASSIFICATION.md` D1–D4 + R1 and kicked
  off the instrument layer: D1 codenames-only labels, D2 FileVault-only (no
  app-layer encryption; verified Application Support path is not under iCloud
  Drive), D3 30-day retention with delete-at-study-end, D4 secure-pride repos
  excluded from the initial study · Filled the `Registered` date in
  `FALSIFICATION.md` and committed it ahead of installing the hook, per
  `docs/INSTRUMENT.md`'s order of operations (sign-off → date the
  pre-registration → install → collect) · Installed `scripts/hooks/post-commit`
  into this repo via `scripts/install-git-hook.sh .` · Reverse: `rm
  events.jsonl` empties the ledger; `bash scripts/install-git-hook.sh
  --uninstall .` removes the hook; the sign-off/date commits themselves are not
  reversed in place — a correction gets a new dated entry, not an edit to this
  one.

## 2026-10-29 — Collector repair and study-window handling

- 2026-10-29 · Confirmed jj observer bypass with an empty controlled `jj commit` (`0fbe0004`): the default ledger remained at one event before and after; the Git observer is installed but jj does not invoke it. The CLI is also absent from the current shell PATH. Adopt a local 60-second LaunchAgent polling finalized `mine() ~ @` changes with pinned executable paths, salted change-ID deduplication, retry IDs, and an installation baseline excluding history. No remote collection or backfill. Scope is this checkout only. Reverse: boot out `com.contextsynapse.jj-collector` and restore the preserved Git observer if returning to Git; retain ledger and checkpoint evidence.

- 2026-10-29 · Do not restart the confirmatory 30-day clock. The registered first event is 2026-09-27T23:53:20-04:00; the original 30-calendar-day window ended 2026-10-27T23:53:20-04:00 with insufficient collection. Apply the pre-specified first seven-day extension through 2026-11-03T23:53:20-05:00 (calendar days in America/New_York, across DST). Only collection counts were inspected; no P1–P4 outcomes were computed. The original event and zero days remain, and FALSIFICATION.md stays byte-for-byte unchanged. Instrument tests are not substantive observations. The interrupted window is insufficient for confirmatory conclusions; any future restarted study needs a separately versioned prospective protocol. Reverse: append a dated protocol amendment, never rewrite the original registration.

## 2026-10-29 — Correct collector and study-readiness claims

- 2026-10-29 · Add --ignore-working-copy to the source and installed jj collector query. The prior query could snapshot the working copy during background polling. Close-together operation timestamps do not prove the poller caused a particular divergence; no such causal claim is made. Reverse: revert the flag only with an alternative demonstrably read-only query.

- 2026-10-29 · Pause the installed LaunchAgent and preserve the ledger/checkpoints pending a prospective attribution rule. mine() matches author identity, not human agency; agent-authored commits under the maintainer email were eligible and cannot be treated as human-only work. Existing observations are contaminated for that interpretation, not silently relabeled or deleted. With one consented synapse and constant commit utility, this study is underpowered and P1–P4 remain indeterminate; do not extend repeatedly or add repositories without consent. Reverse: resume only after a documented eligibility rule and viable sampling plan are in place.

- 2026-10-29 · Correct the earlier assertion that leaving FALSIFICATION.md untouched was sufficient: its Extensions log explicitly requests extension entries. Fill Extension 1 there, retaining all hypotheses and thresholds verbatim, and link the collection pause. The earlier request to use DECISIONS.md explains the location chosen but does not remove the protocol's own record requirement. Reverse: append a correction rather than erasing this history.

## 2026-10-29 — Operation-head and placeholder boundary correction

- 2026-10-29 · Correct the earlier read-only verification claim: --ignore-working-copy suppresses snapshots but can still reconcile divergent operation heads. Add --at-op @ to both collector copies so ambiguous heads fail the poll instead of being reconciled. A real two-head regression probe preserves both heads and the operation-store count, emits no event, and leaves seen unchanged. This establishes the tested boundary, not a general proof against every filesystem race. Collection remains unloaded. Reverse: replace only with an explicitly nonmutating operation selection strategy.

- 2026-10-29 · Exclude empty, undescribed jj changes from both initialization and collection queries using `~ (empty() & description(exact:""))`. They are placeholders, not evidence of completed work. Test two abandoned-in-place placeholders, then fill the same change and verify it remains eligible exactly once. The old change-ID checkpoint could suppress later substantive work after premature recording; do not rewrite seen or fabricate missing observations retrospectively. Empty described changes and empty merges remain a prospective eligibility-policy question before collection resumes; this filter alone does not establish human work or meaningful utility.

- 2026-10-29 · Preserve the existing study ledger as collected, including suspected placeholder observations. Zero changed-file counts alone do not prove a row was a placeholder (merges can also have zero counts). The prior query demonstrably permitted placeholders, so the ledger cannot support a claim that every event represents substantive work. Record this collection defect alongside the agent-attribution confound; do not delete or relabel rows. Reverse: only append independently corroborated quality annotations, preserving original rows.

## 2026-10-29 — Resume v0.4 engineering

- 2026-10-29 · Implement the read-only `--session-diff <before-run.json> <after-run.json>` command first. It compares existing RunLog decay snapshots before app-state initialization, reports unavailable legacy telemetry without inventing zeros, and refuses non-finite telemetry. Two endpoints are not a reconstructed trajectory; no study-ledger outcome analysis is involved. Shadow Context remains the next independent increment, requiring explicit fork/return/promotion choices, anchor-specific persistence, and recoverable state switching. Reverse: remove the additive command; no persisted schema was changed.

## 2026-11-04 — Study v2 pre-registration (Phase A)

- 2026-11-04 · **Attribution rule for run 2: directed work, evidenced by sign-off.** An observation is a finalized change whose description carries `Signed-off-by: Mazze LeCzzare Frazer`, regardless of agent co-authorship. Mazze's directive (verbatim): "my decisions should be recorded as a directive which demonstrated my accountability and presence, otherwise whats the purpose of the ledger? the overwhelming majority of my commits are through agents and include signed off by". · Why: replaces the 2026-10-29 pause rationale (`mine()` matched identity, not agency) with an explicit, deterministic, metadata-only rule — no inference about the person. · Limit stated honestly: the trailer is usually written by the agent at Mazze's direction; it evidences directed-and-owned work, not keyboard presence. · Reverse: append a dated reversal and a v3 pre-registration; never relabel collected rows.
- 2026-11-04 · **Load-bearing assumption checked: sign-off is actually applied.** CHECK: false as of today — 3 of 90 non-bot commits on `main` carry the trailer, and PR #52 (2026-10) lacks it. Consequence: the rule only yields data if agents stamp every commit; v2 records this as a collection precondition, and an unsigned change is simply not an observation. · Reverse: none needed; this is a measurement.
- 2026-11-04 · **Run 2 synapses = jj repos only; Meridian comparison pre-registered separately.** Fleet direction is jj (`~/Projects/docs/jj-playbook.md`); only context-synapse and aletheia are colocated today, so ≥5 synapses depends on Phase B colocation (separate go-ahead). The context-synapse↔Meridian cross-domain comparison gets its own pre-registration before Meridian's model ships, so v2 holds no slot to be filled after data exists. · Reverse: amend via a dated v2.1 before ledger start only.
- 2026-11-04 · **Close run 1 as a collection failure; no Extension 2.** Extension 1 expired 2026-11-03 with 16 events / 1 synapse / 3 active days against ≥300 / ≥5 / ≥20. Collection was paused, so a 7-day extension adds window without data. Only sufficiency counts were inspected — no prediction was evaluated, so closure is not a peek-driven stop. Mazze chose "Close it, pre-register v2" on 2026-11-04. · Reverse: none — a closed pre-registered run stays closed; a new run needs its own pre-registration.
- 2026-11-04 · **Collector eligibility = `mine()` & signed-off & not GitHub-committed.** The sign-off clause implements the attribution rule. The `~ committer_email(exact:"noreply@github.com")` clause was added after checking `main`: the only signed `mine()` commits there (`cf9e814`, `58f9c92`) are GitHub squash merges — copies of local changes with new change IDs, which the poller would otherwise count a second time after `jj git fetch`. Known cost: work committed directly through the GitHub API is also excluded; it is remote, not a local directive. Proof: both clauses mutation-tested — removing either fails `scripts/ops/test_jj_collector.sh`; boundary suite fixture now signed so it still tests placeholder exclusion rather than the new rule. · Reverse: revert the `eligible=` line and the two test hunks; the change is confined to `scripts/collect-jj-events.sh`.
- 2026-11-04 · **Run 2 pre-registered: `docs/study/PREREGISTRATION-v2.md`.** Carries P1–P4, thresholds, bias controls and reporting rule from `FALSIFICATION.md` by reference (not restated, so two copies can't diverge); changes only the construct (directed work via sign-off), the synapse set (jj repos with collectors loaded at collection start, logged in the file), and the window (starts at first eligible event after collection start; nothing before the registration commit counts). Adds bias controls 6 (sign-off reactivity, stamping policy frozen mid-window) and 7 (Meridian/affect boundary, ADR-002). Run 1's outcome record filled `indeterminate` per its own pre-committed reporting rule. · Reverse: amend only by appended dated lines before collection start; after that, a new pre-registration.

## 2026-10-29 — Release reconciliation and architecture boundary

- 2026-10-29 · Record the 2026-10-21 closure of PR #44 as superseded by main and duplicate of closed #27. The closure note records `git diff --diff-filter=A --name-only origin/main origin/rescue/ci-repair-p1-2026-09-16` returning zero files against main `51894f4`, with the branch missing driftReference and six test files. This establishes absence of branch-only files, not semantic equivalence; the accompanying commit-by-commit review is the justification for closure. No branch deleted. Reverse: reopen #44 for any newly demonstrated unique work, without merging the stale branch wholesale.

- 2026-10-29 · Remove affect/biometric inference from the version backlog. Track A ADR-002 permanently excludes surveillance or inference of operator state; Track A ADR-001 requires explicit user confirmation for anchors and does not exempt opt-in webcam, cursor, or scroll inference from ADR-002. Explicit manual context choices remain permitted. Reverse: only a new explicit architecture decision can revisit the permanent boundary; an unchecked roadmap item is not authority.

## 2026-10-29 — Explicit Shadow Context CLI increment

- 2026-10-29 · Implement explicit `--fork-shadow <goal>`, `--return-primary`, and `--promote-shadow` commands. Each fork gets a separate UUID-addressed lighthouse/session directory; a single atomic contexts.json index write selects the active context. Primary files are retained across return and promotion, prior primary IDs remain in the index, and failed pointer writes preserve the old selection. No nested forks or inferred anchors; weights/referee remain shared. CLI run logs carry context IDs and shadow queries emit a return breadcrumb. SwiftUI selection and a retained-shadow resume/list UI remain deferred. Reverse: stop writers and restore the previous index from backup/retained priorPrimaries IDs; preserve all context data.

- 2026-10-29 · Address Shadow Context review gaps: selected lighthouse reads use a caught error path; tests assert a persisted shadow epoch and synapse, not merely file existence. Mixed instrument/context-state commands now fail before initialization, and CLAUDE.md documents why standalone instrument commands precede context loading. Verified release-independent debug build and five focused tests. Reverse: revert this focused patch only with equivalent persistence and error-path coverage.

- 2026-10-05 · Reconcile PR #40 with current main before storage repair: keep main's edge identity, LighthouseStore migration, strict concurrency, GUI persistence seam and later session/ledger work; retain PR #40's isolated-frontier depth fix and move its new circuit coverage to a sibling test file · PR #44 contains overlapping older implementations but is not an ancestor of main; its unique-added-file check against main is empty, which alone does not establish commit equivalence. No PR was closed or merged · reverse: revert the PR #40 repair commit, not the earlier main changes.
- 2026-10-05 · Preserve safe raw user names (including spaces and dots) instead of dropping characters; reject invalid input with a recoverable error before state writes; refuse ambiguous legacy aliases and profile/case conflicts rather than guessing ownership · preserves existing space-named config/regions/logs/session state and uses main's raw-name lighthouse migration. A historical dot-stripped directory must be selected explicitly or backed up and renamed by its owner · reverse: provide an explicit, owner-confirmed migration tool before relaxing ambiguity checks.

## 2026-10-29 — PR #40 final review repair

- 2026-10-29 · Preserve existing exact-owned `Default`/`DEFAULT` namespaces before rejecting creation of new variants of the built-in default. Greptile identified that the early validation guard made legacy saved state inaccessible. Move the reservation to the new-directory branch and test existing ownership/session preservation plus rejection before writes. Reverse: revert this focused validation adjustment only if a replacement preserves existing owners.

## 2026-11-27 — codegraph tool and review

- 2026-11-27 · Keep the generated Obsidian vault (`codegraph-vault/`) out of git and commit only the generator, its config and the review notes. A committed projection can never include the commit that adds it, it is fully derivable from history in seconds, and it is about 850 files of churn per regeneration. Reverse: remove the `.gitignore` entry and commit a vault snapshot if a static copy is needed for readers without Python.

## 2026-12-24 — ADR-007 proposed (assigned anchors, signed error)

- 2026-12-24 · Propose ADR-007 and ship its circuit fixes on one branch; leave run 1 and run 2 pre-registrations untouched and draft run 3 beside them. · Why: P1 and P3 test the formulas ADR-007 changes, and run 2 requires a new pre-registration for that. · Checked: no run 2 collection start is recorded here; the ledger itself is on Mazze's machine and was not inspected. · Reverse: revert the commit and delete the draft.
- 2026-12-24 · Commits on this branch carry no `Signed-off-by: Mazze` trailer. That line is the study's observation trigger and only Mazze can direct its use. · Reverse: none.
- 2026-12-24 · **Withdraw the fixed-floor half of ADR-007. ADR-003 stands: the lighthouse earns its floor.** · Why: Mazze challenged it. The draft took unwired code for a decision, argued against neglect when ADR-003 is about failure, and reversed his published essay without citing it. The withdrawn text is quoted in ADR-007 and the file is renamed to match what is left. · Reverse: none.
- 2026-12-24 · **Record the missing signal as a proposal, not code.** Edgar asks whether to return, promote, continue or dismiss, and nothing reads the answer. Direction from Mazze, mapping from Claude. Building it needs his choice of mapping, a saved lighthouse prior and the wiring. · Reverse: delete the section.
- 2026-12-24 · **Run 2's P3 cannot be settled on commit-only data.** Recorded in the run 3 draft. The run 2 file is not edited. · Reverse: none.
- 2026-12-24 · **Split Edgar's "Continue": only "the goal has changed" lowers the floor.** · Why: "Continue" could also mean a false alarm. Agreed by Mazze. · Reverse: append a dated reversal.
- 2026-12-24 · **Memory before signal before wiring, handed to Claude Code.** See `HANDOFF-graph-memory_v1.0.0.md`. · Why: wired in alone, the earned floor would sit at 0.32 and earn nothing. · Reverse: none.
