# Workstation components W1-W12: spec check against the real repos

**Authority:** design.md 5.2, 5.3, 5.4, 5.5, 5.6. Method: read-only reading of `Analysts/`, `Registrar/`, `EventHub/`, `Operator/`, `InfraSetup/` on 2026-12-02; nothing was run (no test suite, no daemon, no container). `file:line` cites are under `/Users/<user>/FinnancialDaemon/`. State words: **built** (code and tests exist and match the blueprint), **partial** (exists but differs from or lacks part of the blueprint), **not built**. "Tests first" lists what to write before the work, following RULES G2.

Summary

| ID | Component | Blueprint says | Found | Biggest gap |
| :--- | :--- | :--- | :--- | :--- |
| W1 | Operator Kit | exists (Claude Code only) | **partial** (as stated) | no generator, no adapters, no `status`, workspace is not versioned, shims needed |
| W2 | Analyst | exists | **built** for user ideas, **partial** for shared ideas | no Screener tools, no `shared_idea` template, no portfolio fit |
| W3 | Counsel | exists | **built** | none for this scope beyond identity stamping noted by the repo |
| W4 | Toolkit | exists | **partial** | clients loopback-only, no Server tools, three commands that cannot run in a container |
| W5 | Waker | exists (config points at Server) | **partial** | one hub only; cannot ack the Server hub; person-request spoof across hubs |
| W6 | Local EventHub | exists as software | **partial** | instance not provisioned; kinds, tokens, publishers missing |
| W7 | Registrar | exists | **partial** | no hub publisher, no JSON reads, no lock file, interactive role script |
| W8 | Predictor | exists (baselines) | **partial** | IF-W16 does not exist; pit client host rule hole |
| W9 | Portfolio Ledger | partial | **partial** (less than stated) | held/pending reads missing, money owner split, no portfolio concept |
| W10 | Local Alerts | new | **not built** | everything |
| W11 | Scheduler | new | **not built** | everything; host scripts exist to port |
| W12 | Registrar Database | software exists | **partial** | five-role init is interactive; packaging absent |

---

## W1 Operator Kit

**State: partial.** Evidence: `Operator/CLAUDE.md` (role and rules), `Operator/.claude/settings.json` (allow/ask/deny lists, `ANALYSTS_WAKE_PROFILE=operator`), `Operator/.mcp.json` (absolute venv path), `Analysts/deploy/render_operator.sh` + `deploy/operator_workspace/`, `Analysts/skills/operator/SKILL.md`, canonical settings `Analysts/agents/operator-settings.json` (a test compares the copy, `Operator/README.md`). Claude Code only. `Operator/` is a plain folder, not a git repository (`Operator/README.md` first line; `CONTINUE_HERE.md`).

**Gaps against design 5.3 W1 and 5.4:**
1. IF-W11 neutral instructions plus per-host adapters: `CLAUDE.md` is Claude-specific in places (it names Claude Code `ask`, `.claude/settings.json`); the OpenCode agent files exist only for Analyst and Counsel (`Analysts/agents/analyst.md`, `counsel.md`), not Operator. No generator (`agent-interface.md` section 7).
2. IF-W17 `status` command: not built (no `status` group in `Analysts/src/analysts/cli.py:42-49` or Registrar's parser `cli.py:36-79`; `waker status` exists for the waker only, `cli.py:10`).
3. Instructions that cannot hold in a container: `analysts ticker lookup` and `earnings refresh` (`Operator/CLAUDE.md` Flow B and "Refreshing the earnings picks"): `agent-interface.md` section 8.
4. The workspace is generated into `~/FinnancialDaemon/Operator/` outside any repo; in the container design it must be generated into volume `workspace` (IF-W11) and the permission file must be generated from `PROFILE_GROUPS` (today three hand-kept copies).
5. Registrar commands in the Operator's allow-list are text rules that assume `registrar` on PATH (`Operator/README.md`); under Placement A the shim provides it.
6. `registrar order report` is `ask`-gated by the host only (`Operator/.claude/settings.json`); no code gate (`PROFILE_GROUPS` has no `registrar`).

**Tests first:** A5 and A6 of `agent-interface.md` (generated host files equal checked-in; code gate for `registrar`); `status` output schema test (one line per W-component: state, last start, restarts, last error; no secrets); a test that the Operator profile cannot run `ticker lookup` in container mode (A8).

## W2 Analyst

**State: built for the user-idea path (WF1) and radar candidates; partial for shared ideas (WF2).** Evidence: `Analysts/agents/analyst.md`, `skills/analyst/SKILL.md`, `skills/thesis/SKILL.md`, wake templates `user_idea`, `analysis_request`, `idea_search`, `event_digest` (`Analysts/src/analysts/waker_store.py:26`), launchers (`deploy/launchers/analyst_launcher.sh`).

**Gaps:**
1. No template and no rule for `idea_published` (the Server's shared idea); templates are fixed in `waker_store.py:26` (`TEMPLATES`) and the prompt builder (`waker.py:265-283`).
2. No MCP tool reads the Screener (`mcp_server.py:56-88`, `contract.py:19-48` list only DataFeeder, NewsFeeder, EventHub).
3. "Evaluating the Server's ideas against the user's portfolios" (design 5.3 W2) has nothing to evaluate against (W9) and collides with the money-blind rule (`portfolios.md` section 6).
4. `analysts study event-return` and `levels` read bars through the loopback-only client (`clients-for-mode-r.md`, C2).
5. Earnings filter and sector radar still live in the Toolkit; design 5.6 item 8 removes them once the Screener has them (not yet).
6. Ideas on uncovered tickers: the Analyst discards with a reason; the interim path is `analysts ticker lookup` (writes to the Server's DataFeeder: cannot stay).

**Tests first:** `shared_idea` template prompt contains only whitelisted ids (extend `Analysts/tests/test_waker_review.py` pattern); the Analyst profile cannot run `portfolio define`; a golden test that a shared idea thesis carries `trigger {kind: idea, ref: <idea_id>}` and is linked by `trigger_forms` (`waker.py:81-89`).

## W3 Counsel

**State: built.** Evidence: `Analysts/agents/counsel.md`, `deploy/launchers/counsel_launcher.sh`, `counsel_run.py`, the Counsel runner and rounds in `Analysts/src/analysts/waker.py` (`CLAUDE.md` Counsel runner paragraph), `counsel record` bound to version and hash, vendor and model declared and recorded.

**Gaps:** (1) Counsel's prompt version is not stamped on verdicts (`Analysts/docs/analyst.md` line 145, known limit); (2) Counsel profile has no `registrar` group (it needs `portfolio fit` money-blind only); (3) the veto and "different vendor" are declared, not verified by code (known limit). Nothing blocks this scope.

**Tests first:** profile gate test for `registrar portfolio fit` under Counsel (money-blind output); existing `tests/test_counsel_runner.py` stays green after the multi-hub Waker change (Counsel rounds do not use hub events).

## W4 Analysts Toolkit

**State: partial.** Built: thesis format and lifecycle (`thesis.py`), append-only store with filing outbox and receipts (`store.py`), CLI groups per role (`cli.py`), MCP read server (`mcp_server.py`, 23 tools in `TOOLS` plus 5 local and `get_levels`), card renderer (`card.py`), desk (`desk.py`), ideas (`idea.py`, now private-hub only), `analysts.db` in `ANALYSTS_HOME`. Tests: `Analysts/tests/` has ~70 files (names only counted; **not run** here).

**Gaps:**
1. Every HTTP client is loopback-only and drops path prefixes (`clients-for-mode-r.md` C1-C7).
2. No tools or contract rows for the Screener or the Server hub; `contract.ROUTES` lists only the three feeders/hub (`contract.py:19-48`).
3. `ticker lookup`, `earnings refresh`, `radar earnings` use host processes (`feeders.py`, `ticker.py:88-125`, `earnings_refresh.py:54, 99, 301`): not valid in a container (`agent-interface.md` section 8).
4. `registrar_list_orders` MCP tool is a stub returning `available: false` (`mcp_server.py:413-427`); with W9 it should call `registrar portfolio positions` (money-blind projection) or be removed.
5. The settings that are the person's money (`capital:*`, `store.py:195-211`) duplicate W9 (`portfolios.md` section 2).
6. IF-W19: W4 publishes `message` events to the private hub (built); nothing else from W4 publishes.
7. Daily scan request (W11 input): `waker scan` / `scan_queue` exist (`waker_store.py:19`, `waker.py:224-230`); the trigger is host cron in `daily_after_close.sh` (it explicitly runs **no** Analyst wake, line 2 comment), so the blueprint's "Toolkit's daily scan request" has no caller yet.

**Tests first:** the R-series (`clients-for-mode-r.md` section 4); `contract` test requiring a tool or a written reason per new Screener route (existing pattern `Analysts/tests/test_contract.py`); a test that no container-mode command invokes `findaemon` (A8).

## W5 Waker

**State: partial.** Built: rule matching, debounce, limits, cost cap, launcher, audit, Counsel runner, SSE client with cursor and backoff, systemd-style `waker run|start|stop` (`wakerd.py`, `waker.py`, `waker_store.py`; `Analysts/CLAUDE.md` waker paragraph).

**Gaps** (`local-eventhub.md` section 6 has the design):
1. One hub per process: `Hub` is loopback `http` only (`wakerd.py:57-61`) and `Engine` has one integer position (`waker.py:389, 394-398, 559-561`).
2. The Waker cannot ack the Server hub: `assert_private_hub` refuses non-GET to 8704/8804 (`wakerd.py:70-71`, `config.py:86-94`). In Mode R the same guard would not recognize the Server hub at all.
3. `person_template` would treat a Server `message` with source `manual` as the person's request (`waker.py:64-77`).
4. No `shared_idea` template; `TEMPLATES` fixed (`waker_store.py:26`).
5. Launching an agent host that sits **outside** the container (Placement A) has no mechanism (`containers.md` section 9, H2).
6. Server link settings (`server_backlog`) and a token distinct from W10's (design 4.7 gives one token).

**Tests first:** L1-L11 of `local-eventhub.md`; plus existing `Analysts/tests/test_wakerd.py`, `test_waker_engine.py`, `test_private_events.py` unchanged and green first.

## W6 Local EventHub

**State: partial (software exists, the instance does not).** EventHub supports `--instance` and `--port` (`EventHub/src/eventhub/cli.py:232-234`), loopback bind (`daemon.py:20`), kinds, tokens with source binding, SSE with `Last-Event-ID`, cursors (`EventHub/docs/eventhub.md`). Analysts already points at it (8714, `config.py:26`).

**Gaps:** instance not provisioned or known to InfraSetup (`InfraSetup/bin/findaemon:44, 50`); `prune` not in the CLI parser (`cli.py:236-293`); kinds beyond `message` not registered; publish tokens for `registrar` and `scheduler` not created; Registrar publisher not built (`grep eventhub Registrar/src` finds only `bundle.py:45`). Details: `local-eventhub.md`.

**Tests first:** container T-N5/T-C6 (reachable only inside); a startup test that `finn-init` brings W6 up and `GET /v1/health` is 200 before W5 starts; kind registry test: publishing `thesis_filed` before it is registered is a 422 (hub behavior, `EventHub/docs/eventhub.md` line 296).

## W7 Registrar

**State: partial.** Built: bundle ingest with envelope, receipts, held verdicts (`bundle.py`, `filing.py`, `gate.py`), shadow tracking and labelling (`track.py`, `labelling/`), rules, track record, weekly report, doctor, real fills (`orders.py`, migration 0024), PostgreSQL with five roles and 12 migration files numbered 0001 to 0026 (`Registrar/src/registrar/migrations/`), nightly script (`scripts/nightly.sh`).

**Gaps:**
1. **No hub publisher.** `Registrar/docs/registrar.md` section 9 lists fifteen event kinds the Registrar "will publish"; no module opens a connection to EventHub (`grep` result in `local-eventhub.md` section 4). IF-W19 for W7 is unbuilt; `thesis_filed`, `filing_ingested`, `job_failed` (design 5.3 W6) do not exist as events.
2. **IF-W20 reads are text, not JSON, and incomplete** (`order list` and `thesis list` print lines; no held/pending/positions): `portfolios.md` section 1.
3. **No `decide` command or `decision_recorded`:** the user's decision enters through the Analysts outbox lifecycle rows only.
4. **No lock file:** only a direct pin `psycopg[binary]==3.3.8` (`Registrar/pyproject.toml:12`); design 5.1 rule 7 requires pinned locks.
5. **Interactive-only operations** (`order void`, `gate release`, `/dev/tty`) are correct but need `docker exec -it` (`containers.md` 2.3).
6. **Release DSN file rules** (mode 600, owned by the running user, `Registrar/src/registrar/config.py:45-65`) conflict with default container secret mounts (`containers.md` 2.3).
7. **Price source** needs the Mode R fixes (`clients-for-mode-r.md` C8) and is the only Registrar network client besides PostgreSQL.
8. **`REGISTRAR_HOME` volume** for bundle archives is not in the blueprint's volume list (`containers.md` section 3).

**Tests first:** a publisher test mirroring `Analysts/tests/test_private_events.py` (refuses non-loopback, refuses https, no redirects, outbox-first so a hub outage never fails a filing); JSON read command schema tests (P5-P8 in `portfolios.md`); R5 (redirect and plain-http hole); the lock-file test (build in a clean venv from the lock, run `registrar doctor`).

## W8 Predictor

**State: partial (baselines).** Built: `predictor replay|walkforward|report|trials|holdout` (`Registrar/src/predictor/cli.py:28-60`), null and rule baselines (`null_random.py`, `rule_v0.py`), point-in-time price fetch (`pit.py`), holdout seal, store in schema `predictor` with role `predictor_app`. Tests exist under `Registrar/tests/predictor/` (not run here).

**Gaps:**
1. **IF-W16 does not exist:** no command or table gives the Analyst "a score for a candidate" (design 5.4 IF-W16, "to build"). The CLI has no `score` command; reports are evaluations, not live scoring.
2. `pit.py` accepts **plain http to any host** and follows redirects (`pit.py:52-53, 69-72`): `clients-for-mode-r.md` C9, R5. This is a real token-leak hole once the base URL is configurable.
3. IF-W15 (reads labelled outcomes through the Registrar's read interface) is satisfied through database roles, not a read command; fine inside the container (WR1 allows W7 and W8 to connect to W12).
4. A score must record the model version (design 5.3 W8): present in the store schema (not re-verified here beyond the file list).

**Tests first:** the C9 hole (plain http to a non-loopback host refused); an IF-W16 contract test: `predictor score --candidate ... --json` returns a closed key set (`score`, `model_version`, `trained_through`, `n_train`, `advisory: true`), no money, no thesis text; a test that a score is never an input to a Counsel verdict path.

## W9 Portfolio Ledger

**State: partial, and less complete than the blueprint says.** Fills exist; portfolios, cash, risk rules, fill-to-portfolio links, held/pending reads do not. Full audit and design: `portfolios.md`. Money is kept in the Toolkit's store today (`store.py:195-211`), not in the Registrar. D12 is **PENDING**.

**Tests first:** P1-P12 of `portfolios.md`.

## W10 Local Alerts

**State: not built.** No `ntfy`, webhook or alerts-feed code anywhere (grep over `Analysts/src` and `Registrar/src` finds none). Nearest existing code: a desktop-notification helper in the host script `deploy/launchers/daily_after_close.sh` (`osascript`/`notify-send`, lines ~20-30), which cannot run in a container (design 5.3 W10 says so).

**Spec check of the blueprint text:** consumes `price_drop` (IF-W8), asks the Registrar (IF-W20), sends price, percent move, stop, latest news item id (IF-W13). Missing or ambiguous in the blueprint: (1) its own token and cursor (G-3); (2) held/pending definitions (`portfolios.md` section 5); (3) behaviour when the Registrar is down (fail visible); (4) de-duplication of alerts (the event ref is `date:ticker:level`, 4.9, so a replay is a duplicate; W10 keeps a local sent-set keyed by that ref); (5) what leaves the machine (`portfolios.md` section 5); (6) the "latest news item id" needs a NewsFeeder call which exists only in the Standard profile; (7) a `quality`/delay label in the message ("delayed about 15 minutes, not for execution", design 10, D6); (8) channel config is politics with no default and stored where (a settings file in a volume, which one is unspecified: propose `analysts-home/alerts.json` written only by `finn alerts set` at the CLI with a TTY).

**Design sketch (components, not blueprint changes):** a stdlib loop: stream `kind=price_drop` from the Server (own token, own cursor, HTTPS client of `clients-for-mode-r.md`), match `subject` against the held/pending set (refreshed as in `portfolios.md` 5), build the message from whitelisted fields only, send to each configured channel, write the local feed file (JSON lines, append-only, rotation by size), ack its own cursor only after every configured channel was tried (a failed channel is retried with backoff and logged; the feed file append always succeeds first).

**Tests first:** a fake stream emits `price_drop` for a held, a pending and an unrelated ticker: exactly two alerts; a replayed event id sends nothing; Registrar down keeps the last set and marks age; no channel configured sends nothing and says so (WR4); webhook failure does not lose the feed line; `ntfy`/webhook over HTTPS with a private-CA test server from inside the container network (blueprint 5.6 last unverified item); the message contains no field outside the whitelist (no payload text, R10, D5).

## W11 Workstation Scheduler

**State: not built.** What exists on the host and would be ported: `Registrar/scripts/nightly.sh` (steps: `analysts filing pending`, `registrar filing ingest`, `analysts filing confirm`, `registrar track`, `registrar label`; lock directory; `--dry-run`), `Analysts/deploy/launchers/daily_after_close.sh` (radar, digest, enqueue, `candidate expire-due`, then the nightly script), and the waker's own daily scan queue (`scan_queue`, `waker_store.py:19`).

**Spec check:** "no default schedule; every job idempotent; a missed run is simply run on the next start" (design 5.3 W11). Missing in the blueprint: (1) the **schedule format** and where it is stored (propose a table `schedule` in `analysts.db`? WR1 forbids W11 reading the Toolkit's file; propose its own SQLite in `events-local`? That volume is W6's. A fifth place is not allowed by 5.1 rule 3. Decision needed: simplest is a `schedule.json` in `workspace`, written only by `finn schedule set` with a TTY; G-20); (2) job catalogue: `filing` hand-off, `registrar track`, `registrar label`, Predictor jobs, the daily scan request, token-expiry check for private hub tokens, backup reminder; (3) catch-up semantics for "missed": run once on start if the last successful run is older than the interval, never N times; (4) dependency on `eod_closed` from the Server (a better trigger than a wall clock; W11 may subscribe through the Waker or its own link: not in the blueprint, G-20); (5) it publishes `job_failed` to W6 with its own token; (6) job isolation: each job is a process with the container user's rights, with a timeout and a lock (reuse `nightly.sh`'s lock-directory behavior); (7) the Registrar `nightly.sh` **already** orchestrates five steps and refuses unset paths (`nightly.sh:13-26`): W11 should call it rather than reimplement it.

**Tests first:** the idempotent catch-up (clock faked: asleep for 3 days runs each job once); two overlapping runs refuse (lock); a failing step does not stop the next and produces one `job_failed` per job per day (the Registrar's own `ref` rule `<job>:<UTC date>`, `registrar.md` section 9, makes the retry a duplicate, not an error); unset schedule runs nothing (WR4); the scheduler survives a W6 outage (outbox).

## W12 Registrar Database

**State: partial.** PostgreSQL and the role design exist (`Registrar/scripts/create_pg_role.sql`, five roles: owner, app, ro, predictor_app, release; `Registrar/docs/plan_postgres_predictor_eval.md`). Packaging absent.

**Gaps:** the role script is interactive (`\password` prompts, `create_pg_role.sql:48-54`) and must be fed secrets as files for an unattended init (`containers.md` 2.2); the blueprint says "separate roles" without the count and "only W7 and W8 connect" (WR1) while `registrar_release` is intended for a human only (`containers.md` 2.3); no `pg_hba` or TLS decision recorded; backup role absent (`registrar_ro` serves).

**Tests first:** T-C4 of `containers.md`.

## Dependency order for these components

W12 and W6 first (everything else needs them), then W7 changes (JSON reads, publisher), W9 reads, the shared client mechanism (`clients-for-mode-r.md`), W5 multi-hub, W11, W10, W8 score, W1 generator and shims. Full order in `README.md`.
