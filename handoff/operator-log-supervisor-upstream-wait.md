# Operator log - supervisor-upstream-wait

Every supervisor/operator decision for this build, newest last.

## 2026-12-19 12:59 ET - TRIAGE: APPROVE (1/3)
Report: /Users/jimross/Projects/walkaway-cli-supervisor-upstream-wait/handoff/failure-report-supervisor-upstream-wait-codex.md
Rationale: Codex cycle 1 P1 is valid. I checked lib/data.sh:556-584: the case statement has no arm for overdue:OPEN or overdue:REPULLING, so a gap opened through the error fallback keeps re-pulling and can reach the operator for data Amazon never posted, which is the noise this build exists to remove. The P2 gap (unknown:ESCALATED) is also real. The proposed fix changes only data_detect plus tests/test-data-upstream.sh and reuses the existing src_esc block and guards, so it stays inside Plan Decision 2. It involves no Supabase write, no ntfy, no ~/.walkaway-cli state, no credentials and no spend. This is cycle 1, so one Codex cycle is left under the cap.
Directive written to the plan:
RESUME DIRECTIVE (operator, Codex cycle 1 P1 + P2) - supervisor-upstream-wait

What failed: Codex cycle 1 at e34bb6e found two problems in lib/data.sh data_detect. P1: overdue:OPEN and overdue:REPULLING match no case arm, so an already-active gap whose source is still unpublished at the grace deadline keeps re-pulling and goes to the data operator. P2: unknown:ESCALATED on a source_escalated gap is not handled, so the gap stays ESCALATED forever.

Fix (lib/data.sh only, written atomically with tmp + mv):
1. P1: in the upstream case statement (around lines 556-584), add this arm:
   overdue:OPEN|overdue:REPULLING)
     if [[ "$(jq -r '.need_operator // false' <<< "$g")" == true ]] && _data_operator_alive "$name"; then :; else src_esc+=("$p"); fi ;;
   Keep the existing src_esc block as the only escalation path: need_operator false, source_escalated true, one high line, no operator.
   Leave overdue:ESCALATED (operator-escalated) and overdue:FIXING unchanged.
   Document all four overdue cases in the AWAITING_SOURCE comment block.
   Make sure that a gap moved to source-escalated ESCALATED in this tick is skipped by the downstream re-pull/verify/operator handling in the same tick and on later ticks. A pending verify_at must not burn a try or hand off.
2. P2: widen the reopen arm to:
   published:AWAITING_SOURCE|unknown:AWAITING_SOURCE|published:ESCALATED|unknown:ESCALATED
   Keep both existing guards as they are: non-source-escalated ESCALATED gaps are skipped, and an upstream query ERROR does not reopen.
3. Regressions in tests/test-data-upstream.sh. Each must FAIL on e34bb6e and PASS after the fix. Use the stubbed GETs and the ntfy stub only.
   - U-g: cc 12-17 opens through an upstream error at 12-19 11:30 and the errors continue. At 12-22 11:00 the check returns [{"earnings":0}]. Expect exactly one high "still not posted ... Our pulls are working" line, source_escalated true, need_operator false, no operator call, and no run-now or repeat line on the next 2+ ticks.
   - U-g2: same as U-g, but the gap is REPULLING with a pending verify at the deadline. Expect the same single escalation; the verify does not increment failed_tries and does not hand off.
   - U-h: a source-escalated 12-17 gap (from the U-c setup), then the upstream query returns []. Expect OPEN with failed_tries 0 and run-now firing exactly once. Add a guard case: an operator-escalated (not source_escalated) ESCALATED gap with an [] result stays ESCALATED.
   Archive the fail-on-e34bb6e and pass-after outputs under handoff/supervisor-upstream-wait-evidence/ (e.g. upstream-cycle1-fix-fail-on-e34bb6e.txt and upstream-cycle1-fix-pass-after.txt).

Re-run all gates:
- shellcheck -S warning: 0
- all suites: data-gaps, data-operator, data-repull, data-upstream (40 + new), died-done, job-operator, operator, parse, supervisor-states
- jobs-states FAIL list identical to evidence/baseline-jobs-states-preexisting-fails.txt

Do not touch ~/.walkaway-cli state, Supabase writes, or live ntfy.

Then run Codex cycle 2. It is the FINAL cycle and is appended to handoff/codex-review-supervisor-upstream-wait.md. If cycle 2 returns a P1, stop and write a failure report; do not start a third cycle.

Then open the PR, get CI green, and update the build report LAST. The build report must include the Phase 0 audit table, the other noise sources, and this fix.

Then continue the plan from the build log; do not redo committed phases (0-3 at a05b480..e34bb6e).
