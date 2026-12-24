# Run 3 Pre-Registration: DRAFT

**Status:** DRAFT, not a registration. It takes effect only if Mazze accepts
ADR-007, fills in the open items and commits it without the word DRAFT.
**Drafted:** 2026-12-24, by Claude.
**Why it exists:** run 2 carries P1 to P4 verbatim and requires a new
pre-registration for any change to them. ADR-007 changes the formulas behind
P1 and P3. Run 1 and run 2 files are not edited.

## Precondition

Run 2 has no recorded collection start in the repository. **Confirm on the
machine that holds the ledger that no eligible run 2 event exists.** If one does,
run 2 finishes, or closes as a deviation, before run 3 is registered.

## Carried over from run 2 unchanged

Construct and sign-off rule, synapse set, window, minimum data, bias controls,
reporting rule, P2 and P4.

## P1, revised: overprediction specificity

**Blocked: not testable with today's collectors.** They record only `git.commit`,
which scores 1.0, and predictions cannot exceed 1.0. Overprediction is therefore
always zero, rho is undefined, and neither falsification condition can be
evaluated. P1b's new-rule arm is constant for the same reason. Do not register
this draft until a collector records outcomes below 1.0 automatically.
`build.failure` (0.2) already exists as an event type and is not collected.

Among synapses with at least 20 observations, early **overprediction**,
`max(0, mean(predicted − observed))` over the first 10 observations, correlates
positively with the amplifier's weight suppression (gamma 1.2 minus gamma 0,
replayed offline). Spearman rho ≥ 0.4.

**Falsified if** rho < 0.2, or its 95% bootstrap CI includes 0.

The mean is taken before the floor at zero on purpose. Flooring each event first
would score calibrated synapses as overconfident (ADR-007, limits).

**P1b, comparison with the old rule.** Replay the same ledger with the unsigned
term. If the two rules order synapses the same way (Kendall tau ≥ 0.95), the sign
makes no practical difference on real traces. Report that as the finding.

## P3, replaced: assigned anchors hold

The old P3 predicted that an under-used lighthouse's floor would decline. ADR-007
says it should not, so the old P3 cannot be carried over.

**P3a, exploratory.** Report the largest share of tracked weight held by threads
other than the anchor on days when the anchor goes untouched. No threshold is
set, because there is no prior estimate to justify one.

**P3b.** Count how often the person changes or revokes a lighthouse. ADR-007 is
the wrong trade if lighthouses go stale and nobody changes them. **Falsified if**
at least half of the lighthouses that are eventually changed had gone untouched
for 14 days or more beforehand.

## Open items for the analyst

- [ ] Accept, change or reject ADR-007, including per-event or windowed error
- [ ] Confirm the precondition
- [ ] Choose an automatically observed outcome below 1.0, or drop P1 and P1b
- [ ] Set or drop the P1b and P3b thresholds. They are proposals with no data behind them.
- [ ] Fix the analysis script before the first observation
