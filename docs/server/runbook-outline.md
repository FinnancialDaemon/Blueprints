# Runbook outline (S10): structure and contents of `HUB_RUNBOOK.md`

**Authority:** `design.md` v2.0 section 4.6 S10 (amended 2026-12-04, Annex A: Desk, Registrar-Hub, seven tokens, six services), 4.12, 4.13 item 7, 4.7, 9. The runbook is one markdown file at `InfraSetup/docs/HUB_RUNBOOK.md` ("to be written", S10), agent-agnostic, read by the owner or by S11. This document is the outline and the content rules; it is not the runbook. `InfraSetup/docs/AGENT_PLAYBOOK.md` (248 lines, exists) stays the companion for *setup*; `InfraSetup/docs/deploy_ubuntu.md` (283 lines, exists) holds details that the runbook points to instead of copying (sections 5 Tokens, 7 Backups, 10 Restore, 12 Troubleshooting).
**Status:** outline v0.1, 2026-12-02. Nothing is written.
**Marks:** **PROPOSAL** (choice beyond the blueprint), **[GAP-n]** (see `README.md`), **owner-only** (a step an agent must print for the owner and not run).
**Evidence convention:** `repo/path:line`, read-only checks of 2026-12-02 under `/Users/<user>/FinnancialDaemon/`.

---

## 1. Rules for writing it

1. **Agent-agnostic.** Plain commands, no host-specific features, no provider names. The same file serves a human and S11 (`server-operator.md` section 11 lists the skills that point into it).
2. **Every procedure has the same five parts:** *When* (the symptom or the occasion), *Check* (a read-only command and what success looks like), *Do* (exact commands), *Verify* (a command and what it must print), *Rollback* (the exact way back, or "none, ask the owner"). This is the stage format `AGENT_PLAYBOOK.md` already uses ("Do, Verify, GATE, Rollback", lines 20-26).
3. **Owner-only steps are marked** with the literal tag `[OWNER-ONLY]` and are never executed by S11: token create, rotate and revoke; changing a setting, profile, event kind, list, sink, source or provider; anything under `secrets/`; restore; the LLM credential; certificates and keys. S11 prints the exact command and stops (S11 section 9).
4. **No secret in the file, and no step that prints one.** Secrets are referred to by path. Commands that emit a secret (token create, rotate) redirect to a mode-600 file in the same command (`InfraSetup/docs/deploy_ubuntu.md:99-105` pattern).
5. **Each claim of "works" cites the command that proves it,** and anything not run on a real host is labelled `not verified` (the existing documents already do this: `InfraSetup/docs/linux_smoke.md`, `AGENT_PLAYBOOK.md`). The runbook is written so that S11 can quote a section number in its report.
6. **Mode is explicit.** Every command shows both forms where they differ: Mode L / macOS (`findaemon` runs component CLIs, no sudo, `~/.findaemon`) and Ubuntu/WSL (`sudo systemctl`, `/var/lib/findaemon`, `/opt/findaemon`, user `findaemon`). Paths: Ubuntu `CODE=/opt/findaemon`, `DATA=/var/lib/findaemon`, `SVC=findaemon` (`AGENT_PLAYBOOK.md:22-24`); macOS `$FINDAEMON_HOME` default `~/.findaemon` (design 4.10).
7. **Politics are not chosen in it.** Where a value is the owner's (backup directory, off-box command, cadence, thresholds) the text says "the owner's value" and names the command that stores it.
8. **A section per component, in `findaemon` start order** (S1 PostgreSQL, S4 EventHub, S2 DataFeeder, S3 NewsFeeder, S5 Screener, S6 Proxy: design 4.6 S8), then the cross-cutting procedures.

## 2. Table of contents (the structure of the file)

```
0.  How to use this runbook (the five-part format, tags, naming, the paths table)
1.  The system in one page (components, ports, profiles, data flow, what is NOT here)
2.  Day-to-day: the daily checklist (5 commands) and what each result means
3.  Components (one section each, same sub-structure, section 3)
      3.1 PostgreSQL (S1)      3.2 EventHub (S4)      3.3 DataFeeder (S2)
      3.4 NewsFeeder (S3)      3.5 Screener (S5)      3.6 Proxy (S6)
      3.5b Registrar-Hub (S13)   3.5c Desk (S12)   (sections added in v2.0)
      3.7 Scheduler (S7: cron / systemd timers)   3.8 Backup (S9)   3.9 Server Operator (S11)
4.  Start, stop, restart (order, blast radius, verification)
5.  Backup and restore (nightly job, verify, restore a night, rehearsal)
6.  Tokens (issue, rotate, revoke, expiry watch; the seven tokens of a user)
7.  Onboarding and offboarding a user (`finn user`)
8.  Remote mode: Proxy, certificates, private network
9.  Incidents (the case list, section 7 below)
10. Upgrades and migrations
11. Not verified yet (the open list, mirrors design 4.13) and known sharp edges
A.  Command reference (every command used above, one line each, read-only vs mutating)
B.  Agent skills index (maps S11 skills to sections)
```

## 3. Per-component sub-structure and content

Each of 3.1 to 3.9 has the same seven headings. The content to write, from facts already verified:

| Heading | Content rule |
| :--- | :--- |
| **Role and ports** | one line from design 4.2; port and instance rule (default +100 for instance `live`) |
| **Check** | `findaemon status <svc>`; `curl -s http://127.0.0.1:<port>/v1/health`; the component's `status`; what `ready` / not-`ready` means |
| **Logs** | Ubuntu: `journalctl -u findaemon-<svc> -n 200 --no-pager`; macOS and any non-systemd run: `$FINDAEMON_HOME/<svc>/instances/<name>/logs/<svc>.log` (design 4.12). Request logging is off in every service, so there is no request log to look for |
| **Common failures and fix** | a table, each row: symptom, cause, fix, owner-only flag |
| **Restart** | exact command, what stops, who notices, how long |
| **Restore** | the component's data files or database, pointer to section 5 |
| **Owner-only steps** | the commands an agent prints but does not run |

Seed content per component (the "common failures" rows to carry into the runbook; all from existing docs or code):

**3.1 PostgreSQL (S1).** Five databases `datafeeder`, `newsfeeder`, `screener`, `registrar_hub` and `desk` (v2.0); roles per component, read-only `backup` role (4.6 S1). macOS is **on demand**: `findaemon pg start|stop|status` (`InfraSetup/bin/findaemon:11`), "never at boot, never started by a job" (so a cron job meeting a stopped PostgreSQL exits 3 and the owner starts it). Failures: `pg_isready` fails; role password forgotten (remove the DSN file, re-run `setup.sh`, `InfraSetup/docs/deploy_ubuntu.md` section 12 row "role password forgotten"); DSN file wrong owner or mode. Ubuntu: `sudo -u postgres pg_lsclusters`.

**3.2 EventHub (S4), 8704.** Facts to document: kinds registry changed only at its CLI (`eventhub kinds add|set|disable|enable|list`); register the four Screener kinds and `ticker_status` (A6, decided) from `screener.md` section 8, and `thesis_published` and `thesis_updated` (source `registrar`, design 4.9); stream cap 32 (`EventHub/src/eventhub/api.py:45`); heartbeat 15 s (line 43); **failed-token lockout is per client address** (`api.py:266-270`) so Remote-mode users share one address (Proxy): the runbook's incident "everybody got 429 too_many_failures from the hub" (section 7, case I-11); **`eventhub prune` is documented but not built** (`EventHub/docs/eventhub.md:265, 307`), so the "event retention" job of 4.8 cannot run today and the runbook says so in section 11 **[GAP-39]**; events are append-only by trigger (`store.py:54`); `events.db` and `eventhub-auth.db` are backed up by the SQLite online API (`InfraSetup/deploy/backup.sh`).

**3.3 DataFeeder (S2), 8703.** Lists the Server owner must hold: `universe`, `priority`, `benchmarks` (4.6 S2); `datafeeder lists show|add|remove` (`DataFeeder/src/datafeeder/cli.py:1351-1366`); the event sink (`datafeeder sink set|status|test|off`, outbox cap 10,000, `dropped_full` shown by `status`, `DataFeeder/src/datafeeder/sink.py:46`, `cli.py:1444-1450`); `collect backfill` needs the writer lock so the daemon is stopped around it (`deploy_ubuntu.md:278`); token max 90 days; the 120-requests-per-minute per-token limit that the Screener's jobs and every Workstation share a budget of (`DataFeeder/docs/datafeeder_api.md:339`); provider and quote cadence are the owner's. Failures: 429 `rate_limited` means wait (S11 must not rotate a token for it, `agents/operator.md` "Lockout 429"); 401 expired; `409 front_unresolved` for futures until `futures roll-days set`; provider outage shows in `GET /v1/health` `failing`.

**3.4 NewsFeeder (S3), 8701.** Standard profile only. Source health via `newsfeeder` CLI (the `GET /v1/sources` route is not exposed through the Proxy under coverage mode `curated`, `proxy.md` section 5.4). **Token scope is `read:untrusted`** for every route (`NewsFeeder/src/newsfeeder/api.py:38`; `newsfeeder/auth.py:7,24`), not `read` as design 4.7 says **[GAP-22]**. Its text is untrusted (RULES D5).

**3.5 Screener (S5), 8705.** The end-of-day chain: bars arrive, `screener run` waits (exit 3) until completeness, publishes `eod_closed`, screens, `screener grade` and `screener drop` follow; where to look when it does not (`screener runs list`, `GET /v1/health` `waiting_for`, `screener outbox status`, `screener doctor`); profile politics (`screener profile show|list|use`), owner-only; outbox backlog when EventHub is down; the exit codes of `screener.md` section 7.1 so a failed timer unit is read correctly; a day marked `missed` and how to screen it later (`screener run --as-of D`, owner-only decision).

**3.5b Registrar-Hub (S13), 8707.** *(new in v2.0; detail in `registrar-hub.md`)* `registrar --instance hub`, db `registrar_hub`, `plane=hub`. Facts to document: start order after the Screener; the ingest job and the receipts directory; the **late-filing guard setting** (`max_filing_lag_sessions`, unset ⇒ ingest refuses and says why); the gate settings (unset ⇒ `closed: unset`); how to read `GET /v1/gate` and `/v1/stats`; **append-only: nothing is ever edited or deleted, a correction is a new row**; the Hub never opens the Desk's database. Failures: bundles pile up in `desk/outbox/` without receipts (ingest not running or refusing); `rejected:<reason>` receipts (late filing, envelope, schema); outbox relay behind (EventHub down loses nothing); tracking `complete=false` (DataFeeder gap). Owner-only: every setting, every token.

**3.5c Desk (S12), 8706.** *(new in v2.0; detail in `desk.md`)* Two processes: intake `desk serve` (service user) and the run job `desk run` (OS user `findaemon-desk`). Facts to document: **the run job is started by the Scheduler, never by a request; `--dry-run` only by the owner; no real run before a dry run exists**; reading a **run record** (`desk runs show`: `stop_reason` of `no_profile`, `missing_setting:<name>`, `no_dry_run`, `cap:system:<provider>`, `cap:submission:<provider>`, `per_run_cap`); the two budget pools never borrow; submissions pending after a cap stop stay `pending`; the credential's place (mode 600 in `findaemon-desk`'s home, never in a backup or log) and that rotating it is an owner action. **S11 may read and report; it never runs `desk run`, never touches budget, quota or profile, never reads the credential.** Failures: intake health fine but nothing analysed (no scheduled run, a missing setting, a cap); same-vendor refusal; unmetered host refused; a tampered bundle rejected by the Hub.

**3.6 Proxy (S6).** Remote mode only. Check: `finnproxy status` (counters), `findaemon check` row (verified TLS request through the listener to the two public health routes), certificate expiry days. Failures: 502 `upstream_unavailable` for one prefix means that daemon is down (check it, not the proxy); 429 `rate_limited` from the proxy; a Workstation reporting certificate errors means expiry or the private CA not installed; `SIGHUP` reload after a certificate renewal (`finnproxy reload`). Never an access log to read (P8): diagnosis uses the counters and the upstreams' own logs.

**3.7 Scheduler (S7).** The jobs of design 4.8 and their units: existing `findaemon-backup.timer`, `findaemon-tokencheck.timer`, `findaemon-scan.timer` (the old Analysts daily scan: **retired in v2.0**; the Desk's run is the replacement, **[GAP-40]**) in `InfraSetup/deploy/systemd/`; to add `findaemon-desk-run.timer` (calendar is the owner's; a run refuses without a dry run), `findaemon-registrar-hub-ingest.timer` and `findaemon-registrar-hub-track.timer` (after `eod_closed`), `findaemon-screener-run.timer` (retry window until `eod_closed`), `findaemon-screener-grade.timer`, `findaemon-screener-drop.timer`, `findaemon-eventhub-prune.timer` (when prune exists). Cadence is the owner's (`--scan-calendar` pattern: "no default", `findaemon-scan.timer`). macOS: cron does not run while the Mac sleeps and does not catch up, so every job is idempotent and the next run recovers (design 4.1).

**3.8 Backup (S9).** Nightly dump of the five databases (`registrar_hub` and `desk` added in v2.0; `desk` holds submissions with token names and symbols, so its dump is as sensitive as the tokens' own) plus `events.db` and the auth databases; `restore.sh`, `verify.sh`; **secrets are not in a backup on purpose** (`deploy_ubuntu.md:155`), so a restore on a new machine is followed by re-issuing tokens; off-box command output is logged but the command is not (`deploy_ubuntu.md:157-160`); the backup role is read-only. The **Workstation** Registrar's dump and filings (`backup.sh:4-7`) are Workstation data and never belong on the Server; the script's Registrar-first behaviour is inherited from the earlier single-box design **[GAP-41, closed in v2.0 by the amendment of `backup.sh`: dump the Hub's `registrar_hub` and the Desk's `desk` instead; the Desk's LLM credential is never in a backup]**.

**3.9 Server Operator (S11).** How to start a session (`server-operator start --mode operate|setup`), read the report, read the action log (`server-operator log`), verify the chain (`log verify`), rotate its credential (owner), set the budget, what to do when it refuses to start (`doctor`).

## 4. Start, stop, restart (section 4 of the file)

- **Start order** (S8, v2.0): PostgreSQL, EventHub, DataFeeder, NewsFeeder, Screener, Registrar-Hub, Desk, then (Remote mode) Proxy; **stop** is the reverse and verifies each process is gone (design 4.6 S8). `findaemon` today knows `events data news waker` (`InfraSetup/bin/findaemon:101`) and has no Screener or Proxy; the runbook documents both the present commands and the required end state (4.13 item 4) and labels the Screener/Proxy lines `after findaemon is extended`.
- **Whole host:** `findaemon start` / `stop` on macOS; `sudo systemctl start|stop findaemon.target` on Ubuntu (`findaemon.target`, `InfraSetup/deploy/systemd/findaemon.target`).
- **Blast-radius table** (what each stop breaks): EventHub stop: feeders queue in their outboxes (cap 10,000, nothing lost below the cap), the Screener queues in its own, Workstations lose their stream and reconnect with `Last-Event-ID`; DataFeeder stop: the Screener's jobs record incomplete runs and publish nothing, Workstations lose prices; Screener stop: no new ideas or drops, others unaffected (R7); Proxy stop: all Workstations disconnected, Server unaffected; PostgreSQL stop (macOS on demand): DataFeeder, NewsFeeder and Screener stop serving.
- **Verification after any start/stop/restart:** `findaemon status`, `findaemon check`, the six health routes, `screener doctor`; for Remote mode, a request through the Proxy.
- Mac sleep: collection resumes on wake; jobs re-run; EventHub cursors give a gapless catch-up (design 4.11).

## 5. Backup and restore (section 5 of the file)

Points to carry: the nightly timer (`findaemon-backup.timer`), the manifest check (`cd DIR/<stamp> && sha256sum -c MANIFEST.sha256`, `deploy_ubuntu.md:161`), **restore always into a scratch location first, never DROP before the dump is verified** (`deploy_ubuntu.md` section 10), the SQLite restore script and its guarantees (stops the owner service first, moves the old file aside, never deletes, `InfraSetup/deploy/restore.sh:2-11`), the PostgreSQL restore steps **"not exercised by the tests"** (`deploy_ubuntu.md` section 10), the order to restore after a loss (PostgreSQL roles via `setup.sh`, DSN files, databases, `events.db`, auth databases or new tokens), **the Screener's tables are append-only** so a restore of `screener` loses ideas and grades made since the dump and they cannot be recomputed identically (a rerun of `screener run` creates ideas under the same deterministic ids, but `bars_as_of` and later data revisions differ); EventHub cursors restored from the backup may be behind Workstations' acknowledged positions, which is safe (a cursor moves forward only, and re-delivery is deduplicated by event id, R3). A **rehearsal procedure** on a spare machine at least once (`deploy_ubuntu.md:211`), recorded with its date.

## 6. Tokens (section 6 of the file)

| Topic | Content |
| :--- | :--- |
| Who creates | the owner at each service's local CLI only; no network route; S11 may not (R6, `server-operator.md` section 5 for the Setup nuance) |
| Per user | **seven** tokens (design 4.7): `<user>.datafeeder` `df_` (`read`), `<user>.newsfeeder` `nf_` (`read:untrusted`), `<user>.screener` `sc_` (`read`, `request`), `<user>.registrar` `rg_` (`read`), `<user>.desk` `ds_` (`submit`), `<user>.eventhub-waker` and `<user>.eventhub-alerts` `eh_` (`read,ack`; two, because EventHub's cursor is the token name, D18) |
| Names | `NAME_RE = ^[a-z0-9][a-z0-9_.-]{0,39}$` (`EventHub/src/eventhub/auth.py:33`); the user's name is the prefix of the token name in all six services (`<user>.<service>`; max user name 29 characters); **EventHub's cursor is the token name** (design 4.7), so renaming a token starts a new cursor |
| Lifetime | default 30 days, maximum 90 (`auth.py:31`); a stale token silently stops a consumer (`deploy_ubuntu.md:79`) |
| Rotate | `<svc> tokens rotate NAME --grace 1d`: same id, scopes, source; **expiry restarts from now with the same lifetime** (verified for EventHub, `auth.py:299-318`; the feeders' code copies it, `DataFeeder/src/datafeeder/auth.py:291`); the new secret goes to stdout so the command redirects it into a mode-600 file; **grace is at most 1 day** (`auth.py:32`), which for a remote user means the new token must be installed within a day of each rotation **[GAP-42]**. Rotate in place: renaming creates a new EventHub cursor |
| Expiry watch | the token-check timer fails a unit when any token expires within the owner's window (`InfraSetup/deploy/tokencheck.sh:1-6`); the owner decides the window; the runbook adds the list of **user tokens** with expiry dates (from each service's `tokens list`, owner-only) so the owner schedules rotations at about 60 days |
| Revoke | `<svc> tokens revoke NAME` in all six services (`registrar --instance hub tokens …` and `desk tokens …` included); the user's Workstation then gets 401 and stops; their EventHub cursor row remains (harmless) |
| Publish tokens | exist only for DataFeeder, NewsFeeder and Screener (source-bound), never given to a Workstation or S11 (design 4.7) |
| A 429 is not a reason to rotate | wait a minute; read `rate_limited` vs `too_many_failures` (`DataFeeder/docs/datafeeder_api.md:333-334`) |

## 7. Onboarding a user with `finn user` (section 7 of the file)

There is no `docs/multiuser.md` in the Blueprints repo and no `finn user` command anywhere in the repos (checked 2026-12-02; the blueprint names only "the onboarding script", 4.13 item 9, and section 9 "Onboarding") **[GAP-43]**. The runbook therefore documents the *intended* command and what it must do; the commands underneath are real today.

**PROPOSAL, shape of `finn user` (in `InfraSetup/bin/finn`, owner-run, never by S11):**

| Command | Does |
| :--- | :--- |
| `finn user add NAME [--ttl 60d] [--request] [--out DIR]` | validates `NAME` against the token-name rule; creates the seven tokens, each by the component's own CLI with `--file` into a **mode-700 staging directory** (never stdout, never argv, never the environment): `datafeeder tokens create NAME --ttl .. --file`, `newsfeeder tokens create NAME --scopes read:untrusted ...`, `eventhub tokens create NAME --scopes read,ack ...`, `screener tokens create NAME --scopes read,request ...`, `registrar --instance hub tokens create NAME.registrar ...`, `desk tokens create NAME.desk --scopes submit ...` (**refused by the admission check if the submission pool cannot carry one more token**, `desk.md` section 5); EventHub twice (`NAME.eventhub-waker`, `NAME.eventhub-alerts`); `--ttl` is required (D19); stops on the first failure and revokes what it created; writes the **Workstation configuration block** (below) next to them; prints only the staging path, the expiry dates and the checklist |
| `finn user list` | per user: names, scopes, expiry per service, last use (from each service's `tokens list`; no secret) |
| `finn user rotate NAME` | `tokens rotate NAME --grace 1d` in all seven tokens, new staging bundle, reminder that the user has one day |
| `finn user revoke NAME` | revokes all seven; idempotent |
| `finn user show NAME` | the configuration block **without** secrets (base URLs, expiry) for support |

**The Workstation configuration block** (what the owner hands over, over a channel the owner trusts; the file is deleted after delivery):
```
server_name      = hub.example                       # Mode R; Mode L: 127.0.0.1
datafeeder_url   = https://hub.example/datafeeder/v1  # Mode L: http://127.0.0.1:8703/v1
newsfeeder_url   = https://hub.example/newsfeeder/v1
screener_url     = https://hub.example/screener/v1
eventhub_url     = https://hub.example/eventhub/v1
ca_certificate   = <PEM of the owner's private CA, or "system store">
token_files      = datafeeder.token, newsfeeder.token, eventhub.token, screener.token   # each mode 600 on the Workstation
token_expiry     = <dates>
```
The block contains base URLs and token **file** names; the token files are separate files. Mode L onboarding (the owner's own Workstation on the same Mac) uses the same commands with loopback URLs ("the owner's own Workstation tokens are created like any other user's", design 4.11).

**Steps the runbook lists, in order:** (1) confirm D2 is resolved before any second user (design 12 step 8; **PENDING D2**: until the data licence is checked, no second user is onboarded); (2) confirm Remote mode is up (section 8 of the file, `finnproxy status`); (3) run `finn user add`; (4) deliver the bundle and the CA certificate; (5) the user installs the Workstation package and enters them (design 9); (6) **verify from the Server side only what the Server can see**: the four tokens exist with the right scopes and expiry (the Server never records which tickers a user reads, 4.7), and the user's Workstation `status` command (IF-W17) shows all four sources reachable; (7) put the expiry into the owner's rotation calendar; (8) **offboarding:** `finn user revoke`, remove the bundle, note the date. Known tension to state in the runbook: the Waker and Local Alerts both consume the Server stream, and with one `eh_` token per user they would share one cursor **[GAP-30]**; until the owner decides (two tokens per user, or one consumer), `finn user add` has no right answer for EventHub.

## 8. Remote mode (section 8 of the file)

Proxy configuration file (`proxy.md` section 3, owner values only), the private network the owner chose (WireGuard, a tailnet or a LAN; **the proxy cannot verify that a private address is not reachable from the internet**), certificate issue with the owner's private CA (`openssl` steps, leaf lifetime, SAN list), distribution of the root to Workstations, renewal and `finnproxy reload`, the allow-list test before every release (`scripts/check_allowlist.sh`), the `coverage.mode` decision (PENDING B6, the proxy refuses to start until set), and the WSL2 networking caveat (**not verified**, design 4.13). Firewall: only the proxy port is open on the private interface; every daemon stays on loopback (R5).

## 9. Incident cases (the list the runbook must cover)

Each case gets the five-part format. Symptom first, so S11 and a human can search by what they see.

| # | Symptom | First checks | Likely cause and fix (owner-only marked) |
| :--- | :--- | :--- | :--- |
| I-1 | a `findaemon-*` unit is failed or restarting | `systemctl status`, `journalctl -u ... -n 100`, `findaemon status` | start-limit hit: fix cause then `systemctl reset-failed` (tier B); `203/EXEC` missing venv: run the project's `install.sh`; `226/NAMESPACE` missing `ReadWritePaths` directory; permission denied on a secrets file: owner and mode (`deploy_ubuntu.md` section 12) |
| I-2 | health is not `ready` | `curl /v1/health`, `pg_isready` | PostgreSQL down (macOS: `findaemon pg start`); the daemon exits 1 on a held writer lock or a taken port |
| I-3 | no `eod_closed` today | `GET /screener/v1/health` `waiting_for`, `screener runs list`, `datafeeder` bars for the benchmark, `findaemon check` | the bar for D is not yet stored or completeness below the threshold: wait or investigate the provider; the day is later `missed` and screened by hand (owner-only) |
| I-4 | `eod_closed` but no ideas | `screener runs list --kind screen`, `skipped_count`, active profile | run incomplete (DataFeeder or earnings calendar truncated); no active profile (exit 4); filters too strict: owner's profile, not an incident |
| I-5 | ideas present, Workstations did not hear | `screener outbox status`, EventHub health, EventHub `/v1/events?kind=idea_published` | EventHub down or kind not registered (422 bisect shows in `outbox status`): register the kind (owner-only), outbox drains by itself |
| I-6 | grades missing | `screener runs list --kind grade`, the horizon rule | end bar missing (`end_bar_missing`/`ungradable`); `base_mismatch` after a split not recorded in `/v1/adjustments`: investigate DataFeeder |
| I-7 | no `price_drop` during a fall | `screener runs list --kind drop`, quote age, `priority` list | quotes stale (provider delay, DataFeeder interval); outside the window; not on `priority`; latency limits are by design (design section 10) |
| I-8 | DataFeeder collection stopped | `datafeeder status`, `/v1/health` `failing`, provider health | provider key or allowed-domain problem (owner-only settings); sink outbox growing: `datafeeder sink status` |
| I-9 | a token stopped working | which service answered 401 `unauthenticated` ("token expired" vs "invalid token") | expiry: rotate in place with a grace (owner-only); never create a new name for a consumer with a cursor |
| I-10 | 429 `rate_limited` | which service, who | per-token 120/min exceeded: wait; a chatty client; do **not** rotate |
| I-11 | every user gets 429 `too_many_failures` from EventHub | EventHub audit failures, Proxy counters | one source address produced failed attempts; the Proxy's auth-failure limit should stop it (`proxy.md` section 8); until EventHub keys on (address, token) it is a shared lockout **[GAP-28]**; wait one minute, find the source (owner-only audit) |
| I-12 | Workstation cannot connect, certificate error | `finnproxy status` certificate days, `findaemon check` | expired certificate or the private CA not installed on the Workstation: renew, `finnproxy reload` (owner-only) |
| I-13 | Workstation stream keeps dropping | `proxy` counters, EventHub stream count | stream cap (32 total) reached: too many consumers (`proxy.md` section 7); dead-client slots released by the Proxy's write timeout |
| I-14 | disk full | `df -h`, log and backup directories | backups never deleted automatically: prune by hand after review; `quotes-retention`, `eventhub prune` (not built) |
| I-15 | backup failed | `journalctl -u findaemon-backup`, `.partial` folder | the `.partial` snapshot is kept for inspection; nothing was deleted; fix cause and rerun |
| I-16 | restore needed | which data, which night | section 5 of the file; rehearse first; never DROP before verifying (owner-only) |
| I-17 | Mac was asleep, jobs missed | `screener runs list`, `findaemon status` | nothing to fix: jobs are idempotent; the screen targets the latest benchmark day; older days are `missed` |
| I-18 | split suspected | `GET /datafeeder/v1/adjustments` | provider rewrote history; ideas keep their frozen reference price; grades use the rebased series only when explained (`screener.md` section 7.3) |
| I-19 | PostgreSQL role password forgotten | | remove the DSN file and re-run `setup.sh` (owner-only) (`deploy_ubuntu.md` section 12) |
| I-20 | Server Operator refuses to start or ended early | `server-operator doctor`, last `session_end` | missing prerequisite, budget hit, provider rejected the credential (owner replaces it) |
| I-21 | suspected key or token leak | | revoke the affected token(s) everywhere (owner-only), rotate the LLM credential, review the action log chain, review the token audit (`<svc> tokens audit --failed`) |
| I-22 | Desk intake healthy but nothing is analysed | `desk runs list` (last `stop_reason`), `findaemon status`, scheduler unit | no scheduled run; `no_dry_run` (the owner runs `desk run --dry-run`); `missing_setting:<name>` or `no_profile` (owner sets it); `cap:<pool>:<provider>` (owner raises or waits: unused cap does not carry over). **S11 reports; it never runs or sets any of these** |
| I-23 | a user says their submission is stuck `queued` or `analyzing` | the run record, `desk submissions show` (token name, symbol, state only) | run stopped at a cap (candidates stay `pending`), run abandoned mid-candidate (stays `pending`, re-picked next run), or the quota; never edit the row (owner-only) |
| I-24 | submission answers `not_covered` | `GET /screener/v1/ticker-requests?symbols=` for that symbol | the symbol is outside `universe`; the user asks for coverage (IF-B7); the owner approves with the CLI sequence of design 4.6 S5 |
| I-25 | Desk refuses to run: same vendor, unmetered host | `desk settings show`, the run record | Analyst and Counsel must be different vendors (F2); a host that cannot report usage needs the owner's recorded `unmetered_ok` (owner-only) |
| I-26 | bundles pile up in `desk/outbox/` | receipts directory, `registrar-hub ingest` journal | ingest not running, `max_filing_lag_sessions` unset, or a `rejected:*` receipt; bundles are never rewritten; owner fixes the setting and ingest re-offers them |
| I-27 | a thesis was `rejected:late_filing` | the receipt, `bars_as_of` vs `received_at` | the Desk was too slow or the clock/data lagged; the rejection is recorded append-only and the candidate is never silently re-filed; fix the cause (D40) |
| I-28 | `GET /registrar/v1/gate` says `closed: unset` | the report's missing criterion | the owner has not set a gate criterion (D35); Workstations label theses `paper only` (WR11) until set and met; nothing to repair |
| I-29 | Registrar-Hub tracking `complete=false` | `registrar-hub track` journal, DataFeeder bars for the symbols | DataFeeder gap; open theses stay open and nothing is appended for unread sessions; re-run after the bars arrive |
| I-30 | suspected leak of the Desk's LLM credential | file mode, backups, logs | revoke at the provider, rotate the file in `findaemon-desk`'s home (owner-only), review the Desk's run records and S11's action log (E4) |

## 10. Upgrades (section 10 of the file)

`git pull --ff-only` and `install.sh` per project, restart the unit, `./setup.sh --verify` (`deploy_ubuntu.md` section 11); take a backup first for a schema-changing update; read the project's changelog; the Screener's schema migrations are forward-only and run at start with a version table; an upgrade of the Proxy re-runs the allow-list equality test against the Blueprints copy.

## 11. "Not verified yet" (mirror, kept honest)

Copy design 4.13's list and add what the checks above found: every client accepting a base URL with a path prefix; the `findaemon-*` units and the server path on a real Linux host; WSL2 networking for Remote mode; the feeders' event sink end to end into EventHub on real data; `eventhub prune` (documented, **not built**, **[GAP-39]**); the sudo whitelist derived from `findaemon --dry-run check`; the host adapters' usage reporting for the Server Operator budget; the PostgreSQL restore procedure; whether `chattr +a` is available for the action log.

## 12. Build order of the runbook itself

1. Skeleton and sections 0, 1, 2, 4 from existing facts. 2. Sections 3.1-3.4 (existing components) by merging `deploy_ubuntu.md` troubleshooting and token tables. 3. Section 6 and 7 once `screener tokens` and the onboarding command exist. 4. Sections 3.5, 3.6, 8 when S5 and S6 exist. 5. The incident table is validated by *causing* each incident on a scratch instance where safe (kill a daemon, expire a token, stop PostgreSQL) and recording the exact output, because S11 will quote it. 6. A review pass that every `[OWNER-ONLY]` tag matches `server-operator.md` section 9.
