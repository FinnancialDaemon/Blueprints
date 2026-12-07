# Workstation components W1-W13: spec check against the real repos

> **v2.1 amendment (2026-12-07, `design.md` v2.1).** W8 Predictor is retired (moved to the Server as S14). The baselines in `Registrar/src/predictor` move to the new `Predictor` repository.


**Authority:** design.md v2.0 5.2, 5.3, 5.4, 5.5, 5.6. **v2.0 amendment (Annex A, 2026-12-04):** W2 Analyst, W3 Counsel and W4 Toolkit are retired from the Workstation (their code moves under the Desk, S12); W13 Operator Tools is new; W5 only wakes the Operator; W7 is the personal instance of the Registrar (`plane=workstation`) and no longer shadow-tracks theses (S13 does); W9 gains the fit check and sizer. The code reading below is of 2026-12-02 (v1.4 code) and still shows where the code is today; the status words describe the v2.0 target. Method: read-only reading of `Analysts/`, `Registrar/`, `EventHub/`, `Operator/`, `InfraSetup/` on 2026-12-02; nothing was run (no test suite, no daemon, no container). `file:line` cites are under `/Users/<user>/FinnancialDaemon/`. State words: **built** (code and tests exist and match the blueprint), **partial** (exists but differs from or lacks part of the blueprint), **not built**. "Tests first" lists what to write before the work, following RULES G2.

Summary

| ID | Component | Blueprint says | Found | Biggest gap |
| :--- | :--- | :--- | :--- | :--- |
| W1 | Operator Kit | exists (Claude Code only) | **partial** (as stated) | no generator, no adapters, no `status`, workspace not versioned, shims needed; v2.0: no local Analyst or Counsel, disclosure and consent step, approval log |
| ~~W2~~ | ~~Analyst~~ | **retired** (a role of the Desk, S12) | code exists in `Analysts/`; moves | `docs/server/desk.md`; no Workstation work |
| ~~W3~~ | ~~Counsel~~ | **retired** (a role of the Desk, S12) | code exists in `Analysts/`; moves | same |
| ~~W4~~ | ~~Toolkit~~ | **retired** (read tools become W13; the rest moves under the Desk) | code exists; splits | clients loopback-only, store and desk split (see the W4 note) |
| W5 | Waker | exists; **role reduced to waking the Operator** | **partial** | one hub only; cannot ack the Server hub; person-request spoof across hubs; its cost cap moves out of the Counsel runner's path |
| W6 | Local EventHub | exists as software | **partial** | instance not provisioned; kinds, tokens, publishers missing |
| W7 | Registrar (personal instance) | exists; shadow tracking now S13's | **partial** | no hub publisher, no JSON reads, no lock file, interactive role script; v2.0: `plane=workstation`, decisions per (thesis, portfolio), approval log, exact decimals, profile gate |
| W8 | Predictor | exists (baselines) | **partial** | IF-W16 does not exist; pit client host rule hole |
| W9 | Portfolio Ledger, Fit check, Sizer | partial | **partial** (less than stated) | held/pending reads missing, money owner split, no portfolio concept; v2.0: deterministic fit check and sizer to build |
| W10 | Local Alerts | new | **not built** | everything |
| W11 | Scheduler | new | **not built** | everything; host scripts exist to port |
| W12 | Registrar Database | software exists | **partial** | five-role init is interactive; packaging absent |
| W13 | Operator Tools | **new** (built from the retired Toolkit's read-only tools and shims) | **not built** | read-only MCP with a tool or a written reason per route, the allow-listed `finn` write commands, `untrusted_text` field naming |

---

## W1 Operator Kit

**State: partial.** Evidence: `Operator/CLAUDE.md` (role and rules), `Operator/.claude/settings.json` (allow/ask/deny lists, `ANALYSTS_WAKE_PROFILE=operator`), `Operator/.mcp.json` (absolute venv path), `Analysts/deploy/render_operator.sh` + `deploy/operator_workspace/`, `Analysts/skills/operator/SKILL.md`, canonical settings `Analysts/agents/operator-settings.json` (a test compares the copy, `Operator/README.md`). Claude Code only. `Operator/` is a plain folder, not a git repository (`Operator/README.md` first line; `CONTINUE_HERE.md`).

**Gaps against design 5.3 W1 and 5.4:**
1. IF-W11 neutral instructions plus per-host adapters: `CLAUDE.md` is Claude-specific in places (it names Claude Code `ask`, `.claude/settings.json`); the OpenCode agent files exist only for Analyst and Counsel (`Analysts/agents/analyst.md`, `counsel.md`), not Operator. No generator (`agent-interface.md` section 7).
2. IF-W17 `status` command: not built (no `status` group in `Analysts/src/analysts/cli.py:42-49` or Registrar's parser `cli.py:36-79`; `waker status` exists for the waker only, `cli.py:10`).
3. Instructions that cannot hold in a container: `analysts ticker lookup` and `earnings refresh` (`Operator/CLAUDE.md` Flow B and "Refreshing the earnings picks"). **v2.0 (D17): they are owner-side only and are removed from the Operator's instructions**, not reworked for the container (`agent-interface.md` section 8).
3b. **v2.0 additions to the Kit:** no local Analyst or Counsel (the Operator presents the Desk's theses and the Validator's report); the **disclosure and consent step** before `finn submit` and `finn ticker request` (WR8); present the gate state beside every thesis, `paper only` while closed (WR11); show the exact command and wait for the user's approval of every write, with the approval written to the approval log first (WR12); instructions never build a command from `untrusted_text` (WR10).
4. The workspace is generated into `~/FinnancialDaemon/Operator/` outside any repo; in the container design it must be generated into volume `workspace` (IF-W11) and the permission file must be generated from `PROFILE_GROUPS` (today three hand-kept copies).
5. Registrar commands in the Operator's allow-list are text rules that assume `registrar` on PATH (`Operator/README.md`); under Placement A the shim provides it.
6. `registrar order report` is `ask`-gated by the host only (`Operator/.claude/settings.json`); no code gate (`PROFILE_GROUPS` has no `registrar`).

**Tests first:** A5 and A6 of `agent-interface.md` (generated host files equal checked-in; code gate for `registrar`); `status` output schema test (one line per W-component: state, last start, restarts, last error; no secrets); a test that the Operator profile cannot run `ticker lookup` in container mode (A8).

## W2 Analyst, W3 Counsel (retired from the Workstation)

**State: retired by blueprint v2.0.** The Analyst and Counsel are roles of the Desk (S12) on the Server, run on different vendors, with a deterministic Validator between them (`docs/server/desk.md`). No Workstation component calls them. The Workstation does not need `shared_idea` templates, Screener tools for an Analyst, or a portfolio-aware Analyst; the **fit to a portfolio is W9's code** (WR9).

What moves, from the v1.4 reading (kept for the migration, not as work on the Workstation): `Analysts/agents/analyst.md` and `counsel.md`, `skills/analyst`, `skills/thesis`, the launchers, `counsel_run.py`, the Counsel runner and rounds in `waker.py`, `counsel record` bound to version and hash. Old gaps now owned by the Desk: Counsel's prompt version stamped on verdicts; "different vendor" and the veto are **verified by code** in the Desk (the run refuses with equal vendors; Counsel never edits the plan); ideas on uncovered tickers end `not_covered`, never silently dropped.

**Tests that follow the code** are in `docs/server/desk.md` section 11. Workstation-side test: no Workstation image contains the Analyst or Counsel agent files or launchers, and the Waker has no Counsel runner path.

## W4 Analysts Toolkit (retired; split)

**State: retired by blueprint v2.0; its parts go to two places.** Under the Desk: the thesis format and lifecycle (`thesis.py`), the append-only store and filing outbox (`store.py`, now IF-S24), the CLI groups of the two roles, `analysts.db` as the Desk's working copy, the desk module (`desk.py`), the read-only tools as the Desk's tool process (IF-S21). Under **W13**: the read-only MCP tools and shims the Operator needs (`mcp_server.py`, `contract.py`), rebuilt with the client rules of `clients-for-mode-r.md`.

Findings of the v1.4 reading that still apply to the move: (1) every HTTP client is loopback-only and drops path prefixes (`clients-for-mode-r.md` C1-C7) — **only W13, W7, W9, W5 and W10 need the https change; the Desk uses loopback**; (2) `contract.ROUTES` lists only the feeders and the hub: W13 needs a row per route it reads (Screener, Registrar-Hub, Desk status) with a test requiring a tool or a written reason per route; (3) `ticker lookup`, `earnings refresh`, `radar earnings` use host processes and are **not carried to W13** (D17); (4) `registrar_list_orders` is a stub, replaced by `registrar portfolio positions` (money-blind projection) or removed; (5) the money settings (`capital:*`, `store.py:195-211`) duplicate W9 and are **not carried**: the user's money belongs to the Registrar (D16, WR1, C7); (6) the IF-W19 `message` publisher moves to W13 or W11; (7) the daily scan request has no Workstation caller: the Server's Desk run replaces it.

**Tests first for W13:** the R-series (`clients-for-mode-r.md` section 4); a contract test requiring a tool or a written reason per read route; a test that a write is never an MCP tool; a test that every Server prose field is named `untrusted_text`; a test that no container-mode command invokes `findaemon` (A8).

## W5 Waker

**v2.0:** a client that wakes the **Operator** only (design 5.3). It consumes the Server stream (IF-W2) and the Local EventHub (IF-W18) with one independent cursor each. The events that matter now: `thesis_published`, `thesis_updated`, `ticker_status`, `eod_closed` from the Server; `submission_result` and `job_failed` from W6. Its cost cap is the user's (F5) and nothing bypasses it. The Counsel runner and the Analyst launchers are not part of it any more.

**State: partial.** Built: rule matching, debounce, limits, cost cap, launcher, audit, Counsel runner, SSE client with cursor and backoff, systemd-style `waker run|start|stop` (`wakerd.py`, `waker.py`, `waker_store.py`; `Analysts/CLAUDE.md` waker paragraph).

**Gaps** (`local-eventhub.md` section 6 has the design):
1. One hub per process: `Hub` is loopback `http` only (`wakerd.py:57-61`) and `Engine` has one integer position (`waker.py:389, 394-398, 559-561`).
2. The Waker cannot ack the Server hub: `assert_private_hub` refuses non-GET to 8704/8804 (`wakerd.py:70-71`, `config.py:86-94`). In Mode R the same guard would not recognize the Server hub at all.
3. `person_template` would treat a Server `message` with source `manual` as the person's request (`waker.py:64-77`).
4. Templates are fixed (`waker_store.py:26`): v2.0 needs `thesis_published`, `thesis_updated`, `ticker_status` and `submission_result` templates for the **Operator** profile, built from typed fields only (ids, symbols, numbers), never from `untrusted_text` (WR10); the `user_idea`, `analysis_request`, `idea_search` and Counsel templates go with the retired roles.
5. Launching an agent host that sits **outside** the container (Placement A) has no mechanism (`containers.md` section 9, H2).
6. Server link settings (`server_backlog`) and a token distinct from W10's: **closed by D18**, two EventHub tokens per user (`<user>.eventhub-waker`, `<user>.eventhub-alerts`).

**Tests first:** L1-L11 of `local-eventhub.md`; plus existing `Analysts/tests/test_wakerd.py`, `test_waker_engine.py`, `test_private_events.py` unchanged and green first.

## W6 Local EventHub

**State: partial (software exists, the instance does not).** EventHub supports `--instance` and `--port` (`EventHub/src/eventhub/cli.py:232-234`), loopback bind (`daemon.py:20`), kinds, tokens with source binding, SSE with `Last-Event-ID`, cursors (`EventHub/docs/eventhub.md`). Analysts already points at it (8714, `config.py:26`).

**Gaps:** instance not provisioned or known to InfraSetup (`InfraSetup/bin/findaemon:44, 50`); `prune` not in the CLI parser (`cli.py:236-293`); kinds beyond `message` not registered; publish tokens for `registrar` and `scheduler` not created; Registrar publisher not built (`grep eventhub Registrar/src` finds only `bundle.py:45`). Details: `local-eventhub.md`.

**Tests first:** container T-N5/T-C6 (reachable only inside); a startup test that `finn-init` brings W6 up and `GET /v1/health` is 200 before W5 starts; kind registry test: publishing `thesis_filed` before it is registered is a 422 (hub behavior, `EventHub/docs/eventhub.md` line 296).

## W7 Registrar (personal instance)

**v2.0:** the same software as Registrar-Hub (S13) with `plane=workstation`. Shadow tracking and the thesis record are the Hub's, once for everyone (`docs/server/registrar-hub.md`); W7 keeps the user's own journal: the local frozen copy of each public thesis the user looked at or decided on, **decisions per (thesis, portfolio)** with the fit result and the gate state frozen in, orders and fills in **exact decimals**, the user's submissions and results, the approval log of WR12 (append-only `approvals`), and the comparison of the user's real result with the Hub's shadow outcome (IF-B6). A **profile gate** keeps agents from running Registrar commands outside their group. The Desk-fed ingest of bundles (`bundle.py`, `filing.py`, `gate.py`) is the Hub's path and is not used by W7.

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

## W9 Portfolio Ledger, Fit check and Sizer

**v2.0:** adds the deterministic **fit check** and **sizer** (design 5.3 W9, WR9): code only, no model, an unset rule means refusal that names it; sizer output labelled `PAPER` while the Server's gate is closed (WR11); D12 is decided (futures are data only, no futures in portfolios). The Operator presents the output unchanged and the numbers and gate state are frozen into the decision. Tests first: add to P1-P12 of `portfolios.md` the fit-rule and sizer cases of its section 11 (added by this amendment).

**State: partial, and less complete than the blueprint says.** Fills exist; portfolios, cash, risk rules, fill-to-portfolio links, held/pending reads do not. Full audit and design: `portfolios.md`. Money is kept in the Toolkit's store today (`store.py:195-211`), not in the Registrar. D12 is **PENDING**.

**Tests first:** P1-P12 of `portfolios.md`.

## W10 Local Alerts

**State: not built.** No `ntfy`, webhook or alerts-feed code anywhere (grep over `Analysts/src` and `Registrar/src` finds none). Nearest existing code: a desktop-notification helper in the host script `deploy/launchers/daily_after_close.sh` (`osascript`/`notify-send`, lines ~20-30), which cannot run in a container (design 5.3 W10 says so).

**v2.0:** also consumes `thesis_updated` (a published thesis the user holds or accepted reached its stop, target or time stop). **Spec check of the blueprint text:** consumes `price_drop` (IF-W8), asks the Registrar (IF-W20), sends price, percent move, stop, latest news item id (IF-W13). Missing or ambiguous in the blueprint: (1) its own token and cursor (G-3); (2) held/pending definitions (`portfolios.md` section 5); (3) behaviour when the Registrar is down (fail visible); (4) de-duplication of alerts (the event ref is `date:ticker:level`, 4.9, so a replay is a duplicate; W10 keeps a local sent-set keyed by that ref); (5) what leaves the machine (`portfolios.md` section 5); (6) the "latest news item id" needs a NewsFeeder call which exists only in the Standard profile; (7) a `quality`/delay label in the message ("delayed about 15 minutes, not for execution", design 10, D6); (8) channel config is politics with no default and stored where (a settings file in a volume, which one is unspecified: propose `analysts-home/alerts.json` written only by `finn alerts set` at the CLI with a TTY).

**Design sketch (components, not blueprint changes):** a stdlib loop: stream `kind=price_drop` from the Server (own token, own cursor, HTTPS client of `clients-for-mode-r.md`), match `subject` against the held/pending set (refreshed as in `portfolios.md` 5), build the message from whitelisted fields only, send to each configured channel, write the local feed file (JSON lines, append-only, rotation by size), ack its own cursor only after every configured channel was tried (a failed channel is retried with backoff and logged; the feed file append always succeeds first).

**Tests first:** a fake stream emits `price_drop` for a held, a pending and an unrelated ticker: exactly two alerts; a replayed event id sends nothing; Registrar down keeps the last set and marks age; no channel configured sends nothing and says so (WR4); webhook failure does not lose the feed line; `ntfy`/webhook over HTTPS with a private-CA test server from inside the container network (blueprint 5.6 last unverified item); the message contains no field outside the whitelist (no payload text, R10, D5).

## W11 Workstation Scheduler

**v2.0:** its jobs are the Registrar's personal jobs (personal outcome labelling against the Hub's shadow outcomes, track record), the Predictor's jobs if placed here (D33), and `finn submissions poll` (IF-W12), on the user's schedule or when `eod_closed` arrives. **The ported steps of `nightly.sh` that touch the Analysts outbox (`analysts filing pending`, `analysts filing confirm`) and the Analysts radar and wake steps of `daily_after_close.sh` are dropped:** the Desk files and the Hub tracks on the Server.

**State: not built.** What exists on the host and would be ported: `Registrar/scripts/nightly.sh` (steps: `analysts filing pending`, `registrar filing ingest`, `analysts filing confirm`, `registrar track`, `registrar label`; lock directory; `--dry-run`), `Analysts/deploy/launchers/daily_after_close.sh` (radar, digest, enqueue, `candidate expire-due`, then the nightly script), and the waker's own daily scan queue (`scan_queue`, `waker_store.py:19`).

**Spec check:** "no default schedule; every job idempotent; a missed run is simply run on the next start" (design 5.3 W11). Missing in the blueprint: (1) the **schedule format** and where it is stored (propose a table `schedule` in `analysts.db`? WR1 forbids W11 reading the Toolkit's file; propose its own SQLite in `events-local`? That volume is W6's. A fifth place is not allowed by 5.1 rule 3. Decision needed: simplest is a `schedule.json` in `workspace`, written only by `finn schedule set` with a TTY; G-20); (2) job catalogue: `filing` hand-off, `registrar track`, `registrar label`, Predictor jobs, the daily scan request, token-expiry check for private hub tokens, backup reminder; (3) catch-up semantics for "missed": run once on start if the last successful run is older than the interval, never N times; (4) dependency on `eod_closed` from the Server (a better trigger than a wall clock; W11 may subscribe through the Waker or its own link: not in the blueprint, G-20); (5) it publishes `job_failed` to W6 with its own token; (6) job isolation: each job is a process with the container user's rights, with a timeout and a lock (reuse `nightly.sh`'s lock-directory behavior); (7) the Registrar `nightly.sh` **already** orchestrates five steps and refuses unset paths (`nightly.sh:13-26`): W11 should call it rather than reimplement it.

**Tests first:** the idempotent catch-up (clock faked: asleep for 3 days runs each job once); two overlapping runs refuse (lock); a failing step does not stop the next and produces one `job_failed` per job per day (the Registrar's own `ref` rule `<job>:<UTC date>`, `registrar.md` section 9, makes the retry a duplicate, not an error); unset schedule runs nothing (WR4); the scheduler survives a W6 outage (outbox).

## W12 Registrar Database

**State: partial.** PostgreSQL and the role design exist (`Registrar/scripts/create_pg_role.sql`, five roles: owner, app, ro, predictor_app, release; `Registrar/docs/plan_postgres_predictor_eval.md`). Packaging absent.

**Gaps:** the role script is interactive (`\password` prompts, `create_pg_role.sql:48-54`) and must be fed secrets as files for an unattended init (`containers.md` 2.2); the blueprint says "separate roles" without the count and "only W7 and W8 connect" (WR1) while `registrar_release` is intended for a human only (`containers.md` 2.3); no `pg_hba` or TLS decision recorded; backup role absent (`registrar_ro` serves).

**Tests first:** T-C4 of `containers.md`.

## Dependency order for these components

W12 and W6 first (everything else needs them), then W7 changes (JSON reads, publisher), W9 reads, the shared client mechanism (`clients-for-mode-r.md`), W5 multi-hub, W11, W10, W8 score, W1 generator and shims. Full order in `README.md`.

## W13 Operator Tools

**State: not built (new in v2.0).** Built from the retired Toolkit's read-only tools and shims. A read-only MCP server (`finn mcp`; every tool is one GET route, with a test requiring a tool or a written reason per route) and allow-listed `finn` commands for the writes: `finn submit`, `finn ticker request`, `finn submissions poll`, `finn fit`, `finn size`, plus the `registrar decision|order|portfolio …` group. Each write starts only after the user's approval of the exact command (WR12).

**Gaps against design 5.3 W13:** (1) no code exists for `finn submit`, `finn ticker request`, `finn submissions poll`; (2) the MCP tool set must drop the list-index, levels and sources tools (B6) and ticker lookup and earnings refresh (D17); (3) Server prose must come back only inside `untrusted_text` fields and the generated permission file must deny building a write from such a value (WR10); (4) the disclosure text (what the Server learns, design section 6) is shown before any submit or request and consent is recorded locally (WR8); (5) the write path refuses to run if the approval-log write fails (WR12, fail closed).

**Tests first:** one tool or a written reason per route; no write exposed over MCP; `untrusted_text` naming on every Server prose field; `finn submit` refuses without the recorded consent and the approval-log row; the symbol is the only field sent (a byte-exact body test: `{"symbol": "XYZ"}`); polling publishes `submission_result` to W6 only, never the Server hub.

