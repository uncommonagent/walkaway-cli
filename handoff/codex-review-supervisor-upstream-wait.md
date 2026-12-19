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
