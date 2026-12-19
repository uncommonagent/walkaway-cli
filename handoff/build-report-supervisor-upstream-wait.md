# Build Report: supervisor-upstream-wait

Branch `feature/supervisor-upstream-wait`, PR #4 (https://github.com/uncommonagent/walkaway-cli/pull/4): OPEN, CLEAN, MERGEABLE.
Plan: handoff/build-plan-supervisor-upstream-wait.md. Evidence index: handoff/supervisor-upstream-wait-evidence/MANIFEST.md.

Build started: 2026-12-19 12:29 ET (Phase 0 commit a05b480). Build ended: 2026-12-19 ~13:25 ET.
Status: COMPLETE. The build stopped once on a Codex cycle-1 P1; the operator approved the fix and the build resumed.

## TL;DR
- **A gap whose source hasn't published yet now waits silently.** The new `upstream_ready` field in series.yaml asks
  the source "have you posted this day?" (one read-only GET). For cc/spc that source is connect_summary offsite
  earnings > 0 per program.
  - **Source not posted:** AWAITING_SOURCE, with no ping, no re-pull, no try and no operator.
  - **Source posts:** the gap goes OPEN with failed_tries 0, the normal flow.
  - **Still not posted 3 days past the normal lag:** ONE high line, e.g. "Amazon Creator Connections (Affiliate+)
    earnings still not posted for 12/17, 5 days later (normal lag 2). Our pulls are working. Ask Amazon, or keep
    waiting?" No operator.
  - **The check itself errors:** today's behavior, and the error counts in error_ticks.
- **The live 12/17 escalation clears itself on the first tick after merge.** It moves ESCALATED -> AWAITING_SOURCE,
  silently. This was proven against a copy of the live state with live GETs at 13:19 ET.
  - If Amazon posts 12/17 and the rows land, Jim gets one CLOSED line, because he already saw the escalation.
  - If Amazon still hasn't posted by 12-22 11:00, Jim gets the plain one-line question.
- **Noise audit (7 days):** 16 of 23 high-priority pings were not real issues. This build removes the
  source-not-published class. The other classes are logged to ROADMAP (below).
- **Gates:** shellcheck 0. data-upstream 60/60, and every regression fails on the code before its fix. All other
  suites are green. Codex ran 2 cycles: 1 P1 + 2 P2 found, all fixed.
- **Jim:** nothing to decide. The merge gate handles PR #4.

## Acceptance criteria
| AC | Status | Evidence (handoff/supervisor-upstream-wait-evidence/) |
|---|---|---|
| AC1 tests (a)-(f) pass; every pre-existing tests/test-data-*.sh passes | PASS | `phase2-test-data-upstream-on-main.txt` (26 fail on main) / `phase2-test-data-upstream-after.txt`; final `upstream-cycle2-fix-pass-after.txt` 60/60; `cycle2-fix-all-suites.txt` |
| AC2 12/17 cc AWAITING_SOURCE with upstream earnings 0; no trigger/ntfy | PASS | `phase3-live-check.txt`, `phase3-live-dump.txt`, `phase3-dry-tick.txt` (12:56); `cycle1-fix-live-dry-tick.txt` (13:06); `final-live-dry-tick.txt` (13:19, final code) |
| AC3 series.yaml header documents upstream_ready | PASS | `data/series.yaml` header block |
| AC4 Phase 0 audit classifies every high/escalated line of 7 days | PASS | `phase0-noise-audit.md` (47 lines), `phase0-upstream-probe.txt` |

## Phase 0 noise audit (12-12 12:17 .. 12-19 12:17 ET; full table in phase0-noise-audit.md)
| class | lines | of which high |
|---|---|---|
| real | 10 | 7 |
| source-not-published | 4 | 2 |
| self-resolved | 6 | 2 |
| duplicate | 27 | 12 |
| **total** | **47** | **23** |

### Other noise sources found
| Source | Lines | Disposition |
|---|---|---|
| Amazon Affiliate+ (cc) not posted (#46 #47) | 2 | **FIXED** by `upstream_ready`. spc gets the same check because the same signal is verified, though it was not noisy in this window. |
| pulse-weekly-stats mid-rewrite (#34 #35) | 2 | ROADMAP. Same pattern, but there is no verified source-published signal (the cron writes the counted table itself). |
| Host network outage 12-15 04:37-09:54 (#16-#21, #24-#28) | 11 high | ROADMAP: one "Mini cannot reach Supabase" line when every source fails in the same tick. About half are jobs checks, which were out of scope. |
| spc job daily re-ask (#8 #9 #14 #15) | 4 | ROADMAP. jobs.yaml is out of scope, and the job is already disabled on main. |
| Open-gap / "waiting for Jim" heartbeats | 13 | Default priority by design. Unchanged. |
| Stale `last_action` after count errors clear (found in Phase 3) | - | ROADMAP. Cosmetic: status column only. |

## Phases executed
| Phase | Commit | Result |
|---|---|---|
| 0 Noise audit + probe (read-only) | a05b480 | 47 lines classified. connect_summary earnings > 0 separates posted from not-posted across 38 known-good days for both programs, so the stop rule was not hit. |
| 1 Implementation | 5e79103 | `upstream_ready`, AWAITING_SOURCE, grace escalation, Decision-4 migration, status/dump/heartbeat. shellcheck 0. |
| 2 Tests | 47f84a5 | tests/test-data-upstream.sh (a)-(f): 40/40 after, 26 fail on main. (e) is byte-identical to main over 17 ticks. |
| 3 Live dry check (smoke) | e34bb6e | 12/17 cc rows 0, upstream `[{"earnings":0}]` -> AWAITING_SOURCE. 12-15/12-16 ok (47/29), spc 12-17 ok (98). 0 triggers, 0 ntfy. |
| 4 Codex cycle 1 | d81ce9b STOPPED -> 337105e approved -> 1cd6f38 | P1 overdue OPEN/REPULLING + P2 unknown:ESCALATED fixed. 13 FAIL on e34bb6e, 58/58 after. |
| 4 Codex cycle 2 (final) | eaea3fd | 0 P1. 1 P2 fixed (announced gaps get their CLOSED line), U-f3 (2 FAIL on 1cd6f38). 60/60. |
| PR | #4 | OPEN, CLEAN, MERGEABLE. No CI configured in this repo. |

## Files changed (main...HEAD, code: 5 files +544/-11; the rest is handoff/evidence)
- **Phase 0:** handoff only (audit, probe, jobs-states baseline).
- **Phase 1:**
  - lib/data.sh: `_upstream`, `_upstream_deadline`, `_waiting_on`, `_upstream_verdict`, data_check upstream fields,
    data_detect routing, quiet CLOSED, status/dump/heartbeat.
  - data/series.yaml: header doc plus the cc/spc `upstream_ready` entries.
  - README.md: one row.
- **Phase 2:** tests/test-data-upstream.sh (new).
- **Phase 3:** evidence only.
- **Phase 4:**
  - lib/data.sh: cycle-1 overdue/reopen arms and the cycle-2 `announced` flag.
  - tests/test-data-upstream.sh: U-g, U-g1, U-g2, U-h, U-h2, U-h3, U-f3.
  - ROADMAP.md: follow-ups.
  - handoff/codex-review-supervisor-upstream-wait.md.

## Migrations applied
None (no database). The state migration (Decision 4) runs on the first live supervisor tick after merge. Nothing
under ~/.walkaway-cli was written by this build.

## Tests added
tests/test-data-upstream.sh, 60 checks, all using stubbed GETs, the trigger/operator stubs and ntfy disabled:
- (a) U-a, U-a2: silent wait, for cc and spc.
- (b) U-b: flip -> run-now once, tries 0.
- (c) U-c: one escalation at the deadline, no repeat.
- (d) U-d, U-d2, U-d3: an upstream error or missing row follows today's flow, and error_ticks counts.
- (e) U-e: byte-identical to main for series without upstream_ready.
- (f) U-f, U-f2, U-f3: migration of the live state shape, quiet close, and a CLOSED line for announced gaps.
- Cycle-1 regressions:
  - U-g: OPEN at the deadline.
  - U-g1: OPEN with a dead operator hand-off.
  - U-g2: REPULLING with a pending verify.
  - U-h, U-h2: a source-escalated gap reopens on [].
  - U-h3: guard, an operator-escalated gap stays.

## Codex review summary
- **Cycle 1:** found a P1 and a P2.
  - P1: an overdue OPEN/REPULLING gap would still re-pull and go to the operator.
  - P2: a source-escalated gap never reopened on "no row".
  - The build stopped, the operator approved the proposed fix, and the fix went in with regressions.
- **Cycle 2 (final):** 0 P1 and one P2: a gap migrated into the wait after an alert closed silently. Fixed with a
  regression. The cap of 2 was reached.
- **Note on U-h:** the directive asked for "run-now fires exactly once" after the reopen, but at the real deadline
  (age 5) no run-now covers the age (cc run-now = ages 1-2). U-h checks the clean-slate reopen at the real deadline;
  U-h2 proves the single run-now with a grace_days 0 yaml copy.
  - In production, a source-escalated gap that reopens at age 5+ with "no row" goes to the data operator (no re-pull
    path), which is today's flow for a gap that old.

## Smoke test results (real system)
- **Live GETs (13:06 ET):**
  - amz-creator-connections: 12-17 missing rows=0, upstream=waiting value=`[{"earnings":0}]`, deadline 2026-12-22
    11:00. 12-16 ok 29, 12-15 ok 47, 12-14 ok 40, 12-13 ok 40.
  - amz-sponsored-products: 12-17 ok 98, 12-16 109, 12-15 111. No gaps.
- **Final-code dry tick (13:19:41 ET):** run on a copy of the live state.
  - Before: `{"state":"ESCALATED","need_operator":true,"failed_tries":2,"reason":"re-pull failed twice (run-now cc)"}`.
  - After: `{"state":"AWAITING_SOURCE","need_operator":false,"announced":true,...,"deadline":"2026-12-22 11:00"}`.
  - 0 triggers, 0 ntfy, 0 operator calls. Live ntfy.log 651 -> 651. The live gap is still ESCALATED: the main-checkout
    supervisor owns it until merge.
- **Phase 3 dump (12:56 ET):** 20 watched series PASS, amz-creator-connections GAPS 1 (the 12/17 wait).

## Known issues / deferred
- The ROADMAP items in the noise table: pulse-weekly-stats, network-outage fan-out, spc re-ask, stale last_action.
- tests/test-jobs-states.sh has 16 failures on main as well: they replay jobs.yaml with bf-daily/spc disabled. The FAIL
  list is identical to the baseline, and jobs monitoring is out of scope.
- Untracked package-lock.json in the worktree predates the build. It was not committed.

## Branch / PR
feature/supervisor-upstream-wait @ eaea3fd (plus this report commit). PR #4: OPEN, mergeable, not merged.

## CI result
No CI is configured for this repo (no .github/workflows). `gh pr checks` reports no checks. mergeStateStatus CLEAN,
mergeable MERGEABLE (13:21 ET). The local gates above stand in for CI, as on PR #3.

## What Jim should do next
Nothing. After the merge gate merges PR #4, the next supervisor tick moves the 12/17 cc gap to AWAITING_SOURCE
silently. Expect either one CLOSED line when Amazon posts and the rows land, or one plain question at 12-22 11:00 if
Amazon still hasn't posted.
