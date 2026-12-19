# Phase 1 report - supervisor-upstream-wait (implementation)

- `lib/data.sh` (every edit on a /tmp copy, `bash -n` + shellcheck, then cp to `lib/data.sh.tmp.<pid>` + `mv`):
  - `_upstream` (one read-only `_rest_get` per short/missing period) -> `published | waiting | overdue | unknown` with the real rows (`value`), the grace `deadline` and the query; `_upstream_deadline` = anchor + lag_days + grace_days at ready_by; `_waiting_on` = "waiting on <label> since <due date>"; `_upstream_verdict` (dump text).
  - `data_check`: series with upstream_ready add `.upstream` to each short/missing period, `upstream` to each gap and `upstream_errors`; other series' output is unchanged.
  - `data_detect`: new gap + waiting -> AWAITING_SOURCE (silent); new/AWAITING + overdue -> ESCALATED once, priority high, `source_escalated`, no operator ("<label> still not posted for 12/17, 5 days later (normal lag 2). Our pulls are working. Ask Amazon, or keep waiting?"); AWAITING (or source-escalated) + published -> OPEN with failed_tries/tries_today 0; OPEN/REPULLING/ESCALATED + waiting -> AWAITING_SOURCE, need_operator cleared, operator_gaps dropped (Decision 4 migration, skipped while that series' operator is alive); AWAITING + upstream error -> keeps waiting, error counted; AWAITING + no source row -> normal flow; rows landing on an AWAITING gap -> CLOSED silently (`_DGT_QUIET`).
  - Upstream errors count in `error_ticks` (15 in a row escalate once, naming the upstream check); a new gap whose upstream errors opens as today (Decision 2).
  - Heartbeat skips AWAITING_SOURCE; `walkaway status` DATA column shows "12-17 AWAITING_SOURCE (waiting on <label> since <date>)"; dump prints each gap's upstream verdict + real upstream rows.
  - Test seam `WALKAWAY_DATA_UPSTREAM_FIXTURES`; with fixture counts and no upstream fixture the check never goes live (no row -> normal flow), so the existing suites stay hermetic.
- `data/series.yaml`: header documents `upstream_ready` (source, query, predicate, grace_days, label, provider) next to the other fields (AC3); amz-creator-connections (AFFILIATE_CAMPAIGN offsite) and amz-sponsored-products (SPONSORED_PRODUCTS offsite) carry it, columns verified live in Phase 0.
- README data state table: AWAITING_SOURCE row.
- Live read-only sanity: `data.sh check amz-creator-connections` 12:33 -> 12-17 missing, upstream waiting, value `[{"earnings":0}]`, deadline 2026-12-22 11:00.
- Gates: shellcheck 0; data-gaps 38/38, data-operator 25/25, data-repull 92/92, died-done 12/12, job-operator 37/37, operator 68/68, parse 7/7, supervisor-states 18/18; jobs-states 22/38 with the FAIL list identical to the pre-existing baseline.
- Risk: the 12/17 live gap is migrated only by the live tick after merge (Decision 4); nothing under ~/.walkaway-cli was written.
