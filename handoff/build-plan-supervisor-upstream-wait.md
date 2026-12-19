# Walkaway Build Plan: supervisor-upstream-wait

## Feature name
`supervisor-upstream-wait`

## Branch name
`feature/supervisor-upstream-wait`

## Goal
Jim (12/19): "i really only want real issues escalated." The data supervisor escalated amz-creator-connections 2026-12-17
("failed 4 times ... login-required, empty upload, or something else?") when nothing was broken: Amazon had not posted
Affiliate+ earnings for 12/17 yet. Add an upstream-readiness check so a gap whose source has not published yet waits
silently, re-pulls only once the source has the data, and escalates only if the source is still empty well past its
normal lag. Then audit the last 7 days of supervisor ntfy output and remove any other noise of the same kind.

## Evidence (Claude, 12/19 12:15 ET)
- extension_report_state cc / cc_morning / cc_evening last_error_message: `cc parsed=0 errors=1 inserted=0 bytes=160`
  head = CSV header + one row `Others,Others,Others,0,0,0.0,,0.0,Others,Others`. The extension worked; Amazon's file was empty.
- amazon_connect_summary_daily 2026-12-17: AFFILIATE_CAMPAIGN offsite earnings 0, onsite 0; SPONSORED_PRODUCTS offsite
  1133.70 (posted). 12/15 and 12/16 AFFILIATE_CAMPAIGN offsite = 7652.63 and 5124.29, matching
  amazon_cc_tracking_daily to the cent. So connect_summary is a reliable "has Amazon posted this program for this day" signal.
- State: ~/.walkaway-cli/data/state/amz-creator-connections.json gap 2026-12-17 ESCALATED, need_operator true,
  reason "re-pull failed twice (run-now cc)".

## Decisions (locked)
1. New optional series field `upstream_ready` in data/series.yaml:
   ```
   upstream_ready:
     source: audrey
     query: "amazon_connect_summary_daily?select=earnings&user_id=eq.{audrey_user}&program=eq.AFFILIATE_CAMPAIGN&store_type=eq.offsite&date=eq.{period}"
     predicate: 'any(.[]; (.earnings // 0 | tonumber) > 0)'
     grace_days: 3          # days past (anchor + lag_days) before an empty source becomes a real issue
     label: "Amazon Creator Connections (Affiliate+) earnings"
   ```
   Verify the real column names of amazon_connect_summary_daily with a live GET before writing the query (rule 4).
2. Behavior, for a period that is missing/short past its ready_by on a series with upstream_ready:
   - Run the upstream query (GET only). Predicate false = source not published.
   - Not published and now < anchor + lag_days + grace_days at ready_by: new gap state AWAITING_SOURCE. Silent: no
     ntfy, no re-pull, no try counted, no operator spawn. Re-check each tick.
   - Published: normal flow (OPEN -> REPULLING ...) exactly as today. A gap that was AWAITING_SOURCE enters this flow
     with failed_tries 0.
   - Still not published at the grace deadline: ESCALATED once, priority high, with a plain message, e.g.
     "data amz-creator-connections: ESCALATED - Amazon still hasn't posted Creator Connections (Affiliate+) earnings for
     12/17, 5 days later (normal lag 2). Our pulls are working. Ask Amazon, or keep waiting?" No operator spawn for this case.
   - Upstream query error (HTTP/jq failure): treat as unknown and fall back to today's behavior for that tick (never
     suppress a gap because the check itself broke). Count it in error_ticks like other count errors.
3. Apply upstream_ready to amz-creator-connections (AFFILIATE_CAMPAIGN offsite) and amz-sponsored-products
   (SPONSORED_PRODUCTS offsite). Other series only if the Phase 0 audit finds the same pattern AND a verified
   source-published signal exists; otherwise list them in the report.
4. A gap already in need_operator/ESCALATED when this ships: on the first tick after merge, if its series has
   upstream_ready and the source is not published, move it to AWAITING_SOURCE and clear need_operator (log the
   transition, no ntfy). This clears the current 12/17 escalation without a manual edit.
5. `walkaway status` / data dump shows AWAITING_SOURCE gaps with "waiting on <label> since <date>".

## Phases
### Phase 0: Noise audit (read-only)
Read ~/.walkaway-cli/logs/supervisor.log and the ntfy topic history (curl -s "https://ntfy.sh/jim-throughline-9k2x7q-builds/json?poll=1&since=7d"
may only reach ~12h; the log is the source). List every OPEN/ESCALATED/high-priority line from the last 7 days and classify each:
real issue / source-not-published / self-resolved within its own retries / duplicate. Write
handoff/supervisor-upstream-wait-evidence/phase0-noise-audit.md. Do not change anything in this phase.

### Phase 1: Implementation
lib/data.sh (+ data/series.yaml). Write every lib/ edit atomically (tmp + mv). This build runs in a worktree; the live
supervisor stays on the main checkout until merge.

### Phase 2: Tests
New tests/test-data-upstream.sh (style of test-data-gaps.sh, stubbed source GETs). Each must fail on main and pass after:
- (a) cc period missing, upstream predicate false, inside grace: state AWAITING_SOURCE, zero triggers, zero ntfy lines.
- (b) same period, upstream flips true: next tick goes OPEN -> run-now cc fires once, failed_tries starts at 0.
- (c) upstream still false at the grace deadline: exactly one ESCALATED ntfy (high) with the source-not-published
  wording, no operator spawn; later ticks do not repeat it.
- (d) upstream query errors: behaves exactly as today (gap opens, re-pull path unchanged), error_ticks increments.
- (e) series without upstream_ready: byte-identical state transitions to main for the existing gap fixtures.
- (f) migration: a pre-existing ESCALATED need_operator gap with upstream false moves to AWAITING_SOURCE silently.
All existing tests/test-data-*.sh must still pass. Archive fail-on-main and pass-after outputs under
handoff/supervisor-upstream-wait-evidence/.

### Phase 3: Live dry check (read-only)
Run the data check against live Supabase in dry mode (no triggers, no ntfy, no state writes to ~/.walkaway-cli) for
amz-creator-connections and amz-sponsored-products. Archive the dump: 12/17 cc must show AWAITING_SOURCE with the real
upstream value; 12/15-12/16 ok.

### Phase 4: Codex review (max 2 cycles), then final report
handoff/build-report-supervisor-upstream-wait.md: what changed, Phase 0 audit table, other noise sources found and
whether fixed or logged to ROADMAP.

## Acceptance criteria
- AC1: tests (a)-(f) pass; every pre-existing tests/test-data-*.sh passes.
- AC2: Phase 3 dump shows 12/17 cc AWAITING_SOURCE with upstream earnings 0, and no trigger/ntfy was produced.
- AC3: series.yaml documents upstream_ready in the header comment block alongside the other fields.
- AC4: Phase 0 audit exists and classifies every high/escalated line from the last 7 days.

## Do NOT build
- No changes to audrey-ops-platform or the extension.
- No changes to job (jobs.yaml) monitoring; data series only.
- No writes, deletes, or run-now triggers against Supabase during the build or tests. GETs only.
- Do not touch ~/.walkaway-cli/data/state/* during the build; the migration (Decision 4) happens on the live tick after merge.
- Never send ntfy from tests (use the existing stub).

## Stop rules
- If amazon_connect_summary_daily cannot tell "not posted" from "posted $0" for a program (e.g. rows absent vs 0 look
  identical on known-good days), stop and write a failure report with the probe output.
- Two identical test failures after a fix = wrong diagnosis; stop and report.

## Escalate to Jim
Nothing expected. Spend: none. Credentials: none.
