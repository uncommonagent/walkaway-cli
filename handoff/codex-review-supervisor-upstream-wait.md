# Codex review - supervisor-upstream-wait

## Cycle 1 - `codex review --base main` at e34bb6e (2026-12-19 12:58 EST)
Raw output (diff echo + verdict): handoff/supervisor-upstream-wait-evidence/codex1-raw.txt

```
codex
The upstream state routing omits existing active gaps that become overdue and source-escalated gaps whose signal disappears. Both cases can leave gaps in the wrong remediation flow.

Full review comments:
- [P1] Handle overdue sources for existing active gaps — /Users/jimross/Projects/walkaway-cli-supervisor-upstream-wait/lib/data.sh:561-565
  If a gap is already OPEN, REPULLING, or ESCALATED when its upstream check first returns `overdue`—for example, after an upstream outage lasts through the grace deadline—none of these cases matches it. The gap therefore continues through the existing re-pull or operator flow instead of receiving the source-specific escalation, potentially launching unnecessary fixes for data the source has not published.
- [P2] Reopen source-escalated gaps when the signal row disappears — /Users/jimross/Projects/walkaway-cli-supervisor-upstream-wait/lib/data.sh:567-567
  If an already source-escalated gap later gets an empty upstream result, its status is `unknown`, but `unknown:ESCALATED` is not handled here. The gap remains ESCALATED indefinitely without re-pulling or an operator, even though an absent signal row is supposed to return the gap to normal processing.
rc=0
```

## Triage
- P1 (overdue for an already OPEN/REPULLING gap): valid. STOP per protocol -> failure-report-supervisor-upstream-wait-codex.md with the proposed fix.
- P2 (unknown:ESCALATED for a source-escalated gap whose signal row disappears): valid, 1-branch fix, bundled into the same proposal.

## Cycle 1 resolution (approved RESUME DIRECTIVE, commit 1cd6f38)
- P1 fixed: `overdue:OPEN|overdue:REPULLING` -> the single source escalation (skipped while a live data operator decides);
  the escalation drops a pending verify_at (never a failed try) and a void operator_gaps hand-off.
- P2 fixed: reopen arm widened to `unknown:ESCALATED`; operator-escalated gaps and upstream query ERRORS keep their state.
- Regressions U-g, U-g1, U-g2, U-h, U-h2, U-h3: 13 FAIL on e34bb6e, 58/58 after
  (evidence/upstream-cycle1-fix-fail-on-e34bb6e.txt, upstream-cycle1-fix-pass-after.txt).
- U-h note: at the real deadline (12-22, age 5) no run-now covers the age (run-now cc = ages 1-2), so U-h checks the
  clean-slate reopen and U-h2 proves "run-now fires exactly once" with a grace_days 0 copy of series.yaml (deadline 12-19 11:00, age 2).

## Cycle 2 (FINAL) - `codex review --base main` at 1cd6f38 (2026-12-19 13:11 EST)
Raw output: handoff/supervisor-upstream-wait-evidence/codex2-raw.txt

```
codex
Previously alerted gaps can be closed without a resolution notification after they enter the new waiting state.

- [P2] Notify on closure of previously alerted gaps — lib/data.sh:552-552
  When an existing OPEN, REPULLING, or ESCALATED gap is migrated to AWAITING_SOURCE, it may already have generated an
  alert. If its rows subsequently land while waiting, this branch closes it silently, leaving the recipient without a
  resolution to the earlier alert. Preserve whether the gap was previously announced and suppress the CLOSED
  notification only for gaps that were silent from their creation.
rc=0
```

### Triage
- 0 P1. One P2. It is valid and applies to the live 12/17 gap, which already sent Jim an ESCALATED question. FIXED
  (3 lines): a gap that moves into the wait from OPEN, REPULLING, or ESCALATED is marked `announced`. Only an
  AWAITING_SOURCE gap without `announced` closes quietly.
- Regression U-f3 (the live ESCALATED shape is migrated, then rows land, giving exactly one CLOSED line): 2 FAIL on
  1cd6f38, pass after (evidence/upstream-cycle2-fix-fail-on-1cd6f38.txt, upstream-cycle2-fix-pass-after.txt).
- Cycle cap reached (2/2). No third cycle.
