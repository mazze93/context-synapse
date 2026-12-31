# ADR-007: Signed Error and Mean-Preserving Widening

**Status:** Proposed, 2026-12-24
**Drafted by:** Claude, for Mazze's decision
**Amends:** Track B ADR-004 (decay amplifier)
**Leaves in force:** Track B ADR-003 (the lighthouse earns its floor)
**Revised:** 2026-12-24, same day. The fixed-floor decision was withdrawn. See the end.

## Context

**1. The error term punishes modesty.** ADR-004 multiplies decay by
`1 + |predicted − observed| · 1.2`. Predicting 0.9 and delivering 0.0 costs 2.08×.
Predicting 0.1 and delivering 1.0 also costs 2.08×. The stated target is
overconfident context, and the second case is its opposite.

**2. Widening lowered the mean.** `widenUncertainty` added to beta alone. That
moves the mean, contrary to its own documentation, and for an uninformed prior
it lowers the variance too. The 2026-11-27 codegraph review found this first.

## Decision

1. Decay is amplified by overprediction only:
   `λ *= 1 + max(0, predicted − observed) · errorDecayAmplifier`.
   `predictionError` stays unsigned, because the instability flag and the
   propagation step care about surprise in either direction.
2. `widenUncertainty` scales both counts by one factor. The mean holds and the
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

- Repeated errors nearby use up an anchor's evidence weight, so its prior gets
  easier to revise while its mean holds. If that proves too loose, cap the loss.
- **P1 describes the formula this ADR changes.** Run 2 is pre-registered on the old
  one and says any change needs a new pre-registration. See
  `docs/study/PREREGISTRATION-v3-DRAFT.md`.

## Checks

- `Tests/AnchorAndErrorSignTests.swift`: the tie at the floor, an anchor that rises
  and falls only on its own outcomes, the sign of the error, and an anchor's mean under errors elsewhere.
- The same file pins the calibration limit above, so removing it is a visible change.
- `Tests/SynapticCircuitTests.swift`: widening keeps the mean and raises variance.
- Before this change, making `predictionError` one-sided broke no test in the
  circuit and manager suites. The direction of the error was untested.

## Open gap: the earned floor is not wired in

ADR-003 sets the design, though its own status line still says Proposed. The code
does not carry it out yet. `SynapseWeightState`
has used a fixed 0.4 since before ADR-003, and `lighthouseFloor(for:isLighthouse:)`
has never had a caller outside the tests. Three things are missing.

1. **A signal.** `SynapseManager` scores only the thread that was touched. It never
   scores the lighthouse, so nothing can raise or lower its prior.
2. **Memory.** The lighthouse prior is seeded afresh at Beta(8, 2) in every process
   and is not saved in the session. Whatever it earned would be lost on exit.
3. **The wiring.** `finalWeight` and both Referees read the constant.

### Proposed signal: the answer to Edgar's question

Mazze pointed to where to look: an unfinished essay of his that asks what counts as
a valid signal, and who gets to decide. The published lighthouse essay says when to
look: every time context "is asked to contribute and either does or doesn't."

Edgar already does the asking. When rot is high he shows the goal and the drift and
offers four choices. The program prints them and exits. **Nothing reads the answer.**
A commit shows that something happened. This answer is the person's own judgment of
whether the lighthouse still holds, given at the moment it was called on.

Mazze agreed on 2026-12-24 to split "Continue" in two, with only "the goal has
changed" lowering the floor. The other scores are Claude's suggestion and are not
decided:

| Answer | Reading | Score for the lighthouse |
|---|---|---|
| Return to lighthouse | It was asked and it held | High |
| Continue: the goal has changed | It was asked and it did not hold | Low |
| Continue: this is part of the goal | False alarm. A verdict on Edgar, not on the goal | None (suggested) |
| Promote current task | The person replaced it | None. The new anchor starts its own record |
| Dismiss, or no answer | Says nothing about the goal | None |

Neglect never counts against the lighthouse. Only an answer does.

**What could go wrong**
- Edgar asks only when rot is high. A lighthouse that works quietly is never asked,
  so it earns nothing and its failures are over-sampled.
- Rot is a heuristic and will raise false alarms. That is why "Continue" is split.
- The answers must be typed or clicked. Track A ADR-002 rules out inferring them
  from cursor, scroll, camera or mood, and this proposal does not reopen that.
- A person who knows the answer moves the floor may answer differently. The prompt
  should say that it counts.

## Withdrawn: fixed floors for assigned anchors

The first version of this ADR also decided this:

> An anchor a person assigned keeps `DecayConstants.lighthouseFloor` until that
> person changes or revokes it. `lighthouseFloor(for:isLighthouse:)` stays
> available for floors derived from evidence. It is not to be wired to an
> assigned anchor.

Withdrawn on 2026-12-24 after Mazze challenged it. It took unfinished wiring for a
decision, and it reversed the argument of *The Lighthouse Earns Its Floor* without
citing the essay.

- **The reason was wrong.** It said an earned floor would punish neglect. ADR-003 and
  the essay lower the floor for repeated failure. An untouched anchor is not scored.
  Only the widening bug fixed above could lower its prior.
- **A claim was overstated.** It said the prior "has no route upwards". That is true
  only while nothing scores the lighthouse itself. A good outcome raises it.

The full original is in this branch's history at `e4f6da6`.

## How to reverse

Revert the commit. No persisted schema changes.
