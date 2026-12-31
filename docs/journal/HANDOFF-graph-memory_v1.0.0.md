---
title: "Handoff: Give the Graph a Memory, Then Let the Lighthouse Earn Its Floor"
version: 1.0.0
date: 2026-12-24
from: Claude (chat session, Linux sandbox)
to: Claude Code, on Mazze's Mac
base: "PR #72, branch claude/adr-007-assigned-anchors-signed-error"
status: ready to start with PR A
tags: [handoff, circuit, persistence, lighthouse, adr-003, adr-007]
---

# Handoff: Give the Graph a Memory

## Goal

The lighthouse earns its floor (ADR-003). Today it can't. The graph runs, but it
forgets everything between runs and nothing reads its results.

Two pull requests, in this order:

- **PR A, memory.** Save the graph and restore it.
- **PR B, signal and wiring.** Record the answer to Edgar, then let the weights read
  the earned floor.

Do PR A first and stop for review.

## Read first

1. `CLAUDE.md`
2. `docs/adr/ADR-007-signed-error-and-mean-preserving-widening.md`, "Open gap"
3. `docs/adr/ADR-003-004-lighthouse-floor-and-decay-amplifier.md`
4. `Sources/SynapseCore/SynapseManager.swift`, all of it
5. `docs/review/codegraph-review_v1.0.0_2026-11-27.md`

## Decided by Mazze

- The lighthouse earns its floor. Never a fixed or permanent floor.
- Edgar's "Continue" splits in two: **"The goal has changed"** lowers the floor.
  **"This is part of the goal"** does not.
- This work goes to Claude Code.

## Not decided. Ask him

- Whether "This is part of the goal" raises the floor or leaves it alone. Suggested:
  leave it alone.
- The scores for each answer. Suggested: Return 1.0, "The goal has changed" 0.0, and
  nothing recorded for Promote, Dismiss or no answer.
- The learning-rate question in trap 4. It matters for PR B.

## PR A: memory

**What is wrong**
- `SessionState` saves threads and epochs. It does not save priors, links or
  `passCount`.
- `seedCircuitIfNeeded()` gives the lighthouse a fresh Beta(8, 2) and every restored
  thread a fresh Beta(1, 1).
- Links are made only for new threads, so a restored thread has none.
- The CLI builds a new `SynapseManager` for each query, so this happens every time.

**Tasks**
- [ ] Make `computeSchemaHash()` stable across processes (trap 1)
- [ ] Add an optional graph snapshot to `SessionState` (trap 2)
- [ ] Add a way to restore a `SynapticCircuit` from a `CircuitSnapshot`, `passCount`
      included
- [ ] Restore in `seedCircuitIfNeeded()`, and take `lighthouseNodeID` from the
      restored node
- [ ] Relink saved threads that have no links, as in sessions saved before this change
- [ ] Drop the nodes and links of evicted threads before saving (trap 3)
- [ ] If the snapshot is missing or stale, seed as today and keep the threads and epochs

**Traps**
1. **The schema hash changes on every run.** It uses Swift's `hashValue`, which is
   seeded per process. Confirmed by running a binary twice. The existing stability
   test compares two hashes in one process, so it passes anyway. The codegraph review
   recommends SHA-256 over sorted, joined keys. Put a separator between keys, because
   the current `joined()` lets different sets collide.
2. **A required new field would erase saved sessions.** The manager loads with `try?`
   and starts fresh if decoding fails, then overwrites the file on the next save. An
   old file fails to decode when a required field is missing. Make it optional and
   test with an old-format file.
3. **Eviction does not touch the graph.** `evictStaleSynapses()` removes threads only.
   Harmless today because the graph dies with the process. Once saved, it would grow
   without limit.
4. **Saving `passCount` slows all learning for good.** The learning rate falls with
   total passes, whichever thread they were on. Ten misses take a new lighthouse's
   floor from 0.32 to about 0.291. After 1,000 passes on other threads, the same ten
   misses take it only to about 0.316. A lighthouse is asked rarely, so it could
   become almost permanent by another route. Options: count passes per node, or set a
   minimum rate. Raise this with Mazze. Do not settle it silently.
5. **Saved numbers will change meaning.** New epochs will measure prediction error
   against a learned prior and not against a reset one. Old and new epochs are not
   comparable. Mark where the change happens.

**Tests that must exist, each shown to fail without the change**
- Priors, links and `passCount` survive a manager restart
- A revisited thread is still linked to the lighthouse after a restart
- An old-format session file loads with its threads and epochs intact
- The schema hash matches a value fixed in the test
- An evicted thread leaves nothing in the saved graph
- A new lighthouse still starts a fresh graph
- A stale or damaged snapshot falls back to seeding and loses no history

**Done when** the full suite passes on macOS, the app target builds and no weight
changes. Nothing reads the graph yet, so the user should see no difference.

## PR B: signal and wiring

Start only after PR A is reviewed and the open questions are answered.

- **The question is printed and never read.** `EdgarIntervention.render` shows four
  choices and the program ends.
- **Do not block on input.** The CLI also takes its query from standard input. A
  prompt that waits would hang pipes and scripts. Ask only in an interactive terminal,
  or add a separate command that records the answer.
- **Say that the answer counts.** The person should know that it moves the floor.
- **Never infer the answer.** Track A ADR-002 rules out cursor, scroll, camera and mood.
- **Never replace the lighthouse automatically.** "The goal has changed" may offer to
  set a new one. The person confirms (Track A ADR-001).
- **The fixed 0.4 is read in four places:** `finalWeight`, `lighthouseNeedsResync` and
  both Referees. Changing only the first breaks the re-sync check: it needs a weight
  of at least 0.4, and a new earned floor is 0.32. Nothing calls that check
  yet, so no test will catch it.
- **Tests in `Tests/DecayWeightTests.swift` pin the fixed floor.** Update them on
  purpose and say so.
- **Known bias.** Edgar asks only when rot is high, so a lighthouse that works quietly
  is never credited. Record it as a limit.

## Rules

- Do not edit `FALSIFICATION.md` or `docs/study/PREREGISTRATION-v2.md`.
- Do not add a `Signed-off-by: Mazze` line unless he directs it. It triggers a study
  observation.
- The study ledger is separate from this code. Keep it that way (ADR-006).
- Branch from PR #72, or from `main` once it has merged. Mazze uses jj.
- PRs #67 and #68 are open and move the package to Swift 6 mode. Check for overlap.
- Leave the pull requests open for him to merge.
- Pace the work. Do not fan out to parallel agents.

## What is verified and what is not

- **Verified:** every code claim above was read in the source on this branch. Traps 1
  and 2 were reproduced with small programs. The numbers in trap 4 are arithmetic from
  the code's constants for one lighthouse with no neighbors.
- **Tested on Linux only:** 263 tests, without the app target. One URL test fails there,
  and it fails on `main` too.
- **Not verified:** macOS, the app target, and any session file on Mazze's machine.
