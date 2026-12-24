# Run 3 Pre-Registration: DRAFT

**Status:** DRAFT, not a registration. It takes effect only if Mazze accepts
ADR-007, fills in the open items and commits it without the word DRAFT.
**Drafted:** 2026-12-24, by Claude.
**Why it exists:** run 2 carries P1 to P4 verbatim and requires a new
pre-registration for any change to them. ADR-007 changes the formula behind
P1. Run 1 and run 2 files are not edited.

## Precondition

Run 2 has no recorded collection start in the repository. **Confirm on the
machine that holds the ledger that no eligible run 2 event exists.** If one does,
run 2 finishes, or closes as a deviation, before run 3 is registered.

## Carried over from run 2 unchanged

Construct and sign-off rule, synapse set, window, minimum data, bias controls,
reporting rule, P2, P3 and P4.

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

## P3, restored unchanged

P3 (prior stickiness) is carried over verbatim from `FALSIFICATION.md`. An earlier
version of this draft replaced it, because ADR-007 then proposed a fixed floor. That
proposal is withdrawn.

**Blocked, and in run 2 as well.** P3 needs a lighthouse whose observed utility runs
below 0.4. The collectors record only commits, which score 1.0, so no such case can
occur. P3 needs a signal that scores the lighthouse itself. See ADR-007, open gap.

## Open items for the analyst

- [ ] Accept, change or reject ADR-007, including per-event or windowed error
- [ ] Confirm the precondition
- [ ] Choose an automatically observed outcome below 1.0, or drop P1 and P1b
- [ ] Set or drop the P1b threshold. It is a proposal with no data behind it.
- [ ] Choose the signal that scores the lighthouse, or report P3 as untestable
- [ ] Fix the analysis script before the first observation
