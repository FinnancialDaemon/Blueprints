# Finn (FinnancialDaemon) — Design (the Blueprint)

**Status:** binding design, v1.4, 2026-12-01.

## 0. Rules of this document (read first)

1. **Single source of truth.** This document is the architecture. Component repositories, plans and any other proposal (including the earlier Gemini proposal) must conform to it, not the other way round.
2. **Frozen during development.** This file is **not edited, renamed, moved, copied-and-diverged or regenerated in any development session**, by a human or by an agent. Its location is fixed: `/Users/<user>/FinnancialDaemon/design.md`. It is kept read-only at the operating-system level.
3. **How it changes.** Only the owner changes it, in a session the owner explicitly opens as a *blueprint revision*, with a new entry in section 16. Nothing else is a revision.
4. **If work conflicts with it,** the agent or developer stops and reports the conflict to the owner. It does not work around the blueprint and does not edit it.
5. **Interface IDs** (`IF-S*`, `IF-X*`, `IF-W*`, `IF-B*`) and component IDs (`S1`…`S11`) are unique across the whole document and never reused.

Requirements come from `finn_system_requirements_specification.md` (objectives #1–#8). Where a component already exists in this directory, this design uses its real name and behaviour; the component's own docs remain the authority for its internals, and this document fixes its boundary.

---

## 1. Purpose and scope

A prediction and analysis system for short-term stock trading (maximum 3-week horizon) with ETFs as a secondary horizon. It recommends ideas, validates them into theses with executable plans, and records everything so that its own quality can be graded and later predicted.

- **Manual execution.** The owner places every real order by hand at the broker and reports the result. The system never submits orders. Automated trading (#5) is a later phase; only an interface is reserved (section 13).
- **No intraday trading.** The cadence is end-of-day plus intraday drop alerts for watched tickers.
- **Index futures are part of the data interface.** Equity-index futures (ES, NQ, YM and any root the Server owner configures) are served by DataFeeder as read-only market data and reach Workstations through the same interface as stock prices (D11).
- **Multi-user is a design constraint now.** One Server serves many Workstations. Only the first user is built and operated at first.
- **Containers:** every **Workstation** component runs in a container (section 5). **Server** components run as plain processes for now (section 4).

## 2. Principles

1. **Two planes.** The Server holds shared public data and nothing private. The Workstation holds everything private. Section 6 is the only boundary between them.
2. **The Server never learns what a user holds or thinks.** No positions, capital, theses, decisions, broker data or LLM keys of a user ever reach it, and it does not record which tickers a user reads (section 4.7).
3. **Deterministic data path, bounded LLMs.** Data collection, screening, grading, sizing and accounting are code. On the Workstation, LLMs write theses and critiques. On the Server, the only LLM is the **Server Operator (S11)**, which operates the Server and sits in no data path.
4. **Append-only record.** Ideas, theses, verdicts, decisions and outcomes are never edited, only superseded.
5. **Everything shadow-tracked.** Every thesis is graded as a simulated order whatever the verdict or the user decides.
6. **One owner per datum, one door per component.** A component's data is written only by it and read by others only through its REST API (section 4.4).
7. **Contract first.** Server and Workstation meet only through the versioned contracts of section 6.
8. **Boring infrastructure.** PostgreSQL, HTTP + SSE, cron or systemd timers. No message broker, no service mesh. Containers on the Workstation only (D1).

## 3. Topology

```
 OUTSIDE ── Workstations (other machines), owner's shell (SSH), LLM provider, data providers
   │
   │ IF-B1/B2/B3 (REST + SSE)          IF-X3 (SSH, never via the Proxy)
   ▼                                          ▼
 SERVER (this Mac, a Linux server, or WSL2; shared, public data only)
 ┌──────────────────────────────────────────────────────────────────────┐
 │ S6 Proxy (Remote mode only): the only network listener               │
 │        │ routes to loopback                                          │
 │        ▼                                                             │
 │ S2 DataFeeder :8703   S3 NewsFeeder :8701   S4 EventHub :8704        │
 │ S5 Screener   :8705                                                  │
 │        │                                                             │
 │ S1 PostgreSQL (datafeeder, newsfeeder, screener)   events.db         │
 │                                                                      │
 │ S7 Scheduler · S8 Supervisor (findaemon) · S9 Backup                 │
 │ S10 Runbook  ◄── read by ── S11 Server Operator (LLM agent, owner's  │
 │                              credential; operates S1–S9 via S8)      │
 └──────────────────────────────────────────────────────────────────────┘
 WORKSTATION (one per user): Operator · Analyst · Counsel · Waker ·
 Registrar · Predictor · portfolio ledger · local alerts · secrets
```

Two deployment modes, same code, same contracts:

| Mode | Server and Workstation | Proxy | Workstation reaches the Server at |
| :--- | :--- | :--- | :--- |
| **Local (L)** | same machine (this Mac) | not installed | `http://127.0.0.1:<port>/v1` of each service |
| **Remote (R)** | different machines | required | `https://<server>/<service>/v1` through the Proxy |

Moving from L to R changes only the base URLs and tokens in the Workstation configuration.

---

## 4. SERVER COMPONENTS

### 4.1 Runtime targets

The Server runs on any of these, with the same components and ports:

| Target | PostgreSQL | Service manager | Scheduler | Notes |
| :--- | :--- | :--- | :--- | :--- |
| **macOS (this machine)** | Homebrew `postgresql@N` started on demand (`findaemon pg start`) | `findaemon` runs each component's own CLI, no sudo | cron (does not run while the Mac sleeps and does not catch up) or launchd | TimescaleDB not installed. Jobs are idempotent, so a missed run is re-run. |
| **Ubuntu 22.04 / 24.04 server** | PGDG apt PostgreSQL 16 (+ TimescaleDB optional) | systemd system units `findaemon-*` under a dedicated non-login user, grouped by `findaemon.target` | systemd timers | The production target. Nightly backup timer included. |
| **WSL2 Ubuntu 24.04** | as Ubuntu | systemd (must be enabled in WSL) | systemd timers | Checked with `deploy/wslcheck.sh`. |

Common requirements: Python 3.12 (one virtualenv per component), PostgreSQL 16, git. No Docker, no Podman on the Server (D1).

### 4.2 Component inventory

| ID | Component | Kind | Status | Port | Own store | Role |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **S1** | PostgreSQL | infrastructure | exists | 5432, loopback / socket | the databases below | Storage for S2, S3, S5. |
| **S2** | **DataFeeder** | daemon | exists | 8703 | db `datafeeder` | Prices, quotes, earnings dates, ETF data, named lists. |
| **S3** | **NewsFeeder** | daemon | exists | 8701 | db `newsfeeder` | News items per source and ticker. |
| **S4** | **EventHub** | daemon | exists | 8704 | SQLite `events.db`, `eventhub-auth.db` | Append-only event log, SSE push, per-consumer cursor. |
| **S5** | **Screener** | daemon + jobs | **new** | 8705 | db `screener` | Shared ideas, their grades, the end-of-day marker, drop detection. |
| **S6** | **Proxy** | infrastructure | **new** | one TLS port | none | The only network door; Remote mode only. Details in the proxy spec (4.6). |
| **S7** | **Scheduler** | infrastructure | exists | — | none | cron or systemd timers that run the jobs of 4.8. |
| **S8** | **Supervisor `findaemon`** | CLI + units | exists (Screener and Proxy to be added) | — | none | Start, stop, status and check of every daemon. |
| **S9** | **Backup** | jobs | exists | — | backup directory | Nightly dump of every database and SQLite file. |
| **S10** | **Runbook** | one markdown document | **new** | — | none | Diagnostics and setup instructions for a human or an agent. |
| **S11** | **Server Operator** | LLM agent session | **new** | none (no listener) | action log | An LLM agent that diagnoses, sets up and operates the Server, using the owner's LLM credential. |

### 4.3 Profiles: what is required

| Profile | Components | Gives |
| :--- | :--- | :--- |
| **Minimal** | S1, S2, S4, S5, S7, S8, S9, S10 | Objectives #1–#3 without news: prices, earnings, shared ideas, grades, events, drop alerts. |
| **Standard** (recommended) | Minimal + **S3** | Adds news catalysts and news evidence in theses. |
| **Remote** | Minimal or Standard + **S6** and a private network | Serves other machines and other users. |

**S11 is part of every profile but inactive until the owner supplies an LLM credential and a budget.** With no credential the Server runs unchanged and the runbook is used by a human. Nothing depends on S11.

### 4.4 Rules between server components (binding)

| # | Rule |
| :--- | :--- |
| **R1** | **One owner per datum.** Only the owning component writes it. DataFeeder owns prices and earnings dates, NewsFeeder owns news, EventHub owns events, Screener owns shared ideas and grades. |
| **R2** | **One door for data.** A data component (S2, S3, S4, S5) reads another's data only through that component's REST API with a `read` token. Never database-to-database, never by reading its files. Each component's database role has no grants on another's database. **Exception, complete:** the operational components S7, S8, S9 and S11 act on processes and files with their own limited privileges (section 4.6); no data component has this power. |
| **R3** | **Notifications only through EventHub.** Publishers send facts with a `publish` token bound to one source name. Consumers read the stream with a cursor. Delivery is at-least-once; consumers deduplicate by event id. |
| **R4** | **Allowed calls, complete list** (every call between components is an interface of 4.5, 5.4 or 6). Nothing outside that list may call anything. EventHub calls no one. DataFeeder and NewsFeeder call no one except EventHub and their own external data sources. |
| **R5** | **Loopback only.** Every daemon binds `127.0.0.1`; the existing daemons refuse any other bind without TLS and have no TLS option. Only the Proxy listens on a network address. S11 has no listener. |
| **R6** | **Own tokens.** Each component has its own token store; tokens are created only at the local CLI of that component, by the owner; no network route creates one, and S11 may not create one. |
| **R7** | **No component is on another's critical path, except Screener depends on DataFeeder.** EventHub down: feeders queue facts in their local outbox and lose nothing. A feeder down: Screener's job records an incomplete run and publishes nothing. Screener, Proxy or S11 down: the others are unaffected. |
| **R8** | **Time.** Timestamps are UTC ISO-8601 with `Z`. `as_of` is a market date `YYYY-MM-DD` in the exchange's time zone (America/New_York). Provider time text is passed through and labelled by its component. |
| **R9** | **Versioning.** Every API is under `/v1`. Inside `/v1` changes are additive only. A breaking change ships as `/v2` in parallel. |
| **R10** | **No free text in events.** Events carry ids, times, numbers, flags and URLs, never article text or series. |

### 4.5 Server interfaces

**Interfaces between server components**

| ID | From → To | Protocol | Auth | Purpose | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **IF-S1** | DataFeeder → S1 | PostgreSQL | role `datafeeder` | store prices, tokens | exists |
| **IF-S2** | NewsFeeder → S1 | PostgreSQL | role `newsfeeder` | store news, tokens | exists |
| **IF-S3** | Screener → S1 | PostgreSQL | role `screener` | store ideas, grades, runs, profiles | new |
| **IF-S4** | DataFeeder → EventHub | `POST /v1/events` through the feeder's **event sink** and local outbox (cap 10,000 rows, never silent) | publish token, source `datafeeder` | announce new bars, splits, stale source | sink exists; kinds to register |
| **IF-S5** | NewsFeeder → EventHub | same | publish token, source `newsfeeder` | announce news items | sink exists; kinds to register |
| **IF-S6** | Screener → DataFeeder | `GET /v1/bars`, `/v1/quotes`, `/v1/earnings`, `/v1/lists`, `/v1/symbols`, `/v1/adjustments` | `read` token | screening, grading, drop detection | new caller |
| **IF-S7** | Screener → NewsFeeder | `GET /v1/news`, `/v1/counts` | `read` token | catalyst inputs (Standard profile only) | new caller |
| **IF-S8** | Screener → EventHub | `POST /v1/events` | publish token, source `screener` | `eod_closed`, `idea_published`, `idea_graded`, `price_drop` | new |
| **IF-S9** | S7 Scheduler → job commands | process execution of `screener run`, `screener grade`, `screener drop`, `eventhub prune`, backup and token-check jobs | OS user of the service | run jobs on time | exists / new |
| **IF-S10** | S8 Supervisor → daemons | per-component CLI (`start`, `stop`, `status`) or `systemctl`; `GET /v1/health` | OS privilege of the supervisor | start, stop, status, check | exists |
| **IF-S11** | S9 Backup → S1 and SQLite files | `pg_dump` with a read-only backup role; SQLite online backup | backup role / file access | nightly copies | exists |
| **IF-S12** | S6 Proxy → S2, S3, S4, S5 | HTTP proxy to loopback | none; passes the caller's `Authorization` header through | the network door | new |

**Interfaces of the Server Operator (S11)**

| ID | From → To | Protocol | Auth | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| **IF-S13** | S11 → S8 | `findaemon status|check|start|stop|restart` through a sudo whitelist (Linux/WSL) or the owner's shell (macOS) | OS privilege of the operator user | operate the Server |
| **IF-S14** | S11 → component health | `GET /v1/health` on each daemon (public) and the components' `status` CLI commands | none / OS | diagnose |
| **IF-S15** | S11 → logs | read-only access to component log directories and the journal of `findaemon-*` units | OS read permission | diagnose |
| **IF-S16** | S11 ← S10 | reads the runbook and the agent playbook | file read | instructions |
| **IF-S17** | S11 ↔ owner | an interactive terminal session on the Server (local or SSH). On demand only in this version | OS login | requests, reports, approvals |
| **IF-S18** | S11 → LLM provider | outbound HTTPS to the provider and model the owner configured | the owner's LLM credential (4.6, S11) | the model's reasoning |
| **IF-S19** | S11 → action log | append-only file of every command it ran and every approval asked | file append | audit |

**Interfaces to the outside, from the Server**

| ID | From → To | Protocol | Purpose |
| :--- | :--- | :--- | :--- |
| **IF-X1** | DataFeeder → market-data providers | HTTPS to hosts on the owner's allow-list | collect prices, earnings |
| **IF-X2** | NewsFeeder → news sources | HTTPS to hosts on the owner's allow-list | collect news |
| **IF-X3** | Owner → Server shell | SSH or local terminal. **Never through the Proxy.** | operate and set up |

### 4.6 Component specifications

#### S1 PostgreSQL
- One cluster, three databases: `datafeeder`, `newsfeeder`, `screener`. One role per component owning its database, plus one read-only `backup` role; no cross-database grants (R2).
- Loopback or Unix socket only. TimescaleDB is used by DataFeeder where the server has it (Ubuntu), not required.
- Provisioned by InfraSetup (`deploy/ubuntu.sh` on Linux, the Homebrew path on macOS).

#### S2 DataFeeder (exists)
- **Does:** collects daily bars, quotes (with `prev_close`), earnings dates and ETF data from the providers the owner enables; keeps named ticker lists; serves them read-only.
- **Does not:** news, indicators, scores, analysis, orders. Calls no component except EventHub.
- **API:** `GET /v1/health` (public), `/v1/bars/{symbol}` (supports `asof`), `/v1/bars`, `/v1/quotes/{symbol}`, `/v1/symbols`, `/v1/adjustments`, `/v1/lists`, `/v1/lists/{name}`, `/v1/earnings`, `/v1/earnings/calendar`, `/v1/levels`, `/v1/futures`, `/v1/lookup`. Contract: `DataFeeder/docs/datafeeder_api.md`.
- **Auth:** `Authorization: Bearer df_<id>_<secret>`, scope `read` only, lifetime at most 90 days.
- **Futures (part of the interface, D11):** equity-index futures are a second instrument type configured only at the owner's CLI (`datafeeder futures ...`). Symbols are `ROOT:FUT:YYYY-MM` (a raw contract, the only thing stored) and `ROOT:FUT:front` (an alias resolved on read by the owner's roll rule `futures.roll_days`, which has no default; unset gives 409 `front_unresolved`). They are read through the same routes as stocks (`/v1/bars/{symbol}`, `/v1/bars`, `/v1/quotes/{symbol}`) and listed by `GET /v1/futures`. Their quality is `unofficial` or `delayed`, never real time; the alias is not a continuous or back-adjusted series. Futures cannot be placed in lists, so they are never in `universe`, are never screened and never produce a shared idea.
- **Lists the Server owner must hold** (managed at its CLI): `universe` (the wide fixed list screened and readable by all), `priority` (tickers watched for drops), `benchmarks` (SPY and the others the grader uses).
- **Quote cadence is the owner's setting.** The drop detector's resolution can never be better than this cadence, and Cboe data is delayed about 15 minutes (section 10).

#### S3 NewsFeeder (exists, optional)
- **Does:** crawls the owner's enabled sources, stores items (time, source, link, tickers), serves read-only. **Does not:** sentiment, scores, analysis.
- **API:** `GET /v1/health` (public), `/v1/news`, `/v1/tickers/{symbol}/news`, `/v1/news/search`, `/v1/news/{id}`, `/v1/sources`, `/v1/lists`, `/v1/lists/{name}`, `/v1/counts`. Contract: `NewsFeeder/docs/feeds_api.md`.
- **Auth:** `Authorization: Bearer nf_<id>_<secret>`, scope `read`.

#### S4 EventHub (exists)
- **Does:** stores facts append-only, pushes each stored event over SSE, remembers each consumer's cursor so an offline consumer resumes without loss. **Does not:** judge, filter by thresholds, carry outside text, call anyone.
- **API:** `POST /v1/events` (scope publish; one source per token, only that source's registered kinds), `GET /v1/events?after=&limit=&subject=&kind=&source=&since=&until=`, `GET /v1/events/stream` (SSE; `Last-Event-ID`; heartbeat every 15 s; at most 32 open streams), `GET`/`POST /v1/cursor` (consumer = token name; forward only), `GET /v1/kinds`, `GET /v1/watch`, `GET /v1/health` (public). Contract: `EventHub/docs/eventhub.md`.
- **Auth:** `eh_...` tokens, scopes `publish`, `read`, `ack`. Ordinary users get `read,ack` only.
- **Payload limits:** at most 16 keys; values are strings (at most 512 characters), integers or booleans. **No floating-point values**: decimals travel as strings or integer basis points.
- **Retention:** manual (`eventhub prune --older-than 90d`, refuses to delete above the slowest consumer's cursor). The owner schedules it.

#### S5 Screener (new)
Conventions mirror DataFeeder and EventHub: CLI `screener [--home DIR] [--instance NAME] [--port N] run|start|stop|status`, home under `FINDAEMON_HOME`, default port **8705**, pidfile, log file, loopback bind, `GET /v1/health`, tokens at the local CLI (`screener tokens create|list|revoke|rotate|audit`).

- **Does:**
  1. Decides when the day is complete and publishes `eod_closed`.
  2. Runs the **screening pipelines** (deterministic, no model) over the `universe` list and stores **shared ideas** with a frozen quantitative snapshot. Two pipelines, kept separate: `swing` (stocks, horizon up to 15 sessions) and `longterm` (ETFs, secondary).
  3. **Grades** every shared idea against realized prices at fixed horizons, relative to the benchmark.
  4. **Detects drops** on the `priority` list and publishes `price_drop`.
  5. Serves ideas, grades, runs and profile versions read-only.
- **Does not:** write theses or plans, know any user, hold any portfolio, call any LLM, place orders, or judge a Workstation's idea. Barrier-based grading (take-profit, stop, time stop) of a concrete plan is the Registrar's job on the Workstation.
- **Politics are the owner's.** Screening rules, thresholds and drop levels are a **versioned, hashed profile** set only at the local CLI (`screener profile set|use|show|list`). Nothing is adopted by default; with no active profile, `run` and `drop` do nothing and say so.
- **Reads:** DataFeeder REST and, in Standard, NewsFeeder REST. **Writes:** its own database; EventHub (publish only).

**Tables (database `screener`)**

| Table | Content |
| :--- | :--- |
| `profiles` | `name`, `version`, `hash`, `body` (JSON), `created_at`, `active`. Append-only. |
| `runs` | `run_id`, `kind` (`screen`, `grade`, `drop`), `profile_hash`, `as_of`, `started_at`, `finished_at`, `complete` (bool), `symbols_expected`, `symbols_read`, `error`. One atomic run per (kind, profile version, as_of). |
| `ideas` | `idea_id`, `as_of`, `ticker`, `asset_class` (`STOCK`\|`ETF`), `horizon_class` (`SWING`\|`LONG_TERM`), `strategy`, `profile_hash`, `reference_price`, `snapshot` (JSON, frozen), `run_id`, `created_at`. Unique on (`as_of`, `ticker`, `strategy`, `profile_hash`). Append-only. |
| `grades` | `idea_id`, `horizon_days`, `as_of_end`, `return_pct`, `benchmark_ticker`, `benchmark_return_pct`, `excess_pct`, `mfe_pct`, `mae_pct`, `graded_at`. Unique on (`idea_id`, `horizon_days`). Horizons: 5, 10, 15 for `SWING`; 30, 90, 180, 365 for `LONG_TERM`. Append-only. |
| `drops` | `ticker`, `date`, `level`, `price`, `prev_close`, `change_bp`, `quote_ts`, `event_id`. Unique on (`ticker`, `date`, `level`). |

**Snapshot (closed set of keys):** `bars_as_of`, `close`, `adjusted_close`, `atr_pct_15`, `avg_dollar_volume`, `ema20`, `ema50`, `rel_volume`, `next_earnings_date` (or null), `earnings_within_15_sessions` (bool), `news_count_3d` (Standard only, else null), `data_refs` (the DataFeeder and NewsFeeder URLs read). Adding a key is additive within `/v1`.

**Atomic and honest runs.** A `screen` or `grade` run reads every required symbol; if any feeder read fails with anything other than 404, the run is recorded `complete=false`, **publishes nothing and stores no ideas or grades**. A 404 for a symbol is recorded as a skipped symbol with its reason. Re-running the same (kind, profile, as_of) is safe and idempotent.

**Point-in-time.** Screening for `as_of` D reads bars with `asof` set to the close of D, so no later revision leaks in. Grading reads bars later than the idea's `as_of`, never earlier ones.

**End-of-day rule.** `eod_closed` for date D is published exactly once, by `screener run`, when the benchmark's daily bar for D exists in DataFeeder and the share of `universe` symbols with a bar for D is at least the owner's configured completeness threshold. Until then the run waits (retried by the scheduler) and publishes nothing.

**Screener REST API (read-only, scope `read`)**

| Route | Returns |
| :--- | :--- |
| `GET /v1/health` (public) | `status`, `version`, `last_complete_as_of`, `active_profile` (name, version, hash) |
| `GET /v1/ideas?since=&as_of=&horizon=&ticker=&limit=&after=` | page of ideas with `next_after` |
| `GET /v1/ideas/{idea_id}` | one idea with its frozen snapshot |
| `GET /v1/ideas/{idea_id}/grades` | its grades so far |
| `GET /v1/grades?since=&horizon_days=&limit=&after=` | page of grades |
| `GET /v1/profiles` | versions and hashes (bodies included) |
| `GET /v1/runs?kind=&limit=` | recent runs with completeness |

Errors have the feeders' shape `{code, reason}`: 401 unauthenticated, 403 forbidden, 404 not_found, 422 invalid_field, 429 rate_limited. Every response carries `as_of`, `quality`, `status`.

#### S6 Proxy (new, Remote mode only)
The proxy gives the loopback daemons one network door. **Its full specification (product, configuration, certificates, network exposure) is a separate document, `docs/proxy.md`, to be written next and bound by this section.** Until then only the following invariants are fixed; the proxy spec may add detail but may not contradict them.

- **P1.** It is the only network listener of the Server (R5). It exists only in Remote mode.
- **P2.** It fronts exactly four REST APIs: DataFeeder, NewsFeeder, Screener, EventHub, one path prefix per service (`/datafeeder`, `/newsfeeder`, `/screener`, `/eventhub`), prefix stripped before proxying. A new Server API gets a path only through a blueprint revision.
- **P3.** TLS is mandatory. Plain HTTP is never served.
- **P4.** Reachable only from a private network in this version; not exposed to the open internet.
- **P5.** Method and path allow-list: read routes (`GET`, `HEAD`) plus exactly one `POST`, EventHub's `/v1/cursor`. No route that publishes, creates a token, changes a setting or administers anything is reachable through it.
- **P6.** It supports long-lived SSE responses (no buffering, no idle timeout below 60 s).
- **P7.** Service tokens stay the authentication, validated by each service. Any credential the proxy spec adds at the proxy is *additional* and never replaces service tokens.
- **P8.** It keeps no access log of paths or query strings (they contain tickers); errors only.
- **P9.** It fronts neither S11, nor the shell, nor any database, nor any admin function.
- **P10.** It holds no data and makes no decision about content.

#### S7 Scheduler
See 4.8. cron on macOS; systemd timers (`findaemon-*.timer`) on Linux and WSL.

#### S8 Supervisor `findaemon`
- `findaemon status | check | start | stop | restart [SERVICE...]`, `findaemon pg start|stop|status`, `findaemon profile apply DIR`.
- Start order: PostgreSQL, EventHub, DataFeeder, NewsFeeder, Screener, then (Remote mode) the Proxy. Stop is the reverse and verifies each process is gone.
- Where the `findaemon-*` units are installed it uses `sudo systemctl`; elsewhere each component's own CLI.
- `status` reports each daemon's instance, port and health; `check` returns PASS / WARN / FAIL / SKIP and exit 1 only on FAIL.

#### S9 Backup
- Nightly: `pg_dump` of `datafeeder`, `newsfeeder`, `screener`; a consistent copy of `events.db` and the auth databases; local retention; optional off-box copy. `restore.sh` restores a chosen night; `verify.sh` checks it. Existing unit: `findaemon-backup.timer`.

#### S10 Runbook
- One markdown file, `InfraSetup/docs/HUB_RUNBOOK.md` (to be written), agent-agnostic, read by a human or by S11. For each component: how to check it, its log, its common failures and the fix, how to restart it, how to restore from backup, how to issue and rotate a user's tokens (owner-only steps are marked). The existing `InfraSetup/docs/AGENT_PLAYBOOK.md` is its companion for setup.

#### S11 Server Operator (new)
An LLM agent that does the Server's diagnostic, setup and operating work. It is a **session on the Server**, not a daemon.

- **Needs an LLM credential.** The owner supplies provider, model, endpoint and a token or API key. The component is provider-agnostic (Claude, an OpenAI-compatible endpoint, or any other); no provider is wired in. Without a credential it is inactive and nothing else is affected.
- **Agent host.** Any agent host that can run a session with a shell, read the runbook and honour the allow-lists below (for example Claude Code or OpenCode). The host is the owner's choice and may change without touching the Server.
- **Credential custody.** Stored in the operator OS user's own home, mode 600. Never in the service user's `secrets/`, never in a log, never sent to a Workstation. Rotating it is an owner action.
- **System prompt.** Taken from the owner's prompt repository (role `sysadmin`, adapted to this design) and the runbook; versioned, with the version recorded in the action log.
- **Budget.** The owner sets a maximum cost or token budget per session. With none set, the Operator does not run (the same politics-are-the-owner's rule the Waker follows).
- **Two modes**

| Mode | Started by | May do | May not do |
| :--- | :--- | :--- | :--- |
| **Operate** (default) | the owner, on demand | `findaemon status/check/start/stop/restart`; read logs and the journal; call public `/v1/health`; run components' read-only `status` commands; read the runbook; write a diagnostic report | read any file in `secrets/`, token stores or database connection strings; create, revoke or rotate a token; change any component setting, profile or event kind; write to any database; change code or units; run a restore; open a network listener |
| **Setup** (owner present) | the owner | install, configure, upgrade, restore, and any privileged command | run a privileged command the owner has not approved; every such command is shown and approved one by one |

- **Separation.** On Linux and WSL the Operator runs as its own OS user, distinct from the service user, with a sudo whitelist for `findaemon` and read access to logs only. On this Mac the Operator may share the owner's account; there the limits above are enforced only by the agent host's allow-list, and the owner accepts that. The reasoning is in `InfraSetup/docs/role_separation.md`.
- **Audit.** Every command run and every approval asked is appended to the operator action log (IF-S19) with the session id, the prompt version and the model name.
- **Reach.** Server only. It has no access to any Workstation, holds no user data (there is none on the Server), and is not reachable from the network (P9).
- **Failure.** If the provider is unreachable or the credential is rejected, the session ends with a message; the Server is unaffected (R7).

### 4.7 Auth, tokens and privacy

- **One token per user per service**, named after the user: `df_...` (DataFeeder, `read`), `nf_...` (NewsFeeder, `read`), `eh_...` (EventHub, `read,ack`), and the Screener's (`read`). Each is created by the owner at that service's local CLI; none can write.
- **EventHub cursor identity is the token name**, so each user has an independent, durable cursor.
- **Rotation:** DataFeeder tokens live at most 90 days. The existing `findaemon-tokencheck.timer` warns before expiry. Rotation is an owner action at the local CLI.
- **What the Server records about a user:** token id, endpoint *template* (for example `GET /v1/bars/{symbol}`) and HTTP status in each service's auth database. Not the ticker path, query string or body. Service request logs are off and the Proxy has no access log (P8).
- **Publish tokens** exist only for DataFeeder, NewsFeeder and Screener, each bound to its source name, and are never given to a Workstation or to S11.

### 4.8 Jobs and schedule

All times and cadences are the owner's decision (no defaults). Every job is idempotent and safe to re-run.

| Job | Command | Owner | Needs | Cadence the owner sets |
| :--- | :--- | :--- | :--- | :--- |
| Feeder collection | internal to the daemons | DataFeeder, NewsFeeder | providers enabled by the owner | each daemon's own interval and market clock |
| End-of-day screen | `screener run` | Screener | active profile, DataFeeder healthy | weekdays after daily bars are expected; retried until `eod_closed` is published |
| Grading | `screener grade` | Screener | later bars exist | once per weekday |
| Drop check | `screener drop` | Screener | active profile with drop levels, `priority` list | every N minutes inside the market clock; N not below the DataFeeder quote interval |
| Event retention | `eventhub prune --older-than D` | EventHub | — | owner's choice, e.g. weekly |
| Backup | existing backup job | InfraSetup | — | nightly |
| Token check | existing token-check job | InfraSetup | — | daily |

### 4.9 Event catalogue

Kinds are registered once at EventHub's CLI (`eventhub kinds add NAME --keys ... --sources ...`). All are **unfiltered**; Workstations filter locally.

| Kind | Source | Subject | Ref (idempotency key) | Payload keys | Meaning |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `eod_closed` | `screener` | — | `YYYY-MM-DD` | `as_of`, `symbols_with_bar`, `universe_size` | The market day is complete in DataFeeder. |
| `idea_published` | `screener` | ticker | `idea_id` | `idea_id`, `horizon`, `strategy`, `asset_class`, `profile`, `url` | New shared idea; `url` is its Screener API path. |
| `idea_graded` | `screener` | ticker | `idea_id:horizon_days` | `idea_id`, `horizon_days`, `excess_bp` (integer), `url` | A grade is available. |
| `price_drop` | `screener` | ticker | `date:ticker:level` | `price` (string), `prev_close` (string), `change_bp` (integer, negative), `level`, `quote_ts` (string), `list` | A ticker on `priority` first crossed a configured drop level that day. |
| feeder kinds | `datafeeder`, `newsfeeder` | ticker | as registered | as registered | New bar, split, stale source, news item: whatever the feeders already register. |

### 4.10 Layout, secrets, backups

Under `FINDAEMON_HOME` (default `~/.findaemon`): one directory per component (`datafeeder/`, `newsfeeder/`, `eventhub/`, `screener/`), each with `instances/<name>/` holding its databases or SQLite files, `run/<name>.pid`, `logs/<name>.log`; and `secrets/` (mode 700; token files and connection strings mode 600). One OS user owns the service processes (on Linux production a dedicated non-login user; on this Mac the owner's account). Code and units are not writable by the service user. The operator action log lives in `logs/operator/`, readable by the owner, append-only for the Operator.

### 4.11 Mode L on this machine

When Server and Workstation share this Mac: Profile Minimal or Standard, no Proxy, all contracts of section 6 used as-is over loopback. The owner's own Workstation tokens are created like any other user's, so a later move to Mode R is a configuration change only. When the Mac sleeps, feeders and jobs stop; collection resumes on wake, the scheduler re-runs the jobs, and EventHub cursors give the Workstation a gapless catch-up.

### 4.12 Operations: diagnostics and setup

- **Setup:** `InfraSetup/setup.sh` (wizard, `--dry-run` supported); the Ubuntu server path is `./setup.sh --profile server`. S11 may drive it in Setup mode with the owner's approvals.
- **Daily operation:** `findaemon status` and `findaemon check`; health at `http://127.0.0.1:<port>/v1/health`; logs under `FINDAEMON_HOME/<component>/instances/<name>/logs/`.
- **Who does it:** the owner by shell (IF-X3), or S11 in Operate mode on the owner's request (IF-S17). Both follow the runbook (S10).
- **There is no network admin interface.** Starting, stopping and reading logs of Server components is possible only from a shell on the Server machine.

### 4.13 Required work, and what is not verified

**To build or change (nothing here exists yet):**
1. **Screener** (S5): the whole component with install and setup scripts, tests and README, following the feeders' conventions.
2. **Extraction** of the earnings filter and sector radar logic from Analysts into Screener's pipelines. Until then the Server has no shared ideas.
3. **Register** the four new event kinds and the feeders' kinds at EventHub; create the publish tokens; configure the feeders' event sinks.
4. **findaemon:** add `screener` (and the Proxy) to the start, stop, status and check lists and to the systemd target.
5. **Proxy spec** `docs/proxy.md` and its configuration, bound by section S6.
6. **DataFeeder lists** `universe`, `priority`, `benchmarks` created and populated by the owner.
7. **Runbook** `HUB_RUNBOOK.md`.
8. **Server Operator** setup: operator OS user, sudo whitelist, action log, budget setting, agent-host configuration, system prompt.
9. **User onboarding script:** creates the four tokens for a named user and prints the Workstation configuration block.

**Not verified yet (must be proven before relying on it):**
- That every existing client (Analysts, Registrar, MCP servers, waker) accepts a base URL containing a path prefix.
- The `findaemon-*` units and the server path on a real Linux host (the existing smoke document says nothing was run there).
- WSL2 networking for Remote mode (port forwarding or mirrored networking).
- The feeders' event sink publishing end to end into EventHub on real data.
- That `eventhub prune` is built as documented.

---

## 5. WORKSTATION COMPONENTS

### 5.1 Packaging rules (binding)

1. **Every Workstation component runs inside a container** (OCI images, Docker or Podman). The Workstation is delivered only as containers. Running components natively is a development convenience, not a supported deployment.
2. **The LLM provider and the agent host are the user's choice, and neither is a component of the system.** The blueprint fixes only the **Agent Interface** (IF-W10) that every agent host uses. No provider and no agent host is wired in. The user may use Claude, Gemini, an OpenAI-compatible endpoint, a local model, and any agent host that can use the Agent Interface (for example Claude Code or OpenCode).
3. **Two containers, no more:**

| Container | Holds | Persistent state |
| :--- | :--- | :--- |
| **`finn-workstation`** | W1–W11 (everything except the database) | volume `analysts-home`, volume `events-local`, volume `workspace`, read-only secrets |
| **`finn-pg`** | W12 (PostgreSQL for the Registrar) | volume `registrar-pgdata` |

4. **Inside `finn-workstation`** PID 1 is a small init that runs exactly three long-lived processes: the Scheduler (W11), the Waker (W5) and the Local EventHub (W6), plus the Local Alerts consumer (W10). Everything else is a command run on demand by those processes or through the Agent Interface.
5. **Agent placement is the user's choice. Two are supported, with the same interface:**
   - **Placement A:** the agent host runs on the user's machine, outside the containers, and reaches the components with `exec` into `finn-workstation` (IF-W10).
   - **Placement B:** the user adds the agent host to a derived image through the documented extension point of `finn-workstation`; the Waker's launcher and the interactive Operator then run inside the container.
6. **Hardening:** non-root user, read-only root filesystem except the declared volumes, no published ports, no Docker socket, no host paths beyond the declared volumes, secrets mounted read-only as files and never as environment variables or image contents. Outbound network only to the Server base URLs, the user's LLM endpoints and the user's notification endpoint.
7. **Images** are built from the component repositories' pinned lock files. One manifest, `compose.workstation.yml` (to be written), starts the whole Workstation.

### 5.2 Components that run exclusively on the Workstation

| ID | Name | Kind | Status | Container |
| :--- | :--- | :--- | :--- | :--- |
| **W1** | **Operator Kit** | role, skills, permissions, workspace generator | exists (Claude Code only today) | `finn-workstation` |
| **W2** | **Analyst** | agent role | exists | `finn-workstation` (runs in the agent host) |
| **W3** | **Counsel** | agent role | exists | `finn-workstation` (runs in the agent host) |
| **W4** | **Analysts Toolkit** | CLI, read-only MCP server, SQLite store | exists | `finn-workstation` |
| **W5** | **Waker** | daemon | exists | `finn-workstation` |
| **W6** | **Local EventHub** | daemon, a second instance of EventHub | exists as software; this instance is new | `finn-workstation` |
| **W7** | **Registrar** | CLI jobs and library | exists | `finn-workstation` |
| **W8** | **Predictor** | batch jobs inside the Registrar repo | exists (baselines) | `finn-workstation` |
| **W9** | **Portfolio Ledger** | module of the Registrar | partial: orders exist; portfolio definitions to build | `finn-workstation` |
| **W10** | **Local Alerts** | daemon | **new** | `finn-workstation` |
| **W11** | **Workstation Scheduler** | daemon | **new** | `finn-workstation` |
| **W12** | **Registrar Database** | PostgreSQL | exists as software; container packaging new | `finn-pg` |

Not components, but part of the Workstation's surroundings and owned by the user: the **agent host** and **LLM provider** (rule 2), optional **local model runtimes** (for example Ollama) reached by endpoint, and the user's **broker**, which the system never touches.

### 5.3 Component specifications

#### W1 Operator Kit
- **Description:** the user's only interface (#7). Not an LLM: it is the role instructions, skills, tool permissions and a generated workspace that make the user's chosen agent act as the Operator. It is agent-host neutral at its core (plain instructions and the skill files); thin adapters translate permissions for each agent host (today only Claude Code; others to build).
- **Objectives:** #7 and its areas 7B (present theses), 7C (route user ideas to analysis), 7D (portfolio operations and reporting: record the user's decision, record manual order reports, produce reports); the user-facing steps of WF1 and WF2; guarantee that every decision is recorded.
- **Does:** present each thesis with the Analyst's view beside Counsel's; submit user and third-party ideas; record accept or reject with the user's own words and reason; record order reports after reading every number back and getting an explicit yes; produce reports; report the status of the Workstation's own components.
- **Does not:** place orders, create tokens, change the user's politics, read secrets, write to the Server.
- **Interfaces:** IF-W10 (agent host), IF-W11 (workspace), IF-W1 (tools).

#### W2 Analyst
- **Description:** the agent role that analyses an incoming idea and either discards it with a reason or drafts a falsifiable thesis with a plan.
- **Objectives:** #2 (accept ideas from the Screener, the user and third parties; discard or validate; plans with entry, exit, expected profit, risk/reward and executability within the portfolio's horizon, 3 weeks maximum for swing); #1 on the user's side, by evaluating the Server's shared ideas against the user's portfolios.
- **Does:** reads Server data (IF-W6) and the user's notes; drafts theses, never final.
- **Does not:** record a Counsel verdict, record the user's decision, touch orders or any Server write route.
- **Interfaces:** IF-W3 (started by the Waker), IF-W6, IF-W4 (writes drafts through the Toolkit).

#### W3 Counsel
- **Description:** the reviewing agent role, from a different vendor than the Analyst, holding a veto.
- **Objectives:** #2 quality (honest assessment before the user sees a thesis); #3 (the verdict is stored before the outcome is known).
- **Rules:** at most two revision rounds; verdict is one of `approve`, `require_changes`, `reject`, with concerns and reasoning; "approve" means well formed and honestly assessed, never a recommendation to trade.
- **Interfaces:** IF-W3, IF-W4, IF-W6.

#### W4 Analysts Toolkit
- **Description:** the deterministic side of the Analyst, Counsel and Operator roles: the append-only working-copy store (SQLite), the `analysts` CLI, the read-only MCP server, the plan-card renderer and the filing outbox. All politics (settings, limits, rules, launcher) live here and are changed only by the user at the CLI.
- **Objectives:** #2 and #3: store draft theses, versions, Counsel verdicts and the user's decisions; produce the plan card; hand every thesis to the Registrar.
- **Does:** enforces the thesis and plan format and lifecycle; keeps the outbox and its receipts; serves the read-only tools.
- **Does not:** call any LLM, place or record real orders, call any Server write route.
- **Interfaces:** IF-W1, IF-W4, IF-W5, IF-W10, IF-W19, IF-W6.
- **Store:** `analysts.db` in volume `analysts-home`.

#### W5 Waker
- **Description:** a client that consumes events and starts agent sessions by the user's rules.
- **Objectives:** make WF2 automatic (an `idea_published` event leads to an Analyst session) and make the user's requests reach the Analyst, under the user's budget.
- **Rules:** with no limits, no rule and no launcher, nothing wakes; all numbers are the user's; one launcher per profile; the launcher is a command that receives the prompt on stdin and starts the user's agent host.
- **Inputs:** the Server stream (IF-W2) and the Local EventHub (IF-W18).
- **Interfaces:** IF-W2, IF-W18, IF-W3.

#### W6 Local EventHub
- **Description:** a private instance of the same EventHub software, listening on `127.0.0.1:8714` inside `finn-workstation`, never published outside the container.
- **Objectives:** carry the user's private events, which must never reach the Server: user ideas and requests, the Registrar's `thesis_filed`, `filing_ingested`, `job_failed`, the Scheduler's messages. Gives the Waker one uniform way to be woken.
- **Rules:** identical to EventHub (S4): registered kinds, tokens created at the local CLI, no free text beyond the documented message field.
- **Interfaces:** IF-W18, IF-W19.

#### W7 Registrar
- **Description:** the permanent append-only journal of ideas, theses, the evidence behind them, Counsel's verdicts, decisions, the real orders the user reports, and shadow-tracked simulated orders, with deterministic outcome labelling against a benchmark.
- **Objectives:** #3 (record everything, whether accepted, rejected, skipped or discarded; trace which ideas became theses and which were profitable) and the dataset for #4.
- **Does:** ingests filing bundles from the Toolkit; shadow-tracks every filed version automatically; grades realized prices point-in-time; compares the user's real result with the simulated one; produces the track record and the go-live gate.
- **Does not:** predict, place orders or decide.
- **Interfaces:** IF-W1, IF-W5, IF-W6, IF-W7, IF-W19, IF-W20.

#### W8 Predictor
- **Description:** replay, walk-forward evaluation and scoring over the Registrar's labelled data. Baselines first (null, rules); a learned model only when enough closed records exist.
- **Objectives:** #4: improve thesis validation and plan generation once sufficient data exists.
- **Rules:** a score is advisory and never replaces the Counsel veto or the user's decision; every score records the model version.
- **Interfaces:** IF-W15 (reads the journal), IF-W16 (score made available to the Analyst).

#### W9 Portfolio Ledger
- **Description:** the user's portfolios and the orders and fills they report manually. Each portfolio has its own horizon, return target and risk rules.
- **Objectives:** #5 manual mode (track portfolios without any broker interface), 7D, and the multiple-portfolio requirement of the general purpose.
- **Status:** order reporting exists in the Registrar; **portfolio definitions (horizon, return target, risk rules, cash) are to be built.**
- **Interfaces:** IF-W1, IF-W20.

#### W10 Local Alerts
- **Description:** turns Server `price_drop` events into a notification when the ticker is held or has a pending plan.
- **Objectives:** the sudden-intraday-drop requirement: the information reaches the user in a timely way even when no agent is open.
- **Does:** consumes the Server stream (IF-W8), asks the Registrar which tickers are held or pending (IF-W20), and sends a message with price, percent move, the plan's stop and the latest news item id.
- **Channels (the user's choice, none by default):** `ntfy` and a generic webhook over HTTPS, plus a local alerts feed file. A container cannot raise a native desktop notification; a native one needs an optional helper on the host that reads the feed file. That helper is outside the system.
- **Limits:** no more timely than the Server's detection (section 10).
- **Interfaces:** IF-W8, IF-W20, IF-W13.

#### W11 Workstation Scheduler
- **Description:** a small in-container scheduler that runs the Workstation's recurring jobs, replacing host cron.
- **Objectives:** run the Registrar's jobs (filing ingest, shadow tracking, labelling, track record, Predictor jobs) and the Toolkit's daily scan request, on the user's schedule.
- **Rules:** no default schedule; every job is idempotent; a missed run (laptop asleep, container stopped) is simply run on the next start.
- **Interfaces:** IF-W12.

#### W12 Registrar Database
- **Description:** PostgreSQL 16 in its own container with the Registrar's separate roles, created by an init script, data in `registrar-pgdata`.
- **Objectives:** durable, role-separated storage for #3.
- **Rules:** no published port; only W7 and W8 connect; one volume; dumped by the user's backup command.
- **Interfaces:** IF-W7.

### 5.4 Workstation interfaces

IDs `IF-W1`–`IF-W9` keep the meaning given in v1.2; component names are updated to section 5.2.

| ID | From → To | Protocol | Purpose | Status |
| :--- | :--- | :--- | :--- | :--- |
| **IF-W1** | W1 Operator Kit → W4 and W7 | the `analysts` and `registrar` CLIs and the read-only `analysts` MCP server, by allow-list | present theses, record decisions, report orders | exists |
| **IF-W2** | W5 Waker ← Server EventHub | IF-B2 | learn of shared-idea and market events | exists (config points at the Server) |
| **IF-W3** | W5 Waker → agent host | the launcher: a user-set command started with the prompt on stdin | wake the Analyst, Counsel or Operator under the user's rules and budget | exists |
| **IF-W4** | W2 Analyst ↔ W3 Counsel | through W4's store and CLI (`thesis request-counsel`, `counsel record`) | review with veto | exists |
| **IF-W5** | W4 → W7 | filing outbox: bundle files with an envelope (`instance_id`, count, `bundle_sha256`), receipts returned; W7 never opens W4's database | file theses | exists |
| **IF-W6** | W2, W3, W4, W7 → Server | IF-B1 | prices, news, shared ideas | exists (config points at the Server) |
| **IF-W7** | W7, W8 → W12 | PostgreSQL over the private container network | the journal | exists |
| **IF-W8** | W10 Local Alerts ← Server EventHub | IF-B2, `price_drop` | notify | new |
| **IF-W9** | W2, W3, W1 (through the agent host) → LLM providers | outbound HTTPS with the user's credentials | reasoning | exists |
| **IF-W10** | **Agent host ↔ `finn-workstation`: the Agent Interface** | (a) MCP over stdio: `exec -i finn-workstation analysts mcp`, read-only; (b) allow-listed CLI commands through `exec`. Placement A from outside the container, Placement B from inside. The same commands and tools in both. | the only way any agent reaches any component | exists as CLI and MCP; the `exec` packaging is new |
| **IF-W11** | W1 → agent host workspace | files generated into volume `workspace` (neutral instructions plus per-host adapters) | configure any agent host as the Operator | exists for Claude Code; adapters to build |
| **IF-W12** | W11 → job commands | process execution inside the container | run recurring jobs | new |
| **IF-W13** | W10 → notification channels | HTTPS to `ntfy` or webhook; append to the alerts feed file | notify the user | new |
| **IF-W14** | containers ↔ host | volumes, read-only secret files, no published ports, no Docker socket | persistence and secrets | new |
| **IF-W15** | W8 ← W7 | reads labelled outcomes through the Registrar's read interface | training and evaluation | exists |
| **IF-W16** | W2 Analyst ← W8 | a score for a candidate through the Registrar or Toolkit read interface | advisory score in thesis validation | to build |
| **IF-W17** | W1 Operator Kit → W5, W6, W10, W11, W12 | one `status` command through the Agent Interface that reports the health of the Workstation's own components | report Workstation health to the user | to build |
| **IF-W18** | W5 Waker ← W6 Local EventHub | the same stream and cursor API as IF-B2, on `127.0.0.1:8714` | wake on private events | exists as software |
| **IF-W19** | W4, W7, W11 → W6 | `POST /v1/events` with publish tokens bound to their source names | announce user ideas, filings, job failures | to configure |
| **IF-W20** | W10, W9 ↔ W7 | the Registrar's read commands (held, pending, orders) and the order-report command | held and pending tickers, order records | exists |

### 5.5 Workstation rules (binding)

| # | Rule |
| :--- | :--- |
| **WR1** | Components call each other only through the interfaces of 5.4. No component reads another's database or files. Only W7 and W8 connect to W12. |
| **WR2** | An agent reaches the system only through the Agent Interface (IF-W10). It holds no database connection, no token file and no Docker socket. |
| **WR3** | Private events go only to the Local EventHub (W6). Nothing private is ever published to the Server's EventHub; the Workstation's only write to the Server is its own cursor (IF-B3). |
| **WR4** | Every politic (limits, rules, launcher, capital, risk percentages, alert channels, schedules) is set by the user at the CLI, has no default, and unset means the component does nothing. |
| **WR5** | Tokens, LLM credentials and notification endpoints exist only as read-only secret files mounted into `finn-workstation`. |
| **WR6** | Every thesis, verdict, decision and outcome is appended, never edited. |
| **WR7** | The system never submits an order. The user places orders by hand and reports them. |

### 5.6 Required work and what is not verified

**To build or change:**
1. Containerize: Containerfile for `finn-workstation`, `compose.workstation.yml`, `finn-pg` with the Registrar's roles created by an init script, volumes, secrets mounts, hardening of 5.1, and the extension point for Placement B.
2. **Local EventHub (W6):** second EventHub instance on port 8714, kinds registered, tokens issued; Toolkit and Registrar publish to it; Waker consumes both hubs. Today `analysts idea submit` and `idea request` publish to the single EventHub, which would send private user ideas to the Server; this must be redirected to W6.
3. Point the Waker, Toolkit, Registrar and MCP servers at the Server base URLs and tokens (IF-W2, IF-W6).
4. **Operator Kit adapters** for agent hosts other than Claude Code.
5. **Local Alerts (W10)** and **Scheduler (W11)**.
6. **Portfolio definitions (W9):** horizon, return target, risk rules, cash, per portfolio.
7. **IF-W16:** a path for the Predictor's score to reach the Analyst.
8. Remove the earnings filter and sector radar from the Toolkit once they live in the Screener (4.13 item 2).

**Not verified yet:**
- That a container can reach the Server in Mode L, where every Server daemon binds only `127.0.0.1` on the host (Docker Desktop on macOS may; Linux needs host networking or the Proxy).
- That `analysts mcp` over `exec -i` works with the target agent hosts, and that their permission models work inside Placement B.
- That the Registrar's role-separated PostgreSQL setup can be created by an init script in `finn-pg`.
- That the Waker handles two hubs with independent cursors.
- That `ntfy` and webhook delivery behave as needed from inside the container.

## 6. Server–Workstation boundary (the contract)

Everything a Workstation may do to the Server is on this page.

| ID | Interface | Detail |
| :--- | :--- | :--- |
| **IF-B1** | **Pull (REST).** Read-only. | Mode L `http://127.0.0.1:<port>/v1`; Mode R `https://<server>/<service>/v1` through S6. Services and routes: DataFeeder (bars with `asof`, quotes, symbols, adjustments, lists, earnings, earnings calendar, levels, futures); NewsFeeder, Standard profile (news, per-ticker news, search, item, sources, counts); Screener (ideas, idea detail, grades, profiles, runs); EventHub (events list, kinds). Auth: the user's per-service read token. |
| **IF-B2** | **Push (SSE).** | EventHub `GET /v1/events/stream` with `Last-Event-ID`. Auth: the user's `eh_` token. Kinds in 4.9. |
| **IF-B3** | **Cursor.** | EventHub `GET`/`POST /v1/cursor`: the only write a Workstation may make to the Server, and it concerns only its own position. |

**Rules**
1. **Workstations never write to the Server**, except IF-B3. No route lets a Workstation publish, create tokens, change settings or administer anything.
2. **Workstations declare no interest.** The Server covers a wide fixed universe, so a user pulls what they want without subscribing and the Server does not record which tickers they read (4.7). The `priority` list for drop detection is managed by the Server owner.
3. **Events carry ids and URLs; bulk data is pulled** (R10).
4. **Versioned.** Every API is `/v1`; breaking changes arrive as `/v2` alongside.
5. **Each user has their own tokens**, read-only, one per service.
6. **Third-party and user ideas stay on the Workstation.** An opt-in anonymized contribution channel is not part of this version.

## 7. Data ownership

| Data | Lives on | Notes |
| :--- | :--- | :--- |
| Prices, ETF data, index futures, earnings dates, news | Server (DataFeeder, NewsFeeder) | Shared. Subject to the data-provider licence (D2). |
| Shared ideas, snapshots, grades, profiles, runs | Server (Screener) | Public, reproducible, append-only. |
| Events | Server (EventHub) | Retained until the owner prunes. |
| Operator action log | Server | Owner-readable. |
| User ideas (own and third-party), notes | Workstation | Personal. |
| Theses, plans, Counsel verdicts, decisions and reasons | Workstation (Registrar) | Personal, append-only. |
| Portfolios, orders, fills, capital, risk settings | Workstation | Never leaves it. |
| Shadow tracking and outcomes of personal theses | Workstation | Computed locally from Server prices. |
| Prediction models trained on personal data | Workstation | A baseline trained on shared grades may be downloaded. |
| User LLM keys, broker credentials, tokens | Workstation | Never leave it. |
| Server Operator's LLM credential | Server (operator user's home) | The owner's; never leaves the Server. |

## 8. LLM placement

| Role | Plane | Model | Purpose | Credential |
| :--- | :--- | :--- | :--- | :--- |
| **Server Operator (S11)** | Server | owner's choice, provider-agnostic | Diagnose, set up and operate the Server | the owner's, kept on the Server, budget-capped |
| Operator | Workstation | user's choice | Interface, presentation, routing, local operations | the user's, on the Workstation |
| Analyst | Workstation | user's choice | Write or discard theses | the user's |
| Counsel | Workstation | different vendor than the Analyst | Review with veto | the user's |

No LLM is in any Server data path: nothing the Server publishes depends on a model. Server-side news enrichment by a model was considered and rejected (D3). Each Workstation role's provider, model and prompt version are recorded with every thesis it produces. On the Workstation the provider and the agent host are the user's choice and are not components (section 5.1, rule 2).

## 9. Multi-user model

- **Identity:** one token per user per service (4.7), created at the Server's local CLIs.
- **Isolation by placement:** the Server stores nothing personal, so there is nothing to isolate. Each user's database, LLM keys and portfolios live on their own machine.
- **Fairness:** each service's per-token rate limits; Screener results are computed once for all users, so Server load does not grow with the user count.
- **Independence:** each user chooses their own LLMs, portfolios, horizons, return targets and broker or manual mode.
- **Onboarding:** the owner runs the onboarding script (4.13 item 9), gives the user the Proxy address and four tokens, and the user installs the Workstation package and enters them. Nothing is created on the Server except the tokens.
- **Out of scope for now:** federated or community training, shared third-party idea pools, billing, internet-facing exposure.

## 10. Workflows

**WF1 — user idea.**
1. The user gives the Operator an idea (own or third-party). It is recorded with a frozen evidence snapshot pulled from the Server.
2. The Analyst either discards it (reason stored) or drafts a thesis with a plan; Counsel reviews with veto; the verdict is stored.
3. The Operator presents the result. The user accepts or rejects with a reason.
4. Accepted plan: the user places the order by hand and reports it through the Operator; the Registrar records it.

**WF2 — system ideas.**
1. When the day is complete the Screener publishes `eod_closed`, runs the screen, stores shared ideas and publishes `idea_published` for each.
2. The Workstation's Waker, under the user's rules and budgets, has the Analyst evaluate them against the user's portfolios, producing theses or recorded discards.
3. When the user opens the Operator it presents ready theses; the user accepts or rejects each.

**Logging (both workflows).** Every idea, discard, thesis version, verdict, decision with reason, real order report and shadow outcome is recorded append-only. Accepted, rejected, skipped and discarded all continue to be graded, so the dataset for #4 contains the counterfactuals.

**Intraday drop.** `screener drop` reads quotes of the `priority` list and, for each ticker whose price against `prev_close` first crosses a configured level that day, publishes `price_drop`. Each Workstation matches it against its own held and pending tickers and raises a local alert with price, percent move, the plan's stop and the latest news item id. No broker is involved; acting on the stop is manual. **Limits:** detection latency is at least the DataFeeder quote interval plus the provider delay (Cboe about 15 minutes); this is not real-time and not suitable for execution.

## 11. Requirement traceability

| Objective | Where it is met |
| :--- | :--- |
| #1 recommendations | Screener (shared ideas) on the Server; Analyst on the Workstation. |
| #2 plans and thesis validation | Analyst + Counsel on the Workstation, stored in the Registrar. |
| #3 record everything | Registrar (personal); Screener ideas and grades (shared). |
| #4 prediction | Predictor in the Registrar fed by #3; shared grades give a baseline. |
| #5 automation, manual mode | Manual mode is the system today. Algo engine interface reserved (section 13). |
| #6 multi-user | Sections 2, 3, 4.7, 6, 7, 9. |
| #7 Operator, 7A | Workstation Operator for the user's side; Server Operator (S11) with the runbook (S10) for the Server. |
| #7 7B–7D | Operator with Registrar and portfolio ledger. |
| #8 ETF horizon | Screener `longterm` pipeline on the Server; long-term plan type on the Workstation. |
| Event distribution | EventHub stream (4.9). |
| Drop visibility | `price_drop` event and local alerts (section 10). |
| Containers | Workstation: all components in two containers (section 5). Server: none for now (D1). |

## 12. Build order

Aligned with the owner's priority: make suggest, evaluate and grade work first.

1. **Mode L baseline.** Server (Standard profile) and Workstation on this Mac through the real contracts. Register event kinds and sinks; build Screener with the `swing` pipeline and grading; Analyst, Counsel, Operator, Registrar end to end.
2. **Workstation packaging.** Containerize the Workstation (5.6 item 1), Local EventHub, Operator Kit adapters. The Workstation is delivered only as containers.
3. **Drop detection and local alerts.**
4. **Server Operator and runbook** (S10, S11).
5. **Mode R.** Proxy spec and configuration, onboarding script, move the Server to a Linux or WSL2 host; verify the "not verified" items of 4.13.
6. **Prediction (#4)** once enough graded records exist.
7. **ETF horizon (#8).**
8. **Second user** (after D2 is resolved).
9. **Automation (#5)** only when the system is mature.

## 13. Reserved interfaces (not built)

- **Broker and algorithm engine.** A future `OrderIntent` with a risk check in front of any broker adapter, and a plugin contract for algorithms, reserved so the Registrar's order model can accept automated fills later. No code until the owner decides.
- **Scheduled Server Operator runs.** S11 is on demand only in this version.

## 14. Non-goals

Intraday trading, automatic order submission, any user data on the Server, any LLM inside a Server data path, containers on the Server, an agent host or LLM provider wired into the Workstation, a message broker, a network admin interface, internet-facing exposure, custody of funds or credentials.

## 15. Decisions

**Closed**
- **D1 — Containers:** the Workstation runs entirely in containers (two: `finn-workstation`, `finn-pg`); the Server uses none for now and every Server component is a plain process.
- **D9 — Agent and LLM on the Workstation:** the user's choice; neither is a component. Only the Agent Interface (IF-W10) is fixed; two placements (A outside, B inside the container) are supported.
- **D10 — Private events:** the Workstation runs its own Local EventHub (W6); nothing private is published to the Server.
- **D3 — Server-side news enrichment by a model:** rejected.
- **D4 — LLM on the Server:** allowed and planned as one component, the Server Operator (S11). Provider-agnostic, owner-supplied credential, budget-capped, outside every data path, inactive without a credential. The earlier rule against running Claude on the Server is withdrawn; the choice of provider and agent host is the owner's.
- **D6 — Screener:** new component, port 8705, owns shared ideas and grades, deterministic, profile versioned and hashed, owner's politics.
- **D7 — Event kinds:** snake_case names, no floating-point payload values.
- **D8 — Proxy:** a component (S6) with invariants P1–P10 fixed here; its product, configuration, certificates and network exposure are specified in `docs/proxy.md`.

- **D11 — Futures:** equity-index futures are in the Server–Workstation interface as read-only market data (section 4.6 S2). Their routes cross the Proxy (`docs/proxy.md`).

**Open**
- **D2 — Data licence:** check whether the data providers' terms allow serving data to other users. This includes the futures source (the `yahoo` adapter is unofficial and its terms forbid automated access). If not, the Screener and the Proxy serve derived features and signals only, or each user supplies their own provider key. Must be resolved before the second user (build step 7).
- **D12 — Futures in theses and portfolios:** this revision puts futures data in the interface only. Whether theses, plans or portfolios on futures are supported is not decided and needs the owner's answer.

## 16. Version history

- **v1.0 — 2026-12-01.** Initial binding design.
- **v1.1 — 2026-12-01.** Added section 4 SERVER COMPONENTS: runtime targets, inventory, profiles, inter-component rules, per-component specifications, Screener design, jobs, event catalogue, operations, required work.
- **v1.2 — 2026-12-01.** Blueprint frozen during development (section 0). Withdrew the no-LLM-on-Server rule; added the Server Operator (S11) with credential custody, modes, budget and audit. Replaced the Gateway by the Proxy (S6) with binding invariants P1–P10 and details deferred to `docs/proxy.md`. Added the complete interface catalogue with unique IDs (IF-S, IF-X, IF-W, IF-B) across Server, Workstation and boundary. Removed the Caddy decision.
- **v1.3 — 2026-12-01.** Replaced section 5 with WORKSTATION COMPONENTS: packaging rules (all Workstation components in two containers; agent host and LLM provider are the user's choice), twelve components W1–W12 with description, objectives and interfaces, Workstation interfaces IF-W1–IF-W20, rules WR1–WR7, required work and unverified items. Added the Local EventHub so private events never reach the Server. Containers: Workstation yes, Server not for now (D1).
- **v1.4 — 2026-12-01.** Futures added to the blueprint: data scope (section 1), DataFeeder futures symbols and rules (S2), IF-B1 route list, data ownership, decision D11; D2 extended to the futures source; D12 opened (futures in theses and portfolios).
