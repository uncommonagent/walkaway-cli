# walkaway-cli roadmap

## Follow-ups

### supervisor-upstream-wait (2026-12-19, Phase 0 noise audit + Phase 3; logged, not built: out of scope)

- **pulse-weekly-stats mid-rewrite noise.** Audit #34/#35: a weekly gap opened while the Pulse weekly cron was still
  rewriting the week, and the rows landed by themselves 2.5 h later. It is the same pattern as 12/17 cc, but there is
  no verified "source published" signal: the cron writes the table we count. So the series did not get upstream_ready
  (plan Decision 3). Candidates: move its ready_by past the cron's rewrite window, or add a quiet wait before the
  operator for weekly gaps that have no re-pull path.
- **Host network outage = 11 high pings for one cause.** Audit #16-#21 and #24-#28 (12-15 04:37-09:54): every check on
  the Mini failed with curl-failed at once, and each series or job escalated separately. Fix: when every source fails
  in the same tick, send ONE "the Mini cannot reach Supabase" line. About half of these are jobs.yaml checks, which
  this build could not touch.
- **spc job daily re-ask.** Audit #8/#9/#14/#15: a jobs.yaml escalation that nobody answered was asked again every
  day. Out of scope (jobs monitoring). The spc job is disabled on main (d55776d).
- **Stale data last_action after count errors clear.** Phase 3 found amz-sponsored-products with error_ticks 0 but
  last_action still "count error (9): 2026-12-13: HTTP curl-failed". last_action is not refreshed when a run of
  count errors clears on a series with no gaps. Cosmetic: it only affects the status column.

### supervisor-v3-data (2026-11-15, logged by the build, not built: out of scope or owner-repo work)

- **supervisor-v3-data: answering a data ESCALATED.** A data escalation has no plan to write a directive into, so
  today Jim's answer means queuing the owner-repo fix plan by hand. Fix: `walkaway answer <series> "<text>"` re-runs
  the data operator with the answer, which then queues the date-range hook build.
- **supervisor-v3-data: one escalation per cause.** A new gap with the same root cause as an open ESCALATED gap
  (BB 11-14 after 11-09..11-13) got its own diagnosis and a second high-priority ping. Fix: join the new gap into the
  open escalation when the series already has an unanswered one.
- **throughline-app (owner repo): BB login loss is silent.** `maybeRunBbAfterSt` drops needsLogin/bb_error
  (background.js:229, bb-core.js:885-914). The data supervisor catches the gap a day later. The extension should
  report it itself. That needs a throughline-app plan, because it changes how pulls work.

### build-supervisor

Items that remain after build-supervisor's Codex cycle 2. Under the protocol's 2-cycle cap they are logged here and
were not built. Source: handoff/failure-report-build-supervisor-codex-cycle-2.md (Notes).

- **Watcher substring glob.** lib/watcher.sh:74 still matches `failure-report-*<feature>*`, so it can fire on
  another feature's report. The supervisor and operator already use the exact-feature matcher
  `supervisor_failure_report`. Impact today is low, because watchers are suppressed while the supervisor is
  installed. Fix: reuse that helper in the watcher.
- **Feature-name prefix ambiguity.** A feature named `bpo-j` still matches
  `failure-report-bpo-j-phase-5-5-...-phase-0.md`, which is a real report name from another build. Prefix plus
  suffix matching cannot tell the two apart. Fix: put a separator or the full feature id in report names, or
  record the report path in the registry.
- **Protocol report-name doc.** WALKAWAY_BUILD_PROTOCOL.md (~line 457) documents
  `failure-report-<feature>-<phase>.md`. A bare-number suffix such as `-3` would not match the supervisor's
  `-phase*/-codex*/-context*` rule. Every real report seen so far uses `-phase-N` or `-codex`. Fix: make the doc
  say `-phase-N`, or widen the matcher.
- **Relaunch-label ntfy race.** `registry_register` sets `operator_pid` to null on relaunch before the operator
  records its action. As a result, the first RUNNING ntfy after a relaunch can miss the "approved fix N" label.
  This is cosmetic. Fix: have the operator write last_action before it relaunches, or have the supervisor wait for
  it.

### From supervisor-v2-jobs (Codex cycle 2, 2026-11-13)

- **Stale queue-lock takeover race.** `queue_lock` in lib/registry.sh takes over a stale lock (its pid is dead) by
  renaming it aside. Suppose two waiters both see the same dead pid. The first renames the stale lock and makes a
  fresh one before the second runs `mv`. The second then renames away the first waiter's live lock, and both enter
  the launch critical section. This needs a lock holder killed with SIGKILL (or a crash) mid-launch while two other
  launchers for the same repo are waiting. Normal exits release the lock through the EXIT trap. Fix: serialize
  reclamation (a separate reclaim lock), or verify that the renamed directory's pid is the dead pid that was
  inspected and restore it otherwise. Source: handoff/codex-review-supervisor-v2-jobs.md cycle 2.
- **Heartbeat hours default.** lib/supervisor.sh reads `${WALKAWAY_HEARTBEAT_HOURS:-09 13 17}`, so an empty value
  means the default hours, not "off". Tests now use `off`. Consider `${WALKAWAY_HEARTBEAT_HOURS-...}` so that
  empty disables it.
