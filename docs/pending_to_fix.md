> Ported from docs/pending-fix-flow-c-2026-12-24 on 2026-12-26; verbatim below.
<!--
  File: pending_to_fix.md
  Purpose: consolidated list of everything still open / to fix, gathered
  2026-12-22 from the pending-decisions review, the desk admission run
  report (desk_admission_run_2026-12-22.md), and the ticker-ratings plan
  (ticker_ratings_plan_draft_2026-12-22.md). Working doc; owner decides
  order. No secrets here.
-->

# Pending to fix — consolidated 2026-12-22

## 0. Owner's three objectives (verbatim source: `first_live_run.md:4-6`)

1. **Objective 1** — Screener generating and grading ideas.
2. **Objective 2** — Desk evaluating Screener ideas and the owner's
   submitted tickers via LLM host or another configured host.
3. **Objective 3** — Registrar-Hub shadow-tracking, grading, and
   computing the go-live gate.

Status after the 2026-12-23 WP7 completion run (`4e314797`, see
`docs/fix_run_2026-12-22.md` addendum and `CONTINUE_HERE.md`
00000000007):

- Objective 2 mechanics: DONE and proven live end to end —
  `submissions_enabled=true`, `missing_for_run=[]`, `settings check`
  rc=0 (D6 resolved 2026-12-23 via AMZN submission `087e904b-…` +
  dry run `d6ac84cc` measuring both pools), real run `4e314797`
  (`--max-candidates 3`, done/complete, candidates=4, filed=4,
  published=0, host_timeout 0) evaluated the AMZN submission plus
  SHEL/HIMS/WMT system ideas through Analyst -> Validator -> Counsel;
  Registrar-Hub ingested all 4 bundles. A *published thesis* is still
  missing: every candidate ended `invalid`/`discarded` (validator
  rules V1/V4/V6/V7 and counsel look-ahead concerns), so
  `GET :8707/v1/theses` is empty and the gate stays `closed: criteria`.
  The next lever is evidence quality (earnings window still UNKNOWN —
  F1/F2), not mechanics.
- Objective 1: screener `run|grade|drop|fetch` cron lines intact (4
  `findaemon:screener-*`); 2026-12-19 progress estimate was 50.0%
  (`NEXT_SESSION_PROMPT_2026-12-19-CONTINUE.md:40`).
- Objective 3: hub `ingest/relay/track/gate-snapshot` verified working;
  gate `closed: criteria` by design until the D64 numbers are met over
  time (C2).

## 0b. Sessions / tasks to schedule (owner-run)

- **T1 — D77 blueprint-revision session** (the owner opens it;
  `design.md` is frozen, rule A1). Agenda: day trading per A1's
  sub-questions (a)-(f); also fix the B2 vs `LONG_TERM` contradiction
  (A7) and allocate IF-S35/IF-B9 + approve the exact names for ticker
  ratings (A10). Until then, no day-trading or ratings code.
- **T2 — Populate the NewsFeeder watch list** (the fix for B1; D71/D72
  say watch = universe symbols + requested tickers). Today only the
  legacy `default` list exists (5 members) and `watch` is empty, so the
  Desk's evidence has no news and every candidate is discarded. Owner
  CLI, e.g.:
  `newsfeeder --home $PFX/var/newsfeeder watch add <universe symbols...>`
  and/or `newsfeeder lists add universe <SYMBOLS...>` +
  `newsfeeder lists adopt-watch`; then `newsfeeder crawl` /
  `newsfeeder lookup SYM` per D71, hourly fetch via the existing
  `findaemon:screener-fetch` cron. Verify with
  `GET /v1/lists` + `GET /v1/news/<SYM>` on 8701.
  **Status 2026-12-22:** DONE via the fix plan (WP3, D83c) — watch =
  58 symbols (57 universe + QQQ), one `lookup` per universe symbol,
  0 failures; COST news items now carry `published_at`. Report:
  `docs/fix_run_2026-12-22.md`.

## A. Owner decisions still open (from the DECISIONS.md review)

| # | Item | Where | Blocking |
| :--- | :--- | :--- | :--- |
| A1 | **D77 day trading** — owner wants it; `design.md` frozen says no. Needs a blueprint-revision session; sub-questions (a) scope, (b) intraday bars/timeframe + provider path (only `1d` bars exist), (c) `horizon_class` schema (GAP-5), (d) grading, (e) orders unchanged, (f) EODHD call cost | `DECISIONS.md:387-408` | any day-trading work |
| A2 | **D12 futures in theses/portfolios** — formally PENDING; today refused "by accident" by the subject regexes | `docs/workstation/README.md:84`, `portfolios.md:135` | nothing (behavior = no) |
| A3 | **D2 data licence** — EODHD redistribution terms unchecked; gates any second user and any Proxy exposure of raw vendor data | `DECISIONS.md:9`, `runbook-outline.md:135` | multi-user, Proxy exposure |
| A4 | Hub outbox mechanism deviation: append-only `outbox_done` instead of `published_at` — PENDING OWNER CONFIRMATION | `docs/server/registrar-hub.md:183` | docs/code consistency |
| A5 | **PENDING-CERT** — Proxy TLS certificate source (recommended: owner-run private CA) | `docs/server/proxy.md:194` | Remote mode |
| A6 | **GAP-30** — Waker + Local Alerts share one `eh_` token and one cursor; decide two tokens per user vs one consumer | `docs/server/proxy.md:214`, `runbook-outline.md:135` | `finn user add` has no right answer until decided |
| A7 | **ETF plan (O3)** — deferred to "step 8", keys never set; Desk refuses ETF plans; B2 (<=3 weeks) vs `LONG_TERM` grades contradiction queued for next revision | `DECISIONS.md:166`, `rules/components/Desk.CLAUDE.md:35` | ETF theses |
| A8 | `codex`/`muse` Desk hosts wait for blueprint v2.2 (adapter + D45 + usage reporting) | `DECISIONS.md:213` | those hosts |
| A9 | S11 budget-metering policy (`unmetered_ok` for Server Operator) — recommended "refuse unmetered" | `docs/server/README.md:54` | S11 build |
| A10 | Ticker ratings (D79) — 9 open questions (provider/licence, retention, windows, Proxy exposure, ETF scope, schema shape, exact names, EODHD fundamentals entitlement, scheduling); plan ready, names PENDING per R13 | `docs/ticker_ratings_plan_draft_2026-12-22.md` section 8 | D79 build |

## B. From the desk admission run 2026-12-22 (see desk_admission_run_2026-12-22.md)

- B1. **Corrected 2026-12-22:** `watch` was not empty — it held the
  legacy `default` list (AAPL, MSFT, NVDA, QQQ, SPY). Three causes made
  run `1a2f955a` discard all 5 candidates (fix plan section 1.1): R1 the
  60 bars sat in the `Snapshot` but never reached the prompt (no bars
  table; hosts never wired the Toolkit); R2 earnings stored nowhere
  (WP2 blocked, see below); R3 news unwatched (fixed by T2/WP3) and
  `published_at` dropped by `evidence.py` (fixed by WP4). **Status:**
  R1+R3 fixed by WP4 (D83a, `Desk` `3e20c9d`, deployed, health 200) and
  WP3 (D83c, 58 watched, 57/57 lookups) — verified live in run
  `4f10ad33` bundle 1 (`HPQ`, exact bar levels + dated news cited, 0 V1
  errors). R2 remains blocked externally: EODHD `/api/calendar/*`
  returned HTTP 403 on the EOD-prices tier, and the D84 Nasdaq fallback
  (`api.nasdaq.com`) is tarpitted by Akamai CDN from this network (F1/F2
  in `docs/fix_run_2026-12-22.md`).
- B2. **Corrected 2026-12-22:** `localhub.token` belongs to base
  `localhub` = `http://127.0.0.1:8714` (private hub, instance `local`),
  not 8707, so a 401 on 8707 meant nothing. It also 401'd on 8714: the
  hub's `tokens list` had no such token and its audit said
  `verify DENY - unknown token id` — the file was never created on that
  hub. `registrar.token` works on 8707 (GET /v1/theses -> 200).
  **Status:** fixed by WP1 — rotated `op-localhub` into a new
  `localhub.token` (mode 600), hub restarted, `GET /v1/events?limit=1`
  on 8714 -> 200; Waker untouched.
- B3. Design gap: admission check needs submission-pool figures from the
  latest dry run, but submissions can only be created after admission.
  Bootstrapped manually with one owner-seeded queued row; recorded as
  an open item in `docs/server/desk.md` section 12 (WP8).
  **Status 2026-12-23:** resolved in practice (D6) — AMZN submission +
  `desk run --dry-run --sample 1` (`d6ac84cc`) produced both-pool
  figures and `settings check` is rc=0 again. Note: dry runs need a
  TTY (`dry_run_owner_only`); use `script -qec` when detached.
- B4. **Corrected 2026-12-22:** `deskhosts.sh` exists at
  `~/FinnancialDaemon/InfraSetup/deploy/deskhosts.sh`; `linux_c.sh` never
  copies it to `share/libexec`, and the admission plan named the wrong
  path (fixed there, WP8). D83e: docs only, no install change.
- B5. **False as stated 2026-12-22:** the installed
  `/opt/FinnDaemon-2.1/bin/finndaemon` does have `restart` (stop in
  reverse order, sleep 2, start); only `finndaemon-server` lacks the
  verb (D83e: docs only). Runtime note: with `SUP_ON=1` the script
  execs `share/libexec/supervisor.sh`, which only knows
  start|stop|status|check|logs, so `finndaemon restart desk` printed a
  usage error and stop + start was used instead (fix run WP7).
- B6. **Settled by D83(b) 2026-12-22:** `host.analyst.time_limit_seconds`
  and `host.counsel.time_limit_seconds` = 600 (WP5 verified:
  `settings check` rc 0, `missing_for_run` empty). No `host_timeout`
  has occurred since at the 600 s limit.

## C. Process gates (not decisions, but blocking)

- C1. Gate 2 / PROMPT 1 on a real Linux server before pushing InfraSetup
  `main` or relying on the Phase C uninstaller (D69 override stands:
  local-only merge). `CONTINUE_HERE.md:5-18`.
- C2. Go-live gate stays `closed: criteria` until D64 numbers are met over
  time (50 closed fills, 90 days, mean excess >= 0.50, n >= 30). By
  design; everything stays paper-only / `analysis_not_advice`.

## D. Design-debt gap lists (not owner decisions per se)

- Server gaps G1, G3/G4, G5, G6, G8, G11, G18, G19, G22, G24, G28, G35,
  G46 + GAP-19 (no instrument type in feeders), GAP-27, GAP-29, GAP-30 —
  `docs/server/README.md:25`, `docs/server/proxy.md:214`.
- Workstation gaps G-1..G-26, notably G-8 (held/pending definitions —
  "undecided plan is not pending" awaits confirmation) and G-9 (which
  EventHub kinds W6 registers) — `docs/workstation/README.md`,
  `local-eventhub.md:59`.

## E. Just finished 2026-12-22 (for context, not pending)

- Desk admission executed: profile `cfadbfe...e0b12` active, all settings
  set, `missing_for_run` empty, `submissions_enabled=true`, desk health
  200 (pid 1335558), operator token `owner.desk` verified 202, real run
  `1a2f955a` filed 5 bundles (all discarded — see B1), gate closed, all 8
  daemons up, 4 screener cron lines intact. Report:
  `desk_admission_run_2026-12-22.md`.
- Fix run executed 2026-12-22 (WP0-WP8 of
  `fix_plan_pending_2026-12-22.md`, D83 + D84): WP0/WP1/WP3/WP4/WP5/WP6/
  WP8 done; WP2 blocked externally (EODHD 403 + Nasdaq Akamai tarpit);
  WP7 real run `4f10ad33` verified bars + dated news on bundle 1 (`HPQ`)
  and continues detached (see `CONTINUE_HERE.md` 00000000006). Report:
  `docs/fix_run_2026-12-22.md`.
- Ticker-ratings implementation plan drafted (nothing built):
  `ticker_ratings_plan_draft_2026-12-22.md`.
- **2026-12-23:** WP7 continuation done — real run `4e314797` filed 4
  bundles (AMZN user + SHEL/HIMS/WMT system, all invalid/discarded, 0
  host timeouts), D6 resolved (`settings check` rc=0 after AMZN
  submission + dry run `d6ac84cc`), Registrar-Hub ingested the bundles
  (relay nothing pending, gate `closed: criteria`, theses empty).
  Reports: `docs/fix_run_2026-12-22.md` addendum, `CONTINUE_HERE.md`
   00000000007.

## F. Added 2026-12-24 — Operator UX gap on objective #2

- F1. **"Evaluate my ticker" did not reach the Desk.** The owner said
  e.g. "got an idea, I want XYZ/ABC — a ticker or a ticker group —
  evaluated by the Desk" and expected a thesis or a rejection back;
  nothing happened, because the Operator skill's Flow C only triggered
  on an explicit submit phrasing and only for a single symbol.
  **Fix:** Flow C of
  `Analysts/deploy/operator_workspace_opencode/SKILL.md` (and item 3
  of its `AGENTS.md`) now recognizes evaluation intent in his own
  words, resolves a named group read-only via
  `finn_datafeeder_list_members`, and runs the two-step `finn submit`
  per symbol (disclosure -> his yes -> `--consent yes` -> host
  approval of the exact command, WR12). Result is polled with
  `finn submissions poll`; a discard/rejection is shown to him as the
  Desk's answer. Status: refined in Analysts branch
  `fix/operator-flow-c-intent-2026-12-24`; verify live in the next
  Operator session (one ticker -> 202 queued -> next desk run files
  the bundle; one group -> one consent flow per member).

---

## 2026-12-29 — EX_FIX_MANUAL.md execution closed (Phases 0-7)

`EX_FIX_MANUAL.md` (Blueprints/EX_FIX_MANUAL.md) was executed end to
end on 2026-12-29. Phases 0-7 COMPLETE; reviewer (ergo) fixes
applied in §1, 3.1, 3.2, 3.4, 4; verdict PASS. No commit, no push.
Evidence: `docs/operator_examples_results_2026-12-26.md` Phase 7 table
(EX-01 PASS, EX-05 PASS, EX-05b PASS, EX-06 PASS, EX-07 PASS, EX-08
PASS, Flow D PASS known-limit; EX-02/EX-09 BLOCKED OWNER-STEP;
EX-03/EX-04 TIMEOUT environmental). Phase 5 tests all green except the
pre-existing `test_no_float_calls`. Phase 6 services healthy (all 7
ports 200, preflight OK, finndaemon 20 PASS / 9 WARN / 1 FAIL / 3 SKIP).

### Remaining open OWNER-STEP / known limits (from EX_FIX_MANUAL.md §8.3 + Phase 7)

| # | Item | Status | Source |
|---|------|--------|--------|
| 1 | VIX threshold confirmation — 4 numbers (`vix_percentile_cutoff`, `vix_atr_multiple_k`, `vix_lookback_sessions`, `vix_max_stale_days`) are owner politics; profile must be complete else V13 fails closed | OWNER-STEP (open) | §3.4 Step 5; proposal Q1-2 |
| 2 | `_VIX` bars collection — DataFeeder must collect >= 2 daily `_VIX` bars before seeding; else every seeded thesis is `invalid` | OWNER-STEP / feed | §3.4 Step 1, Phase 7 seeding pre-check |
| 3 | op-lh2 renewal — `op-lh2` expires 2027-01-21; owner renews via the install issuing path (7-day TTL cap) | OWNER-STEP (open) | §1.4; D-2026-12-26-15 |
| 4 | Ratings provider binding + Alpha Vantage key file path — provider unbound => `sample_size: 0`; Finnhub earnings fallback note-only | OWNER-STEP (open) | §1.4; D-20, D-19, D-13 |
| 5 | `--consent yes` thesis seeding — owner approves each `--consent yes` (WR12); need >=1 SHORT and >=1 MID thesis with horizon_grades | OWNER-STEP (open) | Phase 7 seeding loop; EX-02/EX-09 |
| 6 | Portfolio numbers — owner's portfolio/risk numbers live in `$FINN_HOME/portfolios/`, enforced by `finn fit`/`finn size` (WR9), never by the Operator | OWNER-STEP (open) | §3.4 Stale-VIX fallback |
| 7 | systemd calendars — on the real server, `@SCREENER_RUN_CALENDAR@` / `@DESK_RUN_CALENDAR@` are owner-supplied at install; WSL uses supervisor.sh | OWNER-STEP (server) | §3.3, §8.3 WSL note |
| 8 | Flow D planned — `finn_registrar_{decisions,orders,pending,positions}` remain `status=planned` stubs; known-limit | known-limit | §4.4 |
| 9 | Predictor on server — 8708 not installed on this host (no .venv); runs on the Server; excluded from Phase 6 health gate | known-limit | §3.6, §8.3 |
| 10 | `~/.local/bin/finn` on PATH — launcher prerequisite; `finn` binary missing caused EX-03/EX-04 TIMEOUTs | **CLOSED (2026-12-29)** — symlinked `~/.local/bin/finn`, `operator` launcher exports `PATH="$HOME/.local/bin:$PATH"`, added `install_operator_launcher()` to `WorkstationSetup/setup.sh`; EX-03/EX-04 rerun **PASS** | §2.4; Phase 7 |
| 11 | Live Desk + Registrar-Hub revoked DataFeeder/NewsFeeder tokens — `desk/settings.json` pointed at revoked `step5-live/tokens/` and `registrar-hub/secrets/datafeeder.token` was Dec 26 token | **CLOSED (2026-12-29)** — pointed both at valid 90-day `analysts/secrets/*.token`; `desk run` filed 3, `registrar hub ingest` ingested, `track` graded `grades=6, errors=0` | Phase 7 rerun |
| 12 | Real EODHD data + Desk `analyst.md` V1 600-char limit — `COST`/`MSFT`/`NVDA` failed V1 (`plan.rationale > 600 chars`); live DB had synthetic placeholder bars | **CLOSED (2026-12-29)** — installed existing EODHD keys (mode 600), reset `market.db` (34,227 pure bars incl. 9,350 `_VIX` + 147 news articles), added explicit 600-char/8-item limits to `Desk/src/desk/agents/analyst.md` (`COST` `a08f7b1f` passed all rules `fails: []`, `V13` passed); **10/11 EX PASS** | Phase 7 rerun |

---

## 2026-12-29 (late evening) — Token ownership, regeneration at install, and Screener/Desk findings

### Token Policy & Installer Gap (MUST FIX in `setup.sh` / docs)

Internal service tokens must **never** be assumed reusable from prior installs; **regenerate and redistribute them at every install/upgrade**, and verify `HTTP 200` in `doctor`/`check` (never `401`).

- **User / owner-provided (external keys, mode `600`):**
  - **EODHD API key:** `<datafeeder>/secrets/eodhd.token`, `<newsfeeder>/secrets/eodhd.token` (real daily bars + news).
  - **CBOE:** public adapter, no key required — note it may return `HTTP 403` on WSL/some networks (disable and use EODHD).
  - **Optional providers:** `tiingo.token`, `alphavantage.token`, `finnhub.token` (only if enabled for ratings/earnings fallback).
  - **Model Host API keys:** `<desk>/secrets/model.analyst.key`, `<desk>/secrets/model.counsel.key` (plus `host.*.ca_cert` for internal CAs).
  - **PostgreSQL role passwords / DSNs:** entered at install (`pg*.dsn`, `db.env`, `release.env`).
- **Installer-generated / regenerated at install (internal service tokens, `--token-ttl D`, mode `600`):**
  - **DataFeeder read token** (`datafeeder token`) → `analysts/secrets/datafeeder.token`, `screener/secrets/datafeeder.token`, `registrar-hub/secrets/datafeeder.token`, `desk` (`feeder_token_file.DataFeeder`).
  - **NewsFeeder read token** (`newsfeeder token`) → `analysts/secrets/newsfeeder.token`, `screener/secrets/newsfeeder.token`, `desk` (`feeder_token_file.NewsFeeder`).
  - **Screener read token** (`screener token`) → `analysts/secrets/screener.token`, `desk` (`feeder_token_file.Screener`).
  - **Desk intake token** (`desk token`) → `analysts/secrets/desk.token` (`<user>.desk`).
  - **Registrar-Hub read token** (`registrar token`) → `analysts/secrets/registrar.token`, `desk` (`feeder_token_file.Registrar-Hub`).
  - **EventHub publish / read tokens** (`eventhub token`) → `screener/secrets/eventhub-publish.token`, `localhub` (`op-lh2`, 7-day TTL cap where enforced).

### Open items discovered 2026-12-29 late evening

| # | Item | Status | Notes |
|---|------|--------|-------|
| 13 | Installer must regenerate & wire ALL internal service tokens (DataFeeder, NewsFeeder, Screener, Desk, Registrar-Hub, EventHub) into every consumer and fail install verify on any `401` | **OPEN (doc updated in `InfraSetup/README.md`)** | Screener's `datafeeder.token` and `newsfeeder.token` were still stale Dec 26 tokens (`HTTP 401`) and DataFeeder lacked `priority`/`benchmarks` lists (`HTTP 404`); fixed live and `screener run` produced 4 new `2026-12-28` ideas (`SPY`, `NVDA`, `COST`, `MSFT`). |
| 14 | Screener EventHub publish token (`screener/secrets/eventhub-publish.token`) returned `events: 0 delivered, 4 refused` (HTTP 422 on empty body probe) | **OPEN** | Needs verification/regeneration against EventHub `8704` kind/token ACLs. |
| 15 | Desk `pipeline.py` crashed batch on `DeskError("no bars")` for Screener symbols missing from DataFeeder (11/14 old ideas) | **FIXED in worktree (`Desk/src/desk/pipeline.py`)** | Now logs warning, marks `no_data`, and continues batch. |
| 16 | Desk `V1` blind re-ask + missing `V3`/`V4`/`V6`/`V7`/`V10` rules in `analyst.md` | **FIXED in worktree (`Desk/src/desk/pipeline.py`, `agents/analyst.md`)** | Logs exact `DraftError` and sends concise hint into draft-2 re-ask (keeps `V1` strict and stored `detail` numeric); `analyst.md` now states `V3` (1–15 sessions), `V4` (<=3 sessions), `V6` (0.5–3.0x ATR), `V7` (R:R >= 1.5), and `V10` (exact URLs or `[]`). |
| 17 | Operator tutorial tests lack an automated assertion script (no false `PASS` guardrail) | **OPEN** | `opencode run` exits `0` even when a required step (`finn status`), live row (HPQ JPMorgan news), or `finn fit`/`size` (0 theses) is missing or a tool call hits HTTP 422 before retrying. |
| 18 | Automated weekday cron/timer schedule for Screener (`coverage`/`run`/`grade`), Desk (`run`), and Registrar-Hub (`ingest`) — plus optional NewsFeeder recurring sources | **OPEN (installer automation; WSL crontab installed 2026-12-29)** | Installed in WSL user crontab with `flock -n` (`coverage` hourly 08:15–18:15, `run` 16:30, `grade` 17:00, `desk run --max-candidates 5` every 15m 08:00–20:45, `hub ingest` offset +5m, Mon–Fri CST). Needs wiring into `setup.sh` / server systemd timers. Documented in `InfraSetup/README.md`. |
| 19 | Screener default scope vs. manual `universe` list (avoid list drift) | **PROPOSED (design note, 2026-12-29)** | Default Screener scope should automatically include all covered tradable symbols in DataFeeder (auto-excluding indices/macro like `_VIX`, benchmarks, and symbols with insufficient history), keeping `universe` only as an optional narrowing filter and `priority` as an optional ranking/watch override. |

---

## 2026-12-30 — Centralized PostgreSQL storage proposals (auth token vault & tickers)

| # | Item | Status | Notes |
|---|------|--------|-------|
| 20 | Centralized auth token vault in PostgreSQL (server-side) | **OPEN (design proposal, 2026-12-30)** | Consolidate auth token storage for all 7 enforcing server services into server-side PostgreSQL so services authenticate against one audited vault instead of fragmented per-service stores. |
| 21 | Centralized tickers storage in PostgreSQL (server-side) | **OPEN (design proposal, 2026-12-30)** | Establish server-side PostgreSQL as the single source of truth for symbols and named lists shared across `DataFeeder`, `NewsFeeder`, `Screener`, and downstream consumers. |

### 20. Centralized auth token vault in PostgreSQL (server-side)

- **Current fragmented state:** 7 enforcing server services manage tokens separately — `DataFeeder`, `NewsFeeder`, `EventHub`, and `Registrar --plane hub` use separate SQLite auth DBs; `Screener`, `Desk`, and `Predictor` use separate PostgreSQL tables (plus distributed `.token` files on disk).
- **Goal:** Single centralized storage vault in the server-side PostgreSQL database so all server components authenticate using tokens stored in the DB.
- **Design points to resolve:**
  - Schema / namespaces (vault tables, token metadata, service & scope identifiers).
  - Storage security: SHA-256 hashed tokens at rest with constant-time comparison.
  - Lifecycle: TTL ≤ 90d, rotation grace window for zero-downtime rollover, and explicit revocation.
  - Append-only audit log (issuance, verify allow/deny, rotation, revocation).
  - Least-privilege per-service / per-scope RBAC (each service reads only its own scope/view or goes through a minimal DB role).
  - Failure / availability behavior when PostgreSQL is unreachable (fail-closed policy vs. short-lived cached read).
  - Migration path from existing per-service SQLite/PG auth stores and `.token` files.

### 21. Centralized tickers storage in PostgreSQL (server-side)

- **Current drift:** `DataFeeder` and `NewsFeeder` maintain separate SQLite list stores synced manually via `lists export | lists import`; `Screener` dynamically reads `DataFeeder` lists. `_VIX` is in `watchlist` (58) but intentionally excluded from `universe` (57) for `Screener` and skipped by EODHD news/sentiments.
- **Goal:** Single source of truth for tickers and named lists in the server-side PostgreSQL database, shared across `DataFeeder`, `NewsFeeder`, `Screener`, and downstream consumers.
- **Design points to resolve:**
  - Normalized tables for symbols + asset class / tradable / index flags (e.g., `_VIX`).
  - Named lists (`universe`, `watchlist`, `priority`, `benchmarks`, sector/custom lists) and membership rules.
  - Versioning and change audit (who changed what list/symbol and when).
  - DB role isolation: who can mutate vs. read symbols and list memberships.
  - Consumption / caching strategy so `DataFeeder`, `NewsFeeder`, and `Screener` pick up updates cleanly without drift or unnecessary DB load.

---

## 2026-12-31 — End-to-end test workflow proposal (built-in fake ticker)

| # | Item | Status | Notes |
|---|------|--------|-------|
| 22 | Add a built-in fake ticker -like XXXX- to test all the stack workflow | **OPEN (pending fix / proposal, 2026-12-31)** | Synthetic ticker usable end-to-end across the stack to validate workflows safely without live market data, vendor quotas, or real record pollution. |

### 22. Add a built-in fake ticker -like XXXX- to test all the stack workflow

- **Goal:** Add a built-in synthetic/fake ticker (e.g., `XXXX`) across the stack (`DataFeeder`, `NewsFeeder`, `Screener`, `Desk`, `Registrar-Hub`, `EventHub`, `Operator`) so the full end-to-end workflow can be tested safely without relying on live market data, vendor quotas, or polluting real ticker/thesis records.

---

## 2026-12-31 — `finn submit` / `--said` audit tracking proposal (request ID)

| # | Item | Status | Notes |
|---|------|--------|-------|
| 23 | Request ID (21-character prompt hash) for `finn submit` / `--said` audit tracking | **OPEN (pending fix / proposal, 2026-12-31)** | Hash user prompt once into a 21-char `request_id` stored in the local `w7` audit log and reference it per `finn submit` call instead of repeating full prompts in `--said`. |

### 23. Request ID (21-character prompt hash) for `finn submit` / `--said` audit tracking

- **Problem:** In multi-ticker requests (e.g., asking Desk to evaluate a list of tickers in Spanish/English), OpenCode repeats the full user prompt in `--said` on every single-symbol `finn submit` call, cluttering commands and risking the 500-char `MAX_SAID` limit (`Analysts/src/finn/symbols.py`).
- **Current behavior:** `--said` is local-only (never sent to Desk `POST /v1/submissions`, which strictly requires `{"symbol": "<TICKER>"}`), is checked to contain `symbol` as a whole word (`check_said()`), is checked for `watchlist`/`favorites` (`Analysts/src/finn/writes.py`), and is stored in the local `w7` consent/approval log. Screener ideas have no `--said` argument.
- **Proposal:** Derive a 21-character request ID hash from the user's prompt (e.g., URL-safe/base62 SHA-256 prefix), store the full original prompt **once** in the local `w7` audit log under that `request_id` (running the `watchlist`/`favorites` check once against it), and reference that ID on each `finn submit` via `--request-id <id>` or `--said "req:<id> <SYMBOL>"`.
- **Optional pairing:** Combine with multi-symbol `finn submit` UX and pre-submit `universe` coverage checks in `Analysts/deploy/operator_workspace_opencode/SKILL.md` / `AGENTS.md`.

---

## 2027-01-01 — Duplicated theses review

| # | Item | Status | Notes |
|---|------|--------|-------|
| 24 | Refine / review duplicated theses | **OPEN (pending fix / review, 2027-01-01)** | Verified duplicate published theses for `COST` (2) and `MSFT` (3) in Desk outbox bundles (ingested per `cron-hub.log`). Root causes in `Desk/src/desk/pipeline.py` and `Registrar` hub schema/ingest. |

### 24. Refine / review duplicated theses

- **Goal:** Review and refine duplicated theses.
- **Observed duplicates** (from Desk outbox bundles `/tmp/opencode/unblock-live/desk/outbox/*.bundle.json`, ingested per `cron-hub.log`):
  - **COST** (2 theses):
    - `th-idea-f39d1360e30d40acb492e0d6757553f7` (`user`, `plan_date: 2026-12-28`, entry 1053.08, stop 1011.64, target 1118.45, R:R 1.58, time stop 2027-01-15)
    - `th-scr-i_c2b061666658dc54` (`system`, `plan_date: 2026-12-29`, entry 1055.00, stop 1030.00, target 1105.04, R:R 2.00, time stop 2027-01-15)
  - **MSFT** (3 theses):
    - `th-idea-51d48c335a314f30940c656cab9a51c4` (`user`, `plan_date: 2026-12-28`, entry 461.00, stop 450.00, target 480.00, R:R 1.73, time stop 2027-01-15)
    - `th-scr-i_7be9456810b6cd34` (`system`, `plan_date: 2026-12-29`, entry 460.50, stop 445.00, target 484.50, R:R 1.55, time stop 2027-01-15)
    - `th-scr-i_fa4d9f36ecc0afe3` (`system`, `plan_date: 2026-12-29`, entry 461.84, stop 454.00, target 477.83, R:R 2.04, time stop 2027-01-12)
- **Root causes:**
  1. `Desk/src/desk/pipeline.py` has no symbol-level dedup: user submissions use `sub:<submission_id>` / random `idea-<uuid>` and Screener ideas use `scr:<idea_id>`, and only already-processed `ref` keys are skipped for `system` ideas.
  2. `Registrar/src/registrar/hub_ingest.py` & `migrations/0028_hub_schema.sql` only enforce uniqueness on `bundle_sha256` and `idea_id` — no constraint on `(symbol, plan_date)` or active-thesis-per-symbol.
