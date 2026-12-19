# Phase 4 report - supervisor-upstream-wait (Codex 2 cycles, fixes, PR)

- Cycle 1 (e34bb6e) found a P1 and a P2. The build stopped, the operator approved fix 1 (337105e), and the fix went in
  at 1cd6f38 (lib/data.sh data_detect):
  - `overdue:OPEN|overdue:REPULLING` now gets the single source escalation, skipped while a live data operator is
    deciding.
  - The source escalation drops verify_at and a void operator_gaps.
  - The reopen arm now covers `unknown:ESCALATED` (guards unchanged).
  - The AWAITING_SOURCE comment block documents all four overdue cases.
- Regressions U-g, U-g1, U-g2, U-h, U-h2 and U-h3: 13 FAIL on e34bb6e, 58/58 after.
  - U-h2 uses a grace_days 0 copy of the yaml to prove that run-now fires exactly once. At the real deadline (age 5) no
    run-now covers the age.
  - Documented in codex-review-supervisor-upstream-wait.md.
- Cycle 2 (final, 1cd6f38) found 0 P1 and 1 P2: a gap migrated into the wait after an alert closed silently.
  - Fixed: such gaps are marked `announced`, and only gaps silent from the start close quietly.
  - Regression U-f3: 2 FAIL on 1cd6f38, pass after. No third cycle.
- Gates on the final code (evidence/cycle2-fix-all-suites.txt):
  - shellcheck -S warning 0.
  - data-gaps 38, data-operator 25, data-repull 92, data-upstream 60, died-done 12, job-operator 37, operator 68,
    parse 7, supervisor-states 18.
  - jobs-states FAIL list identical to the baseline.
- Live dry tick on the final code (evidence/final-live-dry-tick.txt, 13:19 ET):
  - The real 12-17 gap went ESCALATED -> AWAITING_SOURCE (announced true) with upstream `[{"earnings":0}]`, deadline
    12-22 11:00.
  - 0 triggers, 0 ntfy, 0 operator calls. Live ntfy.log 651 -> 651.
- ROADMAP.md: added the supervisor-upstream-wait follow-ups. Phase 0 and Phase 3 said they were logged, but they were
  missing from the file. Items: pulse-weekly-stats, network-outage fan-out, spc re-ask, stale last_action.
- Files: lib/data.sh, tests/test-data-upstream.sh, ROADMAP.md, handoff/codex-review-supervisor-upstream-wait.md,
  evidence/{MANIFEST.md, codex2-raw.txt, cycle1-fix-*, cycle2-fix-*, upstream-cycle1-fix-*, upstream-cycle2-fix-*,
  final-live-dry-tick.txt}.
- Nothing was written under ~/.walkaway-cli. No Supabase writes. No live ntfy.
