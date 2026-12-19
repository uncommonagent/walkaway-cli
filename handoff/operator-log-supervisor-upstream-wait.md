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

## 2026-12-19 13:24 ET - MERGE GATE: PASS (PR #4)
Verdict: PASS (screenshots opened: 0, JSON parsed: 4, rows spot-checked: 35, CI green: true, Codex closed: true)
Criteria:
- AC1: MET - upstream-cycle2-fix-pass-after.txt: 'Results: 60 passed, 0 failed', with U-a (a), U-b (b), U-c (c), U-d (d), U-e (e, byte-identical to main over 17 ticks, non-vacuous) and U-f (f) all ok. phase2-test-data-upstream-on-main.txt: 14 passed, 26 failed on main. upstream-cycle1-fix-fail-on-e34bb6e.txt: 13 fail before the cycle-1 fix; upstream-cycle2-fix-fail-on-1cd6f38.txt: 58/2 fail before the cycle-2 fix. cycle2-fix-all-suites.txt (13:13): shellcheck 0; data-gaps 38/38, data-operator 25/25, data-repull 92/92, data-upstream 60/60, plus the other suites green. jobs-states shows 22 passed / 16 failed, a FAIL list identical to baseline-jobs-states-preexisting-fails.txt (a pre-existing problem, out of scope). git diff eaea3fd..HEAD touches only handoff/, so the archived runs cover the HEAD code. The tests set WALKAWAY_NTFY_DISABLED=1 (tests/test-data-upstream.sh:18).
- AC2: MET - phase3-live-check.txt (12:56): cc 2026-12-17 missing rows=0, upstream=waiting, value=[{"earnings":0}], deadline 2026-12-22 11:00. 12-15 ok 47 and 12-16 ok 29; spc 12-17 ok 98. phase3-live-dump.txt:61 shows 12-17 AWAITING_SOURCE with upstream rows [{"earnings":0}]. phase3-dry-tick.txt: triggers 0, ntfy 0, operator 0, live ntfy.log 647->647. final-live-dry-tick.txt (13:19, final code): ESCALATED -> AWAITING_SOURCE, need_operator false, 0 triggers, 0 ntfy, 0 operator, live ntfy.log 651->651.
- AC3: MET - data/series.yaml header comment block documents upstream_ready (source, query, predicate, grace_days, label, provider, plus the behaviour) alongside the other fields. The entries are at lines 151-157 (cc, AFFILIATE_CAMPAIGN offsite) and 179-185 (spc, SPONSORED_PRODUCTS offsite).
- AC4: MET - phase0-noise-audit.md classifies 47 lines, 23 of them high: real 10/7, source-not-published 4/2, self-resolved 6/2, duplicate 27/12. I independently grepped the live ~/.walkaway-cli/logs/ntfy.log for high lines from 12-12 to 12-19 and got exactly 23 (lines 526..646). Each one maps to an audit row (#4 #9 #12 #15-#21 #24-#28 #33 #35 #38 #41 #42 #44 #45 #47) with matching time and text.
Findings:
- Info, not blocking: the repo has no CI (no .github/workflows), so gh pr checks shows no checks and statusCheckRollup is []. PR #4 is OPEN and CLEAN at head 164434f. ci_green=true under the same empty-rollup grace rule used at the PR #1-#3 gates.
- Info, not blocking: Codex is closed. Cycle 1 (e34bb6e) found 1 P1 and 1 P2, fixed in 1cd6f38 after operator approval, with 13 regressions failing before the fix and passing after. Cycle 2, the final one (1cd6f38), found 0 P1 and 1 P2, fixed in eaea3fd (U-f3: 2 fail before, 60/60 after). The 2-cycle cap was respected.
- Verification limit: the sandbox blocked me from re-running tests/test-data-upstream.sh and shellcheck. I relied on the archived cycle2-fix-all-suites.txt and upstream-cycle2-fix-pass-after.txt (13:13-13:19), after confirming that git diff eaea3fd..HEAD changes only handoff files.
- Spot check, 35 rows: 12 row counts (cc and spc, 12-12..12-17) in phase0-upstream-probe.txt match phase3-live-check.txt and cycle1-fix-live-dry-tick.txt. Every one agrees: cc 28/40/40/47/29/0, spc 115/136/115/111/109/98. The probe's AFFILIATE_CAMPAIGN offsite earnings for 12-15 (7652.63) and 12-16 (5124.29) match the plan's evidence, and 12-17 is 0. I also traced all 23 high ntfy.log lines to rows in the audit table. I did not re-query Supabase live, because that needs the service-role key.
- Info, not blocking: 0 screenshots, because this build has no UI.
- Info, not blocking: the live 12/17 cc gap stays ESCALATED until the first supervisor tick after merge, which migrates it silently (Decision 4). final-live-dry-tick.txt proves this on a copy of the live state.
