# Failure report - supervisor-upstream-wait - Codex cycle 1 P1 (Phase 4)

Status: **STOPPED at Phase 4 (Codex cycle 1, e34bb6e)** per WALKAWAY_BUILD_PROTOCOL "Codex review finds a P1 issue". No fix applied.
Phases 0-3 are complete and committed (a05b480, 5e79103, 47f84a5, e34bb6e); the live smoke passed (handoff/phase-3-report-supervisor-upstream-wait.md).

## Findings (handoff/codex-review-supervisor-upstream-wait.md)
- **[P1] Handle overdue sources for existing active gaps** - lib/data.sh:561-565. In data_detect's upstream routing,
  `overdue:OPEN` / `overdue:REPULLING` (and `overdue:` OPEN+need_operator) match no case. Path: a gap opens normally
  because the upstream check errored (Decision 2 fallback, test U-d) or because the check returned no row; the source
  stays unpublished past anchor + lag + grace. The gap keeps re-pulling, fails twice, and goes to the data operator,
  which can queue a fix build for data Amazon never posted - the exact noise this build removes, and a wasted build.
  (Not reachable for the live 12/17 gap: it migrates to AWAITING_SOURCE on the first tick after merge, deadline 12-22 11:00.)
- **[P2] Reopen source-escalated gaps when the signal row disappears** - lib/data.sh:567. `unknown:ESCALATED` (no source
  row, no error) on a `source_escalated` gap is not handled, so it stays ESCALATED with no re-pull and no operator, while
  the yaml header promises "no row = unknown = the normal flow".

## Proposed fix (in scope: lib/data.sh data_detect only; ~10 lines)
1. P1: add a case arm
   ```
   overdue:OPEN|overdue:REPULLING)
     # source still unpublished at the grace deadline: our pulls cannot help -> the source escalation, not the operator
     if [[ "$(jq -r '.need_operator // false' <<< "$g")" == true ]] && _data_operator_alive "$name"; then :; else src_esc+=("$p"); fi ;;
   ```
   The existing src_esc block already sets need_operator false + source_escalated + one high line. Leave
   `overdue:ESCALATED` (operator-escalated: Jim already has one question - no second high line) and `overdue:FIXING`
   (a fix build is in flight) unchanged; document both in the AWAITING_SOURCE comment block.
2. P2: widen the reopen arm to `published:AWAITING_SOURCE|unknown:AWAITING_SOURCE|published:ESCALATED|unknown:ESCALATED`.
   The existing guards already keep non-source-escalated ESCALATED gaps and upstream ERRORS out (only "no row" reopens).
3. Regressions in tests/test-data-upstream.sh, each failing on e34bb6e:
   - U-g: cc 12-17 opens via an upstream error (12-19 11:30), errors continue, then 12-22 11:00 the check returns
     [{"earnings":0}] -> exactly one high "still not posted ... Our pulls are working" line, source_escalated, need_operator
     false, no operator call, no further run-now on later ticks.
   - U-g2: same with the gap REPULLING at the deadline (verify pending) -> same single escalation, the pending verify does not
     burn a try or hand off.
   - U-h: source-escalated 12-17 (from U-c) then the upstream query returns [] -> OPEN from failed_tries 0, run-now fires once.
4. Re-run all gates (shellcheck 0, all suites; jobs-states = baseline), then Codex cycle 2 (final), PR, CI, build report.

## Gates at stop
- shellcheck -S warning: 0
- data-gaps 38/38, data-operator 25/25, data-repull 92/92, data-upstream 40/40, died-done 12/12, job-operator 37/37,
  operator 68/68, parse 7/7, supervisor-states 18/18; jobs-states 22/38 = pre-existing baseline (jobs.yaml disables
  bf-daily/spc on main; FAIL list identical, evidence/baseline-jobs-states-preexisting-fails.txt)
- git: clean after this commit (untracked package-lock.json predates the build, not ours)

## Recommendation
Approve the proposed fix as a RESUME DIRECTIVE (in scope, non-PROTECTED, lib/data.sh + its test only). No live write,
no credential, no spend. Nothing under ~/.walkaway-cli was written by this build; the live 12/17 gap stays ESCALATED
until the merged code's first tick.
