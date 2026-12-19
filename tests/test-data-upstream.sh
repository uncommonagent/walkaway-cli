#!/usr/bin/env bash
# upstream_ready tests (lib/data.sh): a gap whose SOURCE has not published the period waits silently
# (AWAITING_SOURCE), re-pulls only once the source has it, and escalates once (no operator) past the grace deadline.
# Real data/series.yaml entries (amz-creator-connections / amz-sponsored-products) with fixture counts, fixture
# upstream rows (WALKAWAY_DATA_UPSTREAM_FIXTURES), the trigger stub, the operator stub and ntfy disabled: no network,
# nothing live is called, nothing under ~/.walkaway-cli is touched. The 12/17 fixtures mirror the real incident
# (cc 12-17 0 rows; connect_summary AFFILIATE_CAMPAIGN offsite earnings 0 on 12-19, 7652.63 on posted 12-15).
# (e) runs the same non-upstream scenarios through main's lib/data.sh and this tree's and diffs the results.
# shellcheck disable=SC2034  # variables read inside check's eval strings
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0; FAIL=0
ok()   { PASS=$((PASS + 1)); echo "  ok   $1"; }
bad()  { FAIL=$((FAIL + 1)); echo "  FAIL $1"; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

export WALKAWAY_NTFY_DISABLED=1 WALKAWAY_HEARTBEAT_HOURS=off
REAL_YAML="$ROOT/data/series.yaml"
STUB="$ROOT/tests/fixtures/data/trigger-stub.sh"
OPSTUB="$ROOT/tests/fixtures/data/operator-stub.sh"
LIB="$ROOT/lib/data.sh"

fresh() {
  S=$(mktemp -d); mkdir -p "$S/fx" "$S/up"
  export WALKAWAY_HOME="$S" WALKAWAY_DATA_FIXTURES="$S/fx" WALKAWAY_DATA_UPSTREAM_FIXTURES="$S/up" WALKAWAY_DATA_FILE="${1:-$REAL_YAML}"
  export WALKAWAY_DATA_TRIGGER_CMD="$STUB" WALKAWAY_DATA_OPERATOR="$OPSTUB"
  echo '[]' > "$S/guard.json"; export WALKAWAY_DATA_GUARD_FIXTURE="$S/guard.json"
  unset STUB_LAND STUB_RC
}
# seconds pinned to :00 (BSD date -j fills unspecified fields from the wall clock)
at() { export WALKAWAY_DATA_NOW; WALKAWAY_DATA_NOW=$(TZ=America/New_York date -j -f '%Y-%m-%d %H:%M:%S' "$1:00" +%s); }
fill() {
  python3 - "$S/fx/$1.json" "$2" "$3" "$4" <<'PY'
import json, sys, datetime, os
p, a, b, c = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
d = json.load(open(p)) if os.path.exists(p) else {}
x = datetime.date.fromisoformat(a); e = datetime.date.fromisoformat(b)
while x <= e:
    d[x.isoformat()] = c; x += datetime.timedelta(days=1)
json.dump(d, open(p, "w"))
PY
}
# upstream <series> <period> <rows-json>: the source rows the upstream query returns for that period
upstream() {
  python3 - "$S/up/$1.json" "$2" "$3" <<'PY'
import json, sys, os
p = sys.argv[1]; d = json.load(open(p)) if os.path.exists(p) else {}
d[sys.argv[2]] = json.loads(sys.argv[3]); json.dump(d, open(p, "w"))
PY
}
ev() { bash "$LIB" evaluate "$1" >> "$S/sup.log" 2>&1; }
# gst prints false as false (jq's // would swallow it)
gst() { jq -r --arg p "$2" ".gaps[\$p].$3 | if . == null then empty else . end" "$S/data/state/$1.json" 2>/dev/null; }
sget() { jq -r "$2 // empty" "$S/data/state/$1.json" 2>/dev/null; }
ntfy_all() { local n; n=$(grep -c . "$S/logs/ntfy.log" 2>/dev/null); echo "${n:-0}"; }
ntfy_n() { local n; n=$(grep -c "data $1: $2" "$S/logs/ntfy.log" 2>/dev/null); echo "${n:-0}"; }
trig_n() { local n; n=$(grep -c "^$1 " "$S/triggers.log" 2>/dev/null); echo "${n:-0}"; }
op_n() { local n; n=$(grep -c . "$S/operator-calls.log" 2>/dev/null); echo "${n:-0}"; }

CC=amz-creator-connections
LABEL="Amazon Creator Connections (Affiliate+) earnings"

echo "U-a cc 12/17 missing, upstream earnings 0, inside grace -> AWAITING_SOURCE, zero triggers, zero ntfy"
fresh; at "2026-12-19 11:30"
fill $CC 2026-12-01 2026-12-22 7; fill $CC 2026-12-17 2026-12-17 0
upstream $CC 2026-12-17 '[{"earnings":0}]'
ev $CC
check "12-17 state AWAITING_SOURCE" '[[ "$(gst $CC 2026-12-17 state)" == AWAITING_SOURCE ]]'
check "zero triggers (no run-now cc)" '[[ "$(trig_n $CC)" == 0 ]]'
check "zero ntfy lines" '[[ "$(ntfy_all)" == 0 ]]'
check "no try counted, no operator flag" '[[ "$(gst $CC 2026-12-17 tries_today)" == 0 && "$(gst $CC 2026-12-17 failed_tries)" == 0 && "$(gst $CC 2026-12-17 need_operator)" == false ]]'
check "no operator spawn" '[[ "$(op_n)" == 0 ]]'
check "the gap records the real upstream rows + the grace deadline" '[[ "$(gst $CC 2026-12-17 upstream.value)" == "[{\"earnings\":0}]" && "$(gst $CC 2026-12-17 upstream.deadline)" == "2026-12-22 11:00" ]]'
check "transition logged (no ntfy)" 'grep -q "2026-12-17 -> AWAITING_SOURCE - 2026-12-17 waiting on $LABEL since 2026-12-19" "$S/sup.log"'
at "2026-12-19 11:32"; ev $CC; at "2026-12-19 13:00"; ev $CC; at "2026-12-20 11:30"; ev $CC
check "later ticks inside grace: still silent, still no trigger" '[[ "$(gst $CC 2026-12-17 state)" == AWAITING_SOURCE && "$(trig_n $CC)" == 0 && "$(ntfy_all)" == 0 && "$(op_n)" == 0 ]]'
st_line=$(bash "$LIB" status 2>/dev/null | grep "^$CC ")
check "walkaway status: waiting on <label> since <date>" 'grep -q "12-17 AWAITING_SOURCE (waiting on $LABEL since 2026-12-19)" <<< "$st_line"'
check "heartbeat has no line for an AWAITING_SOURCE gap" '! bash "$LIB" heartbeat 2>/dev/null | grep -q "^data $CC"'

echo "U-a2 amz-sponsored-products: same wait on SPONSORED_PRODUCTS earnings"
fresh; at "2026-12-19 11:30"
fill amz-sponsored-products 2026-12-01 2026-12-22 100; fill amz-sponsored-products 2026-12-17 2026-12-17 0
upstream amz-sponsored-products 2026-12-17 '[{"earnings":0}]'
ev amz-sponsored-products
check "spc 12-17 AWAITING_SOURCE, no trigger, no ntfy" '[[ "$(gst amz-sponsored-products 2026-12-17 state)" == AWAITING_SOURCE && "$(trig_n amz-sponsored-products)" == 0 && "$(ntfy_all)" == 0 ]]'

echo "U-b upstream flips true -> next tick OPEN -> run-now cc fires once, failed_tries starts at 0"
fresh; at "2026-12-19 11:30"
fill $CC 2026-12-01 2026-12-22 7; fill $CC 2026-12-17 2026-12-17 0
upstream $CC 2026-12-17 '[{"earnings":0}]'
ev $CC
at "2026-12-19 11:40"; upstream $CC 2026-12-17 '[{"earnings":7652.63}]'; FLIP=$WALKAWAY_DATA_NOW
ev $CC
check "run-now cc fired exactly once, for 12-17" '[[ "$(trig_n $CC)" == 1 ]] && grep -q "^$CC run_now cc 2026-12-17 2026-12-17$" "$S/triggers.log"'
check "it fired on the flip tick (11:40), not before" '[[ "$(gst $CC 2026-12-17 last_try.at)" == "$FLIP" ]]'
check "gap REPULLING with failed_tries 0, tries_today 1" '[[ "$(gst $CC 2026-12-17 state)" == REPULLING && "$(gst $CC 2026-12-17 failed_tries)" == 0 && "$(gst $CC 2026-12-17 tries_today)" == 1 ]]'
check "one OPEN ntfy (the gap is now a real gap), nothing else" '[[ "$(ntfy_n $CC OPEN)" == 1 && "$(ntfy_all)" == 1 ]]'
check "waiting_on cleared" '[[ -z "$(gst $CC 2026-12-17 waiting_on)" ]]'
at "2026-12-19 11:41"; ev $CC
check "no second trigger inside the verify window" '[[ "$(trig_n $CC)" == 1 ]]'

echo "U-c upstream still false at the grace deadline -> exactly one ESCALATED (high), plain wording, no operator"
fresh; at "2026-12-19 11:30"
fill $CC 2026-12-01 2026-12-22 7; fill $CC 2026-12-17 2026-12-17 0
upstream $CC 2026-12-17 '[{"earnings":0}]'
ev $CC; at "2026-12-21 09:00"; ev $CC; at "2026-12-22 10:59"; ev $CC
check "10:59 on 12-22 (1 min before the deadline): still AWAITING_SOURCE, silent" '[[ "$(gst $CC 2026-12-17 state)" == AWAITING_SOURCE && "$(ntfy_all)" == 0 ]]'
at "2026-12-22 11:00"; ev $CC
check "11:00 deadline: ESCALATED, source_escalated, no operator flag" '[[ "$(gst $CC 2026-12-17 state)" == ESCALATED && "$(gst $CC 2026-12-17 source_escalated)" == true && "$(gst $CC 2026-12-17 need_operator)" == false ]]'
check "exactly one ESCALATED ntfy, priority high" '[[ "$(ntfy_n $CC ESCALATED)" == 1 ]] && grep -q "	high	data $CC: ESCALATED" "$S/logs/ntfy.log"'
check "source-not-published wording" 'grep -qF "data $CC: ESCALATED - $LABEL still not posted for 12/17, 5 days later (normal lag 2). Our pulls are working. Ask Amazon, or keep waiting?" "$S/logs/ntfy.log"'
check "no operator spawn, no trigger" '[[ "$(op_n)" == 0 && "$(trig_n $CC)" == 0 ]]'
at "2026-12-22 11:02"; ev $CC; at "2026-12-22 13:00"; ev $CC; at "2026-12-23 11:00"; ev $CC
check "later ticks do not repeat it" '[[ "$(ntfy_n $CC ESCALATED)" == 1 && "$(ntfy_all)" == 1 && "$(op_n)" == 0 && "$(trig_n $CC)" == 0 ]]'
at "2026-12-23 11:30"; upstream $CC 2026-12-17 '[{"earnings":7000}]'; ev $CC
check "Amazon posts after the escalation -> OPEN, run-now from tries 0" '[[ "$(gst $CC 2026-12-17 failed_tries)" == 0 && "$(gst $CC 2026-12-17 source_escalated)" == "" && "$(ntfy_n $CC OPEN)" == 1 ]]'

echo "U-d upstream query errors -> behaves as today (gap opens, re-pull path unchanged), error_ticks increments"
fresh; at "2026-12-19 11:30"
fill $CC 2026-12-01 2026-12-22 7; fill $CC 2026-12-17 2026-12-17 0
upstream $CC 2026-12-17 '{"__error":"HTTP 503 upstream down"}'
ev $CC
check "gap opened and run-now cc fired once (today's path)" '[[ "$(gst $CC 2026-12-17 state)" == REPULLING && "$(trig_n $CC)" == 1 ]] && grep -q "^$CC run_now cc 2026-12-17 2026-12-17$" "$S/triggers.log"'
check "one OPEN ntfy as today" '[[ "$(ntfy_n $CC OPEN)" == 1 ]] && grep -q "data $CC: OPEN - 2026-12-17 missing (0/3 rows)" "$S/logs/ntfy.log"'
check "error_ticks = 1" '[[ "$(sget $CC .error_ticks)" == 1 ]]'
at "2026-12-19 11:32"; ev $CC
check "error_ticks = 2 on the next erroring tick" '[[ "$(sget $CC .error_ticks)" == 2 ]]'
echo "U-d2 an AWAITING_SOURCE gap whose upstream check errors keeps waiting; the error counts; recovery resets"
fresh; at "2026-12-19 11:30"
fill $CC 2026-12-01 2026-12-22 7; fill $CC 2026-12-17 2026-12-17 0
upstream $CC 2026-12-17 '[{"earnings":0}]'; ev $CC
at "2026-12-19 11:32"; upstream $CC 2026-12-17 '{"__error":"HTTP 500"}'; ev $CC
check "still AWAITING_SOURCE, error_ticks 1, no trigger, no ntfy" '[[ "$(gst $CC 2026-12-17 state)" == AWAITING_SOURCE && "$(sget $CC .error_ticks)" == 1 && "$(trig_n $CC)" == 0 && "$(ntfy_all)" == 0 ]]'
at "2026-12-19 11:34"; upstream $CC 2026-12-17 '[{"earnings":0}]'; ev $CC
check "recovered check resets error_ticks" '[[ "$(sget $CC .error_ticks)" == 0 ]]'
echo "U-d3 the upstream query returns no row at all (signal missing) -> normal flow, never a silent wait"
fresh; at "2026-12-19 11:30"
fill $CC 2026-12-01 2026-12-22 7; fill $CC 2026-12-17 2026-12-17 0
ev $CC
check "no source row -> gap opened, run-now fired" '[[ "$(gst $CC 2026-12-17 state)" == REPULLING && "$(trig_n $CC)" == 1 ]]'

echo "U-f migration: a pre-existing ESCALATED need_operator gap with upstream false -> AWAITING_SOURCE silently"
fresh; at "2026-12-19 11:45"
fill $CC 2026-12-01 2026-12-22 7; fill $CC 2026-12-17 2026-12-17 0
upstream $CC 2026-12-17 '[{"earnings":0}]'
true & DEADPID=$!; wait "$DEADPID"
mkdir -p "$S/data/state"
# The live state file's shape on 2026-12-19 (~/.walkaway-cli/data/state/amz-creator-connections.json, 11:53 ET).
jq -n --argjson pid "$DEADPID" '{series: "amz-creator-connections",
  gaps: {"2026-12-17": {state: "ESCALATED", status: "missing", opened_at: 1797696006, rows_before: 0, rows_now: 0, counted_at: 1797700668,
    failed_tries: 2, tries_today: 2, tries_day: "2026-12-19", since: 1797699201,
    last_try: {at: 1797697561, method: "run_now", label: "run-now cc", rc: 0}, verify_at: 1797699061,
    need_operator: true, reason: "re-pull failed twice (run-now cc)"}},
  ok_periods: ["2026-12-05","2026-12-06","2026-12-07","2026-12-08","2026-12-09","2026-12-10","2026-12-11","2026-12-12","2026-12-13","2026-12-14","2026-12-15","2026-12-16"],
  checked_at: 1797700668, error_ticks: 0, last_complete: "2026-12-16", full_scan_date: "2026-12-19",
  last_action: "The 12/17 Creator Connections pull failed 4 times (code unchanged): what does the Mini'\''s Showrunner diag log or cc last_error_message say: \"login-required\", \"empty upload\", or something else?",
  operator_pid: $pid, operator_gaps: "[\"2026-12-17\"]",
  incident: "/Users/jimross/.walkaway-cli/data-fixes/amz-creator-connections-2026-12-19/handoff/job-incident-amz-creator-connections-2026-12-19.md"}' \
  > "$S/data/state/$CC.json"
ev $CC
check "12-17 ESCALATED -> AWAITING_SOURCE" '[[ "$(gst $CC 2026-12-17 state)" == AWAITING_SOURCE ]]'
check "need_operator cleared, reason dropped, operator_gaps dropped" '[[ "$(gst $CC 2026-12-17 need_operator)" == false && -z "$(gst $CC 2026-12-17 reason)" && -z "$(sget $CC .operator_gaps)" ]]'
check "silent: no ntfy, no trigger, no operator" '[[ "$(ntfy_all)" == 0 && "$(trig_n $CC)" == 0 && "$(op_n)" == 0 ]]'
check "the transition is logged" 'grep -q "2026-12-17 -> AWAITING_SOURCE" "$S/sup.log"'
check "status shows the wait" 'bash "$LIB" status 2>/dev/null | grep "^$CC " | grep -q "12-17 AWAITING_SOURCE (waiting on $LABEL since 2026-12-19)"'
at "2026-12-19 11:55"; upstream $CC 2026-12-17 '[{"earnings":5000}]'; ev $CC
check "Amazon posts -> OPEN from a clean slate: run-now fires, failed_tries 0 (not 2)" '[[ "$(trig_n $CC)" == 1 && "$(gst $CC 2026-12-17 failed_tries)" == 0 && "$(gst $CC 2026-12-17 state)" == REPULLING ]]'
echo "U-f2 rows land while AWAITING_SOURCE -> CLOSED with no ntfy (Jim never saw the gap)"
fresh; at "2026-12-19 11:30"
fill $CC 2026-12-01 2026-12-22 7; fill $CC 2026-12-17 2026-12-17 0
upstream $CC 2026-12-17 '[{"earnings":0}]'; ev $CC
at "2026-12-19 19:00"; fill $CC 2026-12-17 2026-12-17 30; ev $CC
check "CLOSED, rows 0 -> 30, zero ntfy" '[[ "$(gst $CC 2026-12-17 state)" == CLOSED && "$(gst $CC 2026-12-17 rows_after)" == 30 && "$(ntfy_all)" == 0 ]]'

echo "U-f3 a gap migrated into the wait after an alert (U-f's live ESCALATED shape), rows land -> ONE CLOSED line (Codex cycle 2 P2)"
fresh; at "2026-12-19 11:45"
fill $CC 2026-12-01 2026-12-22 7; fill $CC 2026-12-17 2026-12-17 0
upstream $CC 2026-12-17 '[{"earnings":0}]'
mkdir -p "$S/data/state"
jq -n '{series: "amz-creator-connections", gaps: {"2026-12-17": {state: "ESCALATED", status: "missing", opened_at: 1797696006, rows_before: 0, rows_now: 0,
    failed_tries: 2, tries_today: 2, tries_day: "2026-12-19", need_operator: true, reason: "re-pull failed twice (run-now cc)"}},
  ok_periods: [], error_ticks: 0}' > "$S/data/state/$CC.json"
ev $CC
check "setup: migrated to AWAITING_SOURCE silently, marked announced" '[[ "$(gst $CC 2026-12-17 state)" == AWAITING_SOURCE && "$(gst $CC 2026-12-17 announced)" == true && "$(ntfy_all)" == 0 ]]'
at "2026-12-19 19:00"; fill $CC 2026-12-17 2026-12-17 30; ev $CC
check "rows land -> CLOSED with exactly one CLOSED ntfy (Jim saw the escalation, he hears it resolved)" '[[ "$(gst $CC 2026-12-17 state)" == CLOSED && "$(ntfy_n $CC CLOSED)" == 1 && "$(ntfy_all)" == 1 ]]'

echo "U-g cc 12-17 opens through an upstream error and stays OPEN; at the deadline the check returns earnings 0 -> one source escalation, no operator"
fresh; at "2026-12-19 11:30"
fill $CC 2026-12-01 2026-12-22 7; fill $CC 2026-12-17 2026-12-17 0
upstream $CC 2026-12-17 '{"__error":"HTTP 503 upstream down"}'
echo '[{"status":"RUNNING"}]' > "$S/guard.json"     # CC batch in flight: the re-pull defers (no try), the gap stays OPEN
ev $CC; at "2026-12-19 11:45"; ev $CC
check "setup: gap OPEN through the upstream error, no try, error_ticks 2" '[[ "$(gst $CC 2026-12-17 state)" == OPEN && "$(trig_n $CC)" == 0 && "$(sget $CC .error_ticks)" == 2 && "$(ntfy_n $CC OPEN)" == 1 ]]'
echo '[]' > "$S/guard.json"
at "2026-12-22 11:00"; upstream $CC 2026-12-17 '[{"earnings":0}]'; ev $CC
check "deadline: ESCALATED, source_escalated, need_operator false" '[[ "$(gst $CC 2026-12-17 state)" == ESCALATED && "$(gst $CC 2026-12-17 source_escalated)" == true && "$(gst $CC 2026-12-17 need_operator)" == false ]]'
check "exactly one high still-not-posted line" '[[ "$(ntfy_n $CC ESCALATED)" == 1 ]] && grep -q "	high	data $CC: ESCALATED - $LABEL still not posted for 12/17, 5 days later (normal lag 2). Our pulls are working." "$S/logs/ntfy.log"'
check "no operator call, no run-now" '[[ "$(op_n)" == 0 && "$(trig_n $CC)" == 0 ]]'
at "2026-12-22 11:02"; ev $CC; at "2026-12-22 13:00"; ev $CC; at "2026-12-23 11:00"; ev $CC
check "next 3 ticks: no run-now, no repeat line, no operator" '[[ "$(ntfy_n $CC ESCALATED)" == 1 && "$(trig_n $CC)" == 0 && "$(op_n)" == 0 && "$(gst $CC 2026-12-17 state)" == ESCALATED ]]'

echo "U-g1 same, the OPEN gap already handed to a data operator that exited -> the source escalation, hand-off voided"
fresh; at "2026-12-19 11:30"
fill $CC 2026-12-01 2026-12-22 7; fill $CC 2026-12-17 2026-12-17 0
upstream $CC 2026-12-17 '{"__error":"HTTP 503 upstream down"}'
echo '[{"status":"RUNNING"}]' > "$S/guard.json"; ev $CC; echo '[]' > "$S/guard.json"
true & DEADPID=$!; wait "$DEADPID"
dstate_tmp=$(mktemp); jq --argjson pid "$DEADPID" '.gaps["2026-12-17"] += {need_operator: true, reason: "no re-pull path for age 3"} | .operator_pid = $pid | .operator_gaps = "[\"2026-12-17\"]"' "$S/data/state/$CC.json" > "$dstate_tmp" && mv "$dstate_tmp" "$S/data/state/$CC.json"
at "2026-12-22 11:00"; upstream $CC 2026-12-17 '[{"earnings":0}]'; ev $CC
check "ESCALATED once (source), need_operator false, operator_gaps dropped, no operator call" '[[ "$(gst $CC 2026-12-17 state)" == ESCALATED && "$(gst $CC 2026-12-17 source_escalated)" == true && "$(gst $CC 2026-12-17 need_operator)" == false && -z "$(sget $CC .operator_gaps)" && "$(ntfy_n $CC ESCALATED)" == 1 && "$(op_n)" == 0 ]]'
check "no \"Data operator exited without a decision\" line" '! grep -q "Data operator exited" "$S/logs/ntfy.log"'

echo "U-g2 same as U-g, but the gap is REPULLING with a pending verify at the deadline -> same single escalation, no try burned"
fresh; at "2026-12-19 11:30"
fill $CC 2026-12-01 2026-12-22 7; fill $CC 2026-12-17 2026-12-17 0
upstream $CC 2026-12-17 '{"__error":"HTTP 503 upstream down"}'
ev $CC
check "setup: run-now fired, REPULLING, verify pending, failed_tries 0" '[[ "$(gst $CC 2026-12-17 state)" == REPULLING && "$(trig_n $CC)" == 1 && -n "$(gst $CC 2026-12-17 verify_at)" && "$(gst $CC 2026-12-17 failed_tries)" == 0 ]]'
at "2026-12-22 11:00"; upstream $CC 2026-12-17 '[{"earnings":0}]'; ev $CC
check "deadline: ESCALATED, source_escalated, need_operator false" '[[ "$(gst $CC 2026-12-17 state)" == ESCALATED && "$(gst $CC 2026-12-17 source_escalated)" == true && "$(gst $CC 2026-12-17 need_operator)" == false ]]'
check "the pending verify did not burn a try (failed_tries 0) and is dropped" '[[ "$(gst $CC 2026-12-17 failed_tries)" == 0 && -z "$(gst $CC 2026-12-17 verify_at)" ]]'
check "exactly one high still-not-posted line, no hand-off, no operator, no new trigger" '[[ "$(ntfy_n $CC ESCALATED)" == 1 && "$(op_n)" == 0 && "$(trig_n $CC)" == 1 ]] && ! grep -q "data operator" "$S/sup.log" && grep -q "	high	data $CC: ESCALATED - $LABEL still not posted" "$S/logs/ntfy.log"'
at "2026-12-22 11:02"; ev $CC; at "2026-12-22 13:00"; ev $CC; at "2026-12-23 11:00"; ev $CC
check "next 3 ticks: no repeat, no run-now, failed_tries still 0" '[[ "$(ntfy_n $CC ESCALATED)" == 1 && "$(trig_n $CC)" == 1 && "$(op_n)" == 0 && "$(gst $CC 2026-12-17 failed_tries)" == 0 ]]'

echo "U-h a source-escalated 12-17 gap (U-c setup), then the upstream query returns [] (no source row) -> reopens from a clean slate"
fresh; at "2026-12-19 11:30"
fill $CC 2026-12-01 2026-12-22 7; fill $CC 2026-12-17 2026-12-17 0
upstream $CC 2026-12-17 '[{"earnings":0}]'
ev $CC; at "2026-12-22 11:00"; ev $CC
check "setup: source-escalated ESCALATED" '[[ "$(gst $CC 2026-12-17 state)" == ESCALATED && "$(gst $CC 2026-12-17 source_escalated)" == true ]]'
at "2026-12-22 11:30"; upstream $CC 2026-12-17 '[]'; ev $CC
check "reopened: not ESCALATED, failed_tries 0, source_escalated cleared, one OPEN line" '[[ "$(gst $CC 2026-12-17 state)" != ESCALATED && "$(gst $CC 2026-12-17 failed_tries)" == 0 && -z "$(gst $CC 2026-12-17 source_escalated)" && "$(ntfy_n $CC OPEN)" == 1 ]]'
echo "U-h2 the same reopen while a run-now covers the age (grace_days 0 copy of series.yaml: deadline 12-19 11:00, age 2) -> run-now fires exactly once"
G0=$(mktemp); sed 's/grace_days: 3/grace_days: 0/' "$REAL_YAML" > "$G0"
fresh "$G0"; at "2026-12-19 11:15"
fill $CC 2026-12-01 2026-12-22 7; fill $CC 2026-12-17 2026-12-17 0
upstream $CC 2026-12-17 '[{"earnings":0}]'; ev $CC
check "setup: source-escalated at the 12-19 11:00 deadline, no trigger" '[[ "$(gst $CC 2026-12-17 state)" == ESCALATED && "$(gst $CC 2026-12-17 source_escalated)" == true && "$(trig_n $CC)" == 0 ]]'
at "2026-12-19 11:30"; upstream $CC 2026-12-17 '[]'; ev $CC
check "OPEN -> run-now cc fired exactly once for 12-17, failed_tries 0" '[[ "$(trig_n $CC)" == 1 && "$(gst $CC 2026-12-17 failed_tries)" == 0 && "$(gst $CC 2026-12-17 state)" == REPULLING ]] && grep -q "^$CC run_now cc 2026-12-17 2026-12-17$" "$S/triggers.log"'
at "2026-12-19 11:32"; ev $CC
check "no second run-now on the next tick" '[[ "$(trig_n $CC)" == 1 ]]'
echo "U-h3 guard: an operator-escalated (not source_escalated) ESCALATED gap with an [] upstream result stays ESCALATED"
fresh; at "2026-12-22 11:30"
fill $CC 2026-12-01 2026-12-22 7; fill $CC 2026-12-17 2026-12-17 0
upstream $CC 2026-12-17 '[]'
mkdir -p "$S/data/state"
jq -n '{series: "amz-creator-connections", gaps: {"2026-12-17": {state: "ESCALATED", status: "missing", opened_at: 1797696006, rows_before: 0, rows_now: 0,
    failed_tries: 2, tries_today: 0, tries_day: "2026-12-21", need_operator: false, reason: "Data operator exited without a decision"}},
  ok_periods: [], error_ticks: 0}' > "$S/data/state/$CC.json"
ev $CC
check "stays ESCALATED, failed_tries 2, no ntfy, no trigger" '[[ "$(gst $CC 2026-12-17 state)" == ESCALATED && "$(gst $CC 2026-12-17 failed_tries)" == 2 && "$(ntfy_all)" == 0 && "$(trig_n $CC)" == 0 ]]'

echo "U-e series without upstream_ready: byte-identical state transitions to main for the existing gap fixtures"
GITD="${UPW_GIT:-$ROOT}"
MAINREF=$(git -C "$GITD" rev-parse --verify -q main || git -C "$GITD" rev-parse --verify -q origin/main)
if [[ -z "$MAINREF" ]]; then
  bad "no main ref in $GITD"
else
  M=$(mktemp -d); mkdir -p "$M/lib" "$M/data" "$M/tests/fixtures/data"
  for f in lib/data.sh lib/jobs.sh lib/notify.sh data/series.yaml tests/fixtures/data/series-test.yaml; do git -C "$GITD" show "$MAINREF:$f" > "$M/$f"; done
  # scenario <lib> <yaml-dir> <out>: the existing gap fixtures (test-data-gaps D1/D2, test-data-repull R1/R2/R4, the
  # real amz-tracking-offsite run-now) tick by tick; after every tick: sorted state files, ntfy lines, triggers.
  scenario() {
    local lib="$1" yd="$2" out="$3" t
    : > "$out"
    snap() { { echo "== $1"; for t in "$S"/data/state/*.json; do [[ -f "$t" ]] && { echo "-- ${t##*/}"; jq -S "del(.operator_pid)" "$t"; }; done
               cut -f3- "$S/logs/ntfy.log" 2>/dev/null; cat "$S/triggers.log" 2>/dev/null; } >> "$out"; }
    tick() { at "$1"; bash "$lib" evaluate "$2" > /dev/null 2>&1; snap "$1 $2"; }
    fresh "$yd/tests/fixtures/data/series-test.yaml"
    fill scratch-daily 2026-11-01 2026-11-17 12; fill scratch-daily 2026-11-12 2026-11-14 0; fill scratch-daily 2026-11-16 2026-11-16 4
    tick "2026-11-18 13:00" scratch-daily; tick "2026-11-18 13:10" scratch-daily
    export STUB_LAND=12; tick "2026-11-18 13:31" scratch-daily; unset STUB_LAND; tick "2026-11-18 14:02" scratch-daily
    tick "2026-11-19 09:00" scratch-daily
    fresh "$yd/tests/fixtures/data/series-test.yaml"      # never lands: 2 failed tries -> operator hand-off
    fill scratch-daily 2026-11-01 2026-11-17 12; fill scratch-daily 2026-11-16 2026-11-16 0
    tick "2026-11-18 13:00" scratch-daily; tick "2026-11-18 13:31" scratch-daily; tick "2026-11-18 14:02" scratch-daily; tick "2026-11-18 15:00" scratch-daily
    fresh "$yd/tests/fixtures/data/series-test.yaml"
    fill scratch-amazon 2026-11-01 2026-11-17 9; fill scratch-amazon 2026-11-17 2026-11-17 0
    tick "2026-11-18 19:30" scratch-amazon; tick "2026-11-19 09:30" scratch-amazon; tick "2026-11-19 10:05" scratch-amazon; tick "2026-11-19 10:40" scratch-amazon
    fresh "$yd/data/series.yaml"
    fill amz-tracking-offsite 2026-11-01 2026-11-17 27; fill amz-tracking-offsite 2026-11-17 2026-11-17 0
    tick "2026-11-18 11:30" amz-tracking-offsite; export STUB_LAND=27; tick "2026-11-18 12:05" amz-tracking-offsite; unset STUB_LAND
    fresh "$yd/data/series.yaml"
    fill amz-tracking-onsite 2026-11-01 2026-11-17 2; fill amz-tracking-onsite 2026-11-15 2026-11-15 0
    tick "2026-11-18 11:30" amz-tracking-onsite; tick "2026-11-18 15:00" amz-tracking-onsite
  }
  scenario "$M/lib/data.sh" "$M" "$M/main.out"
  scenario "$LIB" "$ROOT" "$M/branch.out"
  check "main and this tree produce the same transitions ($(grep -c '^== ' "$M/main.out") ticks compared)" 'diff -q "$M/main.out" "$M/branch.out" > /dev/null'
  diff "$M/main.out" "$M/branch.out" | head -20; echo "  (main.out: $M/main.out)"
  check "the comparison is not vacuous (gaps opened, triggers fired, a CLOSED landed, an operator hand-off)" 'grep -q "REPULLING" "$M/main.out" && grep -q "data scratch-daily: CLOSED" "$M/main.out" && grep -q " run_now " "$M/main.out" && grep -q "\"need_operator\": true" "$M/main.out"'
fi

echo ""
echo "Results: $PASS passed, $FAIL failed"
(( FAIL == 0 ))
