# CONTINUE HERE

Read this first in the next session. Last updated 2026-12-23 (section
00000000007 is the newest, then 00000000006, then 00000000005, then
00000000004, then 00000000003, then 00000000002, then 00000000001,
then 00000000000, then
0000000000, then 000000000, then 00000000, then 0000000, then 000000,
then 00000, then 0000, then 000, then 00; then section 0a; then 0b; the
rest is older history).

## 00000000007. 2026-12-23 — WP7 run `4e314797` done; D6 resolved

WP7 completion run `4e314797` done; D6 resolved (`settings check`
rc=0); Registrar-Hub ingest/relay/gate run; no theses published yet.

Executed the section-00000000006 continuation steps (1-3) via the
`general` subagent on 2026-12-23; docs + local commit by `manager`.
**Nothing pushed in any repo; no token printed, logged, or committed.**
Full report: `docs/fix_run_2026-12-22.md` addendum (2026-12-23).

### Step 1 — D6 restore: `desk settings check` back to rc=0
- Submitted `AMZN` via Desk intake (POST `:8706/v1/submissions` -> 202,
  `queued`, submission_id `087e904b-6ae4-4358-99e5-791220f40c99`).
- Dry run `d6ac84cc-f57a-4216-9e7b-485eb0376dff` (`run --dry-run
  --sample 1`, rc 0, 122 s, candidates 2, filed 0) measured BOTH
  pools: `dry_run_figures` rows = submission/mistral/analyst 1 sample,
  system/mistral/analyst 1, system/nvidia/counsel 1.
- `settings check` -> **rc=0** (was rc 4 `no_dry_run_figures`). **D6
  resolved.** Gotcha: a dry run needs a TTY (`dry_run_owner_only`
  refusal otherwise) — run it under `script -qec '...' /dev/null` when
  detached.

### Step 2 — real WP7 run `4e314797`
- `desk run --max-candidates 3` -> run
  `4e314797-e74c-4109-9038-32a25aac47f9`, rc 0, 381 s,
  `stop_reason=done`, `complete=t`, **candidates=4, filed=4,
  published=0, host_timeout 0** (AMZN submission + SHEL/HIMS/WMT
  system ideas; BJRI/RKLB still unprocessed).
- Per-bundle outcomes (all `thesis=null`, i.e. nothing published):
  - `4f10ad33-…-1` HPQ (system): DISCARD valid on draft 1 (stale run,
    interrupted overnight; process since terminated).
  - `4e314797-…-1` AMZN (user): 4 drafts, only d2 validator-valid;
    Counsel round 1 `require_changes` (2 concerns: look-ahead 2026-12-23
    catalysts vs plan_date 2026-12-22; entry_zone.high 272.80 below
    12/22 close 272.83, floor 267.00 vs stop 266.50); submission
    terminal state **`invalid`** (`failed_rules: V1,V4,V7`).
  - `4e314797-…-2` SHEL, `-3` HIMS, `-4` WMT (system): all drafts
    invalid (V1 schema on re-drafts, V4 sessions 6>3, V7 RR 1.61<2.0,
    V6 stop ATR out of 0.75-2.50) -> outcome `invalid`.
- Objective 2 mechanics now proven end-to-end live (intake -> Analyst
  -> Validator -> Counsel -> bundle -> `processed`); a *published
  thesis* is still missing because every candidate ended invalid.

### Step 3 — Registrar-Hub cycle
- `ingest` rc 0: 4 new `4e314797` bundles ingested (hub idea rows now
  12, incl. AMZN `user` and earlier HPQ). CLI note: home is
  `REGISTRAR_HOME=...`, there is no `--home` flag.
- `relay --once` rc 0: `nothing pending` (no thesis to publish).
- `gate-snapshot` rc 0: `closed: criteria`, n=0 vs min 50 (by design).
- `GET :8707/v1/theses?limit=10` -> 200, `theses: []`.
- Final: `settings check` rc=0; `finndaemon status` no FAIL (9
  daemons ready; proxy not installed by design).

### Git
- `Blueprints` branch `docs-2026-12-22-fixplan`: this section +
  `docs/fix_run_2026-12-22.md` addendum committed, ff-merged into
  local `main`. **No push.**

## 00000000006. 2026-12-22 ~17:25 CST — D83/D84 pending_to_fix plan executed (WP0-WP8); WP7 run `4f10ad33` finishing in background

Executed `docs/fix_plan_pending_2026-12-22.md` end-to-end against
`/opt/FinnDaemon-2.1` via OpenCode `manager` (`coder`/`tester`/
`reviewer`/`general`). Full report: `docs/fix_run_2026-12-22.md`.
**Nothing pushed in any repo.**

### What is DONE and live
- **D83 & D84 recorded** in `Blueprints/DECISIONS.md` (`main`, local).
- **WP1 (`localhub.token`):** rotated `op-localhub` into
  `~/.analysts/secrets/localhub.token` (mode 600, TTL 2027-01-21);
  restarted local EventHub on `8714` (pid 1353446);
  `GET :8714/v1/events?limit=1` -> `200`.
- **WP3 (NewsFeeder coverage):** watch list = **58 symbols** (57
  `universe` + `QQQ`); **57/57** EODHD `newsfeeder lookup` calls
  succeeded (`0` failures, 2,298 EODHD news items stored); `COST` news
  serves `published_at`.
- **WP4 (`Desk` prompt evidence):** commit `3e20c9d` on local `Desk`
  `main` (63/63 offline pytest passed, reviewer PASS), pulled into
  `/opt/FinnDaemon-2.1/lib/Desk`, `desk` restarted (`8706` health 200).
  Prompts now carry `## Daily bars (frozen this run, oldest first)`
  (60-row CSV table, plain Decimals, outside untrusted markers) and
  defanged `published_at` in news; role files no longer claim tools.
- **WP5 (Desk host timeouts):** `host.analyst.time_limit_seconds=600`
  and `host.counsel.time_limit_seconds=600` set (`0` timeouts since).
- **WP6 (Weekly earnings job):** `InfraSetup/deploy/earnings_collect.sh`
  + `tests/test_earnings_collect.sh` committed (`e63dd01` + `94e9eb7`
  `--provider nasdaq`) on local `InfraSetup` `main` (tests + reviewer
  PASS); 5th cron line `# finndaemon:earnings-collect` (`15 6 * * 1`)
  installed (`crontab -l | grep -c finndaemon:` = `5`).
- **WP2 (Earnings backfill — BLOCKED EXTERNALLY):** EODHD
  `/api/calendar/earnings` returned `HTTP 403` (not in EOD-prices tier);
  D84 switched to `--provider nasdaq` (`api.nasdaq.com` allowed, `eodhd`
  still sole enabled bars provider), which hit an Akamai CDN tarpit on
  this network (HTTP/2 `INTERNAL_ERROR`, HTTP/1.1 `ReadTimeout` 0
  bytes). DataFeeder restarted cleanly via EXIT trap (`8703` health
  200). Earnings remain `UNKNOWN` (allowed by Validator V9) until an
  EODHD Calendar add-on or `alphavantage.token` is added.
- **WP8 (Docs):** `docs/fix_run_2026-12-22.md`, `docs/server/desk.md`,
  `docs/desk_admission_plan_2026-12-22.md`, `rules/components/
  Desk.CLAUDE.md`, and untracked `docs/pending_to_fix.md` updated.

### First 3 steps for the next session (takes ~2 minutes)
1. **Check detached WP7 run `4f10ad33-21c3-4599-8473-6bd7673cc7b7`**
   (started after `screener run` refreshed `as_of: 2026-12-22`; bundle 1
   for `HPQ` already filed on draft 0 citing exact bar highs/lows and
   dated news with 0 V1 errors!):
   ```bash
   psql "postgresql://desk_run@127.0.0.1:5432/desk" -c \
     "SELECT run_id, stop_reason, complete, candidates, filed, published, finished_at FROM run WHERE run_id='4f10ad33-21c3-4599-8473-6bd7673cc7b7';"
   ls -lt /opt/FinnDaemon-2.1/var/desk/outbox/4f10ad33*
   ```
2. **Ingest `4f10ad33` bundles into Registrar-Hub and check theses:**
   ```bash
   REGISTRAR_FILER_DSN="postgresql://registrar_filer@127.0.0.1:5432/registrar_hub" \
     /opt/FinnDaemon-2.1/lib/Registrar/.venv/bin/registrar \
     --home /opt/FinnDaemon-2.1/var/registrar-hub --plane hub \
     ingest --desk /opt/FinnDaemon-2.1/var/desk
   REGISTRAR_TRACKER_DSN="postgresql://registrar_tracker@127.0.0.1:5432/registrar_hub" \
     EVENTHUB_URL="http://127.0.0.1:8704" \
     EVENTHUB_TOKEN_FILE="/opt/FinnDaemon-2.1/etc/secrets/registrar-hub/eventhub-publish.token" \
     /opt/FinnDaemon-2.1/lib/Registrar/.venv/bin/registrar \
     --home /opt/FinnDaemon-2.1/var/registrar-hub --plane hub relay --once
   REGISTRAR_TRACKER_DSN="postgresql://registrar_tracker@127.0.0.1:5432/registrar_hub" \
     /opt/FinnDaemon-2.1/lib/Registrar/.venv/bin/registrar \
     --home /opt/FinnDaemon-2.1/var/registrar-hub --plane hub gate-snapshot
   curl -s -H "Authorization: Bearer $(cat ~/.analysts/secrets/registrar.token)" \
     'http://127.0.0.1:8707/v1/theses?limit=10'
   ```
3. **Optional — restore `desk settings check` submission-pool dry-run
   figure** (supplement dry run `b221807c` had 0 queued submissions, so
   `settings check` returns `no_dry_run_figures`; live submissions still
   work as `submissions_enabled=true`): submit 1 covered ticker via
   `POST :8706/v1/submissions` with `desk.token`, run
   `DESK_PG_DSN_RUN=... desk run --dry-run --sample 1`, then confirm
   `DESK_PG_DSN_OWNER=... desk settings check` returns `rc=0`.

## 00000000005. 2026-12-17 ~12:00 NY — OWNER OVERRIDE (D69): wsl-mode-c merged into InfraSetup main, LOCAL only, NOT pushed

The owner was shown the recorded Gate 2 hold and explicitly overrode it
("merge it. now"). `InfraSetup` `main` fast-forwarded `0cc048b` ->
`wsl-mode-c` @ `bbe2438` (fast-forward, no merge commit; `git branch
--merged main` now lists `wsl-mode-c`). `origin/main` is still `0cc048b` —
NOTHING was pushed. The Phase C Linux uninstaller stays UNVERIFIED on a
real Linux server: PROMPT 1 / Gate 2 is still required before pushing
`main` or relying on Phase C. No tests were run for the merge (D68: no
local suite runs on this WSL sandbox). Recorded as decision 69 in
`DECISIONS.md`. Everything else is as in 00000000004 (EOD cycle still
scheduled 16:50 NY, log `/tmp/opencode/partA3-2026-12-17.log`). Session
handoff same day: owner continues on the Mac with Claude — memory note
`handoff-2026-12-17-wsl-session-ends-claude-takes-over-on-mac`.

## 00000000004. 2026-12-17 morning — PART A done (check green, drop run in window); EOD cycle scheduled 16:50 NY

`NEXT_SESSION_PROMPT_2026-12-17-EOD.md` executed for the morning session
(2026-12-17 11:30 NY, Thursday, trading day). Logs:
`/tmp/opencode/partA-2026-12-17.{sh,log}`.
- A1: `finndaemon check` 9 PASS / 0 FAIL / 1 SKIP (proxy by design), PG apt
  cluster on 5432 (`pgdemand.sh status` running) — no FAIL, nothing restarted;
  screener status: profile owner_swing v1, outbox 0 queued, last screen
  as_of 2026-12-16.
- A2: inside 09:30-16:15 NY → `screener drop` ran: 0 new drops over 57
  symbols (57 skipped), 0 events delivered, exit 0.
- A3: NOT due at 11:30 NY. The full EOD cycle was scheduled via a setsid
  wait wrapper (`/tmp/opencode/partA3-wait-2026-12-17.sh`) that starts
  `/tmp/opencode/partA3-eod-2026-12-17.sh` at 16:50 NY in ONE background
  shell, log `/tmp/opencode/partA3-2026-12-17.log`: stop data →
  `datafeeder collect once` → setsid `finndaemon start data` →
  `screener run` → `desk run --max-candidates 10` → `registrar --plane hub
  ingest --desk .../var/desk` → `relay --once` (EVENTHUB_URL/TOKEN_FILE) →
  `track` → `gate-snapshot` → `screener grade` → `predictor train`/`score`
  (refusal exit 4 correct until n>=100 usable closed records).
- A4: no code work. Git verified unchanged: InfraSetup origin = main,
  postgres-timescaledb-setup, wsl-mode-c (bbe2438), wsl-backup-find-status
  (3368504), wsl-mode-c-approve-sudo-roles (4471f4e),
  wsl-mode-c-uninstall-dispatch-tests (c1778c8); Blueprints origin = main +
  docs-2026-12-16-night (65b3d52). NO merges to main; pushed branches await
  Gate 2 on a real Linux server (PROMPT 1). This section is committed
  locally on new branch `docs-2026-12-17` — NOT pushed (owner's word).
- PART B untouched (owner-blocked): PROMPT 1, WR8/finn submit + finn user
  add, pg_hba scram decision, unset owner politics, merges/v2.2 cut.
- Memory: `next-session-2026-12-17-morning-partA-done`.
- Next: after 16:50 NY read `/tmp/opencode/partA3-2026-12-17.log` and verify
  the cycle (expect screener run for 2026-12-17, desk run, ingest/relay,
  gate closed n small, predictor refusal exit 4). First 5-session grade
  horizon of the 2026-12-16 ideas is due ~2026-12-23.

## 00000000003. 2026-12-17 — owner authorized push; branches on origin; new prompt written

`NEXT_SESSION_PROMPT_2026-12-17-EOD.md` (untracked) is the next-session
prompt. The 2026-12-16 night commit/push/prune ran via subagents and was
verified: InfraSetup origin = main, postgres-timescaledb-setup, wsl-mode-c
(bbe2438), wsl-backup-find-status (3368504), wsl-mode-c-approve-sudo-roles
(4471f4e), wsl-mode-c-uninstall-dispatch-tests (c1778c8); Blueprints origin
= main + docs-2026-12-16-night (b1da469); 31 merged remote branches deleted;
local `newsfeeder-example-sources` deleted; NO merges to main (Gate 2
pending). Live pipeline unchanged since 2026-12-16 20:37 NY (check
9 PASS/0 FAIL/1 SKIP, gate closed n=0, predictor n<100). Today 2026-12-17
is a trading day: drop window 09:30-16:15 NY, EOD gate 16:45 NY — see the
prompt's PART A. Memory: `next-session-2026-12-16-live-partA-done`
(updated with the push state).

## 00000000002. 2026-12-16 night — live-run PART A done; prompt for next session written

`NEXT_SESSION_PROMPT_2026-12-17.md` (untracked, like its predecessor) is the
prompt for the next session. Summary: the 2026-12-16 evening live-run PART A
finished — pipeline healthy (check 9 PASS/0 FAIL/1 SKIP, gate closed n=0,
predictor refused n<100, all correct), and two LOCAL branches off
`wsl-mode-c` @ bbe2438 were built tests-first and reviewed (ship), nothing
pushed: `wsl-mode-c-approve-sudo-roles` @ 4471f4e (linux_c.sh forwards
--approve-sudo to linux_pg.sh roles; fail-closed otherwise; test_linux_c
63/0, test_setup 160/0, test_modes 248/0) and
`wsl-mode-c-uninstall-dispatch-tests` @ c1778c8 (dispatch-path tests for
bin/finndaemon-uninstall + OS-name message fix; test_uninstall_linux.sh
44 pass / 21 fail, the 21 pre-existing environmental on this WSL host —
Gate 2 only per D68). D51 housekeeping verified already on main (7f7cb82,
Integration dfb0350). New gotcha: `registrar --plane hub relay` without
`--once` loops forever; `datafeeder collect once` needs the data daemon
stopped first. PART B (PROMPT 1 on a real Linux server, WR8/finn submit,
pg_hba scram restore, unset owner politics, merges/pushes, v2.2 cut) stays
owner-blocked. Memory: `next-session-2026-12-16-live-partA-done`.

## 00000000001. 2026-12-16 — Gate 1 done; Round 2 paused for server testing (D68)

Gate 1 merged to `main` and pushed on 2026-12-16: the four daemon-stop fixes
(zombie-aware `pid_alive` in `wakerd`, Linux `pid_alive()` treating `/proc/<pid>/stat`
state `Z` as stopped, hermetic `test_install_missing_python_gives_hint`, `postinstall_help.sh`
grep regression, `.pyc`/`.gitignore` housekeeping) plus the Integration clock-independent
`test_price_drop_event` fix. All `wsl-linux-fixes` branches merged to `main` and deleted
locally and on the remote.

**Round 2 (InfraSetup `wsl-mode-c`) is WIP and STOPPED.** Phase A+B are approved
(commits 8882c26, 0c03d11, 1993c7a) and pushed to `origin/wsl-mode-c`. Phase C
(linux uninstaller: `bin/finndaemon-uninstall`, `deploy/uninstall_linux.sh`,
`tests/test_uninstall_linux.sh`) is committed but **unverified** — do NOT merge to
`main` until Gate 2 is green on a real Linux server. The commit is:
`wip: linux uninstaller + dispatch (unverified — Gate 2 on real Linux server)`.

**All remaining Gate 2 verification moves to a real Linux server.** Per D68 and
`docs/owner_prompts_2026-12-16.md` PROMPT 1: component pytest, Integration, the real
`setup.sh --mode C --dry-run`, Linux shell suites, and `tests/docker_ubuntu24.sh`.
Subagent context-exhaustion deaths on the WSL sandbox triggered the third-failure
rule — **no more local test runs** on this sandbox.

**Next steps (owner-run, no subagent execution):**
1. On a REAL Linux server: run PROMPT 1 in `docs/owner_prompts_2026-12-16.md`.
2. Then on this WSL machine: run PROMPT 2 in `docs/owner_prompts_2026-12-16.md`.

## 00000000000. WSL FIRST LOOK, LLM HOST AUDIT, OWNER NUMBERS & FIXER HANDOFF (2026-12-14) — newest
**Read-only analysis & interviews only: NO code repository modified.** Three owner interviews recorded in `DECISIONS.md` (**decisions 44 to 66**). `Desk` cloned on `main`. New docs in `Blueprints`: `FIXER_SESSION_PROMPT.md` (two-round test-first specification for the fixer AI) and `docs/first_live_run.md` (9-stage Mode C checklist + Appendix A with all chosen owner numbers).
**Linux test suites (Ubuntu 24.04.5 WSL2, `umask 0022`):**
- Python: `Desk` 407/26/0; `NewsFeeder` 567/122/0; `Registrar` 667/333/0; `DataFeeder` 892/308/2; `EventHub` 343/0/2; `Analysts` 2320/1/8. (`Screener`, `Predictor`, `Proxy`, `Integration` not cloned on WSL yet.)
- `InfraSetup` Linux suites: `deskhosts` 28/0, `finndaemon` 80/0, `keys` 24/0, `modes` 252/0, `opencode` 124/0, `operator` 98/0 (once `~/.profile` `FINNDAEMON_HOME` scrubbed), `profile` 39/0, `roles` 53/0, `services` 92/0 (`systemd-analyze verify` ran on real Ubuntu 24.04), `setup` 160/0; failing: `install_profiles` 58/3 (2 regressions from `postinstall_help.sh` printing literal `"FAIL"` in `e38a00d` + 1 host `dpkg` leak), `deploy` 190/4 (host `dpkg` leak), `stack` 190/2 (host `dpkg`/`psql` leak), `screener` (sibling checkout absent).
- Root causes diagnosed & cross-checked with OpenCode models (`ergo`, `mistral-large-4`, `nemotron-3-super-120b`, `nemotron-3.5-super-vl`): 4 Python daemon-stop timeouts are non-reaping sandbox PID-1 zombies (`os.kill(pid,0)` stays true on state `Z`); 3 `test_install_missing_python_gives_hint` failures find `/usr/bin/python3.12` on Ubuntu 24.04; 5 `Analysts` failures hardcode `/Users/<user>/agentic_trading`.
**Critical blocker found on Linux/WSL `--mode C`:** `InfraSetup/setup.sh:283` dispatches `--mode C` to `deploy/macos_c.sh` on `Darwin` only; on Linux `--mode C` falls into `PROFILE=full` (`setup.sh:401-432, 471`), which **omits Screener, Registrar-Hub, Desk, and Predictor**, refuses `--include` and `--postgres install` (WSL currently has `postgresql-client-17` only), and never calls `deploy/deskhosts.sh`.
**LLM host + Desk audit:** Desk `ApiHost` works out of the box with the private LLM host (`analyst=mistral/mistral-large-4`, `counsel=nvidia/nemotron-3.5-super-vl` chosen, Rule F2 satisfied, `usage.prompt_tokens`/`completion_tokens` verified live, notional `$1/Mtok` prices chosen) once `<LLM_HOST_CA>.crt` is installed into Ubuntu's system CA store (`sudo update-ca-certificates`, zero Desk interface change).
**Owner numbers decided (`DECISIONS.md` 59–66, `docs/first_live_run.md` Appendix A):** `--token-ttl 30d`, `--min-disk-gb 15`, `SPY`; Desk `mistral-large-4` + `nemotron-3.5-super-vl` (`300s`, `revision_rounds_max=1`), `$1/Mtok` notional caps/quotas (`90d` retention); Balanced Swing Validator profile (`2.0` min R:R, `$20M` ADV, `0.75..2.50` ATR15); Screener EOD `95%` `>=16:45` NY `min_bars=252`, `[5,10,15]`, drops `[300,500,800]` bp; Registrar-Hub `lag=1`, `min_n=30`, `95%` CI (`seed=42`, `10000` resamples), gate `50` filled / `90d` / `0.50%` mean excess; Predictor `min_n=100`, `12/3/3m`, holdout `2027-01-01..2027-03-31`; Workstation `1%` risk / `10%` max pos / `$10k` paper notional.
**Not verified:** daemon-stop tests outside the non-reaping sandbox; `Integration` repo on Linux (not cloned yet); whether WSL `systemd` is active outside the sandbox; `mistral-large-4` and `nemotron-3.5-super-vl` JSON output shape under a real `desk run --dry-run`.
**Next:** run Round 1 then Round 2 on feature branches per `FIXER_SESSION_PROMPT.md` (stop at Gate 1 and Gate 2 for owner review); then real WSL Mode C install (`postgresql-17` on 5432, `update-ca-certificates`), populate DataFeeder lists & Screener swing filter sets, and execute `docs/first_live_run.md`.

## 0000000000. REAL MACOS INSTALL RAN (2026-12-11 night to 12-12)
InfraSetup `main` `530a3cc` (pushed). Decisions 37 to 43 in `DECISIONS.md`. **The real mode C install completed on this Mac** (throwaway PostgreSQL 17 on 55433, `--generate-passwords`; all 10 steps in `install.steps`) and **all 8 daemons are running**: events 8704, events-local 8714, data 8703, news 8701, screener 8705, registrar-hub 8707, predictor 8708, desk 8706. `finndaemon check`: 18 PASS, 1 WARN (Screener has no active profile: expected), 0 FAIL. `smoke_macos.sh --prefix /opt/FinnDaemon`: 31 PASS, 0 FAIL.
**Bugs the real run found (stubs said `ready` everywhere):** Screener `no_active_profile`, Registrar-Hub `analysis_not_advice`, Desk `ok` were treated as down (fixed on both platforms, see decisions 38, 39). New: the install ends with a how-to-run guide (`deploy/postinstall_help.sh`).
**Suites (from `cd ~`), 2026-12-12:** macos 224, setup 160, deploy 193, modes 252, stack 192, services 91, finndaemon 80, roles 53; all 0 failed. Not re-run after the last edits: install_profiles, uninstall_macos, keys, deskhosts, opencode, operator, profile, screener.
**State on the Mac:** the daemons ABOVE ARE UP (stop: `/opt/FinnDaemon/bin/finndaemon stop`). The owner's old live daemons stay retired; the 17:30 job stays paused. Throwaway PostgreSQL on 55433 still running (`~/FinnTestPG`). Backup of the earlier uninstall: `~/FinnTestBackups/uninstall-20261211T225056Z`.
**Not verified:** any Linux or WSL host (the Linux changes of 12-11 and 12-12 are stub-tested only: skip logic, `--generate-passwords`, model menus, health words, the guide); real token use against the daemons; the Screener without a profile makes no ideas (an owner step); no `agy` review of any of this.
**Next (owner continues on WSL):** pull `InfraSetup` `main`, run the suites on Linux, then `WSL_SETUP.md` with `--generate-passwords`; the health-word fix matters there too (`verify.sh`). Then: Screener profile and the first real ideas, the `401` on daily idea requests, Desk host questions on server installs (v2.2).

## 000000000. MACOS INSTALL TEST AND INSTALLER IMPROVEMENTS (2026-12-11) 
InfraSetup `main` `48ed4e9` (pushed). Decisions 30 to 36 in `DECISIONS.md`. Built, on macOS and Ubuntu/WSL alike: `--generate-passwords`; model menus (`deploy/modelmenu.sh`, `deploy/askmodels.sh`, `share/desk-models.claude`); skip of finished steps (`install.steps`); the macOS `--token-file` symlink fix.
**Suites (from `cd ~`):** setup 159, macos 213, deploy 192, deskhosts 28, modes 252, stack 192, install_profiles 61, uninstall_macos 196, services 91, roles 53, finndaemon 80, keys 24, opencode 124, operator 98, profile 39, screener 48; all 0 failed. The stack suite caught a bug (fingerprint needed `python3` before it exists on a fresh WSL): now `cksum`, and an empty fingerprint never skips.
**Not verified:** a complete real install on this Mac with the new flags (the owner's last real run stopped at the symlink bug, before the fix); real `launchctl`; any Linux/WSL host; the mode A `sudo -u` step recording on a real server; no `agy` review.
**State on the Mac:** throwaway PostgreSQL 17 on 55433 still running (`~/FinnTestPG`); a partial install may exist under `/opt/FinnDaemon-2.1` and `~/FinnDaemon`; backup `~/FinnTestBackups/uninstall-20261211T225056Z`. Live daemons (8701, 8703, 8704) stay down; the 17:30 job stays paused.
**Next:** the owner re-runs `./setup.sh --mode C --generate-passwords --backup-dir ~/FinnTestBackups --token-ttl 30d --pg-version 17 --pg-port 55433 --approve-sudo` (with `PGPORT=55433` and the PG17 bin on PATH) in their own Terminal, then `finndaemon-server start`, `finndaemon check`, `deploy/smoke_macos.sh --prefix /opt/FinnDaemon`. Then WSL first look; Desk host questions on server installs (v2.2).

## 00000000. INSTALLER PROMPTS (2026-12-10 evening) 
InfraSetup `main` `f988691` (branches `v2.1-key-login`, `v2.1-desk-hosts`, both merged and pushed): optional EODHD key prompt (DataFeeder and NewsFeeder), `claude`/`agy` login report (WSL and macOS), and on macOS mode C the Analyst/Counsel host questions (`deploy/deskhosts.sh`, re-runnable); the uninstall backup excludes the two model key files. Decisions 25 to 29.
**Not verified:** any real install, any real model or provider, Linux and WSL. Agent command lines are the owner's and their usage output is unchecked against the Desk.
**State on the Mac:** daemons down, do not start them; the 17:30 job is paused (`chmod +x ~/.analysts/bin/refresh_then_daily.sh` to resume, owner's word only). Daily idea requests had been failing with `401` (`hub_unreadable`) since at least 2026-12-02: NOT diagnosed.
**Next:** the `401`; WSL first look; macOS install test; the same host questions for WSL (needs local launchers or a Desk install).
**Local only, deliberately not pushed:** `backup/pre-squash` in EventHub and InfraSetup (4 commits each; old history).

## 0000000. MACOS PREP, UNINSTALLER AND MERGE (2026-12-09 to 2026-12-10) — newest
Everything below is merged to `main` and pushed (owner's order, decision 22). Check `git` for the truth.

**Heads on `main` and suites (re-run on merged `main`):** Registrar `2b9fd83` 907/93; Predictor `5be389d` 226/22; Desk `53f3697` 407/26; Screener `c908700` 331/33; Analysts `5a887cc` 2327/2; Proxy `517c874` 592/4; DataFeeder `2c17b3d` 895/307; NewsFeeder `7fa7329` 568/121; EventHub `fea6ce9` 345; InfraSetup `f2dfda1` (14 scripts, 0 failed: deploy 184, finndaemon 80, install_profiles 61, macos 189, modes 252, opencode 124, operator 98, profile 39, roles 53, screener 48, services 91, setup 144, stack 192, uninstall_macos 195); Integration `223836d` 202 passed 13 skipped (203/12 inside the market window) (12 or 13 skips: the price-drop test runs only inside 09:30-16:15 New York).

**What was built this round:** blank `--ttl` is a usage error in the four feeders; NewsFeeder `tokens create/rotate --file` decides the commit outcome by token id after a rollback and propagates Ctrl-C (`154eda1`, `32407f9`); InfraSetup test asserts tightened (`f5b1a32`, `66af87e`); the macOS **uninstaller** with install **receipt** (`f3cfe9f` to `4a5530c`, five review rounds); `pgdemand.sh` keg-only PATH fix (`d203eb9`); `test_deploy` made hermetic (curl stub; it had depended on the owner's live ports); manifest to `main` (`f2dfda1`).

**macOS state on this Mac:** live daemons STOPPED and backed up (`~/FinnBackups/live-20261209-212916`; restart commands in `restart-live.txt`; decision 20). Nothing of the install exists (`/opt/FinnDaemon`, `~/FinnDaemon` absent); the uninstaller dry run says "already gone", exit 0. Homebrew PostgreSQL 17 on 5432 holds the owner's live databases `datafeeder`, `newsfeeder`, `registrar`. Another PostgreSQL on 55432 (`pgdata`, socket `/tmp/fpg`, up for days) is not from this work; leave it.

**The macOS install test, planned (the owner runs it; sudo and the hidden password prompts are the owner's):**
1. Create a throwaway cluster (owner runs): `PG17_BIN="$(brew --prefix postgresql@17)/bin"; export PATH="$PG17_BIN:$PATH"; mkdir -p -m 700 ~/FinnTestPG/sock; initdb -D ~/FinnTestPG/data -U "$(id -un)" -E UTF8 --auth-local=reject --auth-host=trust; printf 'host all all 127.0.0.1/32 trust\n' > ~/FinnTestPG/data/pg_hba.conf; pg_ctl -D ~/FinnTestPG/data -l ~/FinnTestPG/server.log -o "-p 55433 -c listen_addresses=127.0.0.1 -k $HOME/FinnTestPG/sock" start`. Keep `$PG17_BIN` on `PATH` for every installer, `finndaemon` and uninstaller call. The installer cannot start or stop this cluster.
2. Dry run, then the real run: `PGPORT=55433 ./setup.sh --mode C --dry-run --backup-dir ~/FinnTestBackups --token-ttl 30d --pg-version 17 --pg-port 55433`, then the same without `--dry-run` and with `--approve-sudo`. `agy` read the code and says the installer's `pgdemand.sh --backend brew` refuses to start a cluster on another port; it recognises a cluster already answering on 55433 (fixed `d203eb9`, stub-tested only).
3. `finndaemon-server start`, `finndaemon check`, `deploy/smoke_macos.sh --prefix /opt/FinnDaemon`.
4. Uninstall: `bin/finndaemon-uninstall --backup-dir ~/FinnTestBackups` (dry run), then `--execute`, optionally `--approve-sudo` and `--drop-databases` (receipt-driven). Then stop and delete `~/FinnTestPG`.
5. Restart the owner's live daemons from `restart-live.txt` only on the owner's word.
**Hazards found (read-only):** installing against the LIVE cluster would reset the passwords and attributes of existing roles with the installer's names (`datafeeder`, `newsfeeder`, `registrar_owner`, ...) and change ownership of an existing `registrar_hub` database; the receipt cannot undo that. Hence decision 21.

**Review lessons (agy):** about 12 of 13 findings were real, 2 of about 25 on the uninstaller were wrong (it claimed an empty `shasum` manifest passes, but macOS rejects it; and it claimed the Registrar role lists differ from the script, but they match). It trusts the prompt over the diff (two false "missing change" reports came from my prompt); verify every finding; one file or one diff per call; every fix needs a test that fails before. Every round found smaller issues; the last round fixed the final data-loss path (untrusted receipt copied into the backup).

**Not verified:** the real macOS install and uninstall; real `launchctl print` output (the `pid = N` check assumes the stub's indentation); the Postgres backend of the NewsFeeder token fix; the receipt on a real PostgreSQL; Linux; the TOCTOU millisecond between the receipt lookup and the `psql` start (documented); `deploy/backup.sh` word-splits paths with spaces (fails closed).

## 000000. DECIDE AND FIX ROUND 2026-12-08 (after the build session) — newest
Mode DECIDE then FIX, subagents (Sonnet features, Haiku checks), `agy` with Gemini only (`gemini-4-neon-high`; Claude/GPT quota 8% weekly until 2026-12-10; pass the prompt as `-p="..."`, one small diff per call). **All 12 open questions answered** (`DECISIONS.md`, "2026-12-08 decide session", items 1 to 18). Fixes built on the branches, reviewed, **pushed, nothing merged**. `design.md` untouched.

| Repo | Branch (head) | Tests (re-run by a verification agent, all 0 failed) | What changed |
| :--- | :--- | :--- | :--- |
| Registrar | `v2.1-hub-rules` (`7e798c4`) | 907 passed, 93 skipped (PG variants pass on a scratch PG 17) | `role_prefix` (flag `--role-prefix`, env `REGISTRAR_ROLE_PREFIX`, `secrets/db.env`; flag, then env, then file; `pg_` refused) in migrate, doctor and migrations |
| Desk | `v2.1-hosts` (`3a67232`) | 407 passed, 26 skipped | `desk schema install`, restart line, atomic secret write, shared user-name check (max 24), deny-list (Google keys allowed), missing-role refusal |
| Predictor | `build-predictor` (`a6cb63a`) | 226 passed, 22 skipped | doctor reads `<prefix>/etc/proxy.installed` (prefix = parent of `FINNDAEMON_HOME`) |
| Analysts | `v2.1-operator-tools` (`14d7fec`) | 2327 passed, 2 skipped | `finn user` letter-first names; `--ttl` added where tests/docs called `tokens create` |
| DataFeeder | `v2.1-token-flags` (`17e59f5`) | 895 passed, 307 skipped | `--ttl` required (CLI check before any store opens); library `ttl` required |
| NewsFeeder | `v2.1-token-flags` (`232d06b`) | 561 passed, 121 skipped | same, plus `deliver` hook (transactional `--file`) |
| EventHub | `v2.1-token-flags` (`091ae99`) | 345 passed | same, plus `quality: "n/a"` on every pull-REST body (also via `send_error`) |
| Screener | `v2.1-token-flags` (`38afc64`) | 331 passed, 33 skipped (needs `PYTHONPATH=src` with another venv) | same |
| Proxy | `v2.1-proxy` (`1139538`) | 592 passed, 4 skipped | unchanged |
| InfraSetup | `v2.1-modes` (`5736382`) | 13 scripts, 0 failed (deploy 183, finndaemon 80, install_profiles 61, macos 189, modes 252, opencode 124, operator 98, profile 39, roles 53, screener 48, services 91, setup 144, stack 186) | required `--token-ttl D`, marker `etc/proxy.installed` (mode A only; Proxy refused in mode C), manifest `v2.1-token-flags`, installer migrates the personal DB with `--role-prefix registrar_personal_`, wizard EOF abort |
| Integration (NEW repo) | `v2.1-suite` (`405256a`) | 202 passed, 13 skipped, 0 xfailed | cross-component suite moved here from `InfraSetup/tests/integration` (now a README pointer); sibling repos via `FINND_REPOS` |

**Macos prep done by me:** `finndaemon doctor --mode C --backup-dir ~/FinnBackups` = 20 PASS, 3 WARN (live ports 8701, 8703, 8704 held by the owner's daemons), 0 FAIL; `setup.sh --mode C --dry-run --backup-dir ~/FinnBackups --token-ttl 30d` exits 0, every `tokens create` carries `--ttl 30d`, nothing created; without `--token-ttl` it exits 1. I created an empty `~/FinnBackups`. The real install was NOT run.
**Lesson:** test_deploy greps output for "claude": run tests from a path without that word (not the scratchpad).
**Not verified anywhere:** the real install on this Mac; the personal DB migrate and doctor against a real PG through the installer (stubs only; assumes the Registrar finds the owner DSN in `REGISTRAR_HOME/secrets/db.env`); a real host, provider, model, credential; Linux. `agy` did not review DataFeeder, NewsFeeder and Screener diffs (a Sonnet reviewer read them), and the last InfraSetup commit (`5736382`) has no `agy` review.
**Owner numbers still unset (never invent):** gate stats and rules (`min_sample_size` candidate 30 from the old TUTORIAL, not recorded), Desk budgets and minimum price, Validator profile, Proxy limits, Screener lockout and `requests.*`, portfolio rules, ETF plan keys, `--min-disk-gb`.
**Next (owner):** run the macOS test (`docs/macos_setup.md`); retake the ETF plan; then merge in the decided order (Registrar, Predictor, Desk, Screener, Analysts, Proxy, InfraSetup, DataFeeder, NewsFeeder, EventHub, manifest to `main`), `docs/first_live_run.md`, the v2.2 revision session.

## 00000. BUILD SESSION 2026-12-08 (after the interview) — newest
Mode BUILD, subagents (Sonnet) per repo, tests first; I re-ran every count below myself. **Branches are pushed, nothing merged.** Reviews by `agy` (different vendor): `claude-opus-5-5-high` and `gemini-4-neon-high` reviewed the Desk, Registrar and Predictor diffs; `gemini-4-neon-high` the four feeder diffs and Analysts; both the InfraSetup diff (only Gemini returned). Builders never reviewed their own diff. Findings were verified before fixes.

| Repo | Branch (head) | Tests (verified by me) | Built |
| :--- | :--- | :--- | :--- |
| Registrar | `v2.1-hub-rules` (`a5efc84`) | 856 passed, 90 skipped without PG (946 with PG per builder; 935+ with PG by a second runner) | role script prefix (`registrar_personal_*`), Hub `token rotate --file` and `audit --user --json` (matches `U` or `U.*`), closed-outcome `as_of` golden test |
| Desk | `v2.1-hosts` (`6ae4733`) | 319 passed, 26 PG skipped (342 with PG, second runner) | prices > 0, longer `credential_env` deny-list, `tokens create|rotate --file`, `tokens audit --user --json`, `feeder_token_file.*`, https-unless-loopback for feeder URLs, one transaction per token change, one-line refusal when schema missing. **ETF refusal NOT built** (no plan kind in code) |
| Predictor | `build-predictor` (`50cf03c`) | 224 passed, 22 PG skipped (242 with PG) | `leak_guard`, doctor lockout warning (signal `FINNDAEMON_PROXY_INSTALLED=1`, not decided), token flags, path hardening |
| DataFeeder | `v2.1-token-flags` (`a601fe0`) | 892 passed, 305 skipped (1193 with PG) | token `rotate --file`, `audit --user --json`, create inside the transaction |
| NewsFeeder | `v2.1-token-flags` (`7bec6df`) | 554 passed, 121 skipped (674 with PG) | same |
| EventHub | `v2.1-token-flags` (`2e84d43`) | 339 passed | same |
| Screener | `v2.1-token-flags` from `v2.1-rules` (`2accd8f`) | 328 passed, 31 skipped (357 with PG) | same; UTC fix in audit timestamps |
| Analysts | `v2.1-operator-tools` (`94a93ff`) | 2321 passed, 2 skipped | `finn user`: 24-char names, reserved predictor/proxy/hub, `revoke --out`, `--timeout`, config block (8 info lines), `rotate`, `audit` |
| InfraSetup | `v2.1-modes` (see `git log`) | 13 scripts, 0 failed (modes 248, deploy 182, finndaemon 80, profiles 61, macos 182, opencode 124, operator 98, profile 39, roles 53, screener 48, services 91, setup 131, stack 186) | personal database in mode C, `finndaemon-server|workstation`, `--min-disk-gb`, Predictor calendars, `etc/secrets/backup`, Workstation job calendars, DEPRECATED `--yes`, physical `--file` paths, docs |
| InfraSetup `tests/integration/` | same branch | layers 1 and 2: 138+24 passed, 17 xfail (findings); layers 3 and 4: see the integration report | cross-component suite on throwaway daemons (free ports, never 8701-8708), README inside |

**Rule learned:** every service now refuses a `--file` path with `..` or a symlink in any ancestor. `/opt/FinnDaemon` is a symlink: use `/opt/FinnDaemon-<VERSION>/...` in token commands (docs and installer fixed).

**Open owner decisions (found in the build):**
1. **Personal database cannot be migrated:** `registrar migrate`, the migrations (0021, 0022, 0027, 0028, 0030 to 0032), `RO_ROLE`/`OWNER` and doctor name the plain roles. `registrar_personal` exists as roles only until the Registrar becomes role-name aware (interface decision).
2. `--ttl` is optional (30 d default) on DataFeeder, NewsFeeder, EventHub and Screener `tokens create`; rule E1 says required. Changing it breaks existing use.
3. EventHub responses carry no `quality` field (design says every pull-REST response does).
4. Desk: no CLI installs its schema (only `desk.ddl.install`); token creation needs a measured dry run; ETF "not built" refusal has no place in code.
5. `personal-track` job runs `registrar track` (v1.4 command) while shadow tracking is the Hub's job.
6. `finn` user pattern allows a digit start; services require a letter first.
7. Manifest: `share/stack.manifest` still names `main`/`v2.1-rules` for the four feeders and Screener; they must become `v2.1-token-flags` for the new flags (done at merge time with the rest).
**Not verified anywhere:** a real host, real providers, a real model, the Linux installer, the macOS installer on a real Mac (owner's step), PG paths of the token transaction hooks beyond the throwaway runs.

## 0000. INTERVIEW OF 2026-12-08 (after the autonomous build session) — newest
Interview only: **no code changed**, no branch moved, `design.md` untouched. Every answer is in `DECISIONS.md` under "2026-12-08 interview" (owner chose the recommended option each time; two answers added to it, see 1c and 1e). Heads at the end of the interview are unchanged from section 000.

**Decided (all interface items approved under R13):**
- **macOS / InfraSetup.** Personal Registrar database: same PostgreSQL service, separate database `registrar_personal`, own five roles `registrar_personal_*` (no second cluster). New names approved: `--prefix`, `--calendar NAME=EXPR`, `--include proxy`, `--pg-port`, `--pg-version`, `finndaemon logs`, `etc/postgres.env`. Daemons start by hand only (plists loaded by path, nothing at login). New scripts `bin/finndaemon-server` and `bin/finndaemon-workstation` (`start|stop|status`, plus `check`, `logs`; first line SERVER or WORKSTATION; A installs server, B workstation, C both). `--min-disk-gb N` warns only, no default. Health wait stays 30 s (`FINNDAEMON_WAIT_S`). Desk feeder tokens: you create them with each feeder's CLI; new setting `feeder_token_file.<service>`; documentation to write.
- **Desk.** Prices must be above zero. `credential_env` deny-list extended. `desk tokens create|rotate` take `--file`, `--ttl` required.
- **Tokens and `finn user`.** Every service gets `rotate --file` and `audit --user --json`, then `finn user rotate|audit`. `finn user revoke --out DIR` deletes the eight files. User name max 24. Reserved adds predictor, proxy, hub. EventHub file names unchanged. `finn user add` prints the Workstation config block (show the exact lines first). Opt-in `--timeout S`.
- **Predictor.** Lockout stays per address (document; doctor warns when the Proxy is installed). Leak guard `leak_guard` when a feature day is on or after the outcome `as_of`. Hub outcome `as_of` = closing session, never rewritten (docs plus golden test).
- **InfraSetup Linux.** `--predictor-train-calendar`, `--predictor-score-calendar`. `var` 751. Off-box command file `etc/secrets/backup/offbox.cmd` (700 folder, 600 file). Mode-less `--yes`: deprecation line in v2.1, refused from v2.2.
- **Design.** `docs/amendment_v2.2_draft.md` approved as written; `design.md` is edited only in a revision session the owner opens. Workstation jobs by OS timers now (`personal-label`, `personal-track`, `submissions-poll` as `--calendar` names), the W11 daemon with the containers. ETF plan deferred to step 8 (O3 open); the B2 versus `LONG_TERM` contradiction goes to the next revision.
- **Other.** Merge only after the macOS test passes, in order Registrar, Predictor, Desk, Screener, Analysts, Proxy, InfraSetup (unrelated `main` in Desk, Proxy, Screener: `--allow-unrelated-histories`, keep LICENSE; manifest to `main`). First live run: checklist `docs/first_live_run.md`, on this Mac in mode C. Operator render stays held, later into a new folder.

**Still to show the owner before building:** exact personal role, DSN and database names; the eight config-block lines.
**Not verified:** nothing ran this session; the assumption that the Proxy shows the Predictor the real client address is unchecked (4a note).

## 000. AUTONOMOUS BUILD SESSION 2026-12-07 (after the v2.1 cut) — newest
Builders ran in parallel, tests first, branches pushed, **nothing merged**. I re-ran each suite myself. An independent read-only review by `agy` (diff inlined in the prompt, plan mode) found issues in Desk, Analysts and Proxy; the fixes are in the heads below.

| Repo | Branch (head) | Tests (verified by me) | Built |
| :--- | :--- | :--- | :--- |
| InfraSetup | `v2.1-modes` (`17e386c`) | 12 scripts pass (modes 183, deploy 181, finndaemon 80, profiles 61, macos 141, opencode 124, operator 98, profile 39, screener 48, services 91, setup 131, stack 186) | modes A/B/C, prefix, three users, units, `--backup-dir`, migration plan, upgrade/rollback, `finndaemon` rename, `--include predictor`, Desk role script, etc 751, `desk-intake` folder; macOS mode C (`deploy/macos_c.sh`, supervisor, Homebrew PG, `docs/macos_setup.md`), never run on a real Mac, stubs only; `agy` review fixes. New file `etc/postgres.env` awaits owner approval |
| Predictor (NEW) | `build-predictor` (`693bc1c`) | 187 passed, 20 PG skipped | repo on 8708, `pd_` tokens, GET API, `config` command, clients, baseline `score`, rate limit/lockout settings, point-in-time anchor |
| Registrar | `v2.1-hub-rules` (`e42ae34`) | 916 passed with PG | `hub-shadow-1`, Hub token CLI (`--ttl` required, `--file`, `rotate`, `audit`), `received_at`, old `src/predictor` removed |
| Desk | `v2.1-hosts` (`1e51d18`) | 236 passed, 26 PG skipped (262 with PG per builder) | five host adapters, host settings, price settings, `unmetered_ok` removed, intake DSN via `DESK_PG_DSN_INTAKE`; `desk run` still stops `no_source` (feeder token-file setting open) |
| Proxy | `v2.1-proxy` (`1139538`) | 592 passed, 4 skipped | `/predictor` seventh service, 46 routes; `docs/proxy.md` v0.4 |
| Analysts | `v2.1-operator-tools` (`7dc0cf7`) | `tests/finn` 288 passed; full 2297 passed, 2 skipped (builder and `agy` runner) | IF-B8 score tools; `finn user add|revoke|list` (eight tokens; `rotate`, `audit` not built) |
| Screener | `v2.1-rules` (`b84f6f2`) | 311 passed, 31 PG skipped | `CLAUDE.md` v2.1 only |

`agy` (Antigravity CLI) was used as independent reviewer and second test runner (plan mode, diff inlined; test runs via a scoped `--settings` allow-rule). Its findings were verified and fixed by the builders.

**Not verified anywhere:** nothing ran on a real host, real DataFeeder, EventHub, Hub, Screener, model or credential. Real CLI usage formats of claude/agy/opencode/hermes unknown. Systemd link, sudoers link, 710/700 permissions, launchd untested. Two debug runs of the InfraSetup builder made GET `/v1/health` calls to the owner's live local daemons (read-only, nothing written); committed tests stub curl.
**Not done:** Proxy repo still has `findaemon-*` names and the `FINDAEMON_HOME` fallback (InfraSetup ships its own units); `finn user rotate|audit` and `revoke --out` (need owner approval); Desk `feeder_token_file.<service>`; `design.md` 4.10 text for etc 751, `desk-intake`, `sysop`, `var` 751 (next blueprint revision); Predictor docs left in `Registrar/docs`; ETF plan horizons. Owner answers of 2026-12-07 are in `DECISIONS.md`.
**Questions waiting for the owner** are listed in the session report (also in the builders' reports); none are recorded as decisions in `DECISIONS.md`.

## 00. BLUEPRINT v2.1 CUT (2026-12-07) — newest
- `design.md` is **v2.1** (canonical and mirror identical, sha256 `5602efd8dccc3b98adddab858031dbbe95ffb7a8935471ab6e547f88eee9e83b`); v2.0 archived at `archive/design_v2.0.md`. Owner authorised the cut and merge without review. **No decision is open** in the blueprint (D33 Server, D34 step 2, D42 to D47 added). Unset owner numbers remain the owner's.
- **New standing rule R13:** no interface change without the owner's approval (memory `feedback-no-interface-change-without-approval`). Use component names, not W/S codes, when talking to the owner.
- **What changed:** install modes A/B/C and one prefix (`design.md` 4.10, 4.14); names `finndaemon`; Predictor is Server component S14 (port 8708, `docs/server/predictor.md` draft); Desk hosts (api, claude, agy, opencode, hermes); Registrar-Hub rules as a new labeller rule version; Operator Tools stay in the Analysts repo; Blueprints licence GPL v3 + CC BY-SA 4.0.
- **Built nothing.** Code repos still follow v2.0 names and layout. Next work, each interface change approved first (R13): InfraSetup modes and rename; Predictor repo; Desk host adapters; Hub rule version; Proxy v0.4 (seven services); `finn user` eight tokens.
- Older sections below are history; where they say `findaemon`, `/opt/findaemon`, W8 or "open: D33, D34", v2.1 supersedes.

## 0. STANDING ORDERS FROM THE OWNER (2026-12-04)
- **Follow blueprint v2.0 as written** (`design.md`, frozen). Do not propose reordering or trimming the build (memory `feedback-follow-v2-design`).
- **Work without the owner.** The owner said "continue without me": do the autonomous items below, on **feature branches, tests first, commit locally. Push or merge only when the owner asks.** Never touch real data, real keys, a real Linux host, or the owner's live installs.
- The owner's numbers (Validator thresholds, Desk budgets and quotas, gate criteria, `max_filing_lag_sessions`, minimum sample size, Proxy limits) are **never invented**: leave them unset and make the code refuse and say what is missing.
- Reply in English, short, decision-oriented, say what was not verified.

## 0a. INTERVIEW AND RADAR PORT (2026-12-06 evening) — newest
Owner interview done; every answer is verbatim in `DECISIONS.md` under "2026-12-06 interview". Summary:
- **Decided:** Screener radar port: all four key groups, ATR stays mean-15, earnings styles as filter sets (no composite score), confirmed-earnings rule, market cap dropped (use `avg_dollar_volume`). Hub: `outbox_done` accepted, relay `registrar_tracker`, reader `registrar_ro`, `strategy` = Screener pipeline name, `/v1/theses` filters ticker/status/origin/since newest first. Desk proposals accepted (DB role script in InfraSetup, allow-list, secrets 710 group). Proxy O1-O4, no h11, certs from the reverse proxy accepted. Screener code choices accepted as built. W13 proposals accepted. S11 opt-in, journal 200, systemd only. Radar follow-up: unflagged earnings = unconfirmed, strict windows, 252 bars per run, `sma50_over_sma200` is a ratio.
- **Built:** Screener branch `radar-port` (from `build-pure-core`, head `301003f`): nine new snapshot keys, `jobs.earliest_confirmed`; 311 passed, 31 PG skipped. Not verified against real DataFeeder or PG. `screener.md` sections 4.6, 7.2 and 13 updated on `docs-2026-12-06`.
- **Operator render: HELD by the owner.** Backup `Operator.bak-20261206` exists, live Operator untouched. Blocked anyway: `Analysts/.venv` has no setuptools (no `finn` script, offline), and `~/.finn` has no Server URL or token. Revisit when a Server and read token exist, or when a local setuptools wheel is approved.
- **Still unset (owner "will type" or "later"):** gate stats (seed, resamples, `min_sample_size`, confidence), gate rules (closed-filled, span, mean excess, `max_filing_lag_sessions`, `calendar_symbol`), scoreboard numbers, Desk numbers, Proxy numbers, Screener lockout and `requests.*`, Validator profile, portfolio rules, ETF plan keys, Desk LLM host and credential, git remotes for Screener/Desk/Proxy, DataFeeder read token (8703). Not asked: EventHub kind registration, portfolio rules, raw-bars rescaling rule, D33/D34.
- **Blocked next steps:** 3 Desk LLM adapter (host), 4 ETF plan (keys), 5 real DataFeeder integration (token), 6 Ubuntu install (no host), applying numbers (`screener config set`, `registrar --plane hub settings set`, `desk settings set`, `proxy.toml`).
- **Remotes (2026-12-07):** Screener and Proxy pushed to github.com/FinnancialDaemon (branches only; their `main` holds only GitHub's initial commit). Desk: GitHub repo recreated as SHA-1; branch `build-desk` pushed 2026-12-07 (its `main` holds a LICENSE, 674 lines, and README only). Desk got the same GPL v3 `LICENSE` as the other repos on `build-desk` (`5ab5885`, pushed). All repos with a license use GPL v3; Blueprints has none (owner to decide). New owner decisions 2026-12-07 (Desk hosts, install modes) are in DECISIONS.md and `docs/plan_desk_agent_hosts_and_install_modes.md`.

## 0b. STATE BEFORE THE INTERVIEW (2026-12-06) — supersedes every older progress note below, except 0a
Owner lifted the "no push / no live" limits on 2026-12-05. Decisions: Hub selector `--plane {registrar,hub}`; PG `release` role keeps its meaning; Hub fed only by file-handoff ingest.

| Repo | Branch (head) | Tests | Remote |
| :--- | :--- | :--- | :--- |
| Screener | `radar-port` (`301003f`, from `build-pure-core` `08b8686`) | 311 passed, 31 PG skipped (the 333 count was on `build-pure-core` with PG) | none |
| Desk | `build-desk` (`b3a465b`) | 199 with PG + Hub e2e | none |
| Proxy | `build-proxy` (`9ca162c`) | 564 (stdlib, no h11) | none |
| Registrar | `build-hub` (`f96c597`) | 987 PG / 661 non-PG | origin |
| InfraSetup | `build-services` (`01e22ae`) | 10 offline test scripts pass | origin |
| Analysts | `build-w13` (`253193d`) | 2207 passed, 2 skipped | origin |
| Blueprints | `docs-2026-12-06` | docs only | origin |
EventHub, DataFeeder, NewsFeeder, agentic_trading: `main`, untouched. None merged. Head shas move: re-check with `git log -1`.

**Built since the morning:** Screener news filters (NewsFeeder client, `news_unavailable` note), `requests.allowed_types` setting (no enforcement), `runs prune --kind drop --older-than Nd`. Desk `HttpEvidenceSource`, `start|stop|status`, `tokens rotate|audit`, `submissions prune` (refuses while `retention_days` unset). Hub migration 0032 role custody (`registrar_filer` ingest; `registrar_tracker` track, gate-snapshot, relay; reader `registrar_ro`; app loses Hub base tables). Analysts stdio MCP tests. InfraSetup `setup.sh --include hub|desk|proxy|operator`, units, backup, verify, Server Operator S11 minimum (`policy.py`, `bin/server-operator`).

**Not built:** Screener REST coverage route (spec undefined), `allowed_types` enforcement (GAP-19), `drops.event_id`. Desk real LLM host adapter, LONG_TERM ETF plan (O3). Hub raw-bars reader (rescaling rule undefined). InfraSetup: Desk DB/role script, `sysop-exec|approve|deny|pending`, budget metering beyond `max_minutes`, non-OpenCode hosts. Runbook S10. Anything installed on a host.

**Not verified:** nothing ran on Linux or against real EventHub. Live DataFeeder is port **8703** (8701 is NewsFeeder), only health was called; no read token yet. `drop` untested. Desk, Proxy, W13 never ran against real services. Analysts `.venv` lacks the `finn` console script (`pip install -e .`). Live Operator folder NOT updated (apply `Analysts/deploy/render_operator.sh` after a backup).

**Remotes (owner):** Screener, Desk, Proxy have none; cannot be pushed.

**Open owner decisions:** S11 default-install vs opt-in; Desk DB bootstrap owner (Desk repo vs InfraSetup); Desk run-job network allow-list; Desk secrets 710/group scheme; journal `-n 200` vs up to 500; Hub/Desk daemons outside systemd; relay runs as `registrar_tracker`; reader = `registrar_ro`; raw-bars rescaling rule. Screener: `allowed_types` source, `drops.run_id` FK (leave vs `ON DELETE SET NULL`), pruning failed runs, `news_unavailable` per candidate vs per run, `doctor` exit codes, `no_prev_close` reuse, reject reason format, coverage semantics. Desk: cap period mismatch, submissions before ideas, DISCARD placeholder, ATR15/dollar-vol20. Proxy: h11, certs, O1-O4. W13: fit/size proposals, `FINN_AGENT_ROLE` default, base URL convention, disclosure wording. Hub: `outbox_done`, `strategy` field, `/v1/theses` listing, EventHub registry keys. Older: D33, D34, `desk.md` O1-O5.

**Owner numbers unset (never invent):** Validator profile; Desk settings, caps, retention; gate numbers, confidence, seed, resamples, `min_sample_size`, `max_filing_lag_sessions`; Proxy limits and timeouts; Screener lockout and `requests.*` limits; portfolio rules.

**Objective progress (agent estimates, not measured):**
| Objective | Built offline | Live |
| :--- | :--- | :--- |
| 1 suggest | ~55% | 0% |
| 2 evaluate | ~60% | 0% |
| 3 grade | ~70% | 0% |
Blockers: owner numbers; real LLM host adapter and credential; DataFeeder read token; Ubuntu server install; Operator render.

**Running tests** (each repo, Python 3.12 `.venv`): `.venv/bin/pytest`. PG tests skip unless DSNs are set: Screener `SCREENER_TEST_PG_DSN`; Desk `DESK_TEST_PG_DSN` (+ `DESK_TEST_REGISTRAR_ENV` for the Hub e2e); Registrar `REGISTRAR_TEST_{OWNER,APP,RO,PREDICTOR,RELEASE}_DSN` and `REGISTRAR_TEST_HUB_{OWNER,APP,RO,FILER,TRACKER}_DSN` (database `registrar_hub_test`), from `REGISTRAR_TEST_ENV` or `~/.config/registrar/test.env`. InfraSetup: `tests/*.sh`. Analysts: `.venv/bin/pytest`.
**Throwaway PG recipe** (Homebrew `postgresql@17`; names are your choice, create roles per `Registrar/scripts/create_pg_role.sql`): `initdb -D <scratch>/pgdata -U postgres`; `pg_ctl -D <scratch>/pgdata -o "-k /tmp/fpg -h 127.0.0.1 -p 55432" -l <scratch>/pg.log start` (`mkdir /tmp/fpg` first; keep the socket path short); `createdb -h 127.0.0.1 -p 55432`; DSNs like `postgresql://ROLE:PW@127.0.0.1:55432/DB`; write them to an env file outside the repo (mode 600). Stop with `pg_ctl ... stop`. Never point tests at real data.

**Next steps:** see `NEXT_SESSION_PROMPT.md`.
**Docs updated 2026-12-06 (branch `docs-2026-12-06`):** `docs/install-profiles.md`, `docs/server/{screener,registrar-hub,desk}.md`, this file. `design.md` untouched (both copies).

## 0c. RADAR INVESTIGATION (2026-12-06, owner request)
The v1.4 "radar" was three things; only the **earnings run-up filter** is an idea generator and the ancestor of Screener `swing`. Full findings, port plan, golden fixtures, lessons and drop list: `docs/server/radar-to-screener.md`. Highlights: the Screener lacks SMA200, 52-week range, benchmark excess return, `move_3d_atr`, market cap and the confirmed-earnings-date rule; the 0-100 composite score should NOT be ported as code; the ATR definitions differ (Wilder 14 vs mean 15); historic data (6 radar dates, 1 earnings day) is too small to calibrate anything. All v1.4 numbers are the owner's to confirm. Actions are for the next session after the owner decides.

## 1. STATE
- Blueprint v2.0 adopted; Annex A **docs** done and merged (RULES.md, `docs/proxy.md` v0.3, `docs/server/*` including new `desk.md` and `registrar-hub.md`, `docs/workstation/*` including new `operator-tools.md`, `multiuser.md`, `install-profiles.md`, ticker plan). `design.md` canonical and mirror hashes identical (`7a9960f2bbb7767865be3934bcb2a965462b5149d62d714694adcbf3c185bfb6`).
- **Nothing has been built for v2.0.** Code repos still hold v1.4 behaviour.
- Open owner decisions (do not decide): D33, D34, system rejections public?, plus the O-items at the end of `desk.md`, `registrar-hub.md`, `operator-tools.md`, `containers.md`, `docs/proxy.md`.
- Branches `annex-a-docs`, `annex-a-proxy`, `annex-a-rules`, `blueprint-v2.0-draft` (merged) and `handoff-continue` (contained in `docs-2026-12-06`) were deleted on 2026-12-07 at the owner's word, locally and on GitHub. `docs-2026-12-06` was fast-forward merged into `main` (`71a3b11`) on 2026-12-07 and then deleted; Blueprints now has only `main`.

## 2. AUTONOMOUS WORK, IN ORDER
### Task 1: the component rule files — DONE 2026-12-04 (local commits, NOT pushed, NOT merged)
Branch `v2-rules` in each repo: `Registrar` (`2593417`), `Analysts` (`9e528b0` CLAUDE.md; `007e574` Operator workspace notice), `InfraSetup` (operator prompt and CLAUDE.md/AGENTS.md; branched from `install-profiles`, which is itself unmerged). `Operator/CLAUDE.md` (not a git repo) was updated by copy from `Analysts/deploy/operator_workspace/CLAUDE.md`. Tests: Analysts `test_deploy.py` and `test_operator_brief.py` 174 passed, 1 skipped; InfraSetup `test_opencode.sh` 117 passed, `test_install_profiles.sh` 56 passed. Snapshots in `rules/components/` refreshed and `RULES.md` pending table updated.
- **Deliberate choice:** the live Operator's instructions were NOT rewritten, only given a v2.0 notice, because `finn` commands and W13 do not exist yet and a rewrite would break the owner's working Operator. The full rewrite (finn submit, fit, size, WR8/WR10/WR12, remove `analysts ticker lookup`) belongs to the W13 build, with the lockstep tests listed below.
- **Lockstep tests for that later rewrite:** `Analysts/tests/test_deploy.py:575-580` (required strings "operator ideas", "outside the operator profile's commands", "report list|show", "Todavía no", "You never", "analysts ticker lookup SYMBOL") and `test_operator_brief.py:642-646`; `Operator/.claude/settings.json` equals `Analysts/agents/operator-settings.json` and is tied to `cli.PROFILE_GROUPS["operator"]`.
- **Still v1.4 in InfraSetup (the code half of Annex A):** `bin/findaemon`, `deploy/systemd`, `deploy/backup.sh`, `deploy/opencode/gen_opencode_config.sh` (still allows `waker` and `analysts` rules). The sibling repos were returned to their original branches (`main`, `main`, `install-profiles`) so live checkouts are unchanged; `git checkout v2-rules` to continue or merge on the owner's word.

### Task 2 PROGRESS (2026-12-04): Screener steps 0, pure parts of (a) and (b), and the event contracts are DONE locally
Repo `~/FinnancialDaemon/Screener`, branch `build-pure-core` (commit `570d499`, on top of an empty `main`; local only, **no remote, no push**). Built, pure and offline: `errors`, `clock`, `events` (the four kinds, EventHub payload rules), `profile` (validator; hash equal to the radar function), `snapshot` (ATR, EMA seeded with the SMA, `rel_volume`, average dollar volume, `sessions_between`, closed key set, derived fields, filters; Decimal only). **46 tests pass** (events, profile, snapshot, standalone guard including no `float()` in the money modules). Run: `cd Screener && PYTHONPATH=src ../DataFeeder/.venv/bin/python -m pytest -q tests` (no `.venv` or `install.sh` yet).
**Next, in order:** `config.py` (home, instance, ports 8705 and 8805); the PG layer following `DataFeeder/src/datafeeder/pgdb.py` and `dbconfig.py` (DSN from `<home>/secrets/pg.dsn`, never printed); `ensure_schema` with the DDL of `screener.md` section 5 and the append-only triggers (those tests need `SCREENER_TEST_PG_DSN`; a local PG was reachable at `/tmp:5432` during the Registrar test run, but creating a `screener_test` database is the owner's action or a script the owner approves); `profile set|use|show|list|example` and `config set|unset|show` with history; then the DataFeeder client with a fake server, `run`, outbox, REST and tokens, `grade`, `drop`, per the build order below. First-five tests still to write: EOD (5), point-in-time (6), atomic runs (7).
**Not verified:** nothing has touched a database, a real DataFeeder or an EventHub.

### Task 2: build the Screener (step 1, new repo `Screener`, port 8705)
Spec: `docs/server/screener.md` (580 lines, complete, with the v2.0 amendment at lines 8-14). Handoff findings (read-only survey 2026-12-04):
- **Layout and tooling: copy DataFeeder** (EventHub is the minimal variant): root `.git`, `.gitattributes` (`*.sh text eol=lf`, `*.py text eol=lf`), `.gitignore`, `AGENTS.md` (3 lines pointing to CLAUDE.md), `CLAUDE.md` (shortest model: `EventHub/CLAUDE.md`, 36 lines), `README.md`, `LICENSE`, `docs/`, `install.sh`, `setup.sh`, `src/screener/{__init__,__main__,api,auth,cli,clock,config,daemon,errors}.py`, `tests/`, `pyproject.toml`, `requirements.lock`. `pyproject`: setuptools>=68, `requires-python >=3.12`, `[project.scripts] screener = "screener.cli:main"`, pytest `testpaths=["tests"]`. **All dependencies exact-pinned**; ask the owner before adding any not already in a sibling (httpx 0.28.1, psycopg[binary] 3.3.8, psycopg-pool 3.3.3, pytest 9.1.1, respx 0.23.1 are the sibling set; Screener is Postgres-only so psycopg is a core dependency). Locks are flat `pip freeze`.
- **Config/CLI/daemon: copy EventHub** (`config.py:23-60` home and `Instance`, port offset 5 so 8705 and 8805, `cli.py:232-305` global `--home/--instance/--port` and `main(argv, out, *, clock, sleep)` for testability, `daemon.py` pidfile and start). Jobs (`run`, `grade`, `drop`, `coverage`) are NOT in the daemon and use per-kind PG advisory locks (GAP-9) and exit codes 0/1/2/3/4.
- **HTTP is stdlib `ThreadingHTTPServer`** with a ROUTES tuple and `.handle(method,path,headers,body,client)` (`DataFeeder/src/datafeeder/api.py:147-166, 653`). **Tokens:** copy `EventHub/src/eventhub/auth.py` (prefix `sc`, scopes `read` and `request`, drop `source`); the existing stores are SQLite-first so the **PG port of tokens/token_audit is new work** (`screener.md` 244-249). **PG layer:** reuse `DataFeeder/src/datafeeder/pgdb.py` and `dbconfig.py` patterns (DSN from `<home>/secrets/pg.dsn`, never print it); there is **no migration framework**: use `CREATE TABLE IF NOT EXISTS` in an `ensure_schema` plus a `schema_version` row; append-only triggers as `EventHub/src/eventhub/store.py:54`.
- **Outbox publishing:** pattern in `DataFeeder/src/datafeeder/store.py:565-625` (queue inside the fact's transaction) and `sink.py:142-270` (drain: 200 deletes, 400/413/422 bisect to the bad fact, 401/403/5xx keep and back off). Screener has no loop: it drains at the end of each job.
- **Tests offline:** `DataFeeder/tests/conftest.py` autouse `temp_home` and `no_network`; PG tests use `SCREENER_TEST_PG_DSN` and skip when unset, with a throwaway schema per test; fake servers are loopback `http.server` threads; `FakeClock`. A standalone guard test (AST scan; forbidden imports `datafeeder newsfeeder eventhub analysts registrar trading`). Run: `./install.sh --with-tests && .venv/bin/pytest`.
- **Calls:** DataFeeder GET `/v1/health`, `/v1/lists/{name}`, `/v1/bars/{symbol}`, `/v1/bars?symbols=` (chunks of 100), `/v1/quotes/{symbol}`, `/v1/earnings/calendar` (max 93 days), `/v1/adjustments`, `/v1/symbols`; NewsFeeder `/v1/news` (needs `read:untrusted`); EventHub `POST /v1/events` (kinds must be registered first).
- **Build order:** 0 scaffold (pyproject, locks, conftest, config/errors/clock, standalone test); 1 PG layer + schema + append-only triggers + profile validator/hash + `profile` and `config` commands; 2 pure snapshot functions; 3 DataFeeder client + fake server; 4 `run` (EOD + screen, atomic runs, exit codes); 5 outbox and payload validation; 6 tokens + REST + daemon; 7 `grade`; 8 `drop`; 9 doctor/status/runs CLI; 10 install/setup + `findaemon` entries; 11 ticker requests (IF-B7: `POST/GET /v1/ticker-requests`, scope `request`, token id never audited). **First five failing tests:** (1) the four event payload contracts (`eod_closed`, `idea_published`, `idea_graded`, `price_drop`) against EventHub's payload rules (no float, at most 16 keys, strings at most 512 chars); (2) standalone/allowed-call AST test; (3) profile validator and hash, and "no profile: run/grade/drop exit 4 and write nothing"; (4) snapshot functions (ATR, EMA seeding, `rel_volume` with zero mean, `sessions_between` with a holiday, closed key set); (5) EOD rule (below threshold waits, 95 of 100 boundary, `not_before_ny`, `eod_closed` once).
- Honour GAP-1..27 of `docs/server/README.md`; GAP-46 (earnings calendar missing from the IF-S6 route list) is closed in v2.0 text.
- A new repo needs `git init` and the owner's GitHub remote: **create the repo locally only; do not create a remote or push.**

### Task 3 (after 1 and 2): Registrar-Hub (step 6), then Desk (step 5), then W13
Build with tests first per `docs/server/registrar-hub.md` section 10, `desk.md` section 11 and `docs/workstation/operator-tools.md` section 8. A read-only survey of `Registrar/` and `Analysts/` for this task was requested on 2026-12-04; if its report is not appended below, redo it before starting (layout, roles and migrations, where bundle ingest/envelope/receipts live, how `track.py` and labelling differ from the rules in `registrar-hub.md` section 6, which Analysts modules keep/move/drop for the Desk and W13, test commands and counts).

**Survey of 2026-12-04 (read-only; test baselines: Registrar `.venv/bin/pytest -q` 791 passed, Postgres tests ran against local PG with DB `registrar_test`; Analysts 2057 passed, 1 skipped, ~254 s).**

*Registrar today (v1.4 code):* layout `src/registrar/` (cli, bundle, filing, track, gate, orders, prices, rules, doctor, weekly, track_record, config, migrate, migrations 0001-0026), `src/labelling/` (pure `simulate`), `src/predictor/`. Five PG roles (owner, app, ro, predictor_app, release). Ingest is per outbox row, envelope `analysts-outbox/1`, keyed `(instance_id, outbox_id)` (`bundle.py:14-21,138-179`, `filing.py:65`). No `plane`, no REST server, no outbox/EventHub client, no `visibility`, no `idea|draft|thesis_event|rejection|gate_snapshot` tables, no week-clustered gate (`gate.py` uses a normal-approximation lower bound `:120`), money mostly Decimal but `float` leaks in `gate.py:124`, `track_record.py:100`, `filing.py:101`, and the bundle JSON parse `bundle.py:131`.

*Facts that contradict or sharpen the new docs (decide or fix before building step 6; do not edit `design.md`, which is frozen; docs under `Blueprints/docs/` may be corrected):*
1. **`--instance` collision:** in the Registrar CLI `--instance` is already a *source Analysts instance_id filter* (`cli.py:48,54,59,76`); `registrar --instance hub` (blueprint S13, a home/DB selector) collides. Needs a naming decision (owner) before code: e.g. keep the blueprint's wording as a concept and implement the selector as a different flag, recorded in `registrar-hub.md`.
2. **`release` role:** in the code it is a human `gate release` of a held Counsel verdict (`gate.py:368`, `migrations/0022_release_role.sql`); `design.md` S13 and `registrar-hub.md` §3/O1 assign it to the Desk run job. Open owner question (suggestion: keep the code meaning, since the Hub is fed by file handoff and ingest is the only writer).
3. **Tracking rules differ from `registrar-hub.md` §6** (limit buy at `min(open, entry)` does not exist: today fill is `fill_px = max(fills, key=abs(f - b.open))` `simulate.py:~139`; the fill-session bar is synthetic `eff_bar` `~175`; time stop counts `max_holding_days` from entry, not a fixed `time_stop_date`; `_barrier` `simulate.py:296` was not read for same-bar stop-first and target gaps; benchmark excess is per-session from the entry open, and no `idea_grade` at 5/10/15 sessions exists). The §6 rules need a **new labeller mode with a rule version**; changing the current one breaks `tests/labelling/test_golden.py` and the "labels reproducible from prices and a rule version" invariant on purpose.
4. **Late-filing:** today a recorded lag in hours keyed on the client `frozen_at` (`filing.py:97-101,154-174`); the blueprint needs sessions, `received_at`, a rejection row, and refusal when unset.
5. **Evidence text:** `bundle.py:223 strip_quotes` and the Registrar rule "evidence `quote` text is never stored" must be reconciled with the Desk's evidence `note` field before ingest is written.
6. **`origin`:** today `analyst|user|earnings_filter` (`bundle.py` ORIGINS, migration 0026); v2.0 wants `system|user`.
7. **New work, not a patch:** the Desk bundle (per candidate: idea, drafts, verdicts, thesis version; dedupe on `bundle_sha256`; `desk/outbox` and `desk/receipts`) is a second ingest path; a pinned HTTP server for the read API (ask the owner before adding any dependency; the siblings use stdlib `ThreadingHTTPServer`, so prefer that), the `reader` view hiding `submitter`, the transactional outbox and relay, the week-clustered seeded bootstrap gate (existing `gate` rows must stay readable), `/v1/stats` suppression, migrations that skip money tables under `plane=hub`.
8. Tests that pin today's behaviour and will break on purpose: `tests/registrar/test_release_role.py`, `test_s4_privileges_pg.py`, `test_gate_*`, `test_track_*`, `test_filing_pg.py`, `tests/labelling/test_golden.py`; `tests/test_layering.py` (registrar never imports predictor) must stay green.

*Analysts code to the Desk and W13 (keep/move/drop):* `thesis.py` (630 lines) move and adapt but **a schema rewrite, not a rename** (today `entry|exit|stop|target` conditions, `entry_window_sessions`, `max_holding_days`; Desk wants `entry_price`, `entry_zone`, `stop_price`, `target_price`, `entry_valid_until`, `time_stop_date`); `store.py` drop (SQLite; the Desk uses PostgreSQL `desk` and a file outbox; keep the idea of a canonical-JSON `bundle_sha256` over rows only); `mcp_server.py` move to W13 and prune (keep `datafeeder_*`, `newsfeeder_*`, `get_levels`; add Screener and Registrar-Hub GET tools; drop `eventhub_*` for the private-hub tools, `registrar_list_orders`, `note_*`, local thesis reads); `contract.py` keep the "tool or written reason per route" pattern; `waker*.py` mostly drop (keep the untrusted-block prompt idea and `same_vendor` `waker.py:354` for F2); `deploy/launchers/counsel_run.py` (735 lines) move and adapt as Validator material (`validate`, helpers; note duplicated `us_market_holidays` code); `agents/analyst.md`, `agents/counsel*.md` move and adapt; **`desk.py` name clash**: today's `desk.py` is the Operator's brief/plan display, NOT the Desk S12; drop it from the Desk and never reuse the name; drop `calc, levels(candidate for reuse), card, idea(s), candidates, picks, earnings_*, radar, study, ticker, feeders, news_intensity, calls`.
- The Analysts core is stdlib-only with `tests/test_standalone.py`: keep that discipline for the Desk. `tests/test_private_events.py` needs rework. The Desk's agent host must report usage (not verified; no `agents/*.md` meter was read).

*Suggested order for Task 3:* (a) owner decisions 1 and 2 above (flag name, `release`); (b) a new pure `labelling` mode for §6 with its own golden tests and a rule version; (c) Hub schema and ingest of the Desk bundle with the late-filing guard; (d) tracking job and `idea_grade`; (e) week-clustered gate; (f) read API on stdlib HTTP plus the reader view; (g) outbox and relay; only then the Desk (needs the Hub's ingest) and W13.


## 3. WORKING RULES (all repos)
Blueprint wins on any conflict: stop and report. Never edit `design.md`. Component repos: do not commit or push unless asked; branch first when on the default branch; keep `.gitattributes` LF rules; pin dependencies exactly and ask before adding one. Never run anything against live data or install into the owner's live setup. Verify with the repo's own tests and say what was not verified.

---
(Older content of this file follows unchanged.)

Read this first in the next session. Last updated 2026-12-03 (v2.0 adopted).

## 2026-12-03: blueprint v2.0 ADOPTED
The owner opened a **blueprint revision** session, moved thesis authoring to the Server, reviewed the draft and **adopted it the same day**. **`design.md` is now v2.0 and is the binding text.** v1.4 is archived read-only at `archive/design_v1.4.md` (sha256 `a425d731f9bc047723b5cdf56dc3b243b132ffd93872dad800d5b7c7b3bba2d7`). v2.0 sha256: `7a9960f2bbb7767865be3934bcb2a965462b5149d62d714694adcbf3c185bfb6` (check: `shasum -a 256 design.md ../design.md` must print the same hash; both are chmod 444).
- **What it changes:** new S12 Desk (Analyst, Counsel, deterministic Validator, user-submission intake, budget gate) and S13 Registrar-Hub (second Registrar instance: shared thesis record, shadow tracking, public thesis API); W2 to W4 retired from the Workstation; new W13 Operator Tools; W9 gains the fit check and sizer; boundary IF-B4 to IF-B7; rules R11, R12, WR8, WR9; the Proxy fronts six services with three POSTs.
- **What it absorbs:** every decision of `DECISIONS.md` (D2, D12, A6, B6, D13 to D21), and it closes or re-lists all 73 gaps (Annex B). New decisions D22 to D41 are recorded in `DECISIONS.md` (D35 to D39 were added after the owner's review: go-live gate, split budget with dry run, no free text in submissions, untrusted Server text, example profiles). D40 (late-filing guard) and D41 (exact-command approval, WR12) were added last, with the owner's accepted trade-offs in Annex C. Annex D of the draft is the full interface matrix.
- **Done:** v1.4 archived, canonical replaced, mirror re-copied, hashes checked.
- **Annex A progress:** `RULES.md` is amended (2026-12-03, aligned with v2.0; its last section lists what is still pending). `docs/proxy.md` is amended (v0.3, 2026-12-04: 42 routes, 39 GET and 3 POST; open O1 to O4). `docs/server/` (new `desk.md`, `registrar-hub.md`), `docs/workstation/` (new `operator-tools.md`), `multiuser.md`, `install-profiles.md` and the ticker plan are amended (2026-12-04, on branch `annex-a-docs`). **Next:** `Analysts`, `Operator`, `Registrar`, `InfraSetup` (code repos, separate sessions), then `rules/refresh.sh` for the snapshots. Until then **the snapshots in `rules/components/`, the component `CLAUDE.md` files, `docs/proxy.md`, `docs/server/` and `docs/workstation/` still describe v1.4 and conflict with v2.0 in places** (for example RULES D4, the Workstation Analyst, five tokens, the Proxy's four services). Per `design.md` section 0 rule 4, stop and report to the owner when work meets such a conflict; the blueprint wins.
- **Open:** D33 (Predictor placement, decide at build step 7) and D34 (confirm user submissions as build step 2, because objective #2 depends on them). The Validator's thresholds and the Desk's budget and quotas are the owner's and are not set by the draft.
- **Nothing was built or run.** The draft's own "not verified" list stands.

## What this repo is
The design record of **Finn** (FinnancialDaemon): a stock analysis and prediction system. Manual order execution only, swing horizon of three weeks or less, ETFs secondary, multi-user as a design constraint. The code lives in sibling repos under `~/FinnancialDaemon/`.

## Files
| File | Status |
| :--- | :--- |
| `design.md` | **Blueprint v2.0. Frozen.** Mirror of `/Users/<user>/FinnancialDaemon/design.md`. v1.4 is in `archive/design_v1.4.md`. |
| `RULES.md` | Index of the rules of the whole system (authority order, scope, privacy, components, secrets, agents, engineering). Snapshots of each repo's `CLAUDE.md` in `rules/components/`; refresh with `rules/refresh.sh`. |
| `docs/proxy.md` | Proxy (S6) interface v0.3 (v2.0): 42 routes (39 GET, 3 POST), route IDs DF/NF/SC/EH/DS/RG, refused list, P10 and P11 rules. |
| `docs/plan_ticker_requests_and_coverage.md` | Plan v0.1. **Not applied to the blueprint.** Ticker requests (Part A), coverage exposure (Part B), the blueprint revision it needs (Part C). |

## Rules for the blueprint
- `design.md` is edited only in a session the owner explicitly opens as a **blueprint revision**. Otherwise never edit, rename, move or regenerate it.
- Its own section 0 fixes the canonical location at `/Users/<user>/FinnancialDaemon/design.md` (kept chmod 444). The copy here is a snapshot placed by the owner's request on 2026-12-02. On a revision, update the canonical file first, then re-copy it here in the same commit.
- Check the two are identical:
  `shasum -a 256 design.md ../design.md` must print the same hash. Hash at v2.0: `7a9960f2bbb7767865be3934bcb2a965462b5149d62d714694adcbf3c185bfb6` (v1.4 was `a425d731...ba2d7`, now in `archive/design_v1.4.md`).
- If work conflicts with the blueprint, stop and report to the owner.

## Decisions closed (design.md section 15)
D1 containers on the Workstation yes, on the Server no. D3, D4 (an LLM on the Server is allowed: the Server Operator S11, owner's credential, outside every data path), D6 to D11 (D10: private events never reach the Server; D11: futures are read-only data).

## Design work added 2026-12-02 (agent-written, read-only analysis, nothing built)
| Path | Content |
| :--- | :--- |
| `docs/multiuser.md` | `finn user add\|list\|revoke\|rotate\|audit`: a user is a label on tokens named `<user>.<service>` (max user name 29 chars). No service change required. Options C1 to C5, open choices O1 to O9. |
| `docs/server/` | Detailed designs: `screener.md`, `proxy.md`, `server-operator.md`, `runbook-outline.md`, **`desk.md`, `registrar-hub.md` (new, v2.0)**, README with 47 gaps (`GAP-n`) and their v2.0 status. |
| `docs/workstation/` | `containers.md`, `local-eventhub.md`, `portfolios.md`, `agent-interface.md`, `components-status.md`, `clients-for-mode-r.md`, **`operator-tools.md` (new, v2.0)**, README with 26 gaps (`G-n`) and their v2.0 status. |
| `docs/install-profiles.md` | Install profiles `server`, `workstation`, `full`. Code is in InfraSetup branch `install-profiles` (head 6aa29ee, pushed 2026-12-03 as branch `install-profiles`, **not merged to `main`**). Decision taken: the narrow `--profile server` stays the default. |

All gap lists fed the blueprint revision, now adopted as v2.0 (see its Annex B for the status of every gap). Gaps that block a correct build: see the READMEs and the session summary.

## Decisions taken (2026-12-02)
See `DECISIONS.md`: D2, D12, A6, B6 and D13 to D21 were decided and are now absorbed in `design.md` v2.0 (the v1.5 label was never used). The list below is partly superseded; what remains open is at the end of `DECISIONS.md`.

## Open decisions (owner), older list
1. **D2** data licence for serving other users, including the futures source. The `yahoo` adapter's terms forbid automated access.
2. **D12** are futures allowed in theses and portfolios, or only data?
3. **Plan A6** ticker requests: approval policy (manual recommended), anonymous demand count acceptable, the four limits (requests per token per day, max pending, expiry days, min bars), backfill batching.
4. **Plan B6** coverage exposure: option 2 now (Proxy allows only the lists `universe`, `priority`, `benchmarks`) and option 3 later (`GET /screener/v1/coverage`); are those three names right; accept that everything in DataFeeder is public.
5. `docs/proxy.md` open items O1 (symbols outside the universe) and O2 (levels and lists exposure) are answered by the plan above.

## Proposed next steps
1. Owner answers the open decisions above.
2. ~~Open a blueprint revision (v1.5)~~ Done as v2.0 on 2026-12-03. The next step is Annex A of `design.md` (amend RULES.md and the component docs), then the build order of section 12.
3. Build order is design.md section 12 (9 steps). Not started: Screener (S5, port 8705), Proxy (S6), runbook (S10), Server Operator (S11), Workstation containers (`finn-workstation`, `finn-pg`), Local EventHub W6 (8714), second Waker stream from the Server hub (IF-W2), portfolio definitions (W9). Required work and unverified items: design.md 4.13 and 5.6.

## State of the code repos (checked 2026-12-01)
- DataFeeder, EventHub, NewsFeeder, Registrar, `agentic_trading`: clean, equal to `origin/main` (checked 2026-12-03).
- **InfraSetup**: branch `install-profiles` (install profiles server, workstation, full) is pushed; merge to `main` is the owner's call.
- **Analysts**: commit `d051b41` "Private events never reach the Server's hub", **merged to `main` and pushed on 2026-12-02 (`d259880`)**. It fixes the private-event leak (design WR3, D10): the toolkit's `eventhub` is now the private hub, instance `local`, port 8714; the Server hub ports 8704/8804 are refused by config and by every write path; `tests/test_private_events.py` guards it. Full suite: 2057 passed, 1 skipped.
- `Operator/` is a plain folder, not a git repo.

## Owner actions waiting
- Existing deployments: Analysts no longer reaches EventHub on 8704. Start a private instance (`eventhub --instance local --port 8714 start`) and create the token files with the commands `setup.sh` prints. InfraSetup and `findaemon` do not know this instance yet.

## Known gaps (not verified)
- A container reaching the host's loopback in Mode L.
- Existing clients (Analysts, Registrar, Predictor) accept only loopback URLs and must accept https with a path prefix for Server GETs before Mode R works.
- The `findaemon-*` units on a real Linux host.

## Working conventions
Reply in English. Short, decision-oriented answers with a recommendation; say what was not verified. Commit and push only when asked; branch first when on the default branch.

## 00000000008. 2026-12-26 — owner actions selected (W-08, W-16, W-18,
W-19, W-22; blockers B3/B5/B6)

Selected work-item groups for this session: W-08/W-22 (WP7 detached
run 4f10ad33 bundles, then Registrar-Hub ingest/relay/gate), W-16
(op-lh2 operator token review, expiry 2027-01-21), W-18 (D6
no_dry_run_figures: dry run with a submission-pool candidate, or seed
a queued row, to restore rc=0), W-19 (owner numbers from
DECISIONS.md:91 — gate stats/rules, Desk/Proxy/Screener limits,
Validator profile, portfolio rules, ETF plan keys, LLM host), and B3
(DataFeeder live read token). Gate 2 PROMPT 1 on a real Linux server
plus Ubuntu host install is held by context blockers.

Full checkbox list: docs/owner_actions_2026-12-26.md.

Verification example: step 5 of PROMPT 1 (report per-suite counts and
dry-run verdict to the owner, STOP at Gate 2) is the Operator Task 5
end-to-end verification.
