# Phase 0 noise audit - supervisor ntfy output, 2026-12-12 12:17 .. 2026-12-19 12:17 ET (read-only)

Sources (nothing changed in this phase):
- `~/.walkaway-cli/logs/ntfy.log` - every line the supervisor/operators sent, with priority (647 lines total). This is
  the primary source: `supervisor.log` (520 lines) holds the same transitions and was used to cross-check (no
  transition in supervisor.log is missing from ntfy.log in the window).
- `curl -s "https://ntfy.sh/jim-throughline-9k2x7q-builds/json?poll=1&since=168h"` (`since=7d` is rejected by ntfy:
  `{"code":40008,"error":"invalid since parameter"}`) returned 10 messages, oldest 2026-12-19 02:31 ET - the topic
  cache only reaches ~10 h, as the plan expected. Those 10 are all in ntfy.log or come from other publishers
  (Showrunner "Showings pull", "Extension pull error", "CC opt-in SPC") that are outside this supervisor.

Selection: every line with priority `high`, plus every `OPEN` / `ESCALATED` / `FAILED` / `FIXING` line at default
priority (heartbeat "waiting for Jim" reminders included). 47 lines (awk over ntfy.log; recount matches the table rows).

Classes: **real** = a real issue or decision Jim had to see; **source-not-published** = our pulls worked, the
upstream had not published the period yet; **self-resolved** = cleared within its own retries/next pull without
Jim; **duplicate** = repeats a line already sent for the same open cause.

| # | time (ET) | pri | line (trimmed) | class | why / outcome |
|---|---|---|---|---|---|
| 1 | 12-12 13:01 | default | buydown-calculator: ESCALATED - waiting for Jim | duplicate | heartbeat reminder of a build escalation already sent before the window |
| 2 | 12-12 17:01 | default | buydown-calculator: ESCALATED - waiting for Jim | duplicate | same |
| 3 | 12-12 17:30 | default | job spc: FAILED - PARTIAL accepted 79/143 ... diagnosing | real | Amazon rejecting part of the SPC batch daily since 12/9 |
| 4 | 12-12 17:30 | high | job spc: ESCALATED - Amazon has rejected part of the SPC batch every day since 12/9 ... "count OK" or "keep alerting" | real | Jim decision; led to spc-reject-diagnosis (merged 12-15 13:57) |
| 5 | 12-13 09:01 | default | buydown-calculator: ESCALATED - waiting for Jim | duplicate | heartbeat |
| 6 | 12-13 13:01 | default | buydown-calculator: ESCALATED - waiting for Jim | duplicate | heartbeat |
| 7 | 12-13 17:00 | default | buydown-calculator: ESCALATED - waiting for Jim | duplicate | heartbeat |
| 8 | 12-13 17:30 | default | job spc: FAILED - PARTIAL accepted 78/141 | duplicate | same cause as #3, question #4 unanswered |
| 9 | 12-13 17:31 | high | job spc: ESCALATED - Amazon rejected 63 of 141 ... count as OK (yes/no)? | duplicate | re-asks #4 |
| 10 | 12-14 09:00 | default | buydown-calculator: ESCALATED - waiting for Jim | duplicate | heartbeat |
| 11 | 12-14 13:00 | default | buydown-calculator: ESCALATED - waiting for Jim | duplicate | heartbeat |
| 12 | 12-14 13:07 | high | mba-apps-fix: ESCALATED - stopped ... report marks 'Jim decides' | real | build decision |
| 13 | 12-14 17:01 | default | buydown-calculator: ESCALATED - waiting for Jim | duplicate | heartbeat |
| 14 | 12-14 17:31 | default | job spc: FAILED - PARTIAL accepted 77/141 | duplicate | same cause as #3 |
| 15 | 12-14 17:32 | high | job spc: ESCALATED - SPC has ended PARTIAL every day since 12/9 ... | duplicate | re-asks #4 |
| 16 | 12-15 04:37 | high | job extension-reports: ESCALATED - check failed 15 times (state: HTTP curl-failed) | self-resolved | the Mini could not reach Supabase (every source curl-failed); extension-reports OK 08:35 |
| 17 | 12-15 04:37 | high | data bb-showings-daily: ESCALATED - row count failed 15 ticks (curl-failed) | duplicate | same outage as #16 |
| 18 | 12-15 06:31 | high | job showingtime: ESCALATED - check failed 15 times (curl-failed) | duplicate | same outage; showingtime OK 08:35 |
| 19 | 12-15 07:30 | high | data pulse-daily-snapshots: ESCALATED - row count failed 15 ticks (curl-failed) | duplicate | same outage |
| 20 | 12-15 08:31 | high | data pulse-odds-snapshots: ESCALATED - row count failed 15 ticks (curl-failed) | duplicate | same outage |
| 21 | 12-15 08:31 | high | data pulse-events-refresh: ESCALATED - row count failed 15 ticks (curl-failed) | duplicate | same outage |
| 22 | 12-15 09:00 | default | data markable-spend: OPEN - 2026-12-14 missing (0/1 rows) | self-resolved | self-heal wait; CLOSED 19:55 (0 -> 1) |
| 23 | 12-15 09:00 | default | buydown-calculator: ESCALATED - waiting for Jim | duplicate | heartbeat |
| 24 | 12-15 09:54 | high | job cc-optin-am: ESCALATED - check failed 15 times (curl-failed) | duplicate | second curl-failed run of the same outage; next AM run OK 12-16 |
| 25 | 12-15 09:54 | high | job spc: ESCALATED - check failed 15 times (curl-failed) | duplicate | same outage |
| 26 | 12-15 09:54 | high | job extension-reports: ESCALATED - check failed 15 times (curl-failed) | duplicate | same outage (2nd time the same day); OK 11:25 |
| 27 | 12-15 09:54 | high | data markable-spend: ESCALATED - row count failed 15 ticks (curl-failed) | duplicate | same outage |
| 28 | 12-15 09:54 | high | data bb-showings-daily: ESCALATED - row count failed 15 ticks (curl-failed) | duplicate | same outage (2nd time) |
| 29 | 12-15 13:00 | default | data bb-showings-daily: OPEN - 2026-12-14 missing (0/10 rows) | self-resolved | re-pull CLOSED 13:07 (0 -> 21) |
| 30 | 12-15 13:00 | default | data st-showings-forward: OPEN - 2026-12-15 missing (0/4 rows) | self-resolved | re-pull CLOSED 13:07 (0 -> 4) |
| 31 | 12-15 13:00 | default | mba-apps-fix: ESCALATED - waiting for Jim | duplicate | heartbeat of #12 |
| 32 | 12-15 17:00 | default | job cc-optin-am: ESCALATED - still pending: no AM run row yet | duplicate | heartbeat of #24 |
| 33 | 12-15 20:30 | high | cc-tracking-id: ESCALATED - merge gate passed but PR #50 checks not green ... Merge anyway? | real | merge decision |
| 34 | 12-16 00:01 | default | data pulse-weekly-stats: OPEN - 2026-12-07 missing (0/1 rows) | source-not-published | the weekly row was absent mid-rewrite; landed by itself 02:39 ("rows landed (no re-pull by the supervisor)") |
| 35 | 12-16 00:03 | high | data pulse-weekly-stats: ESCALATED - 2026-12-07 under floor (no re-pull path for age 1): confidence medium | source-not-published | same; CLOSED 02:39 without Jim |
| 36 | 12-16 09:01 | default | cc-tracking-id: ESCALATED - waiting for Jim | duplicate | heartbeat of #33 |
| 37 | 12-16 13:00 | default | data bb-showings-daily: OPEN - 2026-12-15 missing (0/10 rows) | real | BrokerBay signed out on the Mini |
| 38 | 12-16 14:32 | high | data bb-showings-daily: ESCALATED - Is BrokerBay signed in on the Mini ...? | real | needed Jim to sign in; CLOSED 12-17 10:41 (0 -> 21) |
| 39 | 12-16 17:01 | default | data bb-showings-daily: 1 open gap(s) 2026-12-15 ESCALATED - ... | duplicate | heartbeat of #38 |
| 40 | 12-18 17:31 | default | job spc: FAILED - UNVERIFIED accepted 140/140 ... still listed 140 | real | new failure mode (Amazon removed SPC opt-in; spc job disabled in d55776d) |
| 41 | 12-18 17:32 | high | job spc: ESCALATED - Amazon answered SUCCESS for all 140 ... (yes/wait) | real | Jim decision |
| 42 | 12-18 20:29 | high | new-reporting-ui: ESCALATED - Builder DIED again after 2 auto-resumes | real | build decision |
| 43 | 12-18 22:14 | default | job extension-reports: FAILED - no success in 26 h: tracking_offsite_today; diagnosing | self-resolved | OK 23:02 (47 min later, next extension pull) |
| 44 | 12-18 22:15 | high | job extension-reports: ESCALATED - Was the Mini's Chrome extension reloaded to 1.9.1 ...? | self-resolved | same; resolved 23:02 without an answer |
| 45 | 12-19 02:36 | high | storefront-content: ESCALATED - ... merge on the DOM-vs-DB evidence, yes/no? | real | merge decision |
| 46 | 12-19 11:00 | default | data amz-creator-connections: OPEN - 2026-12-17 missing (0/3 rows) | source-not-published | Amazon has not posted Affiliate+ 12/17 (connect_summary AFFILIATE_CAMPAIGN offsite earnings 0 on 12/17, > 0 every day 11-09..12-16) |
| 47 | 12-19 11:53 | high | data amz-creator-connections: ESCALATED - The 12/17 Creator Connections pull failed 4 times ... | source-not-published | the target of this build |

## Totals

| class | lines | of which high |
|---|---|---|
| real | 10 (#3 #4 #12 #33 #37 #38 #40 #41 #42 #45) | 7 |
| source-not-published | 4 (#34 #35 #46 #47) | 2 |
| self-resolved | 6 (#16 #22 #29 #30 #43 #44) | 2 |
| duplicate | 27 | 12 |
| **total** | **47** | **23** |

High-priority lines that were not a real issue: 16 of 23 (12 duplicates, 2 self-resolved, 2 source-not-published).

## Noise sources found (same kind as the 12/17 cc escalation, and others)

1. **Amazon Affiliate+ (cc) not posted** (#46 #47) - FIXED by this build: `upstream_ready` on amz-creator-connections.
   amz-sponsored-products gets the same check (same lag, same connect_summary signal: SPONSORED_PRODUCTS offsite
   earnings > 0 on every posted day, see phase0-upstream-probe.txt) - it has not produced noise in the window
   but would on the first late SP day.
2. **pulse-weekly-stats mid-rewrite** (#34 #35) - same pattern (source had not finished publishing the week; rows
   landed 2.5 h later by themselves), but there is NO verified source-published signal for it (the Pulse weekly
   cron writes the table itself; the "signal" would be the row we count). Per Decision 3: not given upstream_ready;
   logged to ROADMAP (candidate: move its ready_by past the cron's rewrite window, or add a quiet wait before the
   operator for "no re-pull path" weekly gaps).
3. **Host network outage = 11 high lines** (#16-#21, #24-#28, 12-15 04:37-09:54): every check on the Mini failed with
   `curl-failed` for every source at once, and each check escalated separately, twice. One cause, 11 high pings.
   Half of these are jobs.yaml checks (out of scope: "No changes to job (jobs.yaml) monitoring"). Logged to ROADMAP
   (candidate: when every source fails in the same tick, send ONE "the Mini cannot reach Supabase" line).
4. **spc daily re-ask** (#8 #9 #14 #15) - a job (jobs.yaml) re-escalating an unanswered question daily. Out of scope
   (jobs monitoring); logged to ROADMAP. The spc job is now disabled (d55776d).
5. **"waiting for Jim" / open-gap heartbeats** (13 lines) - default priority by design (the heartbeat); not changed.
