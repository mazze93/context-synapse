# ADR-007: Assigned Anchors and Signed Error

**Status:** Proposed, 2026-12-24
**Drafted by:** Claude, for Mazze's decision
**Amends:** Track B ADR-003 (lighthouse floor), Track B ADR-004 (decay amplifier)
**Relies on:** Track A ADR-001 (anchors are set only by confirmed user choice)

## Context

**1. The earned floor applies the wrong test to a goal.** ADR-003 derives the
lighthouse floor from the anchor's prior, so an anchor that stops delivering loses
protection. That is right for context whose claim to a place is that it is
useful. A lighthouse is different: under ADR-001 it exists only because a person
chose it. Neglect is not evidence that the person changed their mind. It is the
condition the anchor is there to survive.

`SynapseManager` also observes only the thread that was touched, so an anchor's
prior has no route upwards. A floor derived from it could be lost and never earned.

The shipped `SynapseWeightState` already uses the fixed 0.4 floor. ADR-003 was
never wired in. This ADR makes the shipped behaviour the decision.

**2. The error term punishes modesty.** ADR-004 multiplies decay by
`1 + |predicted − observed| · 1.2`. Predicting 0.9 and delivering 0.0 costs 2.08×.
Predicting 0.1 and delivering 1.0 also costs 2.08×. The stated target is
overconfident context, and the second case is its opposite.

**3. Widening lowered the mean.** `widenUncertainty` added to beta alone. That
moves the mean, contrary to its own documentation, and for an uninformed prior
it lowers the variance too. The 2026-11-27 codegraph review found this first.

## Decision

1. An anchor a person assigned keeps `DecayConstants.lighthouseFloor` until that
   person changes or revokes it. `lighthouseFloor(for:isLighthouse:)` stays
   available for floors derived from evidence. It is not to be wired to an
   assigned anchor.
2. Decay is amplified by overprediction only:
   `λ *= 1 + max(0, predicted − observed) · errorDecayAmplifier`.
   `predictionError` stays unsigned, because the instability flag and the
   propagation step care about surprise in either direction.
3. `widenUncertainty` scales both counts by one factor. The mean holds and the
   variance rises. A prior at `minimumAlpha` cannot widen and is left alone.
   Only synapses observed in the current pass widen their neighbors. Before, an
   old error was replayed on every pass, which would have worn a neighbor's
   evidence away. Found by the automated review of this pull request.

## What this does not fix

- **The new decay rule has nothing to act on yet.** Both collectors record only
  `git.commit`, which always scores 1.0, and predictions are capped at 1.0. So
  nothing is ever overpredicted and the multiplier stays at 1.0. The same fact
  means that, on commit-only data, all of the old rule's extra decay was a charge
  for *under*prediction. The rule needs a collector that also records outcomes
  below 1.0. Found by the automated review of this pull request.
- **Calibrated context is still penalised.** A synapse that promises 0.8 and
  delivers fully 80% of the time is right about itself, yet each miss counts as
  overprediction. Its average multiplier is 1.19 (it was 1.38). Per event the
  expected cost is `p(1 − p) · 1.2`, so this rule halves the old penalty and does
  not remove it. The better quantity is the *mean* signed error over a window,
  `max(0, mean(predicted − observed))`, which is zero for calibrated context. That
  needs stored history the node does not have, so it is left as a decision.
  Found by scoring the reviewer's own forecasts with this rule.
- **The floor does not rank the anchor first.** A fully rotted thread that was
  just committed scores 0.4, a tie with an idle anchor. A partly rotted one
  scores higher. The floor keeps the anchor findable. Catching drift is the job
  of the rot score and the Referee.
- **A commit scores 1.0 whatever it contains.** Utility here measures activity.
- **The circuit is still not wired into the weights.** Nothing here changes a
  weight that users see today.

## Consequences

- An anchor set in error no longer corrects itself. The person has to change it.
  ADR-003 rejected that as "a consent wall, not a safety net". For a goal, consent
  is the point. Surfacing a stale anchor and asking is the better remedy.
- Repeated errors nearby use up an anchor's evidence weight, so its prior gets
  easier to revise while its mean holds. If that proves too loose, cap the loss.
- **P1 and P3 describe the formulas this ADR changes.** Run 2 is pre-registered on
  the old ones and says any change needs a new pre-registration. See
  `docs/study/PREREGISTRATION-v3-DRAFT.md`.

## Checks

- `Tests/AnchorAndErrorSignTests.swift`: the tie at the floor, the anchor that
  cannot rise, the sign of the error, and an anchor's mean under errors elsewhere.
- The same file pins the calibration limit above, so removing it is a visible change.
- `Tests/SynapticCircuitTests.swift`: widening keeps the mean and raises variance.
- Before this change, making `predictionError` one-sided broke no test in the
  circuit and manager suites. The direction of the error was untested.

## How to reverse

Revert the commit. No persisted schema changes.
