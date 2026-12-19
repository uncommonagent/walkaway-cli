# Evidence manifest - supervisor-upstream-wait

| AC | Evidence (this folder unless noted) |
|---|---|
| AC1 tests (a)-(f) pass; every pre-existing tests/test-data-*.sh passes | `phase2-test-data-upstream-on-main.txt` (26 fail on main), `phase2-test-data-upstream-after.txt` (40/40), `upstream-cycle1-fix-fail-on-e34bb6e.txt` (13 fail) / `upstream-cycle1-fix-pass-after.txt` (58/58), `upstream-cycle2-fix-fail-on-1cd6f38.txt` (2 fail) / `upstream-cycle2-fix-pass-after.txt` (60/60), `cycle2-fix-all-suites.txt` (all suites, final code), `baseline-jobs-states-preexisting-fails.txt` |
| AC2 Phase 3 dump: 12/17 cc AWAITING_SOURCE, upstream earnings 0, no trigger/ntfy | `phase3-live-check.txt`, `phase3-live-dump.txt`, `phase3-dry-tick.txt` (12:56 ET, e34bb6e); re-run on the fixed code: `cycle1-fix-live-dry-tick.txt` (13:06 ET), `final-live-dry-tick.txt` (13:19 ET, final code) |
| AC3 series.yaml documents upstream_ready in the header comment block | `../../data/series.yaml` (header block + amz-creator-connections / amz-sponsored-products entries) |
| AC4 Phase 0 audit classifies every high/escalated line of the last 7 days | `phase0-noise-audit.md` (47 lines: real 10 / source-not-published 4 / self-resolved 6 / duplicate 27), `phase0-upstream-probe.txt` (stop-rule probe) |
| Codex (2 cycles) | `codex1-raw.txt`, `codex2-raw.txt`, `../codex-review-supervisor-upstream-wait.md` |
