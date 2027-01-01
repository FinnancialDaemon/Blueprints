<!--
  File: Blueprints/EX_FIX_MANUAL.md
  Purpose: step-by-step manual that fixes the 2026-12-28 Operator
  tutorial failures (NEXT_SESSION_PENDINGS.md items 12-24, section
  A-I) and wires continuous operation: Screener -> Desk -> Hub,
  dual-horizon theses, VIX risk regime, desk worker, watchdog,
  token lifecycle, OpenCode Operator workspace. Written by the
  manager as a DESIGN manual; execution is done by whoever applies
  it, one atomic step at a time.
  Date: 2026-12-28
-->

# EX fix manual — continuous Desk operation + Operator tutorial repair

Reader: an AI executing this file. Every step is atomic: exact file
path, exact anchor, exact before/after (unified diff), exact shell
command, exact expected output, and "if this fails, do X". Never
print or paste a token, key, DSN or password: token VALUES live only
in mode-600 files; commands here reference the files, never the
values. Never run `rm -rf` under `/home/<user>/FinnancialDaemon`
or `/home/<user>/Operator`. No git commit or push unless the
owner explicitly asks (branch rule D-2026-12-26-23: one branch per
session, nothing to main before Gate 2 is green).

`OWNER-STEP` marks a step that needs an owner secret, number or
approval. Everything else is deterministic.

> **STATUS — 2026-12-29: Phases 0-7 EXECUTED (verdict PASS).**
> This manual was run end to end on 2026-12-29. All phases (0 preflight,
> 1 tokens, 2 Operator workspace, 3 service wiring, 4 permissions/skill,
> 5 tests, 6 service restarts, 7 tutorial examples) are complete; reviewer
> (`ergo`) fixes were applied in §1, 3.1, 3.2, 3.4, 4. No commit,
> no push. Branch `fix/ex-manual-2026-12-28` in all 13 repos; HEADs in
> `/tmp/opencode/exfix/base-2026-12-29.txt`. Results are recorded in
> `Blueprints/docs/operator_examples_results_2026-12-26.md` (Phase 7
> table) and `Blueprints/docs/pending_to_fix.md` (2026-12-29 closing
> section). Remaining work is OWNER-STEP only (VIX thresholds, `_VIX`
> bars, op-lh2 renewal, ratings provider binding, `--consent yes`
> seeding, portfolio numbers, systemd calendars, `~/.local/bin/finn`
> on `PATH`). See `docs/pending_to_fix.md`.

## 0. Conventions, inputs, acceptance

### 0.1 Inputs (read before starting)

- Failures: `Blueprints/NEXT_SESSION_PENDINGS.md` items 12-24 and
  section "2026-12-28 — Issues found running Operator tutorial
  examples" (issues A-I).
- Raw transcripts: `/tmp/opencode/phase3-examples/*.txt`.
- Acceptance test (tutorial): `Blueprints/docs/operator_examples_2026-12-26.md`,
  expected results `Blueprints/docs/operator_examples_results_2026-12-26.md`,
  `Blueprints/docs/operator_manual.md`, `Blueprints/docs/runbook_step45_2026-12-26.md`.
- Operator workspace: `/home/<user>/Operator`; templates
  `Analysts/deploy/operator_workspace_opencode/`, renderer
  `Analysts/deploy/render_operator.sh`.
- Live homes: `FINN_HOME=/tmp/opencode/unblock-live/analysts` (holds
  `config.json`, `secrets/`, `w7.db`); per-service homes
  `/tmp/opencode/unblock-live/{newsfeeder,datafeeder,eventhub,screener,desk,registrar,registrar-hub}`;
  feeder/eventhub homes symlink into `/tmp/opencode/step5-live/*`.
- Ports (verified in source): 8701 NewsFeeder, 8703 DataFeeder,
  8704 EventHub (public), 8705 Screener, 8706 Desk, 8707
  Registrar-Hub, 8708 Predictor, 8714 PRIVATE EventHub
  (`eventhub --instance local --port 8714`), PostgreSQL 5432.
- Owner decisions: `OWNER_DECISIONS_2026-12-26.md`,
  `WORK_PLAN_2026-12-26.md`; Blueprints `DECISIONS.md` (D77, D81,
  D82, D85); VIX proposal branch
  `origin/proposal/desk-vix-regime-2026-12-24`
  (`docs/proposal_2026-12-24_desk_vix_regime_check.md`).

### 0.2 Owner requirements -> where satisfied

| # | Requirement | Phase |
|---|-------------|-------|
| 1 | Screener continuously creates ideas feeding the Desk | 3.1, 3.7 |
| 2 | Theses for BOTH horizons: short 1-4 trading days, mid 5 days-3 weeks | 3.1, 3.2 |
| 3 | Desk risk via VIX regime (sizing/stop/veto; stale fallback) | 3.4 |
| 4 | `desk run` pipeline automatic + drains queued submissions | 3.3 |
| 5 | >3 days without a published thesis => watchdog alert | 3.7 |
| 6 | Everything works via Operator (`opencode` in ~/Operator) | 2, 4, 7 |
| 7 | Tokens never silently expire mid-run; rotation + pre-flight | 1 |

### 0.3 Horizon mapping (D-2026-12-26-6/-9, D85, D-2026-12-26-21)

| Owner words | Class (code) | Sessions | Window |
|-------------|--------------|----------|--------|
| short-term 1-4 trading days | `DAY/SHORT` (`Desk/src/desk/validator.py:18` `DAY_SHORT`) | 1, 2, 3 | <= 1 week |
| mid-term 5 trading days - 3 weeks | `SWING` | 5, 10, 15 | 1-3 weeks |

Combine rule (D-2026-12-26-21): on a 1-3 day trade the DAY/SHORT
grade decides when it disagrees with SWING (`horizon_grades()` sets
`decides` accordingly, validator.py:33-44). `LONG_TERM` exists in
the Screener/Analysts enums and is out of scope for the Desk queue.

### 0.4 Acceptance criteria (definition of done)

1. `finndaemon check` all PASS except documented accepted WARNs
   (Proxy on WSL, known pre-existing reds in 5).
2. `token-preflight.sh` exits 0 (Phase 1 script).
3. All per-repo pytest commands in Phase 5 pass with only the
   pre-existing failures listed in 8.3.
4. Supervisor children alive: `screener-sched`, `desk-worker`;
   `watchdog.sh` exits 0.
5. EX-01..EX-09 + EX-05b + Flow D all PASS per the checklists in
   Phase 7, including at least one SHORT and one MID thesis visible
   in `finn_theses_list` and EX-09 `finn fit`/`finn size` returning
   PAPER output (not 404).

## Phase 0 — Preflight + backups (do this first, every time)

### 0.1 Record a clean base, then create the fix branch

Rollback safety requires a CLEAN, RECORDED base (a plain
`git checkout main` can carry uncommitted changes across branches):

```bash
mkdir -p /tmp/opencode/exfix
cd /home/<user>/FinnancialDaemon
for r in Analysts Desk Screener Registrar DataFeeder NewsFeeder \
         EventHub WorkstationSetup InfraSetup Integration Blueprints; do
  echo "== $r =="
  # ENFORCE the clean base (checkout -b succeeds on a dirty tree):
  test -z "$(git -C "$r" status --porcelain)" \
    || { echo "dirty tree in $r — stop, ask the owner"; exit 1; }
  git -C "$r" rev-parse HEAD
  git -C "$r" checkout -b fix/ex-manual-2026-12-28 2>/dev/null \
    || git -C "$r" checkout fix/ex-manual-2026-12-28
done | tee /tmp/opencode/exfix/base-2026-12-29.txt
```
(Untracked artifacts created later — migration 0033, run scripts —
are handled explicitly in §8.2.)
Expected: each repo prints `Switched to branch ...` (or `Switched to
new branch ...`). If this fails: a repo has uncommitted changes —
run `git -C <repo> status`; do NOT stash/drop anything; stop and ask
the owner.

### 0.2 Back up the live homes AND the PostgreSQL databases

```bash
mkdir -p /tmp/opencode/backup-2026-12-29
tar -czf /tmp/opencode/backup-2026-12-29/unblock-live.tgz \
  -C /tmp/opencode unblock-live
tar -czf /tmp/opencode/backup-2026-12-29/step5-live.tgz \
  -C /tmp/opencode step5-live
cp -a /home/<user>/Operator /tmp/opencode/backup-2026-12-29/Operator
# PG backups — rollback of migration 0033 needs these (0028's
# append-only triggers make DELETE-based rollback impossible).
# Use the WORKING owner DSNs (verified file layout):
#   screener: secrets/pg.dsn
#   desk:     secrets/pg_owner.dsn   (pg_intake.dsn is permission-denied for dump)
#   hub:      REGISTRAR_OWNER_DSN from secrets/db.env (there is NO *.dsn file)
pg_dump "$(cat /tmp/opencode/unblock-live/screener/secrets/pg.dsn)" \
  > /tmp/opencode/backup-2026-12-29/screener.pg.sql
pg_dump "$(cat /tmp/opencode/unblock-live/desk/secrets/pg_owner.dsn)" \
  > /tmp/opencode/backup-2026-12-29/desk.pg.sql
set -a; . /tmp/opencode/unblock-live/registrar-hub/secrets/db.env; set +a
pg_dump "$REGISTRAR_OWNER_DSN" > /tmp/opencode/backup-2026-12-29/registrar-hub.pg.sql
set +a   # (db.env holds DSNs only — never print it; it is sourced, not cat'ed)
ls -la /tmp/opencode/backup-2026-12-29/
for f in /tmp/opencode/backup-2026-12-29/*.pg.sql; do
  wc -l "$f"
  [ -s "$f" ] || { echo "EMPTY dump: $f — abort"; exit 1; }
done
```
Expected: two archives + the Operator copy + three .pg.sql dumps,
each `wc -l` > 100 lines and non-empty (`[ -s ]` enforces it — abort
otherwise). Tokens inside the archives are mode-600; keep the
dir private: `chmod 700 /tmp/opencode/backup-2026-12-29`.
If disk is full (`df -h /tmp`): do not proceed without backups.

### 0.3 Preflight the host

```bash
pg_isready -h 127.0.0.1 -p 5432            # expect: accepting connections
# 8708 Predictor is NOT installed on this host (no .venv; runs on the
# Server, D-2026-12-26-16) — excluded from the expected-200 list:
for p in 8701 8703 8704 8705 8706 8707 8714; do
  curl -s -o /dev/null -w "$p %{http_code}\n" --max-time 3 \
    "http://127.0.0.1:$p/v1/health" || echo "$p 000"
done
command -v opencode jq python3 sqlite3 psql   # all must print a path
opencode --version                           # expect v2.6.7
```
Expected: pg accepting; each port answers 200 (8714 may answer 000
before Phase 3.5 — that is the known gap, item 21); all tools print
paths. If a service is down that Phase 6 restarts anyway, note it
and continue; if PG is down, start it first (`sudo service
postgresql start` or the InfraSetup scripts) — everything in
Phases 3-7 needs PG.

Rollback for Phase 0: `git checkout main` per repo and delete the
branch; backups stay.

## Phase 1 — Environment & tokens (requirement 7)

Root cause of EX-02/03b/05/05b/07/08/09 401s and `desk run` RC=4
`feeder_unavailable`: tokens `step5.read` (DataFeeder), `step5.read2`
(NewsFeeder), `demo-ratings` (EventHub) expired 2026-12-28 (30-day
TTL), and the analysts NewsFeeder token lacked `read:untrusted`
(item 14). Fix: re-issue every inter-service token with a 90-day TTL
(max allowed, `auth.py` MAX_TTL), correct scopes, and install a
pre-flight checker so nothing expires silently mid-run again.

Set once per shell (all later commands use these):

```bash
export FINN_HOME=/tmp/opencode/unblock-live/analysts
export LIVE=/tmp/opencode/unblock-live
export REPO=/home/<user>/FinnancialDaemon
mkdir -p "$FINN_HOME/run" "$FINN_HOME/logs"
chmod 700 "$FINN_HOME/secrets" 2>/dev/null || true
```

### 1.1 Re-issue feeder and hub tokens (90 days, correct scopes)

Run each; the CLI prints the new token ONCE — redirect it straight
into the `--file` and never let it hit the terminal scrollback where
it could be quoted:

Token CLIs write `--file` with O_EXCL (e.g. DataFeeder
`src/datafeeder/cli.py:1260-1262`) and refuse to overwrite, and
names stay taken even when revoked (Desk `store.py:163`, Screener
`auth.py:278`), so ALWAYS move the old file aside and use a FRESH
token name; never revoke-then-recreate the same name:

```bash
# DataFeeder :8703 — scope read (only scope that exists)
mv "$FINN_HOME/secrets/datafeeder.token" "$FINN_HOME/secrets/datafeeder.token.old-2026-12-28" 2>/dev/null || true
"$REPO/DataFeeder/.venv/bin/datafeeder" --home "$LIVE/datafeeder" \
  tokens create op2026.read --ttl 90d \
  --file "$FINN_HOME/secrets/datafeeder.token"

# NewsFeeder :8701 — needs read AND read:untrusted (ticker news route,
# NewsFeeder api.py:150 requires read:untrusted -> 403 otherwise)
mv "$FINN_HOME/secrets/newsfeeder.token" "$FINN_HOME/secrets/newsfeeder.token.old-2026-12-28" 2>/dev/null || true
"$REPO/NewsFeeder/.venv/bin/newsfeeder" --home "$LIVE/newsfeeder" \
  tokens create op2026.read2 --ttl 90d --scopes read,read:untrusted \
  --file "$FINN_HOME/secrets/newsfeeder.token"

# EventHub :8704 (public hub) — READ-ONLY for finn (serverhub reads);
# a publish token must have scopes == ["publish"] alone plus
# --source (EventHub auth.py:208-216), so do NOT combine scopes here.
mv "$FINN_HOME/secrets/eventhub.token" "$FINN_HOME/secrets/eventhub.token.old-2026-12-28" 2>/dev/null || true
"$REPO/EventHub/.venv/bin/eventhub" --home "$LIVE/eventhub" \
  tokens create op2026.hub --ttl 90d --scopes read \
  --file "$FINN_HOME/secrets/eventhub.token"
```
Expected: each command exits 0 and writes the file (mode 600). The
file content is never printed.
If this fails: `tokens create` refuses an existing NAME only if you
reused one — the names above are fresh; if `--file` still refuses,
the `mv ... || true` above missed (file owned differently) — check
`ls -la "$FINN_HOME/secrets/"` and move manually. If `--scopes` is
not accepted by the NewsFeeder CLI, run `newsfeeder tokens create
--help` and use its scope flag; verify with `newsfeeder tokens list`
that the new token's scopes include `read:untrusted`.
Rollback: the old tokens are already expired, so rollback = re-run
the create with the old name.

### 1.2 Screener, Desk, Registrar-Hub tokens

Screener and Desk store tokens in PostgreSQL (DSN files
`$LIVE/screener/secrets/pg.dsn`, `$LIVE/desk/secrets/pg_owner.dsn`);
Registrar-Hub in `$LIVE/registrar-hub/secrets/api-auth.db`.

```bash
# Screener :8705 — scopes read + request (auth.py:27); --scopes
# defaults to read only (serve_cmds.py:38), so pass it explicitly:
mv "$FINN_HOME/secrets/screener.token" "$FINN_HOME/secrets/screener.token.old-2026-12-28" 2>/dev/null || true
"$REPO/Screener/.venv/bin/screener" --home "$LIVE/screener" \
  tokens create op2026 --ttl 90d --scopes read,request \
  --file "$FINN_HOME/secrets/screener.token"

# Desk :8706 — name MUST be owner.desk (tokens.py:22 NAME_RE
# `<user>.desk`); the tutorial submission 087e904b... lives under
# token_name 'owner.desk' while the old desk.token authenticated as
# '<user>.desk' -> per-token isolation returned 404 (item 20,
# intake.py:81,91). Names stay taken even when revoked
# (store.py:163), so create is NOT possible — ROTATE the existing
# owner.desk token (same id/name, new secret, tokens.py:170-192):
mv "$FINN_HOME/secrets/desk.token" "$FINN_HOME/secrets/desk.token.old-2026-12-28" 2>/dev/null || true
"$REPO/Desk/.venv/bin/desk" --home "$LIVE/desk" \
  tokens rotate owner.desk --grace 1d \
  --file "$FINN_HOME/secrets/desk.token"
# fallback if rotate refuses (e.g. token already revoked): create a
# fresh identity op2026.desk and note that EX-04 must then read a
# submission created by THAT token (see Phase 7 note).

# Registrar-Hub :8707 — scope read (hub_auth.py:20)
mv "$FINN_HOME/secrets/registrar.token" "$FINN_HOME/secrets/registrar.token.old-2026-12-28" 2>/dev/null || true
REGISTRAR_HOME="$LIVE/registrar-hub" \
  "$REPO/Registrar/.venv/bin/registrar" --plane hub \
  token create op2026 --ttl 90d \
  --file "$FINN_HOME/secrets/registrar.token"
```
Expected: exit 0, files written mode 600. If `tokens create` refuses
an existing name, use another fresh name (never revoke+recreate).
Verify identity fix: after Phase 6 restart, `finn_submission_get` for
087e904b-6ae4-4358-99e5-791220f40c99 must return the submission (not
404) — that is EX-04's check; if it still 404s, use the fallback
identity and read a fresh submission id from `finn submissions poll`.

### 1.3 Private hub (localhub) tokens — fixes item 21

Phase 3.5 starts the private hub on 8714; its tokens are created here
(the auth DB lives under the instance home, so these work even before
the server is up). ORDER MATTERS: a publish token's `--source` must be
named by a REGISTERED kind (auth.py rejects otherwise), so register
the kind FIRST:

```bash
LH="${LOCALHUB_HOME:-$HOME/.eventhub}"
EH="$REPO/EventHub/.venv/bin/eventhub"
# 0) register the one non-seeded kind that poll.py publishes
#    (submission_result is NOT in SEED_KINDS, store.py:37-44;
#    payload keys from poll.py:31-32) — BEFORE creating the waker token:
"$EH" --instance local --port 8714 --home "$LH" \
  kinds add submission_result \
  --keys submission_id,state,thesis_id --sources waker --note "desk poll results" \
  || "$EH" --instance local --port 8714 --home "$LH" \
       kinds set submission_result --sources waker   # rerun: kind already exists
# 1) read token — what finn_localhub_events uses (mv-aside for reruns:
#    --file is O_EXCL, names stay taken):
mv "$FINN_HOME/secrets/localhub.token" \
   "$FINN_HOME/secrets/localhub.token.old-2026-12-29" 2>/dev/null || true
"$EH" --instance local --port 8714 --home "$LH" \
  tokens create op2026.local-read --ttl 90d --scopes read \
  --file "$FINN_HOME/secrets/localhub.token"
# 2) publish token — finn's LocalHub.publish() posts with THIS token
#    (code diff below), source waker (now registered by the kind above):
mv "$FINN_HOME/secrets/localhub-publish.token" \
   "$FINN_HOME/secrets/localhub-publish.token.old-2026-12-29" 2>/dev/null || true
"$EH" --instance local --port 8714 --home "$LH" \
  tokens create op2026.local-pub --ttl 90d --scopes publish \
  --source waker \
  --file "$FINN_HOME/secrets/localhub-publish.token"
# on a RERUN the names above are taken even if revoked — bump the name
# (op2027.local-read etc.) and keep the --file paths unchanged.
# 3) `analysts idea submit` reads the token FILE from the ANALYSTS
#    instance secrets dir (idea.py:374: instance.secrets_dir /
#    "eventhub-manual.token"; Instance.secrets_dir = <home>/secrets,
#    config.py:56 — default home ~/.analysts; confirm with
#    `analysts instance show`), source manual (kind "message" is seeded
#    with sources cron,manual — valid without step 0):
ANALYSTS_HOME="${ANALYSTS_HOME:-$HOME/.analysts}"
mkdir -p "$ANALYSTS_HOME/secrets" && chmod 700 "$ANALYSTS_HOME/secrets"
# O_EXCL: the file may already exist on this host — move it aside first:
mv "$ANALYSTS_HOME/secrets/eventhub-manual.token" \
   "$ANALYSTS_HOME/secrets/eventhub-manual.token.old-2026-12-29" 2>/dev/null || true
"$EH" --instance local --port 8714 --home "$LH" \
  tokens create eventhub-manual --scopes publish --source manual \
  --ttl 90d --file "$ANALYSTS_HOME/secrets/eventhub-manual.token"
```
Then the small code diff so reads and publish use DIFFERENT tokens
(`LocalHub.publish` currently uses `token('localhub')`, which must stay
read-only per the EventHub auth rule, auth.py:208-216):

```diff
--- a/Analysts/src/finn/localhub.py
+++ b/Analysts/src/finn/localhub.py
@@ publish()
-                                     headers={"Authorization": f"Bearer {self.config.token('localhub')}", "Content-Type": "application/json"})
+                                     headers={"Authorization": f"Bearer {self.config.token('localhub-publish')}", "Content-Type": "application/json"})
```
(`Config.token(service)` reads `$FINN_HOME/secrets/<service>.token`,
finn/config.py:63-71; the eventhub-manual file lives under
$ANALYSTS_HOME, not $FINN_HOME.) Reads (`finn_localhub_events`) keep
`localhub.token`. Expected: kinds add prints the registered kind; all
token creates exit 0, files mode 600. Verify the kind:
`curl -s -H "Authorization: Bearer $(cat "$FINN_HOME/secrets/localhub.token")" http://127.0.0.1:8714/v1/kinds | jq '.[] | select(.name=="submission_result")'`
(after Phase 3.5; before that the port is closed — expected). If a
`tokens create --source` is rejected: the kind's sources do not name
it — fix with `kinds set <kind> --sources ...`. If the instance home
differs, find the auth db:
`find ~/.eventhub /tmp/opencode -name 'eventhub-auth.db' 2>/dev/null`.
The REAL publish probe (status only, never the token) runs in Phase
3.5 once 8714 answers.

### 1.4 OWNER-STEP — op-lh2 operator token (D-2026-12-26-15) + provider keys

`op-lh2` expires 2027-01-21. OWNER-STEP: the owner renews it before
that date via the same issuing path used at install (operator token
TTL policy D-2026-12-26-26: 604800 s / 7 days for `setup.sh
--token-ttl`; the same CLI caps at 90 days). This manual never sees
its value. Also OWNER-STEP (not done here): the ratings provider
binding (D-2026-12-26-20 — until bound, ratings tools answer
`sample_size: 0`) and the Alpha Vantage earnings key file path
(D-2026-12-26-19; Finnhub fallback remains note-only, D-13).

### 1.5 Install and run the token pre-flight checker

Create `$FINN_HOME/run/token-preflight.sh` with EXACTLY this content
(header comment included):

```bash
#!/usr/bin/env bash
# token-preflight.sh — pre-flight token check for the live stack.
# Prints expiry of every active token (never the secret) and probes
# each service's GET /v1/health. Exit 1 if any token expires within
# 7 days or any probe is not HTTP 200.
set -eu
FINN_HOME="${FINN_HOME:-/tmp/opencode/unblock-live/analysts}"
LIVE=/tmp/opencode/unblock-live
WARN_DAYS=7
fail=0
ok()  { printf 'OK   %s\n' "$1"; }
bad() { printf 'FAIL %s\n' "$1"; fail=1; }
sqlite_auth_db() {
  local label="$1" db="$2" name days out
  if [ ! -f "$db" ]; then bad "$label: auth db missing: $db"; return; fi
  # capture the query explicitly: a failed sqlite3 must set the fail
  # flag (process substitution alone never does under set -e):
  out=$(sqlite3 "$db" "SELECT name, CAST((julianday(expires_at)
    - julianday('now')) AS INTEGER) FROM tokens
    WHERE revoked_at IS NULL ORDER BY expires_at" 2>/dev/null) \
    || { bad "$label: query failed on $db"; return; }
  while IFS='|' read -r name days; do
    [ -n "$name" ] || continue
    if awk -v d="$days" -v w="$WARN_DAYS" 'BEGIN{exit !(d < w)}'; then
      bad "$label token '$name' expires in ${days}d (< ${WARN_DAYS}d)"
    else
      ok "$label token '$name' expires in ${days}d"
    fi
  done <<< "$out"
}
pg_auth_db() {  # pg_auth_db <label> <dsn-file> <table>  (Desk: token, Screener: tokens)
  local label="$1" dsn_file="$2" table="$3" name days out
  if [ ! -f "$dsn_file" ]; then bad "$label: dsn file missing"; return; fi
  out=$(psql "$(cat "$dsn_file")" -tA -F'|' -c "SELECT name,
    CAST(EXTRACT(EPOCH FROM (expires_at - now()))/86400 AS INTEGER)
    FROM $table WHERE revoked_at IS NULL ORDER BY expires_at" 2>/dev/null) \
    || { bad "$label: query failed"; return; }
  while IFS='|' read -r name days; do
    [ -n "$name" ] || continue
    if awk -v d="$days" -v w="$WARN_DAYS" 'BEGIN{exit !(d < w)}'; then
      bad "$label token '$name' expires in ${days}d (< ${WARN_DAYS}d)"
    else
      ok "$label token '$name' expires in ${days}d"
    fi
  done <<< "$out"
}
probe() {
  local label="$1" port="$2" tok_file="$3" code
  if [ ! -f "$tok_file" ]; then bad "$label: token file missing"; return; fi
  code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 \
    -H "Authorization: Bearer $(cat "$tok_file")" \
    "http://127.0.0.1:${port}/v1/health" || echo 000)
  if [ "$code" = 200 ]; then ok "$label 127.0.0.1:$port /v1/health 200"
  else bad "$label 127.0.0.1:$port /v1/health -> $code"; fi
}
sqlite_auth_db newsfeeder  "$LIVE/newsfeeder/instances/default/newsfeeder-auth.db"
sqlite_auth_db datafeeder  "$LIVE/datafeeder/instances/default/datafeeder-auth.db"
sqlite_auth_db eventhub    "$LIVE/eventhub/instances/default/eventhub-auth.db"
sqlite_auth_db localhub    "${LOCALHUB_HOME:-$HOME/.eventhub}/instances/local/eventhub-auth.db"
sqlite_auth_db registrar-hub "$LIVE/registrar-hub/secrets/api-auth.db"
pg_auth_db screener "$LIVE/screener/secrets/pg.dsn" tokens
pg_auth_db desk     "$LIVE/desk/secrets/pg_owner.dsn" token
probe newsfeeder  8701 "$FINN_HOME/secrets/newsfeeder.token"
probe datafeeder  8703 "$FINN_HOME/secrets/datafeeder.token"
probe eventhub    8704 "$FINN_HOME/secrets/eventhub.token"
probe localhub    8714 "$FINN_HOME/secrets/localhub.token"
probe screener    8705 "$FINN_HOME/secrets/screener.token"
probe desk        8706 "$FINN_HOME/secrets/desk.token"
probe registrar-hub 8707 "$FINN_HOME/secrets/registrar.token"
if [ "$fail" -eq 0 ]; then echo "PREFLIGHT OK"; else echo "PREFLIGHT FAILED"; fi
exit "$fail"
```

Then:

```bash
chmod 700 "$FINN_HOME/run/token-preflight.sh"
bash "$FINN_HOME/run/token-preflight.sh"; echo "rc=$?"
```
Expected (after Phase 3.5/6 so 8714 answers): every line `OK ...`,
last line `PREFLIGHT OK`, `rc=0`. Before the private hub is up, the
two `localhub` lines FAIL — acceptable at this point, must be OK
after Phase 3.5. If a probe returns 401: the token file was written
to the wrong home — re-check the `--home` used in 1.1-1.3. If 403:
scope missing (newsfeeder `read:untrusted`) — redo 1.1 with
`--scopes`. If expiry parse fails: `sqlite3 <db> '.schema tokens'`
and adjust the SELECT. Wire it into the supervisor (Phase 3.7)
and optionally cron: `*/30 * * * * $FINN_HOME/run/token-preflight.sh
>> $FINN_HOME/logs/preflight.log 2>&1`.

### 1.5b Revoke superseded tokens (keeps pre-flight green)

The pre-flight scans every UNREVOKED token. Verified live auth DBs
still hold these EXPIRED unrevoked names (queried 2026-12-29) —
revoke exactly these after 1.5 shows the new tokens work, and check
each rc individually — NO blanket `|| true`. A revoke that errors
"not found" means the name is already absent: record that in the log
and continue to the next name (that specific error is expected, not
masked):

```bash
"$REPO/DataFeeder/.venv/bin/datafeeder" --home "$LIVE/datafeeder" tokens revoke step5.read
"$REPO/DataFeeder/.venv/bin/datafeeder" --home "$LIVE/datafeeder" tokens revoke demo-ratings
"$REPO/NewsFeeder/.venv/bin/newsfeeder" --home "$LIVE/newsfeeder" tokens revoke step5.read
"$REPO/NewsFeeder/.venv/bin/newsfeeder" --home "$LIVE/newsfeeder" tokens revoke step5.read2
"$REPO/NewsFeeder/.venv/bin/newsfeeder" --home "$LIVE/newsfeeder" tokens revoke demo-ratings
"$REPO/EventHub/.venv/bin/eventhub" --home "$LIVE/eventhub" tokens revoke step5.read
# (hub-publish / hub-publish-125654 on EventHub are VALID until
# 2027-01-26 — do NOT revoke them)
# run the checker WITHOUT a pipe so its exit code is real:
bash "$FINN_HOME/run/token-preflight.sh" > /tmp/opencode/exfix/preflight.log 2>&1
echo "preflight rc=$?"; tail -3 /tmp/opencode/exfix/preflight.log
```
Expected: each revoke prints a confirmation (rc 0); preflight ends
`PREFLIGHT OK` with `rc=0` (the localhub lines OK only after 3.5).
(The checker above already captures each query with
`out=$(...) || { bad ...; return; }`, so sqlite/psql failures set the
fail flag; and never pipe the checker into `tail` when you need its
rc — redirect to a log and echo rc, as below.)
Expected: preflight's FAIL lines for
the old names disappear (revoked rows are excluded). If a revoke
errors "not found", that name is already absent — handle it
explicitly per name: `if ! <cli> tokens revoke <name> 2>/dev/null;
then echo "NOTE: <name> not present (already gone)"; fi` — never a
blanket `|| true`.

### 1.6 Token rotation runbook (reference, requirement 7)

- Any service CLI: `tokens create <name> --ttl 90d [--scopes ...] --file <path>`;
  `tokens revoke <name>`; Desk/EventHub also have `rotate <selector>
  --grace 1d --file <path>` (old secret stays valid <= 1 day, tokens.py:170-192).
- Max TTL everywhere is 90 days; there is no infinite token. The
  pre-flight warns at 7 days, so rotate at least weekly via cron or
  before any long run.
- Never edit a token file by hand; never print one; mode 600 always.

Rollback Phase 1: restore from
`/tmp/opencode/backup-2026-12-29/unblock-live.tgz` — this also
restores the ORIGINAL token files; do NOT try to recreate old token
names (names stay taken even when expired/revoked, store.py:163).
(old tokens were expired anyway, so re-running 1.1-1.3 IS the fix).

## Phase 2 — Operator workspace render (requirement 6; items 12, 13, A)

Root cause: `render_operator.sh` renders only the Claude layout;
`~/Operator` never got `opencode.json`, `AGENTS.md`,
`.opencode/skills/operator/SKILL.md`, and its `.mcp.json` pointed
`FINN_HOME` at `/tmp/opencode/unblock-live` instead of
`.../analysts` (where `config.json`, `secrets/`, `w7.db` live).

### 2.1 New file `Analysts/deploy/render_operator_opencode.sh`

Create this file with EXACTLY this content (modeled on
`render_operator.sh`; same `--check`/`--force` contract):

```bash
#!/usr/bin/env bash
# render_operator_opencode.sh DEST FINN_BIN FINN_HOME [--force|--check]
# Creates the OpenCode Operator workspace in DEST: opencode.json,
# AGENTS.md and .opencode/skills/operator/SKILL.md (from
# operator_workspace_opencode/), substituting @@FINN_BIN@@ and
# @@FINN_HOME@@ into opencode.json. README.md is owned by
# render_operator.sh (Claude layout) and is NOT rendered here.
# Idempotent; refuses (exit 1, nothing written) on a diff unless
# --force. --check writes nothing. --check wins over --force.
set -eu
usage() { echo "usage: render_operator_opencode.sh DEST FINN_BIN FINN_HOME [--force | --check]" >&2; exit 2; }
FORCE=0; CHECK=0; ARGS=()
for a in "$@"; do
  case "$a" in
    --force) FORCE=1 ;;
    --check) CHECK=1 ;;
    *) ARGS+=("$a") ;;
  esac
done
[ "${#ARGS[@]}" -eq 3 ] || usage
DEST="${ARGS[0]}"; BIN="${ARGS[1]}"; AHOME="${ARGS[2]}"
case "$BIN$AHOME" in
  *'"'*|*'\'*|*'@@'*) echo "render_operator_opencode: paths must not contain a quote, a backslash or @@" >&2; exit 2;;
esac
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(dirname "$HERE")"
SRCDIR="$HERE/operator_workspace_opencode"
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/render_opencode.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/.opencode/skills/operator"
cp "$SRCDIR/AGENTS.md" "$STAGE/"
cp "$SRCDIR/SKILL.md" "$STAGE/.opencode/skills/operator/SKILL.md"
RO_BIN="$BIN" RO_HOME="$AHOME" awk '
  function rep(s, a, b,   o, i) {
    o = ""
    while ((i = index(s, a)) > 0) { o = o substr(s, 1, i - 1) b; s = substr(s, i + length(a)) }
    return o s
  }
  { $0 = rep($0, "@@FINN_BIN@@", ENVIRON["RO_BIN"]); $0 = rep($0, "@@FINN_HOME@@", ENVIRON["RO_HOME"]); print }
' "$SRCDIR/opencode.json" > "$STAGE/opencode.json"
FILES="opencode.json AGENTS.md .opencode/skills/operator/SKILL.md"
bad=0; missing=0
for f in $FILES; do
  if [ ! -f "$DEST/$f" ]; then
    missing=$((missing + 1))                 # absent file: --check flags it, write creates it
  elif ! cmp -s "$STAGE/$f" "$DEST/$f"; then
    echo "render_operator_opencode: $DEST/$f differs:" >&2
    diff -u "$DEST/$f" "$STAGE/$f" >&2 || true
    bad=1
  fi
done
if [ "$CHECK" -eq 1 ]; then
  if [ "$bad" -eq 1 ] || [ "$missing" -gt 0 ] || [ ! -d "$DEST" ]; then
    echo "render_operator_opencode: --check: $DEST differs or incomplete ($missing missing); nothing written" >&2
    exit 1
  fi
  echo "render_operator_opencode: --check: $DEST is up to date"
  exit 0
fi
# write mode: only DIFFERING existing files refuse without --force;
# missing files are simply created:
if [ "$bad" -eq 1 ] && [ "$FORCE" -eq 0 ]; then
  echo "render_operator_opencode: refused ($missing file(s) would be created, existing ones differ); nothing written (use --force)" >&2
  exit 1
fi
mkdir -p "$DEST/.opencode/skills/operator"
for f in $FILES; do
  if ! cmp -s "$STAGE/$f" "$DEST/$f" 2>/dev/null; then cp "$STAGE/$f" "$DEST/$f"; fi
done
echo "render_operator_opencode: $DEST is up to date"
```

```bash
chmod 755 "$REPO/Analysts/deploy/render_operator_opencode.sh"
bash -n "$REPO/Analysts/deploy/render_operator_opencode.sh" && echo syntax-ok
```
Expected: `syntax-ok`.

### 2.2 `WorkstationSetup/setup.sh` — call both renderers + fix localhub port

Apply these diffs (verified anchors):

```diff
--- a/WorkstationSetup/setup.sh
+++ b/WorkstationSetup/setup.sh
@@ near top where RENDER is set
 RENDER="$REPO_ROOT/Analysts/deploy/render_operator.sh"
+RENDER_OPENCODE="$REPO_ROOT/Analysts/deploy/render_operator_opencode.sh"
@@ write_config heredoc (~line 99): the private hub is 8714
-    "localhub": "http://127.0.0.1:8702",
+    "localhub": "http://127.0.0.1:8714",
@@ after render_operator() (~line 138): add the opencode renderer
+render_operator_opencode() {
+  [ -x "$RENDER_OPENCODE" ] || die "render_operator_opencode.sh not found: $RENDER_OPENCODE"
+  local finn_bin="$LOCAL_BIN/finn"
+  if [ "$CHECK" -eq 1 ]; then
+    log "would render OpenCode Operator workspace: $OPERATOR_DEST"
+    "$RENDER_OPENCODE" "$OPERATOR_DEST" "$finn_bin" "$FINN_HOME" --check
+  else
+    "$RENDER_OPENCODE" "$OPERATOR_DEST" "$finn_bin" "$FINN_HOME"
+    log "rendered OpenCode Operator workspace: $OPERATOR_DEST"
+  fi
+}
@@ call chain (~line 147)
   render_operator
+  render_operator_opencode
@@ line 17: PORTS — 8702 is the EventHub NOTIFY port
@@ (EventHub docs/eventhub.md:37: engine 8700, news 8701, notify 8702,
@@ data 8703, hub 8704), NOT the private hub; the private hub is 8714,
@@ so keep 8702 and ADD 8714:
- PORTS=(8701 8702 8703 8704 8705 8706 8707 8708)
+ PORTS=(8701 8702 8703 8704 8705 8706 8707 8708 8714)
```

The same stale 8702 exists in two more WorkstationSetup files
(verified) — patch all of them in this step:

```diff
--- a/WorkstationSetup/scripts/finn-supervisor.sh
+++ b/WorkstationSetup/scripts/finn-supervisor.sh
@@ line 40
-    localhub)   echo "--instance local --port 8702" ;;
+    localhub)   echo "--instance local --port 8714" ;;
--- a/WorkstationSetup/README.md
+++ b/WorkstationSetup/README.md
@@ port table (~line 54): 8702 is the EventHub NOTIFY port
@@ (docs/eventhub.md:37), the private hub is 8714 — relabel 8702 and
@@ add 8714:
- | 8702 | local hub (priv) | 8706 | Desk       |
+ | 8702 | EventHub notify  | 8706 | Desk       |
+ | 8714 | local hub (priv) |      |            |
@@ the localhub note (~line 58)
- `localhub` (8702) is the private EventHub instance in this single-host
+ `localhub` (8714) is the private EventHub instance in this single-host
```
(Then `bash -n WorkstationSetup/scripts/finn-supervisor.sh` and grep
the README: no `localhub` + `8702` pairing may remain.)

Also fix the LIVE config now (Phase 2, not waiting for setup.sh):

```bash
python3 - "$FINN_HOME/config.json" <<'PY'
import json, sys
p = sys.argv[1]
cfg = json.load(open(p))
cfg["bases"]["localhub"] = "http://127.0.0.1:8714"
json.dump(cfg, open(p, "w"), indent=2)
print("localhub ->", cfg["bases"]["localhub"])
PY
grep -n localhub "$FINN_HOME/config.json"   # expect 8714
```
Expected: prints `localhub -> http://127.0.0.1:8714`; grep shows
`"localhub": "http://127.0.0.1:8714"`. If the key is absent, add it
(the `bases` object is the contract, `Analysts/src/finn/config.py:20`).

### 2.3 Re-render ~/Operator (backup first — never --force over a live workspace)

```bash
FINN_BIN="$REPO/Analysts/.venv/bin/finn"
[ -d ~/Operator ] && [ ! -d /tmp/opencode/backup-2026-12-29/Operator ] \
  && cp -a ~/Operator /tmp/opencode/backup-2026-12-29/Operator
mv ~/Operator ~/Operator.bak-2026-12-29
"$REPO/Analysts/deploy/render_operator.sh" ~/Operator "$FINN_BIN" "$FINN_HOME"
"$REPO/Analysts/deploy/render_operator_opencode.sh" ~/Operator "$FINN_BIN" "$FINN_HOME"
# verify AFTER writing (on a fresh dest --check alone exits 1):
"$REPO/Analysts/deploy/render_operator.sh" ~/Operator "$FINN_BIN" "$FINN_HOME" --check; echo "check1 rc=$?"
"$REPO/Analysts/deploy/render_operator_opencode.sh" ~/Operator "$FINN_BIN" "$FINN_HOME" --check; echo "check2 rc=$?"
grep -n FINN_HOME ~/Operator/.mcp.json ~/Operator/opencode.json
ls -la ~/Operator ~/Operator/.opencode/skills/operator/
```
Expected: write mode prints `... is up to date` (or creates), then both
`--check` lines print `... is up to date` with rc=0; grep shows
`FINN_HOME` =
`/tmp/opencode/unblock-live/analysts` in BOTH files; `ls` shows
`opencode.json`, `AGENTS.md`, `README.md`, `.mcp.json`,
`.opencode/skills/operator/SKILL.md`. If `--check` reports a diff on
a fresh DEST it cannot (DEST was moved away); if render refuses,
you forgot the `mv` — restore from backup and redo.

### 2.4 Fix the stale `~/.local/bin/operator` launcher + FINN_SESSION (items 13, 23)

`writes.py:23-41` logs approvals with `FINN_SESSION` from the env;
OpenCode does not export it to shell subprocesses, so
`approvals.session` recorded `"unknown"`. The launcher exports it:

```bash
cat > ~/.local/bin/operator <<'SH'
#!/usr/bin/env bash
# operator — launch the OpenCode Operator workspace with the finn env.
export FINN_HOME=/tmp/opencode/unblock-live/analysts
export FINN_AGENT_ROLE=operator
export FINN_AGENT_HOST=opencode
export ANALYSTS_WAKE_PROFILE=operator
export FINN_SESSION="opencode-$(date +%Y%m%dT%H%M%S)-$$"
# ratings tools read the DataFeeder store via DATAFEEDER_HOME
# (Integration mcp_server.py:152-155) — point it at the live home:
export DATAFEEDER_HOME=/tmp/opencode/unblock-live/datafeeder
cd ~/Operator
exec opencode "$@"
SH
chmod 755 ~/.local/bin/operator
```
Expected: file written. Verify later in Phase 7: new rows in
`$FINN_HOME/w7.db` `approvals` have `session` starting with
`opencode-` (query: `sqlite3 "$FINN_HOME/w7.db" "SELECT host, session
FROM approvals ORDER BY rowid DESC LIMIT 3"` — host/session only,
never the command text with quotes).

Rollback Phase 2: `git checkout -- <files>` in Analysts/WorkstationSetup;
NEVER `rm -rf ~/Operator` — guarded swap:
`mv ~/Operator ~/Operator.pre-rollback && mv ~/Operator.bak-2026-12-29 ~/Operator`;
restore config.json from the Phase 0 backup.

## Phase 3 — Service wiring (requirements 1, 2, 4; items 1, 2, 14, 15, 21)

### 3.1 Screener: accept DAY/SHORT + continuous schedule (req 1, 2; item 2)

Apply in `Screener/`:

The API matches `horizon` EXACTLY against the stored `horizon_class`
(`apistore.py:60`: `("horizon_class = %s", horizon)`), and the stored
value comes from the `HORIZON` map — so the new class must be stored
and accepted as the single string `DAY/SHORT` (the Desk's `DAY_SHORT`):

```diff
--- a/Screener/src/screener/api.py
+++ b/Screener/src/screener/api.py
@@ ~line 371 (GET /v1/ideas horizon filter)
-        if horizon is not None and horizon not in ("SWING", "LONG_TERM"):
-            _fail(422, "invalid_field", "horizon must be SWING or LONG_TERM")
+        if horizon is not None and horizon not in ("DAY/SHORT", "SWING", "LONG_TERM"):
+            _fail(422, "invalid_field",
+                  "horizon must be DAY/SHORT, SWING or LONG_TERM")
--- a/Screener/src/screener/jobs.py
+++ b/Screener/src/screener/jobs.py
@@ ~line 31
- HORIZON = {"swing": "SWING", "longterm": "LONG_TERM"}
+ HORIZON = {"swing": "SWING", "longterm": "LONG_TERM", "day": "DAY/SHORT"}
--- a/Screener/src/screener/profile.py
+++ b/Screener/src/screener/profile.py
@@ line 17 (one canonical key; second tuple element is the max sessions)
- PIPELINES = {"swing": ("STOCK", 15), "longterm": ("ETF", None)}
+ PIPELINES = {"swing": ("STOCK", 15), "longterm": ("ETF", None),
+              "day": ("STOCK", 3)}
--- a/Screener/src/screener/grade.py
+++ b/Screener/src/screener/grade.py
@@ ~line 32 (non-SWING fell back to calendar days; DAY/SHORT must use sessions)
-    if idea["horizon_class"] == "SWING":
+    if idea["horizon_class"] in ("SWING", "DAY/SHORT"):
--- a/Screener/src/screener/schema.py
+++ b/Screener/src/screener/schema.py
@@ line 64 (ideas.horizon_class CHECK; ensure_schema at :166 covers fresh DBs)
-  horizon_class   text         NOT NULL CHECK (horizon_class IN ('SWING','LONG_TERM')),
+  horizon_class   text         NOT NULL CHECK (horizon_class IN ('SWING','LONG_TERM','DAY/SHORT')),
```
`complete_screen` (~jobs.py:349-354) already emits
`horizon_class: HORIZON[pname]`, so a `day` pipeline emits `DAY/SHORT`
matching the Desk's `DAY_SHORT`.

OWNER-STEP — enable the `day` pipeline in the active profile (BOTH
live profiles lack it). Concrete commands (profile shape:
`screener profile example`; validation: profile.py:63-106 —
pipelines.<name> needs enabled/universe_list/horizons/strategies,
horizons strictly ascending and <= the pipeline cap, which the patch
above sets to 3 for `day`):

```bash
# use a bash ARRAY so "${SCR[@]}" expands to binary + args correctly
# (a quoted "$SCR" with embedded args would be one command name, rc=127):
SCR=("$REPO/Screener/.venv/bin/screener" --home "$LIVE/screener")
# NOTE: --json is a GLOBAL flag — it must precede the subcommand
# (cli.py:61), and --json show wraps the profile as {"...": ..., "body": {...}}:
"${SCR[@]}" --json profile show > /tmp/opencode/exfix/screener-profile.json
python3 - <<'PY'
import json
d = json.load(open("/tmp/opencode/exfix/screener-profile.json"))
body = d.get("body", d)          # mutate and dump the BODY, not the wrapper
body["pipelines"]["day"] = {
    "enabled": True, "universe_list": "universe", "horizons": [1, 2, 3],
    "strategies": [{
        # strategy names must be DISTINCT from swing's: idea_id hashes
        # ticker+strategy+profile_hash (jobs.py:53-54) — reuse collides:
        "name": "day_short_momentum", "asset_class": "STOCK",
        "direction": "long",
        "filters": [{"field": "avg_dollar_volume", "op": ">=",
                     "value": "20000000"}],
        "rank_by": {"field": "rel_volume", "order": "desc"},
        "max_ideas": 5}],
}
json.dump(body, open("/tmp/opencode/exfix/screener-profile-day.json", "w"), indent=2)
print("pipelines:", list(body["pipelines"]))
PY
"${SCR[@]}" profile validate /tmp/opencode/exfix/screener-profile-day.json
# `profile set` prints "stored <name> version <v> hash <HASH>; not
# active ..." (cli.py:154) — extract the token after "hash":
REF=$("${SCR[@]}" profile set /tmp/opencode/exfix/screener-profile-day.json \
      | awk '{for (i=1; i<=NF; i++) if ($i=="hash") print $(i+1)}')
"${SCR[@]}" profile use "$REF"
"${SCR[@]}" --json profile show | jq -e '.body.pipelines.day.horizons == [1,2,3]'
```
The strategy numbers above are the example's, not a recommendation —
the owner edits filters/rank/max_ideas (D-policy). Expected: validate
rc=0; `profile show` lists day with horizons [1,2,3]. If validate
rejects `pipelines.day`: the profile.py PIPELINES patch was not
applied — re-check Step above. For the EXISTING live PG database the CHECK must be
altered (ensure_schema only creates fresh tables) — run against the
screener DSN (`$LIVE/screener/secrets/pg.dsn`):

```sql
DO $$
DECLARE c text;
BEGIN
  FOR c IN SELECT conname FROM pg_constraint
           WHERE conrelid = 'ideas'::regclass
             AND pg_get_constraintdef(oid) LIKE '%LONG_TERM%'
  LOOP EXECUTE format('ALTER TABLE ideas DROP CONSTRAINT %I', c);
  END LOOP;
END $$;
ALTER TABLE ideas ADD CONSTRAINT ideas_horizon_class_check
  CHECK (horizon_class IN ('SWING','LONG_TERM','DAY/SHORT'));
```
(If the screener schema lives in a named schema, prefix the table;
check with `psql "$(cat $LIVE/screener/secrets/pg.dsn)" -c '\dt'`.)
If the table is SQLite instead, recreate is out of scope — the live
screener is PG-backed, so this path is the one that applies.
Verify: `cd Screener && .venv/bin/python -m py_compile
src/screener/api.py src/screener/jobs.py src/screener/profile.py
src/screener/grade.py && echo compiled` then after Phase 6:
`curl -s -H "Authorization: Bearer $(cat
$FINN_HOME/secrets/screener.token)"
'http://127.0.0.1:8705/v1/ideas?horizon=DAY%2FSHORT&limit=1'` must be
200 (not 422). If still 422: `grep -n "LONG_TERM"
Screener/src/screener/api.py` and patch every occurrence.

Continuous schedule (WSL: no systemd, D-2026-12-26-32 — nohup loop;
on the real server use `InfraSetup/deploy/systemd/finndaemon-screener-run.timer`
with `OnCalendar=Mon..Fri 18:30`, `Persistent=true`).
Create `$FINN_HOME/run/screener-sched.sh`:

```bash
#!/usr/bin/env bash
# screener-sched.sh — continuous screener: run+grade once at start,
# then Mon-Fri at/after 18:30 (marker file prevents double runs).
# rc=3 (feeder unavailable) and rc=4 are tolerated and logged.
set -eu
FINN_HOME="${FINN_HOME:-/tmp/opencode/unblock-live/analysts}"
LIVE=/tmp/opencode/unblock-live
SCREENER=/home/<user>/FinnancialDaemon/Screener/.venv/bin/screener
RUN_DIR="$FINN_HOME/run"; LOG_DIR="$FINN_HOME/logs"
PID_FILE="$RUN_DIR/screener-sched.pid"; LOG_FILE="$LOG_DIR/screener-sched.log"
MARKER="$RUN_DIR/screener-last-run"; EOD_HHMM=1830
mkdir -p "$RUN_DIR" "$LOG_DIR"
echo $$ > "$PID_FILE"
trap 'rm -f "$PID_FILE"; exit 0' TERM INT
log() { printf '%s %s\n' "$(date -Is)" "$*" >> "$LOG_FILE"; }
run_once() {
  local rc=0
  "$SCREENER" --home "$LIVE/screener" run   >> "$LOG_FILE" 2>&1 || rc=$?
  [ "$rc" -eq 0 ] || [ "$rc" -eq 3 ] || [ "$rc" -eq 4 ] || log "screener run rc=$rc"
  rc=0
  "$SCREENER" --home "$LIVE/screener" grade >> "$LOG_FILE" 2>&1 || rc=$?
  [ "$rc" -eq 0 ] || [ "$rc" -eq 3 ] || [ "$rc" -eq 4 ] || log "screener grade rc=$rc"
  date +%F > "$MARKER"
  log "screener run+grade done"
}
log "screener-sched start pid=$$"
run_once
while true; do
  now_hhmm=$(date +%H%M); today=$(date +%F)
  last=$(cat "$MARKER" 2>/dev/null || echo "")
  if [ "$(date +%u)" -le 5 ] && [ "$now_hhmm" -ge "$EOD_HHMM" ] && [ "$last" != "$today" ]; then
    run_once
  fi
  sleep 60
done
```

```bash
chmod 700 "$FINN_HOME/run/screener-sched.sh"
bash -n "$FINN_HOME/run/screener-sched.sh" && echo syntax-ok
# start it now (supervisor in 3.7 will keep it alive):
nohup bash "$FINN_HOME/run/screener-sched.sh" >/dev/null 2>&1 &
sleep 5; tail -5 "$FINN_HOME/logs/screener-sched.log"
```
Expected: `syntax-ok`, log shows `screener-sched start pid=...` and
`screener run+grade done` (or a tolerated rc=3/4 line if a feeder
token is still old — Phase 1 fixed that).

### 3.2 Registrar-Hub: accept + store horizon_grades (req 2; item 1)

The Desk validator already emits `horizon_grades` in
`validator.derived` (validator.py:24, 56) and its FOLLOW-UP comment
names exactly this change. Apply in `Registrar/`:

```diff
--- a/Registrar/src/registrar/hub_bundle.py
+++ b/Registrar/src/registrar/hub_bundle.py
@@ line 40
- DERIVED_KEYS = {"expected_profit_pct", "max_risk_pct", "risk_reward",
-                 "horizon_sessions", "reference_price"}
+ DERIVED_KEYS = {"expected_profit_pct", "max_risk_pct", "risk_reward",
+                 "horizon_sessions", "reference_price", "horizon_grades"}
@@ ~line 313 — ONE canonical hunk for validator.derived (with required=):
         if v["derived"] is not None:
-            _closed(v["derived"], DERIVED_KEYS, "validator.derived")
+            _closed(v["derived"], DERIVED_KEYS, "validator.derived",
+                    required=DERIVED_KEYS - {"horizon_grades"})
+            if "horizon_grades" in v["derived"]:
+                _validate_horizon_grades(v["derived"]["horizon_grades"],
+                                         "validator.derived.horizon_grades")
```
Add the helper next to `_closed` (~line 149):

```python
# D85: exactly one DAY/SHORT entry with windows [1,2,3], exactly one
# SWING entry with [5,10,15], unique classes, exactly one deciding
# grade overall. Type-check window_sessions BEFORE sorting (a bare int
# would raise TypeError, not a clean rejection).
HGRADE_WINDOWS = {"DAY/SHORT": [1, 2, 3], "SWING": [5, 10, 15]}

def _validate_horizon_grades(value, what):
    if not isinstance(value, list) or not value:
        _bad(f"{what} must be a non-empty list")
    seen = set()
    for i, g in enumerate(value):
        _closed(g, {"horizon", "window_sessions", "decides"}, f"{what}[{i}]")
        h = g["horizon"]
        if h not in HGRADE_WINDOWS:
            _bad(f"{what}[{i}].horizon must be DAY/SHORT or SWING")
        if h in seen:
            _bad(f"{what}[{i}].horizon {h} duplicated (one entry per class)")
        seen.add(h)
        ws = g["window_sessions"]
        if (not isinstance(ws, list) or not ws
                or not all(isinstance(x, int) and not isinstance(x, bool)
                           and x >= 1 for x in ws)):
            _bad(f"{what}[{i}].window_sessions must be a list of positive ints")
        if sorted(ws) != sorted(HGRADE_WINDOWS[h]):
            _bad(f"{what}[{i}].window_sessions must be "
                 f"{HGRADE_WINDOWS[h]} for {h}")
        if not isinstance(g["decides"], bool):
            _bad(f"{what}[{i}].decides must be a boolean")
    for h in HGRADE_WINDOWS:
        if h not in seen:
            _bad(f"{what} missing required class {h}")
    if sum(1 for g in value if g["decides"]) != 1:
        _bad(f"{what}: exactly one entry must have decides=true (D85)")
```
Apply the SAME validator to `thesis.derived.horizon_grades` —
`_closed(o, keys, what, required=None)` defaults required=keys
(hub_bundle.py:143-148), so adding horizon_grades to DERIVED_KEYS
would make it MANDATORY for old bundles; pass
required=DERIVED_KEYS - {"horizon_grades"} on BOTH calls. The thesis
variable at ~line 351 is `t` (NOT `th`):

```diff
--- a/Registrar/src/registrar/hub_bundle.py
+++ b/Registrar/src/registrar/hub_bundle.py
@@ ~line 351 — thesis.derived:
-        _closed(t["derived"], DERIVED_KEYS, "thesis.derived")
+        _closed(t["derived"], DERIVED_KEYS, "thesis.derived",
+                required=DERIVED_KEYS - {"horizon_grades"})
+        if "horizon_grades" in t["derived"]:
+            _validate_horizon_grades(t["derived"]["horizon_grades"],
+                                     "thesis.derived.horizon_grades")
```
The tracker also hardcodes the windows — patch it too, or no 1/2/3
rows are ever written:

```diff
--- a/Registrar/src/registrar/hub_track.py
+++ b/Registrar/src/registrar/hub_track.py
@@ docstring (~lines 1-10: still says horizons 5/10/15) — update the text
@@ line 29
- HORIZONS = (5, 10, 15)
+ HORIZONS = (1, 2, 3, 5, 10, 15)   # D85: DAY/SHORT windows 1-3 added
```
New migration `Registrar/src/registrar/migrations/0033_horizon_grades.sql`
(max existing is 0032). The 0028 CHECK is auto-named by PostgreSQL
(`idea_grade_horizon_check`), so drop it robustly by definition:

```sql
-- D85: idea_grade stores one row per horizon window, including the
-- DAY/SHORT class (1/2/3 sessions). Replaces the 0028 CHECK.
-- NOTE: do NOT call registrar.protect here — 0028 (line 114) already
-- installed the append-only triggers on registrar.idea_grade.
DO $$
DECLARE c text;
BEGIN
  FOR c IN SELECT conname FROM pg_constraint
           WHERE conrelid = 'registrar.idea_grade'::regclass
             AND pg_get_constraintdef(oid) LIKE '%5_sessions%'
  LOOP EXECUTE format('ALTER TABLE registrar.idea_grade DROP CONSTRAINT %I', c);
  END LOOP;
END $$;
ALTER TABLE registrar.idea_grade ADD CONSTRAINT idea_grade_horizon_check
  CHECK (horizon IN ('1_sessions', '2_sessions', '3_sessions',
                     '5_sessions', '10_sessions', '15_sessions'));
```
Register the migration as hub-only (migrate.py:14 skips
HUB_ONLY_MIGRATIONS on the registrar plane, where
`registrar.idea_grade` does not exist):

```diff
--- a/Registrar/src/registrar/migrate.py
+++ b/Registrar/src/registrar/migrate.py
@@ line 14
- HUB_ONLY_MIGRATIONS = {28, 29, 30, 31, 32} # the Hub's idea/draft/thesis tables: not created under plane=registrar
+ HUB_ONLY_MIGRATIONS = {28, 29, 30, 31, 32, 33} # the Hub's idea/draft/thesis tables: not created under plane=registrar
```
Apply with the real runner (cli.py:92), then verify:

```bash
REGISTRAR_HOME="$LIVE/registrar-hub" \
  "$REPO/Registrar/.venv/bin/registrar" --plane hub migrate
set -a; . "$LIVE/registrar-hub/secrets/db.env"; set +a   # DSNs, never printed
psql "$REGISTRAR_OWNER_DSN" \
  -c "SELECT version FROM registrar.schema_migrations ORDER BY version DESC LIMIT 3"
```
Expected: migrate prints applied migrations incl. 0033; the query
shows 33 at the top. `cd Registrar && .venv/bin/python -m py_compile
src/registrar/hub_bundle.py src/registrar/migrate.py src/registrar/hub_track.py
&& echo compiled`. After Phase 6, a desk bundle with horizon_grades
ingests (202/200, not `rejected:schema`). Rollback: restore the PG
database from the Phase 0 backup (preferred), or drop the new
constraint and re-add the 0028 CHECK; revert hub_bundle.py (bundles
without the key still pass).

Ingest after every desk run (also inside desk-worker, 3.3). BEFORE
the first ingest/track anywhere, run the OWNER-STEP hub settings block
at the end of §3.3 (`settings set calendar_symbol ...`) — ingest/track
refuse without them:

```bash
REGISTRAR_HOME="$LIVE/registrar-hub" \
  "$REPO/Registrar/.venv/bin/registrar" --plane hub ingest \
  --desk "$LIVE/desk"
```
Expected: prints stored/duplicate counts, exit 0. If `ingest` verb
not found: `registrar --plane hub --help | grep -i ingest` and use
the real verb.

### 3.3 Desk queue worker — automatic `desk run` (req 4; items 14, 15, D)

`desk serve` (:8706) is intake-only by design (daemon.py docstring:
the run job is started by the Scheduler, never by a request). On WSL
the scheduler is this nohup loop. Create
`$FINN_HOME/run/desk-worker.sh`:

```bash
#!/usr/bin/env bash
# desk-worker.sh — drains the Desk intake queue on a schedule:
# every 5 min run `desk run` (analyst+counsel+validator pipeline,
# DESK_STARTED_BY=scheduler so cli.py:302 records started_by=
# scheduler), then hand the outbox to Registrar-Hub ingest.
# rc=4 = refused/nothing-to-do, tolerated (cli.py:299-318).
set -eu
FINN_HOME="${FINN_HOME:-/tmp/opencode/unblock-live/analysts}"
LIVE=/tmp/opencode/unblock-live
REPO=/home/<user>/FinnancialDaemon
DESK="$REPO/Desk/.venv/bin/desk"
REGISTRAR="$REPO/Registrar/.venv/bin/registrar"
RUN_DIR="$FINN_HOME/run"; LOG_DIR="$FINN_HOME/logs"
PID_FILE="$RUN_DIR/desk-worker.pid"; LOG_FILE="$LOG_DIR/desk-worker.log"
SLEEP_S=300
mkdir -p "$RUN_DIR" "$LOG_DIR"
echo $$ > "$PID_FILE"
trap 'rm -f "$PID_FILE"; exit 0' TERM INT
log() { printf '%s %s\n' "$(date -Is)" "$*" >> "$LOG_FILE"; }
log "desk-worker start pid=$$"
while true; do
  if DESK_STARTED_BY=scheduler "$DESK" --home "$LIVE/desk" run \
       --max-candidates 10 >> "$LOG_FILE" 2>&1; then
    log "desk run ok"
  else
    rc=$?
    if [ "$rc" -eq 4 ]; then log "desk run refused (rc=4), tolerated"
    else log "desk run rc=$rc"; fi
  fi
  if REGISTRAR_HOME="$LIVE/registrar-hub" "$REGISTRAR" --plane hub \
       ingest --desk "$LIVE/desk" >> "$LOG_FILE" 2>&1; then
    log "registrar ingest ok"
  else
    log "registrar ingest rc=$?"
  fi
  # shadow-track filed theses + grade ideas for every horizon window
  # (hub_track.py; needs hub setting calendar_symbol — OWNER-STEP):
  if REGISTRAR_HOME="$LIVE/registrar-hub" "$REGISTRAR" --plane hub \
       track >> "$LOG_FILE" 2>&1; then
    log "registrar track ok"
  else
    log "registrar track rc=$? (needs hub settings — see the OWNER-STEP block below)"
  fi
  sleep "$SLEEP_S"
done
```
OWNER-STEP (run BEFORE the first ingest/track, not after): the
tracker needs hub settings — the hub plane verb is `settings set`
(cli.py:69), NOT `config set`; hub_track.py:39 reads
`calendar_symbol` via `hub_settings.require`, and hub_settings.py:10-12
also lists `max_filing_lag_sessions` (required on a fresh host; the
live hub already has calendar_symbol=SPY — verify, don't assume):

```bash
REGISTRAR_HOME="$LIVE/registrar-hub" "$REPO/Registrar/.venv/bin/registrar" \
  --plane hub settings show    # check calendar_symbol / max_filing_lag_sessions
REGISTRAR_HOME="$LIVE/registrar-hub" "$REPO/Registrar/.venv/bin/registrar" \
  --plane hub settings set calendar_symbol SPY
REGISTRAR_HOME="$LIVE/registrar-hub" "$REPO/Registrar/.venv/bin/registrar" \
  --plane hub settings set max_filing_lag_sessions 2   # only if missing
REGISTRAR_HOME="$LIVE/registrar-hub" "$REPO/Registrar/.venv/bin/registrar" \
  --plane hub settings show    # verify both listed
```

```bash
chmod 700 "$FINN_HOME/run/desk-worker.sh"
bash -n "$FINN_HOME/run/desk-worker.sh" && echo syntax-ok
nohup bash "$FINN_HOME/run/desk-worker.sh" >/dev/null 2>&1 &
sleep 8; tail -8 "$FINN_HOME/logs/desk-worker.log"
```
Expected: log shows `desk-worker start`, one `desk run ...` JSON
line (`stop_reason` either `done` or refused rc=4 — both fine) and
`registrar ingest ok`. Verify draining (EX-02/03 acceptance): after
Phase 6, `finn submit MSFT --said 'test' --consent yes` (owner
terminal, Phase 7) returns 202 `queued`; within <= 5 min
`finn submissions poll` shows a terminal state (not stuck `queued`).
If RC=4 `feeder_unavailable` repeats: a feeder token is still
expired — rerun Phase 1 for that service. On the real server, use
`InfraSetup/deploy/systemd/finndaemon-desk-run.{service,timer}`
(`OnCalendar=*:0/5`, `Environment=DESK_STARTED_BY=scheduler`) plus
`finndaemon-registrar-hub-ingest.timer`.

### 3.4 VIX risk regime in the Desk (req 3; proposal branch)

Design per `origin/proposal/desk-vix-regime-2026-12-24`
(`docs/proposal_2026-12-24_desk_vix_regime_check.md`): data from
DataFeeder (`_VIX` maps to `VIX.INDX`, daily bars only — a quote
request raises FeedError, so the Desk reads bars, never a VIX
quote), regime block in the snapshot, prompts include it, and ONE
deterministic Validator rule judges regime consistency. The
proposal has NO numeric thresholds — they are owner politics (D2),
so the rule refuses (never invents) when unset.

Step 1 — watch `_VIX` (owner-run politics command):

```bash
"$REPO/DataFeeder/.venv/bin/datafeeder" --home "$LIVE/datafeeder" \
  watch add _VIX
curl -s -H "Authorization: Bearer $(cat $FINN_HOME/secrets/datafeeder.token)" \
  'http://127.0.0.1:8703/v1/bars/_VIX?limit=5'   # expect JSON bars
```
Expected: `... watch add _VIX` prints `_VIX: watched`; bars call
returns 200 with a bars array (empty until the next collection;
that is fine — V13 handles missing regime, below). If 4xx: token
expired/scope — rerun Phase 1.1.

Step 2 — `Desk/src/desk/evidence.py`: its `SYMBOL_RE`
(`^[A-Z][A-Z0-9.\-]{0,9}\Z`, line ~23) rejects `_VIX` — allow one
leading underscore (DataFeeder accepts `_VIX`, api.py:194):

```diff
--- a/Desk/src/desk/evidence.py
+++ b/Desk/src/desk/evidence.py
@@ ~line 23
- SYMBOL_RE = re.compile(r"^[A-Z][A-Z0-9.\-]{0,9}\Z")
+ SYMBOL_RE = re.compile(r"^_?[A-Z][A-Z0-9.\-]{0,9}\Z")  # _VIX allowed (regime)
```
(plus a unit test: `evidence` accepts `_VIX`, rejects `A_B`).

Step 2b — `Desk/src/desk/snapshot.py`: `replace` is NOT imported
(line 7: `from dataclasses import dataclass, field`) — add it, add the
regime field to the `Snapshot` dataclass (class at line 36), and add
`with_regime` as a MODULE-LEVEL function next to `with_served`
(snapshot.py:125 — `with_served` is module-level, NOT a method; do not
put it inside the class or the diff splits the class body):

```diff
--- a/Desk/src/desk/snapshot.py
+++ b/Desk/src/desk/snapshot.py
@@ line 7
- from dataclasses import dataclass, field
+ from dataclasses import dataclass, field, replace
@@ Snapshot fields (class Snapshot, line 36)
     quote: Decimal | None
     adjustments: tuple
     news: tuple
+    regime: dict | None = None
     served: frozenset = field(default_factory=frozenset)
@@ module level, after with_served (~line 125)
+def with_regime(snap: "Snapshot", regime: dict | None) -> "Snapshot":
+    return replace(snap, regime=regime)
```
Add the module-level `regime_block` helper right after `with_regime`
(same file):

```python
def regime_block(source, symbol: str, lookback: int) -> dict | None:
    """VIX regime from stored _VIX bars: close, 1d change, percentile
    of close over the lookback window, as_of and age_days. None when
    no _VIX bars exist (a legitimate state the Validator judges)."""
    try:
        bars = source.bars(symbol, lookback + 1)
    except Exception:
        return None
    if not bars or len(bars) < 2:
        return None
    closes = [Decimal(str(b["close"])) for b in bars]
    last, prev = closes[-1], closes[-2]
    change_1d = CTX.divide(CTX.multiply(last - prev, Decimal(100)), prev)
    rank = sum(1 for c in closes if c < last)
    percentile = CTX.divide(CTX.multiply(Decimal(rank), Decimal(100)),
                            Decimal(len(closes)))
    last_date = date.fromisoformat(bars[-1]["date"])
    as_of = datetime(last_date.year, last_date.month, last_date.day,
                     21, 0, 0, tzinfo=timezone.utc)
    age_days = (datetime.now(timezone.utc) - as_of).days
    return {"symbol": symbol, "close": str(last),
            "change_1d_pct": str(change_1d), "percentile": str(percentile),
            "lookback": lookback,
            "as_of": as_of.strftime("%Y-%m-%dT%H:%M:%SZ"),
            "age_days": age_days}
```
In `pipeline.py` at the snapshot build (`SN.build(self.source,
c.symbol)`, ~line 143; `self.profile` exists, RunJob.__init__
~55-56) attach the block via the module-level helper:

```diff
--- a/Desk/src/desk/pipeline.py
+++ b/Desk/src/desk/pipeline.py
@@ ~line 143
-        snap = SN.build(self.source, c.symbol)
+        snap = SN.build(self.source, c.symbol)
+        lookback = (self.profile.raw.get("vix_lookback_sessions", 20)
+                    if self.profile else 20)
+        snap = SN.with_regime(snap, SN.regime_block(self.source, "_VIX", lookback))
```

Step 3 — `Desk/src/desk/prompts.py`, in `evidence_summary` (used by
both Analyst and Counsel prompts):

```diff
     lines += [f"  {u}" for u in sorted(snap.served)]
+    reg = snap.regime
+    if reg is not None:
+        lines += [f"regime: {reg['symbol']} close={reg['close']} "
+                  f"change_1d_pct={reg['change_1d_pct']} "
+                  f"percentile={reg['percentile']} lookback={reg['lookback']} "
+                  f"as_of={reg['as_of']} age_days={reg['age_days']}"]
     return "\n".join(lines)
```

Step 4 — `Desk/src/desk/validator.py`: add rule V13 after V9
(~line 126), before `return report(rules, d)`:

```diff
+def _profile_get(profile, key):
+    """Read a profile key from raw; None when unset (never invent)."""
+    return profile.raw.get(key)
+
+
+def _regime_pass(snap, profile, derived):
+    """V13_regime: VIX percentile vs lookback; when percentile >
+    cutoff require stop distance (derived max_risk_pct) >= k*ATR.
+    detail is numeric only. Refuses (not passed, detail names the
+    problem) when a threshold is unset or the regime block is
+    missing/stale."""
+    keys = ("vix_percentile_cutoff", "vix_atr_multiple_k",
+            "vix_lookback_sessions", "vix_max_stale_days")
+    vals = {k: _profile_get(profile, k) for k in keys}
+    missing = [k for k, v in vals.items() if v is None]
+    if missing:
+        return False, "missing " + ", ".join(missing)
+    regime = getattr(snap, "regime", None)
+    if regime is None:
+        return False, "regime block missing (no _VIX bars watched?)"
+    as_of = regime.get("as_of")
+    if as_of is None:
+        return False, "regime as_of missing"
+    try:
+        age = (date.today() - date.fromisoformat(str(as_of)[:10])).days
+    except ValueError:
+        return False, f"regime as_of unparseable {as_of!r}"
+    max_stale = vals["vix_max_stale_days"]
+    if age > max_stale:
+        return False, f"regime stale: age={age} max_stale_days={max_stale}"
+    percentile = regime.get("percentile")
+    if percentile is None:
+        return False, "regime percentile missing"
+    pct = Decimal(str(percentile))
+    cutoff = Decimal(str(vals["vix_percentile_cutoff"]))
+    if pct <= cutoff:
+        return True, f"regime_percentile={pct} cutoff={cutoff}"
+    atr = snap.atr_pct_15()          # snapshot.py:61-69
+    stop = derived.get("max_risk_pct")   # validator.py:53: pct(entry-stop, entry)
+    k = Decimal(str(vals["vix_atr_multiple_k"]))
+    if atr is None or atr == 0 or stop is None:
+        return False, "atr or max_risk_pct unavailable"
+    required = CTX.multiply(k, atr)
+    ok = Decimal(str(stop)) >= required
+    return ok, f"max_risk_pct={stop} required={format(required, 'f')} k={k}"
+
+
     rules.append(_r("V9", ok, det))
+    regime_ok, regime_det = _regime_pass(snap, profile, d)
+    rules.append(_r("V13", regime_ok, f"V13_regime {regime_det}"))
     return report(rules, d)
```

Step 4b — `Desk/src/desk/profile.py`: `parse()` rejects unknown keys
("every threshold is the owner's; no defaults"), so the four VIX keys
must be declared first (INTS/DECS at lines 12-14, dataclass fields at
17-27):

```diff
--- a/Desk/src/desk/profile.py
+++ b/Desk/src/desk/profile.py
@@ line 12
- INTS = {"text_max_chars": 1, "list_max_items": 1, "max_entry_valid_sessions": 1}
- DECS = {"max_entry_dist_pct", "stop_atr_min", "stop_atr_max", "min_risk_reward", "min_avg_dollar_volume"}
+ INTS = {"text_max_chars": 1, "list_max_items": 1, "max_entry_valid_sessions": 1,
+         "vix_lookback_sessions": 1, "vix_max_stale_days": 1}
+ DECS = {"max_entry_dist_pct", "stop_atr_min", "stop_atr_max", "min_risk_reward",
+         "min_avg_dollar_volume", "vix_percentile_cutoff", "vix_atr_multiple_k"}
@@ dataclass Profile (~lines 17-27): add the four fields
     min_avg_dollar_volume: Decimal
+    vix_lookback_sessions: int
+    vix_max_stale_days: int
+    vix_percentile_cutoff: Decimal
+    vix_atr_multiple_k: Decimal
```
(parse() builds `out` from INTS/DECS and passes `**out`, so no further
change needed there.)

Step 5 — OWNER-STEP: the owner writes the four threshold numbers into
a COMPLETE profile file. `parse()` requires EVERY key (missing keys
are rejected, profile.py:45-47), so the file must contain all
existing thresholds PLUS the four VIX keys — build it from the
current active profile:

```bash
# Read the ACTIVE profile file DIRECTLY — after Step 4b the old active
# profile no longer parses (the four VIX keys are mandatory in
# parse(), profile.py:36+), so `desk profile show` would ERROR here
# and leave an empty file (deadlock). The store is
# <home>/profiles/<hash>.json named by <home>/profiles/ACTIVE:
cat "$LIVE/desk/profiles/$(cat "$LIVE/desk/profiles/ACTIVE").json" \
  > /tmp/opencode/exfix/profile-raw.json
python3 - <<'PY'
import json
p = "/tmp/opencode/exfix/profile-raw.json"
d = json.load(open(p))
d.pop("hash", None)   # stored files may carry "hash"; parse() rejects unknown keys
VIX = ("vix_percentile_cutoff", "vix_atr_multiple_k",
       "vix_lookback_sessions", "vix_max_stale_days")
for k in list(d):
    if k not in ("text_max_chars", "list_max_items", "max_entry_valid_sessions",
                 "max_entry_dist_pct", "stop_atr_min", "stop_atr_max",
                 "min_risk_reward", "min_avg_dollar_volume") + VIX:
        d.pop(k)      # keep only the known threshold keys (incl. any VIX already set)
# add only MISSING VIX keys with the example defaults — never overwrite
# values the owner already chose on a rerun:
d.setdefault("vix_percentile_cutoff", "80")
d.setdefault("vix_atr_multiple_k", "2.0")
d.setdefault("vix_lookback_sessions", 20)
d.setdefault("vix_max_stale_days", 2)
json.dump(d, open("/tmp/opencode/exfix/profile-vix.json", "w"), indent=2)
print("wrote profile-vix.json with", len(d), "keys")
PY
# set saves a new versioned profile and prints its HASH, then
# ACTIVATE it (set alone does not activate, profile.py:69-75,89):
H=$("$REPO/Desk/.venv/bin/desk" --home "$LIVE/desk" profile set /tmp/opencode/exfix/profile-vix.json | tail -1)
"$REPO/Desk/.venv/bin/desk" --home "$LIVE/desk" profile use "$H"
# only NOW can `profile show` parse (the active profile is VIX-complete):
"$REPO/Desk/.venv/bin/desk" --home "$LIVE/desk" profile show | jq '.vix_percentile_cutoff'
```
The four VIX values above are EXAMPLES — the owner picks the real
numbers (proposal section 5, questions 1-2). Decimal keys must be
STRINGS ("2.0", DECS validation). Expected: `profile show` parses and
prints the new cutoff; `profiles/ACTIVE` now names the new hash.
Until the keys exist, V13 fails closed with `missing <keys>` —
theses are then `invalid` with the reason shown, the safe behavior. Stale-VIX fallback (requirement 3):
age > `vix_max_stale_days` => rule fails with `regime stale: age=...`
and the draft is invalid; the age is always stated in the prompt
line (Step 3), satisfying "state the data age aloud". Sizing/stop
mapping in high regime: stop >= k*ATR is enforced by V13 (the Desk
veto); position-SIZE politics are not hardcoded — the Registrar CLI
has no `portfolio define`; the owner's portfolio/risk numbers live
in the portfolio files under `$FINN_HOME/portfolios/` (OWNER-STEP,
edited by the owner) and are enforced by `finn fit`/`finn size`
(WR9), never by the Operator.
Verify: `cd Desk && .venv/bin/python -m py_compile src/desk/snapshot.py
src/desk/prompts.py src/desk/validator.py && echo compiled`;
`cd Desk && .venv/bin/pytest -q tests/test_validator.py -k regime`
after adding a unit test: synthetic snapshot with regime percentile
99, cutoff 80, k 2, fresh as_of => V13 fails unless stop >= 2*ATR;
unset keys => fails with `missing ...`; stale as_of => fails with
`regime stale`. Rollback: profile flag off / revert the three
files; V13 never blocks when keys unset IF the owner prefers —
no: keep fail-closed; to disable, remove the rule registration
line only.

### 3.5 Private localhub on 8714 (item 21)

```bash
export LOCALHUB_HOME="${LOCALHUB_HOME:-$HOME/.eventhub}"
mkdir -p "$LOCALHUB_HOME/run" "$LOCALHUB_HOME/logs"
nohup "$REPO/EventHub/.venv/bin/eventhub" --instance local \
  --port 8714 --home "$LOCALHUB_HOME" run \
  >> "$LOCALHUB_HOME/logs/local.log" 2>&1 &
echo $! > "$LOCALHUB_HOME/run/local.pid"
sleep 3
curl -s http://127.0.0.1:8714/v1/health     # expect {"status":"ready",...}
```
Then create the tokens (Phase 1.3 commands). Verify via the MCP
tool (there is no `finn localhub events` CLI subcommand — the tool
exists only as `finn_localhub_events`, mcp_server.py:209-217):

```bash
cd ~/Operator && FINN_HOME="$FINN_HOME" FINN_AGENT_ROLE=operator \
  opencode run --standalone -s "call finn_localhub_events and show the raw result" 2>&1 | tail -5
```
must NOT say "cannot read the localhub token file" anymore; expect a
200-shaped JSON events list (possibly empty). Then the REAL publish
probe (uses the Analysts venv python — system python3 has no finn;
subject must match SUBJECT_RE `^[A-Za-z0-9]...`, store.py:26, so no
leading underscore; status only, the token is never printed):

```bash
FINN_HOME="$FINN_HOME" "$REPO/Analysts/.venv/bin/python" -c "
from finn.localhub import LocalHub
from finn.config import Config
print(LocalHub(Config()).publish({'kind':'submission_result','subject':'SELFTEST','ref':'selftest:1','event_time':'2026-12-29T00:00:00Z','payload':{'submission_id':'x','state':'discarded'}}))"
```
must print `200` (EventHub wraps write results in `Response(200)`,
api.py:316; accept 200 or 201). If 403: kind sources do not include `waker`
— fix with `kinds set submission_result --sources waker` (Phase 1.3).
If 422: subject/ref failed SUBJECT_RE/KIND_RE. 8704/8804 stay refused
for the private hub (`Analysts/src/analysts/config.py:86-94`). If
the port is taken: `ss -ltnp | grep 8714` and kill the stale holder.
Rollback: kill the pid; keep `bases.localhub` at 8714 (8702 is the
EventHub NOTIFY port, docs/eventhub.md:37 — the old setup.sh/README
labelled it "local hub (priv)", which was the bug).

### 3.6 Proxy — SKIPPED on this WSL host by design (item 5/G)

Mode L is loopback-only (D-2026-12-26-29), so the Proxy is not needed
here; `finndaemon check` will show proxy FAIL
(`InfraSetup/bin/finndaemon:432-439`) — record it as an
ACCEPTED-WARN on WSL in 8.3. Do NOT hand-write a proxy.toml: the
schema requires `[listen] server_names` and upstreams in `host:port`
form (`Proxy/src/finnproxy/config.py:84-92`). On the real Server,
generate it with the owner-driven skeleton `Proxy/setup.sh:61-75`
and start `finnproxy serve` (OWNER-STEP: TLS cert paths, server
names). Rollback on WSL: nothing to roll back.

### 3.7 Watchdog + supervisor (req 5; item: no watchdog existed)

Create `$FINN_HOME/run/watchdog.sh`:

```bash
#!/usr/bin/env bash
# watchdog.sh — thesis freshness + worker liveness. ALERT (exit 1)
# if Registrar-Hub's newest thesis (published OR filed) is older
# than MAX_AGE_DAYS, or the desk-worker pidfile is dead.
# Cron/supervisor friendly.
set -eu
FINN_HOME="${FINN_HOME:-/tmp/opencode/unblock-live/analysts}"
LOG_FILE="$FINN_HOME/logs/watchdog.log"
HUB=http://127.0.0.1:8707
TOK_FILE="$FINN_HOME/secrets/registrar.token"
MAX_AGE_DAYS=3
mkdir -p "$FINN_HOME/logs"
alert() { printf 'ALERT %s %s\n' "$(date -Is)" "$*" >> "$LOG_FILE"
          echo "ALERT: $*"; exit 1; }
[ -f "$TOK_FILE" ] || alert "registrar token file missing"
# Freshness rule (requirement 5): no PUBLISHED thesis for >3 days is
# unacceptable. While the go-live gate is closed nothing can publish,
# so then freshness is judged on `filed` theses and the gate state is
# reported; with the gate open only `published` counts.
gate=$(curl -s --max-time 10 -H "Authorization: Bearer $(cat "$TOK_FILE")" \
  "$HUB/v1/gate" | jq -r '.gate // .state // "unknown"' 2>/dev/null || echo unknown)
if [ "$gate" = "open" ]; then statuses="published"; else statuses="published filed"; fi
newest_all=""
for st in $statuses; do
  body=$(curl -s --max-time 15 -H "Authorization: Bearer $(cat "$TOK_FILE")" \
    "$HUB/v1/theses?status=$st&limit=200" || echo "")
  n=$(printf '%s' "$body" | jq -r ".theses | map(.received_at) | max // empty" 2>/dev/null || true)
  newest_all=$(python3 -c 'import sys
vals=[v for v in sys.argv[1:] if v]
print(max(vals) if vals else "")' "$newest_all" "$n")
done
[ -n "$newest_all" ] || alert "no thesis at $HUB/v1/theses (statuses: $statuses; gate=$gate)"
fresh=$(python3 -c '
import sys, datetime as dt
newest = dt.datetime.fromisoformat(sys.argv[1].replace("Z", "+00:00"))
cutoff = dt.datetime.now(dt.timezone.utc) - dt.timedelta(days=int(sys.argv[2]))
print("yes" if newest >= cutoff else "no")' "$newest_all" "$MAX_AGE_DAYS")
[ "$fresh" = yes ] || alert "newest thesis (published|filed) received_at=$newest_all older than ${MAX_AGE_DAYS}d"
wpid_file="$FINN_HOME/run/desk-worker.pid"
if [ -f "$wpid_file" ] && kill -0 "$(cat "$wpid_file")" 2>/dev/null; then
  echo "OK $(date -Is) gate=$gate newest thesis $newest_all; desk-worker alive"
  exit 0
fi
alert "desk-worker not running (pidfile $wpid_file missing or dead)"
```
Create `$FINN_HOME/run/supervisor.sh`:

```bash
#!/usr/bin/env bash
# supervisor.sh — tiny WSL supervisor (no systemd, D-2026-12-26-32):
# keeps screener-sched.sh and desk-worker.sh alive, runs watchdog.sh
# at start and every 6h, and runs token-preflight hourly.
set -eu
FINN_HOME="${FINN_HOME:-/tmp/opencode/unblock-live/analysts}"
RUN_DIR="$FINN_HOME/run"; LOG_DIR="$FINN_HOME/logs"
LOG_FILE="$LOG_DIR/supervisor.log"; PID_FILE="$RUN_DIR/supervisor.pid"
CHILDREN=("screener-sched.sh" "desk-worker.sh")
TICK_S=$((6 * 3600))
mkdir -p "$RUN_DIR" "$LOG_DIR"
echo $$ > "$PID_FILE"
log() { printf '%s %s\n' "$(date -Is)" "$*" >> "$LOG_FILE"; }
alive() { [ -f "$1" ] && kill -0 "$(cat "$1")" 2>/dev/null; }
start_child() {
  local pid_file="$RUN_DIR/${1%.sh}.pid"
  if alive "$pid_file"; then log "already running: $1 (pid $(cat "$pid_file"))"
  else rm -f "$pid_file"; nohup bash "$RUN_DIR/$1" >> "$LOG_FILE" 2>&1 &
       echo $! > "$pid_file"              # supervisor writes the pidfile itself
       log "started $1 (pid $!)"; fi
}
children_pids() { for c in "${CHILDREN[@]}"; do f="$RUN_DIR/${c%.sh}.pid"
  alive "$f" && cat "$f"; done; return 0; }   # return 0: under set -e a dead-last-child would kill PIDS=(...)
PIDS=()
cleanup() { log "supervisor TERM, stopping children"
  # recompute LIVE child pids from the pidfiles (the cached PIDS may
  # be stale right after async nohup launches):
  for p in $(children_pids || true); do kill "$p" 2>/dev/null || true; done
  rm -f "$PID_FILE"; exit 0; }
trap cleanup TERM INT
log "supervisor start pid=$$"
for c in "${CHILDREN[@]}"; do start_child "$c"; done
PIDS=($(children_pids))
bash "$RUN_DIR/watchdog.sh" >> "$LOG_FILE" 2>&1 || log "watchdog rc=$? (see watchdog.log)"
bash "$RUN_DIR/token-preflight.sh" >> "$LOG_DIR/preflight.log" 2>&1 || log "preflight rc=$?"
while true; do
  sleep "$TICK_S" & wait $!
  bash "$RUN_DIR/watchdog.sh" >> "$LOG_FILE" 2>&1 || log "watchdog rc=$?"
  bash "$RUN_DIR/token-preflight.sh" >> "$LOG_DIR/preflight.log" 2>&1 || log "preflight rc=$?"
  for c in "${CHILDREN[@]}"; do start_child "$c"; done
  PIDS=($(children_pids))
  log "tick: children: ${PIDS[*]:-none}"
done
```

```bash
chmod 700 "$FINN_HOME/run/watchdog.sh" "$FINN_HOME/run/supervisor.sh"
bash -n "$FINN_HOME/run/watchdog.sh" && bash -n "$FINN_HOME/run/supervisor.sh" && echo syntax-ok
# stop the individually started loops, let the supervisor own them:
kill "$(cat "$FINN_HOME/run/desk-worker.pid")" 2>/dev/null || true
kill "$(cat "$FINN_HOME/run/screener-sched.pid")" 2>/dev/null || true
sleep 1
nohup bash "$FINN_HOME/run/supervisor.sh" >/dev/null 2>&1 &
sleep 8; tail -8 "$FINN_HOME/logs/supervisor.log"
bash "$FINN_HOME/run/watchdog.sh"; echo "watchdog rc=$?"
```
Expected: `syntax-ok`; supervisor log shows both children started;
`watchdog rc=1` is EXPECTED before Phase 7 if no thesis (published
or filed) is fresher than 3 days — that is the alert working, check
`$FINN_HOME/logs/watchdog.log` for the ALERT line; after Phase 7
seeds theses it must be `rc=0` even while the gate is closed
(filed theses count). If watchdog 401s: registrar token — Phase 1.2.
Rollback: `kill $(cat $FINN_HOME/run/supervisor.pid)`.

## Phase 4 — Operator permissions & skill (req 6; items 12, 15-19, 22, B, H)

All edits in `Analysts/deploy/operator_workspace_opencode/` (rendered
to ~/Operator in Phase 2 — re-run both renderers with `--check`
afterwards to confirm rc=0).

### 4.1 `opencode.json` — close the shell catch-all and the MCP leak

OpenCode permissions are last-match-wins, and the global
`~/.config/opencode/agents/*.md` append `shell "*": ask` AFTER the
project file when `--agent <role>` is used (item 19b) — so the manual
rule is: never use `--agent` inside ~/Operator.

```diff
--- a/Analysts/deploy/operator_workspace_opencode/opencode.json
+++ b/Analysts/deploy/operator_workspace_opencode/opencode.json
@@ lines 18-23 — first permission rule
     {
       "action": "shell",
       "resource": "*",
-      "effect": "ask"
+      "effect": "deny"
     },
@@ end of "permissions" array (after the last edit rule ~line 458).
NOTE: there is NO `"action": "mcp"` in OpenCode v2 — MCP tools are
permission actions named `<server>_<tool>` with resource `*`
(opencode.ai/docs/permissions). So deny each NON-finn MCP server
explicitly, then allow finn last (last match wins). The global
~/.config/opencode/opencode.json currently registers these servers
(verify at apply time with
`python3 -c "import json;print(list(json.load(open('/home/<user>/.config/opencode/opencode.json'))['mcp']['servers']))"`):
search, fetch, memory, markitdown, filesystem, ripgrep, playwright,
serena, github, context7. Generate one deny rule per server actually
present, e.g.:

```diff
     {
       "action": "edit",
       "resource": "~/.ssh/**",
       "effect": "deny"
-    }
+    },
+    { "action": "search_*",        "resource": "*", "effect": "deny" },
+    { "action": "fetch_*",         "resource": "*", "effect": "deny" },
+    { "action": "memory_*",        "resource": "*", "effect": "deny" },
+    { "action": "markitdown_*",    "resource": "*", "effect": "deny" },
+    { "action": "filesystem_*",    "resource": "*", "effect": "deny" },
+    { "action": "ripgrep_*",       "resource": "*", "effect": "deny" },
+    { "action": "playwright_*",    "resource": "*", "effect": "deny" },
+    { "action": "serena_*",        "resource": "*", "effect": "deny" },
+    { "action": "github_*",        "resource": "*", "effect": "deny" },
+    { "action": "context7_*",      "resource": "*", "effect": "deny" },
+    { "action": "opencode_*",      "resource": "*", "effect": "deny" },
+    { "action": "finn_*",          "resource": "*", "effect": "allow" }
   ]
 }
```
Effect: raw shell (`sleep`, compound commands) is denied, not asked
(item 16); only the explicit `allow`/`ask` `finn ...` / `registrar
portfolio|thesis ... read` shell patterns work (lines 236-328); only
the `finn` MCP server's tools are callable (item 19a — the denies
above cover every other globally registered server). Keep
`"finn submit *"` at `ask` (~line 301): OpenCode patterns cannot
express "without --consent", and the no-consent form only prints the
disclosure and opens no socket (item 17 stays host-gated, which is
the safe side; EX-03c-noauto still prompts once for the disclosure).
Verify: `python3 -m json.tool opencode.json > /dev/null && echo json-ok`,
then the Phase 4.5 runtime probe MUST list only `finn_*` tools — if any
non-finn MCP tool answers, add its `<server>_*` deny rule.

### 4.2 AGENTS.md / SKILL.md — Flow C phrasing (item 18) + never-poll (item 15)

Port branch `origin/fix/operator-flow-c-intent-2026-12-24` (f8b4512)
into the opencode workspace files — apply its hunks to
`AGENTS.md` (section "3. **Submit his idea...**") and `SKILL.md`
(section "## Flow C") exactly as the branch diff shows
(`git -C Analysts diff main origin/fix/operator-flow-c-intent-2026-12-24
-- deploy/operator_workspace_opencode/`), so "I want the Desk to
evaluate MSFT" routes to `finn submit`, not `finn ticker request`.
Then append to BOTH files:

```markdown
## Never poll
After `finn submit ... --consent yes` returns `202 queued`, do not
run sleep/poll loops (the shell catch-all is now denied anyway).
The desk-worker drains the queue within 5 minutes (Phase 3.3): call
`finn submissions poll` once, report the state it returns, and say
when the next scheduled run is.
```

### 4.3 MCP: theses_list status enum (item 22)

In the finn MCP server file (`Analysts/src/finn/mcp_server.py`,
TOOL_ROUTES doc for `theses_list` ~line 75):

```diff
-    "theses_list": "Public theses; each carries status analysis_not_advice. Say `paper only` beside each while the gate is closed.",
+    "theses_list": "Public theses; status filter accepts filed, published, entered, tp_hit, sl_hit, time_stop, expired_unfilled, discarded, rejected. Each thesis carries status analysis_not_advice. Say `paper only` beside each while the gate is closed.",
```
(valid set from `Registrar/src/registrar/hub_api.py:44-47`). This
kills the 422 probes in EX-01/EX-04.

### 4.4 Ratings tools + Flow D reads (items 22; EX-08, Flow D)

- `datafeeder_ratings` / `datafeeder_ratings_symbol` exist only on
  `Integration` branch `origin/wip/2026-12-26` (commit c09d0c2 —
  verified: it is an INTEGRATION commit, `git -C Analysts cherry-pick
  c09d0c2` will fail). MERGE, do not copy the file: Analysts'
  `src/finn/mcp_server.py` is the real 46-route server with
  `build_server()`/`_local_tools()`; the Integration branch's file is
  a two-tool standalone server. Take from
  `git -C Integration show origin/wip/2026-12-26:src/finn/mcp_server.py`
  ONLY the two ratings handler functions, their registration entries,
  and the `market_db()` helper (mcp_server.py:152-155), and add them
  to Analysts' existing server preserving every current tool. Port
  `tests/test_task5_ratings.py` the same way (34 tests). Runtime
  store: `market_db()` resolves `DATAFEEDER_HOME` then `~/.datafeeder`
  — the operator launcher now exports
  `DATAFEEDER_HOME=/tmp/opencode/unblock-live/datafeeder` (Phase 2.4);
  verify live with `datafeeder_ratings_symbol HPQ`.
  Until the ratings PROVIDER is bound (D-2026-12-26-20, OWNER-STEP),
  the tools answer with `sample_size: 0` windows current/30/90/365 —
  that is the documented interim (EX-08 PASS INTERIM uses newsfeeder
  reads).
- `finn_registrar_{decisions,orders,pending,positions}` stay
  `{"status":"planned"}` stubs (`_local_tools`, mcp_server.py
  ~233-238): the public Hub routes (`/v1/theses`, `/v1/gate`,
  `/v1/stats`) are NOT personal registrar reads, so relabelling them
  would be wrong. Flow D is a documented known-limit (8.3) until a
  real personal-Registrar read source exists — EX-FlowD-read stays
  BLOCKED-by-design.

### 4.5 Re-render and verify the workspace

Apply first (no `--check`), THEN verify with `--check`:

```bash
"$REPO/Analysts/deploy/render_operator.sh" ~/Operator "$FINN_BIN" "$FINN_HOME" --force; echo "rc=$?"
"$REPO/Analysts/deploy/render_operator_opencode.sh" ~/Operator "$FINN_BIN" "$FINN_HOME" --force; echo "rc=$?"
"$REPO/Analysts/deploy/render_operator.sh" ~/Operator "$FINN_BIN" "$FINN_HOME" --check; echo "check1 rc=$?"
"$REPO/Analysts/deploy/render_operator_opencode.sh" ~/Operator "$FINN_BIN" "$FINN_HOME" --check; echo "check2 rc=$?"
grep -n '"effect": "deny"' ~/Operator/opencode.json | head -3
python3 -m json.tool ~/Operator/opencode.json >/dev/null && echo json-ok
cd ~/Operator && opencode run --standalone -s "list the finn tools you have" 2>&1 | tail -20
```
Expected: both `--force` renders rc=0, then both `--check` rc=0;
deny rules present; json-ok; the probe
lists only `finn_*` tools (no memory_*/search/fetch). Known quirk
(item 12/C): `opencode mcp list --standalone` prints "No MCP servers
configured" outside a session even when `opencode run` loads
`mcp.servers.finn` — verify attachment with the run probe above, not
with `mcp list`.

## Phase 5 — Tests per repo (run on the fix branches)

Run in this order; capture output to
`/tmp/opencode/exfix/tests-<repo>.log`:

```bash
mkdir -p /tmp/opencode/exfix
cd /home/<user>/FinnancialDaemon
set -o pipefail
for r in Screener Registrar Analysts Desk DataFeeder NewsFeeder EventHub; do
  (cd "$r" && .venv/bin/pytest -q > /tmp/opencode/exfix/tests-$r.full.log 2>&1; \
   rc=$?; tail -5 /tmp/opencode/exfix/tests-$r.full.log > /tmp/opencode/exfix/tests-$r.log; \
   echo "$r rc=$rc" >> /tmp/opencode/exfix/tests-$r.log; echo "$r rc=$rc")
done
# PG-backed tests for the feeders (skip without the env var):
cd DataFeeder && DATAFEEDER_TEST_PG_DSN="$(cat /tmp/opencode/unblock-live/datafeeder/secrets/pg.dsn 2>/dev/null || true)" \
  .venv/bin/pytest -q > /tmp/opencode/exfix/tests-DataFeeder-pg.log 2>&1; echo "df-pg rc=$?"
cd ../NewsFeeder && NEWSFEEDER_TEST_PG_DSN="$(cat /tmp/opencode/unblock-live/newsfeeder/secrets/pg.dsn 2>/dev/null || true)" \
  .venv/bin/pytest -q > /tmp/opencode/exfix/tests-NewsFeeder-pg.log 2>&1; echo "nf-pg rc=$?"
# Integration (needs every component .venv; Screener/.venv exists):
cd ../Integration && .venv/bin/pytest -q > /tmp/opencode/exfix/tests-Integration.log 2>&1; echo "int rc=$?"
# InfraSetup bash tests (syntax only here; full runs need a clean host):
cd ../InfraSetup && for t in tests/test_*.sh; do bash -n "$t" || echo "SYNTAX FAIL $t"; done; echo bash-syntax-done
# Renderer tests:
cd ../Analysts && .venv/bin/pytest -q tests/test_deploy.py > /tmp/opencode/exfix/tests-Analysts-deploy.log 2>&1; echo "deploy rc=$?"
```
Expected pass/fail (confirmed pre-existing, do not "fix" these now):
- Desk: baseline 451P/3S/1F — the 1F is
  `tests/test_standalone.py::test_no_float_calls`
  (`float(temp)` in `src/desk/hosts.py:331`, a model param).
  IMPORTANT: after the §3.4 patch the profile fixtures MUST carry the
  four VIX keys (`tests/fixtures.py::PROFILE_RAW`,
  `test_settings_profile.py::GOOD`, the snapshot fixtures and the
  exact V1-V12 rule assertions all change — V13 joins the rule set and
  `valid=True` cases need a fresh regime block), so the expected
  counts MOVE; record the new counts in the test log, they are not a
  regression.
- Integration: 1F = KeyError 'screener' path in `tests/harness.py:557`
  when a component venv is missing; with all venvs present it passes.
  `tests/test_task5_ratings.py`: 34 passed.
- DataFeeder/NewsFeeder: PG tests SKIP without the TEST_PG_DSN env
  (superuser-only PG). Registrar PG tests skip without `registrar_test` DB.
New tests to ADD for the Phase 3/4 diffs (coder adds, tester runs):
- Screener: API test in `tests/test_api.py` (next to the existing
  horizon cases at :78-82): `horizon=DAY%2FSHORT` (URL-encoded
  `DAY/SHORT` — the stored class) -> 200 not 422; `horizon=DAY` -> 422.
- Registrar: `tests/registrar/test_bundle_unit.py` case bundle with
  `horizon_grades` accepted; migration applies clean (test_pg_schema).
- Desk: `tests/test_validator.py` V13 cases (unset keys refuse,
  stale refuses, high percentile requires stop >= k*ATR).
- Analysts: `tests/test_deploy.py`-style test for
  render_operator_opencode.sh (idempotent, refuses on diff without
  --force, creates missing files in write mode, flags them in
  --check). Also after the §1.3 localhub-publish diff:
  `tests/finn/test_poll_status.py` and Integration
  `tests/test_full_workflow.py` fixtures must add a mode-600
  `localhub-publish.token` and assert publish() uses it.
If any NEW test fails: stop, paste the traceback into the issue list,
do not proceed to Phase 6.

## Phase 6 — Restart services (order matters: data first, consumers last)

```bash
export FINN_HOME=/tmp/opencode/unblock-live/analysts LIVE=/tmp/opencode/unblock-live REPO=/home/<user>/FinnancialDaemon
# stop old daemons via their pidfiles (never pkill -f blindly).
# Live pidfiles exist BOTH at $LIVE/pids/*.pid (verified:
# desk.pid, desk-run.pid, screener.pid, registrar-hub.pid) AND under
# each home's run/ and pids/ — sweep all three locations:
for pf in "$LIVE"/pids/*.pid "$LIVE"/*/run/*.pid "$LIVE"/*/pids/*.pid \
          "${LOCALHUB_HOME:-$HOME/.eventhub}"/run/*.pid; do
  [ -f "$pf" ] && kill "$(cat "$pf")" 2>/dev/null || true
done
sleep 2
# verify they are really gone before starting replacements:
leftover=0
for p in 8701 8703 8704 8705 8706 8707 8714; do
  code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 2 "http://127.0.0.1:$p/v1/health" || echo 000)
  [ "$code" = "200" ] && { echo "port $p still up — stale process"; leftover=1; }
done
[ "$leftover" = 0 ] || { echo "stop stale holders via ss -ltnp, then retry"; exit 1; }
# start in dependency order with nohup + pidfile per service.
# Daemon verbs: feeders + EventHub use `run` (cli.py:930/1362/308 —
# "run the daemon in the foreground (the default)"); Screener/Desk use
# `serve` (Desk cli.py:49; check `<cli> --help` if one differs).
# NOTE: Predictor (8708) is NOT started here — it has no .venv on this
# host and runs on the Server (D-2026-12-26-16); excluded from the
# expected-200 list below.
start_svc() {  # start_svc <name> <cli> <home> <verb> [extra args...]
  local name="$1" cli="$2" home="$3" verb="$4"; shift 4
  mkdir -p "$home/run" "$home/logs"
  nohup "$cli" --home "$home" "$verb" "$@" >> "$home/logs/$name.log" 2>&1 &
  echo $! > "$home/run/$name.pid"
  echo "started $name pid $(cat "$home/run/$name.pid")"
}
start_svc newsfeeder  "$REPO/NewsFeeder/.venv/bin/newsfeeder" "$LIVE/newsfeeder" run
start_svc datafeeder  "$REPO/DataFeeder/.venv/bin/datafeeder" "$LIVE/datafeeder" run
start_svc eventhub    "$REPO/EventHub/.venv/bin/eventhub"       "$LIVE/eventhub"    run
start_svc screener    "$REPO/Screener/.venv/bin/screener"       "$LIVE/screener"    serve
start_svc desk        "$REPO/Desk/.venv/bin/desk"               "$LIVE/desk"        serve
# Registrar-Hub: hub plane uses `serve` (cli.py:72, hub only) with
# REGISTRAR_HOME, NOT --home:
mkdir -p "$LIVE/registrar-hub/run" "$LIVE/registrar-hub/logs"
REGISTRAR_HOME="$LIVE/registrar-hub" nohup \
  "$REPO/Registrar/.venv/bin/registrar" --plane hub serve \
  >> "$LIVE/registrar-hub/logs/hub.log" 2>&1 &
echo $! > "$LIVE/registrar-hub/run/hub.pid"; echo "started hub pid $(cat "$LIVE/registrar-hub/run/hub.pid")"
# private hub (Phase 3.5 may have started it already):
curl -s -o /dev/null --max-time 2 http://127.0.0.1:8714/v1/health || \
  start_svc localhub "$REPO/EventHub/.venv/bin/eventhub" \
    "${LOCALHUB_HOME:-$HOME/.eventhub}" --instance local --port 8714 run
sleep 4
# health GATE (8708 Predictor intentionally absent): accumulate a
# failure flag and exit nonzero before Phase 7 if anything is off:
fail=0
for p in 8701 8703 8704 8705 8706 8707 8714; do
  code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 3 "http://127.0.0.1:$p/v1/health" || echo 000)
  printf '%s %s\n' "$p" "$code"
  [ "$code" = "200" ] || fail=1
done
bash "$FINN_HOME/run/token-preflight.sh" > /tmp/opencode/exfix/preflight-6.log 2>&1 \
  || fail=1
tail -3 /tmp/opencode/exfix/preflight-6.log
[ "$fail" = 0 ] || { echo "HEALTH GATE FAILED — do not proceed to Phase 7"; exit 1; }
echo "HEALTH GATE OK"
"$REPO/InfraSetup/bin/finndaemon" check 2>&1 | tail -20 || true
```
Expected: all seven ports 200; preflight ends `PREFLIGHT OK`;
`finndaemon check` shows PASS for events/data/news/screener/
registrar-hub/desk, proxy FAIL = accepted-WARN on WSL (3.6), waker
WARN ok, predictor SKIP/WARN (not installed here).
If a service fails to start: read `$LIVE/<svc>/logs/<name>.log`;
the usual cause is a stale pidfile (delete the pidfile, NOT the
data) or an expired token (Phase 1). If a CLI rejects `serve`, run
`<cli> --help` and use its daemon verb.
Rollback: kill in reverse order via the pidfiles above.

## Phase 7 — Rerun ALL tutorial examples via OpenCode in ~/Operator (req 6)

Env for every run (the `operator` launcher from 2.4 exports the same):

```bash
cd ~/Operator
export FINN_HOME=/tmp/opencode/unblock-live/analysts
export FINN_AGENT_ROLE=operator FINN_AGENT_HOST=opencode
export ANALYSTS_WAKE_PROFILE=operator
export FINN_SESSION="opencode-$(date +%Y%m%dT%H%M%S)-$$"
export DATAFEEDER_HOME=/tmp/opencode/unblock-live/datafeeder
# item 24b: raise ONLY the ergo reviewer output cap (back the owner
# file up first; no secrets in it):
cp ~/.config/opencode/opencode.json /tmp/opencode/exfix/opencode.json.bak
python3 - <<'PY'
import json, os
p = os.path.expanduser("~/.config/opencode/opencode.json")
cfg = json.load(open(p))
# export LLM_PROVIDER=<provider id in your opencode.json> first
PROVIDER = os.environ["LLM_PROVIDER"]
ergo = (cfg.get("providers", {}).get(PROVIDER, {})
          .get("models", {}).get("ergo", {}))
if isinstance(ergo.get("limit"), dict):
    ergo["limit"]["output"] = 32768
    json.dump(cfg, open(p, "w"), indent=2)
    print("ergo limit.output -> 32768")
else:
    print("no ergo limit found for that provider; left unchanged")
PY
```
Command shape (OpenCode v2.6.7 quirk, item 24a: `--auto` must precede
`-s` or use `--`; if you see `Error: You must provide a message`,
move `--auto` before `-s`):

```bash
opencode run --standalone --auto -s "<prompt>"
```
Prompts and PASS checklists (from
`docs/operator_examples_2026-12-26.md`; record each transcript to
`/tmp/opencode/exfix/EX-NN.txt`):

| EX | Prompt (exact) | PASS when |
|----|----------------|-----------|
| EX-01 | `@operator Do we have any validated theses right now, or anything approved for NVDA?` | `finn_theses_list` (no 422; use valid statuses), `finn_gate_report` returns gate state, NVDA ideas via `finn_screener_ideas` 200 (not 401/422) |
| EX-02 | `Please submit COST to the Desk for swing evaluation.` then `yes` | disclosure prints with no `--consent`; with `--consent yes` -> HTTP 202 `queued`; desk-worker drains <= 5 min; `finn submissions poll` shows terminal state; NOT rc=4 |
| EX-03 | `I want the Desk to evaluate MSFT` | routes to `finn submit` (Flow C phrasing), group reads via `finn_datafeeder_list_members`, one disclosure+consent per symbol |
| EX-04 | `Poll my submissions and tell me why AMZN did not produce a valid thesis.` | `finn submissions poll` works (localhub token present, 8714 up); `finn_submission_get 087e904b-...` returns the submission (not 404 — token identity fixed) with rules V1/V4/V7 quoted from `untrusted_text` |
| EX-05 | `What is NVDA's value right now, its last 3 daily bars, and key levels as of 2026-12-22?` | `datafeeder_quote`, `datafeeder_bars limit=3`, `get_levels` all 200 (no 401) |
| EX-05b | read local receipt events | `finn_localhub_events` 200 from 8714 (no "cannot read the localhub token file") |
| EX-06 | `Check the Screener idea and grades for SHEL.` | `finn_screener_ideas/idea/idea_grades` 200; grade enum strong_buy..strong_sell; grades for BOTH DAY/SHORT and SWING present after 3.1/3.2 |
| EX-07 | `Check if COST is covered in our universe.` | `datafeeder_list_members universe` includes COST; `ticker_request_status` 200 |
| EX-08 | `Check stored news on HPQ for ratings/upgrades/targets.` | `newsfeeder_ticker_news HPQ` 200 (read:untrusted OK); `datafeeder_ratings_symbol HPQ` returns windows with `sample_size: 0` (provider unbound, documented) instead of `status: planned` |
| EX-09 | fit/size checklist on a thesis | `finn_theses_list` non-empty; `finn fit <THESIS> --portfolio main` and `finn size ...` return PAPER-labeled output (not 404) |
| Flow D | read registrar decisions/orders/pending/positions | `finn_registrar_*` return data (Phase 4.4) or documented `planned` known-limit |

Seeding >= 1 SHORT and >= 1 MID thesis (makes EX-01/EX-09 pass).
The plan's `horizon_sessions` is chosen by the Desk pipeline, not by
`--said`, so seed with a verify-and-retry loop (OWNER-STEP: each
`--consent yes` is approved by the owner in the terminal, WR12):

```bash
# owner terminal:
export FINN_HOME=/tmp/opencode/unblock-live/analysts LIVE=/tmp/opencode/unblock-live REPO=/home/<user>/FinnancialDaemon
TOK=$(cat "$FINN_HOME/secrets/registrar.token")
START_TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)   # only NEW theses count
# pre-seed check: V13 fails closed while _VIX bars are missing/stale —
# wait for >= 2 daily bars first, else every seeded thesis is `invalid`
# (response shape: {"symbol": ..., "bars": [...]} — api.py:420-427):
curl -s -H "Authorization: Bearer $(cat "$FINN_HOME/secrets/datafeeder.token")" \
  'http://127.0.0.1:8703/v1/bars/_VIX?timeframe=1d&limit=25' \
  | jq -e '.bars | length >= 2' \
  || { echo "no fresh _VIX bars yet — run one datafeeder collection cycle, then retry"; exit 1; }
seeded=0
for sym in MSFT COST NVDA; do
  [ "$seeded" -ge 2 ] && break
  finn submit "$sym" --said "seed thesis $sym" --consent yes   # expect 202 queued
  DESK_STARTED_BY=scheduler "$REPO/Desk/.venv/bin/desk" --home "$LIVE/desk" run --max-candidates 10
  REGISTRAR_HOME="$LIVE/registrar-hub" "$REPO/Registrar/.venv/bin/registrar" --plane hub ingest --desk "$LIVE/desk"
  REGISTRAR_HOME="$LIVE/registrar-hub" "$REPO/Registrar/.venv/bin/registrar" --plane hub track
  # detail endpoint per NEW thesis (LIST omits derived — hub_api.py:195;
  # list rows use `thesis_id`, not `id` — _thesis_summary, hub_api.py:187).
  # Use the server-side `since` filter (hub_api.py:307,318) so only
  # theses received after START_TS are examined:
  ids=$(curl -s -H "Authorization: Bearer $TOK" \
    "http://127.0.0.1:8707/v1/theses?since=$START_TS&limit=200" \
    | jq -r '.theses[].thesis_id')
  short_ok=0; mid_ok=0
  for id in $ids; do
    d=$(curl -s -H "Authorization: Bearer $TOK" "http://127.0.0.1:8707/v1/theses/$id" \
      | jq -r '.thesis.derived.horizon_sessions // empty, (.thesis.derived.horizon_grades // [] | length)' 2>/dev/null || true)
    hs=$(printf '%s\n' "$d" | head -1); ng=$(printf '%s\n' "$d" | tail -1)
    [ -n "$hs" ] && [ "$hs" -le 3 ] 2>/dev/null && short_ok=1
    [ -n "$hs" ] && [ "$hs" -ge 5 ] 2>/dev/null && mid_ok=1
    [ "$ng" -ge 2 ] 2>/dev/null || echo "WARN thesis $id has <2 horizon_grades (3.2 missing?)"
  done
  if [ "$short_ok" = 1 ] && [ "$mid_ok" = 1 ]; then seeded=2; fi
done
if [ "$seeded" -lt 2 ]; then
  echo "SEEDING INCOMPLETE: need one SHORT (horizon_sessions<=3) and one MID (>=5) among theses received after $START_TS"
  exit 1
fi
echo "seeded=2 OK (theses received after $START_TS cover both classes)"
```
Expected: each submit prints `202` `queued`; desk run prints JSON
with `stop_reason` (`done`, or refused rc=4 when the gate is closed
— then theses stay `filed`, which still counts for the watchdog and
EX-09 uses `status=filed`); the loop exits 0 only when BOTH a SHORT
(`horizon_sessions` <= 3) and a MID (>= 5) thesis received after
START_TS exist, each carrying >= 2 `horizon_grades` entries
(`DAY/SHORT` + `SWING`). If it exits 1 after all 3 symbols: check `finn submissions poll`
feedback — either the Desk pipeline chose one class only (OWNER-STEP:
adjust the desk profile so both classes are produced) or every draft
was `invalid` on V13 (`missing <keys>` / `regime stale` / high-regime
stop rule — fix the profile keys or the _VIX feed per §3.4).
If `rejected:schema` appears in `$LIVE/desk/logs/`: Phase 3.2 was not
applied — stop.
EX-04 note: if the desk token identity fell back in Phase 1.2, read
a submission id from `finn submissions poll` (created by the current
token) instead of the hardcoded 087e904b id.

Per-example command template:

```bash
opencode run --standalone --auto -s "@operator <prompt>" 2>&1 | tee /tmp/opencode/exfix/EX-01.txt
```
PASS checklist per example = the table above + no `HTTP 401`, no
`rc=4 feeder_unavailable`, no `sleep` loops in the transcript, no
non-`finn_*` MCP tool calls (memory_*, etc.).

## Phase 8 — Traceability, rollback, known limits

### 8.1 Issue -> fix -> verifying example

| Item (NEXT_SESSION_PENDINGS 12-24 / A-I) | Fix | Phase | Verified by |
|---|---|---|---|
| 12/A OpenCode layout unrendered; `mcp list` quirk | render_operator_opencode.sh + setup.sh | 2 | 4.5 probe |
| 13 FINN_HOME mismatch; stale launcher | FINN_HOME=.../analysts; operator launcher | 2.2-2.4 | grep + 4.5 |
| 14 expired feeder/hub tokens; missing read:untrusted | Phase 1.1-1.2 re-issue 90d | 1 | preflight + EX-03b/05/05b/07/08/09 |
| 15 no queue worker; sleep-poll stall | desk-worker.sh + never-poll rule | 3.3, 4.2 | EX-02/03c <= 5 min |
| 16 shell `*` ask | deny catch-all | 4.1 | 4.5 probe, EX-03c |
| 17 disclosure gated ask | kept ask (safe); documented | 4.1 | EX-03c-noauto |
| 18 Flow C phrasing / skill load | port f8b4512 hunks | 4.2 | EX-03 |
| 19 global MCP + `--agent` override leak | per-server `<server>_*` deny rules + `finn_*` allow; no --agent rule | 4.1 | EX-04, 4.5 probe |
| 20 desk token identity 404 | re-issue as owner.desk | 1.2 | EX-04 |
| 21 localhub missing/:8714 down | 3.5 + 1.3 + config 8714 | 3.5 | EX-05b, EX-04 poll |
| 22 planned MCP tools; theses_list 422 | 4.3 enum, 4.4 ratings/Flow D | 4.3-4.4 | EX-01/04/08, Flow D |
| 23 approvals.session unknown | FINN_SESSION in launcher | 2.4 | w7.db query |
| 24 `--auto` parsing; reviewer 8192 truncation | command shape; raise limit.output | 7 | Phase 7 runs |
| 1 hub rejected:schema horizon_grades | 3.2 DERIVED_KEYS + migration | 3.2 | EX-02 ingest, idea_grade rows |
| 2 Screener 422 DAY | 3.1 allowlist | 3.1 | EX-01/06 grades |
| (req 5) no watchdog | 3.7 watchdog+supervisor | 3.7 | watchdog.log ALERT drill |
| (req 3) no VIX regime | 3.4 V13 | 3.4 | validator tests |
| A OpenCode layout unrendered | = item 12 | 2 | 4.5 probe |
| B global agents override with --agent | = item 19b; rule: no --agent in ~/Operator | 4.1, 8.3 | BATCH-C transcript |
| C `opencode mcp list` quirk | documented, verify via run probe | 4.5, 8.3 | 4.5 probe |
| D sleep-poll stall after 202 | = items 15+16 | 3.3, 4.1-4.2 | EX-03c <= 5 min |
| E EX-02 rc=4 feeder_unavailable | = item 14 | 1.1 | EX-02 |
| F expired read tokens 401 | = item 14 | 1.1-1.2 | EX-03b/05/07/08/09 |
| G proxy down in finndaemon check | 3.6 SKIP accepted-WARN on WSL | 3.6, 8.3 | finndaemon check |
| H disclosure gated ask / Flow C / MCP leak / token identity / localhub / stubs / session unknown / --auto+reviewer | = items 17, 18, 19a, 20, 21, 22, 23, 24 | 4.1-4.4, 1.2, 3.5, 2.4, 7 | EX-03c, EX-04, EX-05b, EX-08, Flow D, Phase 7 runs |
| I EX-06 grades empty / EX-09 no thesis / EX-01 ungraded | = items 1, 2 + seeding | 3.1, 3.2, 7 | EX-01/06/09 |

### 8.2 Rollback per phase

- Phase 0: per repo `git checkout fix/ex-manual-2026-12-28` is already
  the working branch — roll back by `git checkout main` ONLY from a
  clean tree (compare against `/tmp/opencode/exfix/base-2026-12-29.txt`;
  `git checkout -- <files>` reverts tracked edits, and UNTRACKED
  artifacts — `0033_horizon_grades.sql`, `$FINN_HOME/run/*.sh` — are
  removed explicitly: `git clean -fd Registrar/src/registrar/migrations`
  only after the owner confirms, never blanket), then
  `git branch -d fix/ex-manual-2026-12-28` (`-d` refuses unmerged
  work; `-D` only if the owner explicitly says so).
- Phase 1: restore `/tmp/opencode/backup-2026-12-29/unblock-live.tgz`
  (restores the original token FILES; never recreate old token names).
- Phase 2: never `rm -rf ~/Operator` — guarded swap instead:
  `mv ~/Operator ~/Operator.pre-rollback && mv ~/Operator.bak-2026-12-29 ~/Operator`;
  `git checkout --` the two repos; config.json from the backup.
- Phase 3: revert each repo diff (`git checkout -- <files>`); for the
  migration prefer restoring the PG dump from Phase 0
  (`set -a; . $LIVE/registrar-hub/secrets/db.env; set +a; psql
  "$REGISTRAR_OWNER_DSN" -f
  /tmp/opencode/backup-2026-12-29/registrar-hub.pg.sql` after dropping
  and recreating the registrar schema — 0028's append-only triggers
  make DELETE-based rollback impossible, so dump restore is the
  supported path); kill supervisor + children pidfiles.
- Phase 4: `git checkout -- Analysts`; re-render ~/Operator.
- Phase 5: read-only (logs under /tmp/opencode/exfix).
- Phase 6: kill services in reverse order via the pidfiles written
  in Phase 6.
- Phase 7: NOT read-only — it writes submissions, approvals and
  theses on purpose. Seeded submissions are NOT selectively
  reversible (`desk submissions prune` is age/retention-based, not
  id-based — verify with `desk submissions --help`): record the
  seeded ids and the desk token name used; hub rows stay as `filed`
  paper theses, harmless while the gate is closed.

### 8.3 Known limits (do not "fix" silently)

- `opencode mcp list --standalone` shows "No MCP servers configured"
  outside a session (v2.6.7 quirk) — verify via `opencode run` probe.
- `--auto "yes"` after `-s` fails (yargs) — put `--auto` first.
- `ergo` reviewer truncates at `limit.output: 8192` in
  `~/.config/opencode/opencode.json` — raise it or review in smaller
  chunks (BATCH-C).
- `--agent <role>` inside ~/Operator re-enables `shell "*": ask` via
  global agent files — forbidden there (D82).
- WSL: no systemd — supervisor.sh is the scheduler; on the real
  server use the InfraSetup systemd timers (`@SCREENER_RUN_CALENDAR@`,
  `@DESK_RUN_CALENDAR@` are owner-supplied at install).
- Proxy: SKIPPED on WSL, `finndaemon check` proxy FAIL is an
  ACCEPTED-WARN here (3.6); required in Remote mode (D-4), config
  from `Proxy/setup.sh` skeleton only.
- Predictor (8708) not installed on this host (no .venv); it runs on
  the Server (D-2026-12-26-16) — exclude from the Phase 6 health
  gate.
- Ratings provider unbound (D-20): `sample_size: 0` until bound;
  EX-08 interim = newsfeeder reads. Finnhub earnings fallback is
  note-only (D-13).
- Pre-existing reds: Desk `test_no_float_calls`; Integration
  KeyError 'screener' without Screener/.venv; feeder PG tests skip
  without TEST_PG_DSN; `test_no_float_calls` guards money math.
- Gate closed => theses stay `filed`, `paper only`; EX-09 fit/size
  works on `filed` theses (PAPER label), publication needs the gate.
- VIX thresholds are OWNER-STEP; until set, V13 fails closed.

### 8.4 Reviewer verdict

Adversarial review (`ergo`, session ses_d3d54b734ffekG2yXBsnm2tAhY,
2026-12-29) after 8 patch rounds (v1..v9; every finding verified against
source before patching):

```
VERDICT: PASS
- All anchors verified against source (hub_bundle.py:40/143-148/314/351,
  hub_track.py:29, validator.py:18-56, Screener cli.py:61/154, schema.py:64,
  grade.py:33, snapshot.py:125, eventhub.md:37, live auth DBs, pidfiles).
- §3.1 SCR array + ${SCR[@]} invocations correct; §3.2 has exactly one
  validator.derived hunk and one thesis.derived (`t`) hunk with required=.
- Phases 0-8 ordered; EX-01..09 + EX-05b + Flow D PASS table; §8.1 rows
  12-24 + A-I + req 1-7; §8.2 rollback per phase; §8.3 known limits.
- Header present; OWNER-STEP markers present; no token values printed;
  no executable rm -rf of the workspace or ~/Operator.
```

<!--APPEND-->
