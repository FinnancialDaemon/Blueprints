# Finn (FinnancialDaemon) — Design (the Blueprint)

**Status:** binding design, v2.1, 2026-12-07 (v2.0 of 2026-12-03 is archived read-only at `Blueprints/archive/design_v2.0.md`, sha256 `7a9960f2bbb7767865be3934bcb2a965462b5149d62d714694adcbf3c185bfb6`). Adopted by the owner in a session opened as a *blueprint revision*; it replaces v1.4, which is archived read-only at `Blueprints/archive/design_v1.4.md` (sha256 `a425d731f9bc047723b5cdf56dc3b243b132ffd93872dad800d5b7c7b3bba2d7`). No decision is open in this revision (section 15); the owner's numbers stay unset by design.

**What v2.0 changes, in one paragraph.** Thesis authoring moves from the Workstation to the Server. A new **Desk (S12)** runs the Analyst and Counsel LLM roles under the owner's credential and a hard budget, a deterministic **Validator** bounds every model output, and a **second Registrar instance (S13)** keeps the shared, append-only thesis record and shadow-tracks every thesis against a benchmark. Approved theses are portfolio-blind and public to every user. The Workstation keeps everything personal: the Operator, the portfolio ledger, a deterministic fit check and position sizer, decisions, manual order reports, and local alerts. A user's own ideas reach the Server only by an explicit, consented submission. The decisions of `DECISIONS.md` (D2, D12, A6, B6, D13–D21) are folded in. Section numbers are kept from v1.4 so the two can be compared side by side.

**What v2.1 changes, in one paragraph.** (Revision opened by the owner on 2026-12-07; every change below is an owner decision recorded in `DECISIONS.md`.) **Install modes A, B and C** with a single prefix, `/opt/FinnDaemon-<version>` on the Server and `$HOME/FinnDaemon` on the Workstation, everything inside the prefix, three OS users in mode A, PostgreSQL left at its system default (4.10, 4.14, D42); the names become `finndaemon` (D43). The **Predictor moves to the Server** as a new component, S14, with its own REST API and a new `<user>.predictor` token (D33 closed, D44; W8, IF-W15 and IF-W16 retired). The **Desk may run its two roles through an API or an agent CLI** (D45). **Registrar-Hub** tracking rules ship as a new labeller rule version with the interfaces unchanged (D46). New rule **R13: no interface changes without the owner's approval**. D34 is confirmed and no decision is left open. Section numbers and IDs are kept; retired IDs stay listed.

## 0. Rules of this document (read first)

1. **Single source of truth.** This document is the architecture. Component repositories, plans and any other proposal must conform to it, not the other way round.
2. **Frozen during development.** This file is **not edited, renamed, moved, copied-and-diverged or regenerated in any development session**, by a human or by an agent. Its location is fixed: `/Users/<user>/FinnancialDaemon/design.md`. It is kept read-only at the operating-system level (mode 444). The copy in the `Blueprints` repository is a mirror; on a revision the canonical file is updated first and re-copied in the same commit.
3. **How it changes.** Only the owner changes it, in a session the owner explicitly opens as a *blueprint revision*, with a new entry in section 16. Nothing else is a revision.
4. **If work conflicts with it,** the agent or developer stops and reports the conflict to the owner. It does not work around the blueprint and does not edit it.
5. **Interface IDs** (`IF-S*`, `IF-X*`, `IF-W*`, `IF-B*`) and component IDs (`S1`…, `W1`…) are unique across the whole document and never reused. A retired ID stays listed as retired.

Requirements come from `finn_system_requirements_specification.md` (objectives #1–#8). Where a component already exists in this directory, this design uses its real name and behaviour; the component's own docs remain the authority for its internals, and this document fixes its boundary.

---

## 1. Purpose and scope

A prediction and analysis system for short-term stock trading (maximum 3-week horizon) with ETFs as a secondary horizon. It recommends ideas, validates them into theses with executable plans, and records everything so that its own quality can be graded and later predicted.

- **Manual execution.** The owner places every real order by hand at the broker and reports the result. The system never submits orders. Automated trading (#5) is a later phase; only an interface is reserved (section 13).
- **No intraday trading.** The cadence is end-of-day plus intraday drop alerts for the Server's priority list.
- **Dual-horizon grading (D85, 2026-12-26):** the Desk evaluates every
    idea for both the short-term DAY/SHORT class (1-3 trading sessions)
    and the mid-term SWING class (5/10/15 sessions), emitting two horizon
    grades per idea; Registrar-Hub stores `idea_grade` rows for both.
- **ETF plans in scope (D88, 2026-12-26):** ETF plans/horizons are built
    this round (H3), not deferred to v2.2; horizon numbers and plan keys
    come from the owner backups (paths in docs/etf_plans_2026-12-26.md);
    ratings cover ETFs (D87) and are exposed via Proxy Remote
    (D-2026-12-26-4); DAY/SHORT + SWING dual grading per D85.
- **Ticker ratings (D86, D87, 2026-12-26):** provider analyst ratings are
    collected as raw append-only data and shown in the Operator; see
    docs/ratings_design_2026-12-26.md. Ratings never enter a decision
    path.
- **Index futures are read-only market data** (D11, D12). They are never screened, never in theses, never in portfolios.
- **Analysis, not advice.** A thesis is an analysis the system has graded; "approved" means well formed and honestly assessed, never a recommendation to trade. Every thesis response says so (`status`, section 4.6 S12).
- **Multi-user is a design constraint now.** One Server serves many Workstations. Only the owner is served until the data licence is resolved (D2).
- **Containers:** every **Workstation** component runs in a container (section 5). **Server** components run as plain processes (D1, section 4).

## 2. Principles

1. **Two planes.** The Server holds shared public data and the shared analysis of it. The Workstation holds everything personal. Section 6 is the only boundary between them.
2. **The Server never learns what a user holds or decides.** No positions, capital, portfolios, decisions, orders, broker data or LLM keys of a user ever reach it, and it does not record which tickers a user reads (4.7). **The one exception is explicit and user-initiated:** a user may submit an idea for analysis (IF-B4) or request coverage of a ticker (IF-B7). The Server then learns exactly what was sent and nothing else; section 6 lists it.
3. **Deterministic data path; LLMs propose, code disposes.** Collection, screening, grading, validation, fit checks, sizing and accounting are code. LLMs appear in two places only: on the Server, the **Analyst and Counsel roles inside the Desk (S12)** and the **Server Operator (S11)**; on the Workstation, the user's **Operator**. An LLM's output enters a stored record only as schema-bounded JSON that the **Validator** (code) has accepted; every derived number (percentages, risk/reward, sizes) is computed by code, never taken from a model. No LLM is in the data path (feeders, Screener, events, grading).
4. **Append-only record.** Ideas, theses, verdicts, lifecycle moves, decisions and outcomes are never edited, only superseded. A thesis's status is derived from an append-only event table.
5. **Everything shadow-tracked, including what was discarded.** Every filed idea and thesis is graded against realized prices whatever the verdict or the user's decision, so the dataset for #4 contains the counterfactuals. Nothing filters candidates out of grading.
6. **One owner per datum, one door per component.** A component's data is written only by it and read by others only through its REST API (4.4).
7. **Contract first.** Server and Workstation meet only through the versioned contracts of section 6.
8. **Boring infrastructure.** PostgreSQL, HTTP + SSE, cron or systemd timers. No message broker, no service mesh. Containers on the Workstation only (D1).
9. **Costs are the owner's politics.** Every LLM run is gated by an owner-set budget; with none set, nothing runs.

## 3. Topology

```
 OUTSIDE ── Workstations (other machines), owner's shell (SSH), LLM providers, data providers
   │
   │ IF-B1 (REST) · IF-B2 (SSE) · IF-B3 (cursor) · IF-B4/B5 (submit) · IF-B6 (theses) · IF-B7 (ticker request) · IF-B8 (scores)
   │                                           IF-X3 (SSH, never via the Proxy)
   ▼                                                  ▼
 SERVER (this Mac, a Linux server, or WSL2; shared data and shared analysis, nothing personal)
 ┌─────────────────────────────────────────────────────────────────────────────┐
 │ S6 Proxy (Remote mode only): the only network listener                      │
 │        │ routes to loopback                                                 │
 │        ▼                                                                    │
 │ S2 DataFeeder :8703   S3 NewsFeeder :8701   S4 EventHub :8704               │
 │ S5 Screener   :8705   S12 Desk (intake) :8706   S13 Registrar-Hub :8707     │
 │ S14 Predictor :8708                                                         │
 │        │                                                                    │
 │ S1 PostgreSQL (datafeeder, newsfeeder, screener, desk, registrar_hub,       │
 │    predictor)                                                               │
 │ events.db                                                                   │
 │                                                                             │
 │ S12 Desk jobs: Analyst ─► Validator ─► Counsel ─► file ─► S13   (LLM runs   │
 │       use the owner's credential, budget-gated; separate OS user)           │
 │ S7 Scheduler · S8 Supervisor (finndaemon) · S9 Backup                        │
 │ S10 Runbook  ◄── read by ── S11 Server Operator (LLM agent, owner's         │
 │                              credential; operates S1–S9, S12, S13 via S8)   │
 └─────────────────────────────────────────────────────────────────────────────┘
 WORKSTATION (one per user): Operator Kit · Operator Tools · Waker · Local EventHub ·
 Registrar (personal) with portfolio ledger, fit check and sizer · Local Alerts ·
 Scheduler · secrets
```

Two deployment modes, same code, same contracts:

| Mode | Server and Workstation | Proxy | Workstation reaches the Server at |
| :--- | :--- | :--- | :--- |
| **Local (L)** | same machine (this Mac) | not installed | `http://127.0.0.1:<port>/v1` of each service; from a container on macOS `http://host.docker.internal:<port>/v1` (D14) |
| **Remote (R)** | different machines, or Linux/WSL2 same host with containers | required | `https://<server>/<service>/v1` through the Proxy |

Moving from L to R changes only the base URLs and tokens in the Workstation configuration.

---

## 4. SERVER COMPONENTS

### 4.1 Runtime targets

The Server runs on any of these, with the same components and ports:

| Target | PostgreSQL | Service manager | Scheduler | Notes |
| :--- | :--- | :--- | :--- | :--- |
| **macOS (this machine)** | Homebrew `postgresql@N` started on demand (`finndaemon pg start`) | `finndaemon` runs each component's own CLI, no sudo | cron (does not run while the Mac sleeps and does not catch up) or launchd | TimescaleDB not installed. Jobs are idempotent, so a missed run is re-run. |
| **Ubuntu 22.04 / 24.04 server** | PGDG apt PostgreSQL 16 (+ TimescaleDB optional) | systemd system units `finndaemon-*` kept in the prefix and enabled with `systemctl link`, run by the three users of 4.10, grouped by `finndaemon.target` (mode A) | systemd timers | The production target. Nightly backup timer included. |
| **WSL2 Ubuntu 24.04** | as Ubuntu | systemd (must be enabled in WSL) | systemd timers | Checked with `deploy/wslcheck.sh`. |
| **macOS, mode A** | Homebrew `postgresql@N` as the system cluster | launchd daemons (plists kept in the prefix, linked into `/Library/LaunchDaemons`) under the three users of 4.10 | launchd calendar intervals | Offered by the owner's decision (D42); built and tested offline first. |
| **Any OS, mode B or C** | the system PostgreSQL | user privileges: `systemctl --user` units on Linux and WSL2, the `finndaemon` supervisor on macOS | user timers, cron or launchd user agents | See 4.14. |

Common requirements: Python 3.12 (one virtualenv per component), PostgreSQL 16, git. No Docker, no Podman on the Server (D1).

### 4.2 Component inventory

| ID | Component | Kind | Status | Port | Own store | Role |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **S1** | PostgreSQL | infrastructure | exists | 5432, loopback / socket | the databases below | Storage for S2, S3, S5, S12, S13, S14. |
| **S2** | **DataFeeder** | daemon | exists | 8703 | db `datafeeder` | Prices, quotes, earnings dates, ETF data, futures, named lists. |
| **S3** | **NewsFeeder** | daemon | exists | 8701 | db `newsfeeder` | News items per source and ticker. |
| **S4** | **EventHub** | daemon | exists | 8704 | SQLite `events.db`, `eventhub-auth.db` | Append-only event log, SSE push, per-consumer cursor. |
| **S5** | **Screener** | daemon + jobs | **new** | 8705 | db `screener` | Shared ideas, their horizon grades, the end-of-day marker, drop detection, ticker requests. |
| **S6** | **Proxy** | infrastructure | **new** | one TLS port | none | The only network door; Remote mode only (`finnproxy`, D13). |
| **S7** | **Scheduler** | infrastructure | exists | — | none | cron or systemd timers that run the jobs of 4.8. |
| **S8** | **Supervisor `finndaemon`** | CLI + units | exists (Screener, Desk, Registrar-Hub, Predictor, Proxy to be added) | — | none | Start, stop, status and check of every daemon. |
| **S9** | **Backup** | jobs | exists | — | backup directory | Nightly dump of every Server database and SQLite file. |
| **S10** | **Runbook** | one markdown document | **new** | — | none | Diagnostics and setup instructions for a human or an agent. |
| **S11** | **Server Operator** | LLM agent session | **new** | none (no listener) | action log | An LLM agent that diagnoses, sets up and operates the Server. |
| **S12** | **Desk** | daemon (intake) + jobs (analysis) | **new** (reuses Analysts code) | 8706 | db `desk` | Runs the Analyst and Counsel roles, the Validator and the Analysts Toolkit; takes user submissions; enforces the budget gate. |
| **S13** | **Registrar-Hub** | daemon (read API) + jobs | **new instance of the existing Registrar**, read API new | 8707 | db `registrar_hub` | The shared, append-only record of theses, verdicts and evidence; shadow tracking and outcomes; public thesis API. No money. |
| **S14** | **Predictor** | daemon (read API) + jobs | **new** (moved from the Workstation, D33 closed; its baselines exist in the Registrar repo) | 8708 | db `predictor` | Trains and evaluates on the public record (S13 outcomes and S5 grades, read only through their REST APIs), serves versioned advisory scores. No user data, no money. |

### 4.3 Profiles: what is required

| Profile | Components | Gives |
| :--- | :--- | :--- |
| **Minimal** | S1, S2, S4, S5, S7, S8, S9, S10 | Shared ideas, horizon grades, events, drop alerts. No theses. |
| **Standard** (recommended) | Minimal + **S3** | Adds news catalysts and news evidence. |
| **Analysis** | Standard + **S12, S13** and an LLM credential with a budget | Adds shared theses (objectives #1, #2, #3 in full). |
| **Prediction** | Analysis + **S14** | Adds the advisory score (objective #4). Inert until the owner's minimum sample size of closed records exists. |
| **Remote** | any of the above + **S6** and a private network | Serves other machines and other users (after D2). |

**Example profiles (D39).** To avoid a long setup before the first loop can run, each component that needs a profile ships clearly labelled **examples** in its repository: the Screener's screening and drop profile, and the Desk's Validator thresholds and prompts. Every example is named `example-…` and its first line reads "EXAMPLE, NOT A RECOMMENDATION". An example is **inert**: no component loads one by itself, and with no adopted profile nothing runs. The owner reads it and adopts it with `profile use`, which is recorded in the append-only activation log with the adopted hash. Examples never contain money or limits (budgets, quotas, caps, drop levels' alert channels): those are always the owner's own numbers.

**S11 is part of every profile but inactive until the owner supplies an LLM credential and a budget.** The **Desk is likewise inert** without its credential, budget and quotas. With neither, the Server runs unchanged and the runbook is used by a human. Nothing in the data path depends on S11 or S12.

### 4.4 Rules between server components (binding)

| # | Rule |
| :--- | :--- |
| **R1** | **One owner per datum.** Only the owning component writes it. DataFeeder owns prices and earnings dates, NewsFeeder owns news, EventHub owns events, Screener owns shared ideas, their grades and ticker requests, **Desk owns submissions, runs and the budget meter, Registrar-Hub owns theses, verdicts, evidence and outcomes, Predictor owns models and scores.** |
| **R2** | **One door for data.** A data component (S2, S3, S4, S5, S13, S14) is read by another only through its REST API with a `read` token. Never database-to-database, never by reading its files. Each component's database role has no grants on another's database. **Exceptions, complete:** the operational components S7, S8, S9 and S11 act on processes and files with their own limited privileges (4.6); **and the Desk files into Registrar-Hub only through the filing outbox (IF-S24): bundle files with an envelope and receipts, never database access.** |
| **R3** | **Notifications only through EventHub.** Publishers send facts with a `publish` token bound to one source name. Consumers read the stream with a cursor. Delivery is at-least-once; consumers deduplicate by event id. A fact is announced from a **transactional outbox** committed with the row it announces. |
| **R4** | **Allowed calls, complete list** (every call between components is an interface of 4.5, 5.4 or 6). Nothing outside that list may call anything. EventHub calls no one. DataFeeder and NewsFeeder call no one except EventHub and their own external data sources. **The Analyst and Counsel sessions call only the read-only Toolkit tools, which are GET routes of S2, S3, S5 and S13.** |
| **R5** | **Loopback only.** Every daemon binds `127.0.0.1`; the existing daemons refuse any other bind without TLS and have no TLS option. Only the Proxy listens on a network address. S11 has no listener. |
| **R6** | **Own tokens.** Each component has its own token store; tokens are created only at the local CLI of that component, by the owner; no network route creates one, and neither S11 nor S12 may create one. |
| **R7** | **No component is on another's critical path, except Screener depends on DataFeeder and the Desk depends on Screener, DataFeeder and Registrar-Hub.** EventHub down: publishers queue facts in their local outbox and lose nothing. A feeder down: the Screener's run records an incomplete run and publishes nothing. Desk, Registrar-Hub, Proxy or S11 down: the data path is unaffected. |
| **R8** | **Time.** Timestamps are UTC ISO-8601 with `Z`. `as_of` is a market date `YYYY-MM-DD` in the exchange's time zone (America/New_York). Provider time text is passed through and labelled by its component; a quote time without a zone is read as America/New_York, and an unparseable one is skipped and counted. |
| **R9** | **Versioning.** Every API is under `/v1`. Inside `/v1` changes are additive only. A breaking change ships as `/v2` in parallel. |
| **R10** | **No free text in events.** Events carry ids, times, numbers, flags and URLs, never article text, thesis text or series. |
| **R11** | **LLM output is data, never authority.** Text a model writes and text from outside (news, provider details, the Analyst's and Counsel's own prose) is stored verbatim, length-capped and marked `untrusted`; it cannot widen any power, is never executed, and reaches a stored record only through the Validator (4.6 S12). Only code publishes. |
| **R12** | **No network administration.** No route on any Server component creates tokens, changes settings or profiles, starts or stops a process, restores data or reads logs. Administration is possible only from a shell on the Server (IF-X3, S11). |
| **R13** | **No interface changes without the owner's approval.** A route, CLI command or flag, file or bundle format, event payload, database schema read by another component, or MCP tool is an interface. An agent or developer never adds, removes or alters one on its own: it stops, shows the exact before and after, and the owner approves it in `DECISIONS.md` first. Behaviour behind an unchanged interface (for example a new rule version) is not an interface change. Inside `/v1` only additive changes are allowed (R9), and only after that approval. |

### 4.5 Server interfaces

**Interfaces between server components**

| ID | From → To | Protocol | Auth | Purpose | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **IF-S1** | DataFeeder → S1 | PostgreSQL | role `datafeeder` | store prices, tokens | exists |
| **IF-S2** | NewsFeeder → S1 | PostgreSQL | role `newsfeeder` | store news, tokens | exists |
| **IF-S3** | Screener → S1 | PostgreSQL | role `screener` | store ideas, grades, runs, profiles, ticker requests | new |
| **IF-S4** | DataFeeder → EventHub | `POST /v1/events` through the feeder's **event sink** and local outbox (cap 10,000 rows, never silent) | publish token, source `datafeeder` | announce new bars, splits, stale source | sink exists; kinds to register |
| **IF-S5** | NewsFeeder → EventHub | same | publish token, source `newsfeeder` | announce news items | sink exists; kinds to register |
| **IF-S6** | Screener → DataFeeder | `GET /v1/bars`, `/v1/quotes`, `/v1/earnings`, `/v1/earnings/calendar`, `/v1/lists`, `/v1/symbols`, `/v1/adjustments` | `read` token | screening, grading, drop detection | new caller |
| **IF-S7** | Screener → NewsFeeder | `GET /v1/news`, `/v1/counts` | `read:untrusted` token | catalyst inputs (Standard profile only) | new caller |
| **IF-S8** | Screener → EventHub | `POST /v1/events` through the Screener's outbox | publish token, source `screener` | `eod_closed`, `idea_published`, `idea_graded`, `price_drop` | new |
| **IF-S9** | S7 Scheduler → job commands | process execution of `screener run`, `screener grade`, `screener drop`, `desk run`, `registrar-hub ingest`, `registrar-hub track`, `eventhub prune`, backup and token-check jobs | OS user of the service | run jobs on time | exists / new |
| **IF-S10** | S8 Supervisor → daemons | per-component CLI (`start`, `stop`, `status`) or `systemctl`; `GET /v1/health` | OS privilege of the supervisor | start, stop, status, check | exists |
| **IF-S11** | S9 Backup → S1 and SQLite files | `pg_dump` with a read-only backup role; SQLite online backup | backup role / file access | nightly copies | exists |
| **IF-S12** | S6 Proxy → S2, S3, S4, S5, S12, S13 | HTTP proxy to loopback | none; passes the caller's `Authorization` header through | the network door | new |

**Interfaces of the Server Operator (S11)**

| ID | From → To | Protocol | Auth | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| **IF-S13** | S11 → S8 | `finndaemon status|check|start|stop|restart` through a sudo whitelist (Linux/WSL) or the owner's shell (macOS) | OS privilege of the operator user | operate the Server |
| **IF-S14** | S11 → component health | `GET /v1/health` on each daemon (public) and the components' `status` CLI commands | none / OS | diagnose |
| **IF-S15** | S11 → logs | read-only access to component log directories and the journal of `finndaemon-*` units | OS read permission | diagnose |
| **IF-S16** | S11 ← S10 | reads the runbook and the agent playbook | file read | instructions |
| **IF-S17** | S11 ↔ owner | an interactive terminal session on the Server (local or SSH). On demand only in this version | OS login | requests, reports, approvals |
| **IF-S18** | S11 → LLM provider | outbound HTTPS to the provider and model the owner configured | the owner's LLM credential (4.6, S11) | the model's reasoning |
| **IF-S19** | S11 → action log | append-only file of every command it ran and every approval asked | file append | audit |

**Interfaces of the Desk (S12) and Registrar-Hub (S13)**

| ID | From → To | Protocol | Auth | Purpose | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **IF-S20** | Desk → S1 | PostgreSQL | role `desk` | submissions, runs, budget meter, quotas | new |
| **IF-S21** | Desk (Analyst and Counsel tools) → DataFeeder, NewsFeeder, Screener, Registrar-Hub | read-only Toolkit MCP over their GET routes | `read` / `read:untrusted` tokens held by the tool process, **never visible to the model** | evidence for the roles | exists as the Toolkit's MCP; token handling to confirm |
| **IF-S22** | Desk job → agent host → LLM provider | launcher command with the prompt on stdin; outbound HTTPS | the owner's LLM credentials, one per vendor (4.6 S12) | Analyst and Counsel reasoning | new on the Server |
| **IF-S23** | Desk job → Screener | `GET /v1/ideas`, `/v1/ideas/{id}` | `read` token | pick candidate ideas | new caller |
| **IF-S24** | Desk run job → Registrar-Hub | **filing outbox**: the run job writes bundle files with an envelope (`instance_id`, count, `bundle_sha256`) into `desk/outbox/` (owned by `finndaemon-desk`, readable by the service user's group, write-once); the job `registrar-hub ingest` reads them, **re-validates every bundle against the closed schema and the late-filing guard** (it does not trust the Desk), and writes a receipt into `desk/receipts/` (owned by the service user, readable by `finndaemon-desk`). A bundle is ingested at most once (dedupe on `bundle_sha256`); an unreceipted bundle is re-offered. Registrar-Hub never opens the Desk's database | file handoff, two OS users | file every idea, draft, verdict and thesis | exists in the Registrar; new path |
| **IF-S25** | Registrar-Hub → S1 | PostgreSQL | the Registrar's separate roles (`filer`, `reader`, `release`, …) on db `registrar_hub` | the record | exists as software |
| **IF-S26** | Registrar-Hub → DataFeeder | `GET /v1/bars`, `/v1/adjustments`, `/v1/quotes` | `read` token | shadow tracking and labelling | new caller |
| **IF-S27** | Registrar-Hub → EventHub | `POST /v1/events` through its transactional outbox | publish token, source `registrar` | `thesis_published`, `thesis_updated` | new |
| **IF-S28** | Registrar-Hub → Screener | `GET /v1/grades`, `/v1/runs` | `read` token | benchmark list and calendar anchor (`eod_closed`) | new caller |
| **IF-S29** | Desk intake daemon ↔ Desk run job | the Desk's own database `desk`, no socket between them; the intake role may only insert a submission and read the status of a row; the run job's role may change state, record runs and the meter | roles `desk_intake` and `desk_run` | hand over submissions and their results, with different privileges | new |
| **IF-S30** | Desk run job (Validator and evidence snapshot, code only) → DataFeeder, NewsFeeder | `GET /v1/bars`, `/v1/quotes`, `/v1/earnings`, `/v1/adjustments`, `/v1/news` | `read` / `read:untrusted` tokens held by the run job only | the Validator's plausibility checks and the frozen evidence snapshot; the model never calls these directly | new caller |

**Interfaces of the Predictor (S14)**

| ID | From → To | Protocol | Auth | Purpose | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **IF-S31** | Predictor → Registrar-Hub | `GET /v1/theses`, `/theses/{id}/outcome`, `/stats` | `read` token | labelled outcomes for training and evaluation (replaces the retired IF-W15) | new caller |
| **IF-S32** | Predictor → Screener | `GET /v1/ideas`, `/v1/grades`, `/v1/runs` | `read` token | idea snapshots and horizon grades as features and labels | new caller |
| **IF-S33** | Predictor → PostgreSQL | SQL on loopback or socket | role `predictor`, database `predictor` | models, evaluations, scores | new |
| **IF-S34** | S7 Scheduler → Predictor jobs | process execution of `predictor train` and `predictor score` | OS user of the service | train and score on time | new |

**Interfaces to the outside, from the Server**

| ID | From → To | Protocol | Purpose |
| :--- | :--- | :--- | :--- |
| **IF-X1** | DataFeeder → market-data providers | HTTPS to hosts on the owner's allow-list | collect prices, earnings |
| **IF-X2** | NewsFeeder → news sources | HTTPS to hosts on the owner's allow-list | collect news |
| **IF-X3** | Owner → Server shell | SSH or local terminal. **Never through the Proxy.** | operate and set up |
| **IF-X4** | Desk job → LLM providers | HTTPS to the vendor endpoint of each host the owner configured (different vendors for the Analyst and the Counsel) | Analyst and Counsel reasoning. **No web search and no other egress** |


### 4.6 Component specifications

#### S1 PostgreSQL
- One cluster, six databases: `datafeeder`, `newsfeeder`, `screener`, `desk`, `registrar_hub`, `predictor`. One role per component owning its database (Registrar-Hub keeps the Registrar's own separate roles inside its database), plus one read-only `backup` role; no cross-database grants (R2).
- Loopback or Unix socket only. TimescaleDB is used by DataFeeder where the server has it (Ubuntu), not required.
- Provisioned by InfraSetup (`deploy/ubuntu.sh` on Linux, the Homebrew path on macOS).

#### S2 DataFeeder (exists)
- **Does:** collects daily bars, quotes (with `prev_close`), earnings dates and ETF data from the providers the owner enables; keeps named ticker lists; serves them read-only.
- **Does not:** news, indicators, scores, analysis, orders. Calls no component except EventHub.
- **API:** `GET /v1/health` (public), `/v1/bars/{symbol}` (supports `asof`), `/v1/bars`, `/v1/quotes/{symbol}`, `/v1/symbols`, `/v1/adjustments`, `/v1/lists`, `/v1/lists/{name}`, `/v1/earnings`, `/v1/earnings/calendar`, `/v1/levels`, `/v1/futures`, `/v1/lookup`. Contract: `DataFeeder/docs/datafeeder_api.md`.
- **Auth:** `Authorization: Bearer df_<id>_<secret>`, scope `read` only, lifetime at most 90 days.
- **Futures (part of the interface, D11):** equity-index futures are a second instrument type configured only at the owner's CLI (`datafeeder futures ...`). Symbols are `ROOT:FUT:YYYY-MM` (a raw contract, the only thing stored) and `ROOT:FUT:front` (an alias resolved on read by the owner's roll rule `futures.roll_days`, which has no default; unset gives 409 `front_unresolved`). They are read through the same routes as stocks (`/v1/bars/{symbol}`, `/v1/bars`, `/v1/quotes/{symbol}`) and listed by `GET /v1/futures`. Their quality is `unofficial` or `delayed`, never real time; the alias is not a continuous or back-adjusted series. Futures cannot be placed in lists, so they are never in `universe`, are never screened and never produce a shared idea.
- **Lists the Server owner must hold** (managed at its CLI): `universe` (the wide fixed list screened and readable by all), `priority` (tickers watched for drops), `benchmarks` (SPY and the others the grader uses).
- **Quote cadence is the owner's setting.** The drop detector's resolution can never be better than this cadence, and the provider's delay (stated in each response's `quality`) adds to it (section 10).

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
Conventions mirror DataFeeder and EventHub: CLI `screener [--home DIR] [--instance NAME] [--port N] serve|start|stop|status` for the daemon and `screener run|grade|drop|requests|profile|tokens|settings` for jobs and politics; home under `FINNDAEMON_HOME`; default port **8705**; pidfile, log file, loopback bind, `GET /v1/health`; tokens at the local CLI (`screener tokens create|list|revoke|rotate|audit`, prefix `sc_`). Detailed design: `docs/server/screener.md`.

- **Does:**
  1. Decides when the day is complete and publishes `eod_closed`.
  2. Runs the **screening pipelines** (deterministic, no model) over the lists named in the active profile and stores **shared ideas** with a frozen quantitative snapshot. Two pipelines, kept separate: `swing` (stocks, horizon up to 15 sessions) and `longterm` (ETFs, secondary). Direction is **long only** in this version.
  3. **Grades every idea it stored**, whatever later happens to it, at fixed horizons relative to the benchmark.
  4. **Detects drops** on the `priority` list and publishes `price_drop`.
  5. Records **ticker requests** (below) and detects coverage.
  6. Serves ideas, grades, runs, profile versions and request status read-only.
- **Does not:** write theses or plans, know any user, hold any portfolio, call any LLM, place orders, or judge a user's idea. Barrier-based grading (take-profit, stop, time stop) of a concrete plan is Registrar-Hub's job (S13).
- **Politics are the owner's.** Screening rules, thresholds and drop levels are a **versioned, hashed profile** set only at the local CLI (`screener profile set|use|show|list`). Nothing is adopted by default; with no active profile, `run` and `drop` do nothing and say so. Snapshot parameters are fixed in v1 (`ema20`, `ema50`, `atr_pct_15`); changing one needs new, additive keys.
- **Reads:** DataFeeder REST and, in Standard, NewsFeeder REST. **Writes:** its own database; EventHub (publish only, through its outbox, IF-S8).

**Tables (database `screener`)**

| Table | Content |
| :--- | :--- |
| `profiles` | `name`, `version`, `hash`, `body` (JSON), `created_at`. Append-only. |
| `profile_activations` | append-only log of which profile hash was active from when; "active" is derived from it |
| `settings`, `settings_history` | the owner's politics and their history |
| `runs` | `run_id`, `kind` (`screen`, `grade`, `drop`), `profile_hash`, `as_of`, `bars_as_of`, `started_at`, `finished_at`, `complete` (bool), `symbols_expected`, `symbols_read`, `skipped`, `error`. Uniqueness only for **complete** `screen` and `grade` runs (partial unique index); `drop` runs repeat and incomplete runs are retried |
| `eod_marks` | the dates for which `eod_closed` was published, and dates marked `missed` |
| `ideas` | `idea_id`, `seq`, `as_of`, `ticker`, `asset_class` (`STOCK`\|`ETF`), `horizon_class` (`SWING`\|`LONG_TERM`), `strategy`, `profile_hash`, `reference_price`, `snapshot` (JSON, frozen), `run_id`, `created_at`. Unique on (`as_of`, `ticker`, `strategy`, `profile_hash`). Append-only |
| `grades` | `idea_id`, `seq`, `run_id`, `horizon_days`, `as_of_end`, `return_pct`, `benchmark_ticker`, `benchmark_return_pct`, `excess_pct`, `mfe_pct`, `mae_pct`, `graded_at`. Unique on (`idea_id`, `horizon_days`). `horizon_days` are **sessions** for `SWING` (5, 10, 15) and **calendar days** for `LONG_TERM` (30, 90, 180, 365). Append-only |
| `drops` | `ticker`, `date`, `level` (positive integer basis points), `price`, `prev_close`, `change_bp`, `quote_ts`, `event_id`, `run_id`. Unique on (`ticker`, `date`, `level`) |
| `ticker_requests` | `symbol`, `first_requested_on` (a date), `count`, `status` (`pending`, `covered`, `rejected`, `expired`), `reason`. **No token id, no user, no per-request timestamp** (A6) |
| `outbox`, `tokens`, `token_audit` | events awaiting delivery (same rules as the feeders' sink); tokens and their audit |

**Snapshot (closed set of keys):** `bars_as_of`, `close`, `adjusted_close`, `atr_pct_15`, `avg_dollar_volume`, `ema20`, `ema50`, `rel_volume`, `next_earnings_date` (or null), `earnings_within_15_sessions` (bool), `news_count_3d` (Standard only, else null; counted from `/v1/news?ticker=`, capped at 400, only for candidates), `quality` (`official`, `delayed`, `unofficial`), `data_refs` (the DataFeeder and NewsFeeder URLs read). `close` and `adjusted_close` are both the provider's adjusted figures; DataFeeder applies no adjustment itself. Adding a key is additive within `/v1`.

**Atomic and honest runs.** A `screen` or `grade` run reads every required symbol; if any feeder read fails with anything other than 404, the run is recorded `complete=false`, **publishes nothing and stores no ideas or grades**. A 404 for a symbol is recorded as a skipped symbol with its reason. Re-running the same (kind, profile, as_of) is safe and idempotent. Several missed days are never processed in order: the run screens the latest benchmark date, earlier ones are marked `missed`, and the owner screens them with `--as-of`. A new profile version screening the same day again needs `--allow-reprofile`.

**Point-in-time.** A run's `asof` for DataFeeder is **the run's own start instant**, stored as `bars_as_of`, with the bar `end` set to the market date D; this keeps the bar for D visible (it is stored after the close) and hides every later revision. Grading reads bars later than the idea's `as_of`, never earlier ones. **Sessions** are the dates of the benchmark's bars; forward counts use weekdays minus the owner's holiday list in the profile.

**End-of-day rule.** `eod_closed` for date D is published exactly once, by `screener run`, when (a) the benchmark's daily bar for D exists in DataFeeder and (b) the share of the universe with a bar for D is at least the owner's completeness threshold. D is always the most recent benchmark-bar day, whatever the wall clock: the run is not restricted to market hours or weekdays (D70, 2026-12-20). `eod.not_before_ny` is advisory only — running before it prints a warning that the D bar may be provisional — and when D is older than today (weekend/holiday) the run prints a warning and uses the most recent day. Until the completeness threshold is met the run waits (retried by the scheduler) and publishes nothing.

**Ticker requests (A6, decided).** A user may ask for coverage of a ticker that is not in `universe` (IF-B7). The request is manual-approval and anonymous.
- `POST /v1/ticker-requests` body `{"symbol": "XYZ"}` (at most 256 bytes; scope `request`) answers `covered`, `pending`, or `refused` with a reason (bad syntax, a futures symbol, rate limit). `GET /v1/ticker-requests?symbols=A,B` (scope `read`) returns the status of only the symbols asked about; there is no list-all.
- The token id is used for the per-token daily limit in memory and **never written or audited on this route**.
- The owner decides at the CLIs: `screener requests list|reject SYM --reason CODE`; to approve, `datafeeder lists add universe SYM`, `newsfeeder lists add universe SYM`, then a batched backfill (nightly, so collection stops once). The Screener detects coverage itself when the symbol is in `universe` with at least N bars and publishes `ticker_status`.
- The owner sets, with no defaults: requests per token per day, expiry days, minimum bars for covered.

**Screener REST API (read-only except the request, scope `read`)**

| Route | Returns |
| :--- | :--- |
| `GET /v1/health` (public) | `status`, `version`, `last_complete_as_of`, `active_profile` (`name@version`, hash) |
| `GET /v1/ideas?since=&as_of=&horizon=&ticker=&limit=&after=` | page of ideas with `next_after` |
| `GET /v1/ideas/{idea_id}` | one idea with its frozen snapshot |
| `GET /v1/ideas/{idea_id}/grades` | its grades so far |
| `GET /v1/grades?since=&horizon_days=&limit=&after=` | page of grades |
| `GET /v1/profiles` | versions and hashes (bodies included) |
| `GET /v1/runs?kind=&limit=` | recent runs with completeness |
| `POST /v1/ticker-requests`, `GET /v1/ticker-requests?symbols=` | as above |

Errors have the feeders' shape (`{code, reason, rule, as_of, provider, quality}`, of which `{code, reason}` is the minimum): 401 unauthenticated, 403 forbidden, 404 not_found, 422 invalid_field, 429 rate_limited. Every response carries `as_of`, `quality`, `status`.

#### S6 Proxy (new, Remote mode only)
The proxy gives the loopback daemons one network door. It is the owner's own small program, `finnproxy`, on the pinned library `h11` (D13); its full specification is `docs/proxy.md`, bound by this section. The proxy spec may add detail but may not contradict these invariants.

- **P1.** It is the only network listener of the Server (R5). It exists only in Remote mode.
- **P2.** It fronts exactly seven REST APIs: DataFeeder, NewsFeeder, Screener, EventHub, Desk, Registrar-Hub **and Predictor**, one path prefix per service (`/datafeeder`, `/newsfeeder`, `/screener`, `/eventhub`, `/desk`, `/registrar`, **`/predictor`**), prefix stripped before proxying. A new Server API gets a path only through a blueprint revision.
- **P3.** TLS is mandatory. Plain HTTP is never served.
- **P4.** Reachable only from a private network in this version; not exposed to the open internet.
- **P5.** Method and path allow-list: read routes (`GET`, `HEAD`) plus exactly **three** `POST`s: EventHub's `/v1/cursor`, the Screener's `/v1/ticker-requests` (body at most 256 bytes) and the Desk's `/v1/submissions` (body at most 256 bytes). No route that publishes, creates a token, changes a setting or administers anything is reachable through it.
- **P6.** It supports long-lived SSE responses (no buffering, no idle timeout below 60 s) and caps streams per user.
- **P7.** Service tokens stay the authentication, validated by each service. Any credential the proxy spec adds at the proxy is *additional* and never replaces service tokens.
- **P8.** It keeps no access log of paths or query strings (they contain tickers); errors only.
- **P9.** It fronts neither S11, nor the shell, nor any database, nor any admin function.
- **P10.** It holds no data and makes no decision about content, except the coverage rule: it allows list members only for the public lists `universe`, `priority`, `benchmarks`, and refuses the list index, `levels` and `sources` (B6, `coverage.mode = curated`; it refuses to start with `coverage.mode` unset).
- **P11.** It stops forwarding a source address after 5 upstream 401s in a minute, so one caller cannot lock out the others (EventHub's failed-token lockout is per address).

#### S7 Scheduler
See 4.8. cron on macOS; systemd timers (`finndaemon-*.timer`) on Linux and WSL.

#### S8 Supervisor `finndaemon`
- `finndaemon status | check | start | stop | restart [SERVICE...]`, `finndaemon pg start|stop|status`, `finndaemon profile apply DIR`.
- Start order: PostgreSQL, EventHub, DataFeeder, NewsFeeder, Screener, Registrar-Hub, Predictor, Desk, then (Remote mode) the Proxy. Stop is the reverse and verifies each process is gone.
- Where the `finndaemon-*` units are installed it uses `sudo systemctl`; elsewhere each component's own CLI. It manages **Server components only**: the Workstation's Waker and the Analysts scan timer are removed from the Server target.
- `status` reports each daemon's instance, port and health; `check` returns PASS / WARN / FAIL / SKIP and exit 1 only on FAIL.

#### S9 Backup
- Nightly: `pg_dump` of `datafeeder`, `newsfeeder`, `screener`, `desk`, `registrar_hub`, `predictor`; a consistent copy of `events.db` and the auth databases; local retention; optional off-box copy. `restore.sh` restores a chosen night; `verify.sh` checks it. Existing unit: `finndaemon-backup.timer`.
- **It never dumps a Workstation's Registrar.** The Hub's `registrar_hub` is a different instance and holds no personal data. Credentials (including the Desk's LLM credential) are never in a backup.

#### S10 Runbook
- One markdown file, `InfraSetup/docs/HUB_RUNBOOK.md` (to be written), agent-agnostic, read by a human or by S11. For each component: how to check it, its log, its common failures and the fix, how to restart it, how to restore from backup, how to issue and rotate a user's tokens (owner-only steps are marked), and for the Desk how to read its budget meter and quotas. The existing `InfraSetup/docs/AGENT_PLAYBOOK.md` is its companion for setup.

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
| **Operate** (default) | the owner, on demand | `finndaemon status/check/start/stop/restart`; read logs and the journal; call public `/v1/health`; run components' read-only `status` commands; read the runbook; write a diagnostic report | read any file in `secrets/`, token stores or database connection strings; create, revoke or rotate a token; change any component setting, profile or event kind; write to any database; change code or units; run a restore; open a network listener |
| **Setup** (owner present) | the owner | install, configure, upgrade, restore, and any privileged command | run a privileged command the owner has not approved; every such command is shown and approved one by one |

- **Separation.** On Linux and WSL the Operator runs as its own OS user, distinct from the service user, with a sudo whitelist for `finndaemon` and read access to logs only. On this Mac the Operator may share the owner's account; there the limits above are enforced only by the agent host's allow-list, and the owner accepts that. The reasoning is in `InfraSetup/docs/role_separation.md`.
- **Audit.** Every command run and every approval asked is appended to the operator action log (IF-S19) with the session id, the prompt version and the model name.
- **Reach.** Server only. It has no access to any Workstation, holds no user data (there is none on the Server), and is not reachable from the network (P9).
- **Failure.** If the provider is unreachable or the credential is rejected, the session ends with a message; the Server is unaffected (R7).

**Amendment (v2.0).** In both modes S11 never creates, rotates or revokes a token, changes the Desk's budget, quotas or profile, or reads the Desk's credential: it prints the command and the owner runs it (R6, R12). The name "Operator" without qualification always means the Workstation's W1; this component is always the Server Operator (S11), with its own OS user (`finndaemon-sysop`, 4.10) on Linux.

#### S12 Desk (new)
The Desk is where a shared thesis is made. It has **two parts that run as different processes with different privileges**, so the model credential never sits in a process that listens on a port.

| Part | Process | Holds | May |
| :--- | :--- | :--- | :--- |
| **Intake daemon** `desk serve` (port 8706) | service user, loopback | db role `desk`; tokens (`ds_`, scopes `submit`) | accept a submission, answer its status to the submitter; **no LLM credential, no model call** |
| **Run job** `desk run` (started by S7, never by a request) | its own OS user `finndaemon-desk` in mode A (the installing user in mode C, with the limits enforced by the agent host's allow-list) | the owner's LLM credentials (mode 600 under `etc/secrets/desk/`, 4.10), read tokens for S2, S3, S5, S13, the filing outbox | run Analyst and Counsel sessions, validate, file, meter |

**Pipeline (one run, per candidate)**

1. **Pick.** Candidates are (a) Screener ideas not yet processed for the active profile, newest first, and (b) queued user submissions. A candidate is processed at most once per (idea or submission, profile hash). Order and caps are the owner's.
2. **Analyst.** A session of the Analyst role, vendor/model A, with only the read-only Toolkit tools (IF-S21). It returns one JSON `AnalystDraft`: `decision` (`DISCARD`|`PROPOSE`), reasons, and for `PROPOSE` a plan (below), catalysts, risks, evidence references. No web access (IF-X4); earnings dates come from DataFeeder, and an unknown timing is a stated constraint of the plan.
3. **Validator** (code, no model; see below). An invalid draft is recorded as `invalid` with the failed rules and gets **one** automatic re-ask; a second failure ends the candidate. A `DISCARD` is recorded with its reason.
4. **Counsel.** A session of the Counsel role, **a different vendor than the Analyst** (the Desk refuses to run if both roles are configured with the same vendor; F2), same read-only tools, sees the validated draft and the same evidence. Verdict `approve`, `require_changes` or `reject` with concerns; at most two revision rounds; **Counsel's veto is final and dissent is never deleted.** Counsel may not edit the plan; a change is a new Analyst draft that goes through the Validator again.
5. **File.** Every idea, draft, validator report, verdict and thesis version is filed in Registrar-Hub through the filing outbox (IF-S24), including discards, invalid drafts and rejections.
6. **Publish.** Only an `approve` that passed the Validator becomes a public thesis, and only Registrar-Hub's code announces it (`thesis_published`, from its outbox, in the same transaction as the thesis row). **No model, no tool and no session can publish.**

**The plan (`SWING` stocks).** The model proposes only these fields: `ticker`, `entry_price`, `entry_zone` (low, high), `entry_valid_until`, `stop_price`, `target_price`, `time_stop_date`, `invalidation` (text), `entry_conditions` and `exit_conditions` (lists of text), `rationale` (text). **Everything derived is computed by code and never accepted from a model:** `expected_profit_pct`, `max_risk_pct`, `risk_reward`, `horizon_sessions`, `reference_price`, `bars_as_of`. A `LONG_TERM` ETF plan has its own closed field set (reference price, cadence, review days, invalidation, benchmark) in the Desk's contract.

**Validator rules** (code; thresholds are the owner's politics in the Desk profile, with no defaults, and with no profile the Desk files drafts as `invalid:no_profile` and publishes nothing):
- Schema exact: closed keys, types, lengths capped, text fields marked `untrusted`.
- Price order: `stop < entry_zone.low <= entry_price <= entry_zone.high < target`.
- Horizon: `time_stop_date` within 15 sessions of the plan date; `entry_valid_until` within the owner's number of sessions.
- Plausibility against the evidence the code itself read: entry within the owner's percentage of the last close; stop distance within the owner's multiple range of `atr_pct_15`; minimum risk/reward and minimum `avg_dollar_volume` from the profile.
- Earnings: a plan whose window contains the earnings date is allowed only if it says so in a closed flag, and a `UNKNOWN` timing is carried into the thesis.
- Evidence: every evidence reference must resolve to a Server URL the Desk's tools actually served in this run; an invented reference fails the draft.
- Symbols: a futures symbol, or one outside the covered stocks and ETFs, fails.

**Untrusted text.** News and provider details are shown to the model inside a delimited block marked untrusted, with the standing instruction that nothing inside it is an instruction (R11). The tools are read-only, the model has no shell, no write route and no network, so an injected instruction has nothing to act with; the Validator and Counsel stand in front of publication.

**Budget gate (the owner's politics, no defaults, E4; D36).** The Desk keeps **two separate pools, and neither borrows from the other**: the **system pool** (Screener ideas) and the **submission pool** (users' ideas). For each, and **per provider**, the owner sets a daily token or cost cap. The owner also sets a per-run cap, the maximum candidates per run, **a per-user submission quota per day**, and the maximum revision rounds. With any of these unset the Desk runs nothing and says which is missing. Unused cap does not carry over. The meter reads usage from the agent host or provider response; a host that cannot report usage is refused unless the owner records `unmetered_ok`.
- **Admission check.** `desk settings check` refuses to enable submissions unless `quota per user × number of tokens with scope submit × measured cost per submission` fits inside the submission pool. A new `submit` token is refused at creation by the same check.
- **Dry run first.** `desk run --dry-run` (started only by the owner, never by the scheduler) runs the full pipeline, Analyst, Validator and Counsel, on a sample of candidates (the owner's number) with the real providers, meters usage per role and per provider, and **files nothing and publishes nothing**; it records the measured cost per candidate in a run record. **The Desk refuses its first real run until a dry run exists**, and the measured figures are what the admission check and the owner's caps are checked against.
- **At the cap** a run stops cleanly: candidates not yet processed stay `pending`, nothing partial is published, and the stop and its pool are recorded in the run record (read by S11 and the runbook), never as a public event.

**User submissions (IF-B4, IF-B5).** `POST /v1/submissions` body `{"symbol": "XYZ"}` (scope `submit`; at most 256 bytes) returns `202` with a `submission_id`. **There is deliberately no free-text field (D37):** nothing a user types beyond a ticker symbol reaches the Server, so a position, a price paid or a reason cannot leak by accident, and the Desk has no user-authored text to defend against. The Desk stores the symbol, **token name**, time and state, in its own database, for quotas and cost control. `GET /v1/submissions/{id}` returns the state and result **to the submitter's token only**: `queued` → `analyzing` → `discarded` | `rejected` | `approved` | `invalid` | `not_covered` | `refused_quota`, with Analyst and Counsel feedback text. Results are **never sent as events**; the Workstation polls. A discard, an invalid draft or a Counsel rejection is visible only to the submitter. An approval becomes an ordinary public thesis with origin `user`, **without the submitter's name or token**; the link from thesis to submission lives only in the Desk's database. A ticker that is not covered answers `not_covered` and points to the ticker request (IF-B7); the idea is not silently dropped.

**Hosts (D45).** For each role the owner chooses in the Desk's settings a host kind: **`api`** (a direct call to an LLM API with the owner's token) or **`agent`** (an agent CLI: `claude`, `agy`, `opencode` or `hermes`, started in a configured working directory with its skills, MCP servers, system prompt and parameters), so that a paying user of a Claude, Gemini or ChatGPT plan can use that plan. R11 and R12 apply unchanged: the model proposes, code disposes; the tool process exposes no write route; no model session holds an administration credential; the working directory holds no write-capable MCP server and no credential; the Analyst and the Counsel use different vendors. The working directory's contents are versioned and their hash is written into the run record. **A host must report token usage**; one that cannot is refused for real runs (the dry run measures it). A `rate_limited` answer stops the run, never a retry loop. The network allow-list of the run job is DataFeeder, NewsFeeder, Screener, Registrar-Hub and the vendor endpoint of each configured host, generated from the configuration and shown by `desk settings check`. **Not verified:** the vendors' terms for automated use of a consumer subscription (the owner's responsibility), the usage report format of each CLI, and the storage of a service login (mode 600 under `etc/secrets/desk/`).

**Does not:** publish by itself, create a token, change a setting, call any provider other than the two configured, search the web, know any user's money, or read a Workstation.

**Detailed design:** to be written as `docs/server/desk.md` (process model, DDL, `AnalystDraft` and verdict schemas, validator rule table, tests first).

#### S13 Registrar-Hub (new instance of the Registrar)
The Registrar software run as a second instance, `registrar --instance hub`, on db `registrar_hub`, with `plane=hub`. It is the **shared permanent record** of the analysis.

- **Holds:** ideas (Screener ideas that the Desk processed and user submissions), analyst drafts and their validator reports, Counsel verdicts, thesis versions, the evidence references, **thesis events** (append-only: `filed`, `published`, `entry_triggered`, `tp_hit`, `sl_hit`, `time_stop`, `expired_unfilled`), and outcomes. The status of a thesis is derived from its events; nothing is updated in place.
- **Visibility.** Rows have `visibility`: `public` (system ideas, approved theses, and system discards and rejections, which are public for transparency of the track record) or `submitter` (everything from a user submission that was not approved). **No route returns a `submitter` row**; they feed only the aggregate statistics, without ticker.
- **Does not hold:** portfolios, capital, orders, decisions or any user data. The `plane=hub` setting makes the Registrar refuse every money and portfolio command. The Registrar's own role separation (`filer`, `reader`, `release`) applies; the `release` role belongs to the Desk's run job only, never to a model session.
- **Shadow tracking and labelling** (jobs `registrar-hub track`, started by S7 after `eod_closed`). Every filed thesis that has a plan is tracked as a simulated order; every filed idea, whatever its verdict, is graded at fixed horizons. **Rules:**
  - The shadow order is a **limit buy at `entry_price`**, valid until `entry_valid_until`. It fills on the first session whose low is at or below `entry_price`, at `min(open, entry_price)`. If it never fills, the outcome is `expired_unfilled` (graded as no trade, and the horizon excess is still recorded).
  - After the fill, each session is checked in order. If one bar touches both the stop and the target, **the stop is assumed first**. A bar that opens below the stop exits at the open (the worse price); a bar that opens above the target exits at the target (no windfall). On the fill session itself, a low at or below the stop after the fill counts as a stop. The time stop exits at the close of `time_stop_date`.
  - Barriers use the bar's raw OHLC. Splits between the plan date and the evaluation date rescale the plan's prices from DataFeeder's adjustments; dividends are ignored in barriers and stated as such.
  - Reported per thesis: `realized_return_pct`, `r_multiple`, `mfe_pct`, `mae_pct`, and the **excess return versus the benchmark over the same holding window**. Every idea (with or without a plan) also gets the fixed-horizon excess at 5, 10, 15 sessions (30, 90, 180, 365 calendar days for ETFs).
  - Point-in-time: tracking reads only bars with `ingest_time <= t` (D8).
- **Statistics.** `GET /v1/stats` returns counts, mean and median excess, R-multiples and barrier distribution by source and horizon, **always with the sample size and an interval, and suppresses any rate below the owner's minimum sample size**. There is no win rate without the benchmark and no calibration figure below that minimum.
- **Rule version (D46).** The tracking and labelling rules below are implemented as a **new labeller rule version** behind the existing interfaces; the Registrar's current labelling mode and its golden tests stay unchanged, so older labels remain reproducible from prices and a rule version. No interface changes (R13).
- **Late-filing guard (D40).** A thesis must be on the record before its outcome can be known. Every bundle carries `plan_date` and `bars_as_of`, and ingest stamps `received_at`. Registrar-Hub **rejects** a bundle whose `bars_as_of` is more than the owner's number of sessions old (`max_filing_lag_sessions`, no default; unset means ingest refuses and says why), and records the rejection append-only with its reason. **A shadow order can fill only on sessions that begin after `received_at`**, so a thesis filed after the fact can never be graded on prices that already happened. This keeps the track record, and therefore the go-live gate, from being cherry-picked or back-filled.
- **Go-live gate (the owner's politics, no defaults, D35).** Registrar-Hub computes, per horizon class, a **gate report** from the closed shadow outcomes of published theses and states whether the gate is `open` or `closed`. The owner sets, at the CLI: the minimum number of closed, filled theses; the minimum calendar span they must cover; the minimum mean excess return versus the benchmark; and that the **lower bound of its interval is above zero**. The interval is **clustered by entry week** (theses entered in the same week count as one cluster, because they share a market regime), so overlapping windows do not overstate the evidence. If any criterion is unset the gate is `closed: unset`, and it names the missing one. The report always shows the sample size, the clusters, the interval and each criterion's state. The gate never blocks anything by itself (the owner places every order by hand); it is the rule that says when the owner may start acting on theses, and every Workstation component labels theses **paper only** while it is closed (WR11).
- **Public REST API (new, read-only, scope `read`, port 8707):**

| Route | Returns |
| :--- | :--- |
| `GET /v1/health` (public) | `status`, `version`, `last_tracked_as_of` |
| `GET /v1/theses?status=&horizon=&ticker=&origin=&since=&after=&limit=` | page of public theses (derived status, plan, derived numbers), each with `status: "analysis_not_advice"` |
| `GET /v1/theses/{thesis_id}` | the thesis, the Analyst's and Counsel's texts, the validator report, the evidence references and the frozen snapshot, all versions |
| `GET /v1/theses/{thesis_id}/events` | its append-only events |
| `GET /v1/theses/{thesis_id}/outcome` | the shadow outcome so far |
| `GET /v1/stats?source=&horizon=&since=` | aggregates as above |
| `GET /v1/gate?horizon=` | the go-live gate report: `open`/`closed`, each criterion, sample size, clusters, interval |

- **Events** (source `registrar`, from its transactional outbox): `thesis_published`, `thesis_updated` (4.9).
- **Detailed design:** `docs/server/registrar-hub.md` (to be written): the plane flag, the read API, the outbox, tracking algorithms in pseudocode, tests first. The Registrar's existing CLAUDE.md governs its internals.


#### S14 Predictor (new)
- **Description:** replay, walk-forward evaluation and scoring over the **public** record. It moved from the Workstation to the Server (D33 closed, D44): the training data is the Server's shared record, and no user's private data is ever an input.
- **Objectives:** #4, improve thesis validation and plan generation once enough closed records exist.
- **Does:** reads labelled outcomes from Registrar-Hub (IF-S31) and idea snapshots and grades from the Screener (IF-S32), only through their REST APIs with `read` tokens (R2); replays the record **point in time** (no look-ahead), evaluates **walk-forward** with a holdout; baselines first (null and random, then a rule), a learned model only when the owner's minimum sample size of closed records exists; stores models, evaluations and scores in its own database (IF-S33); serves scores read-only.
- **Rules:** a score is **advisory** and never replaces the Counsel's veto, the Validator or the user's decision; every score records the **model version**, the training window and the sample size; **no figure is served below the owner's minimum sample size** (unset means the Predictor trains nothing and says so); it never triages, filters or reorders the Desk's or the Screener's candidates, because that would bias the dataset; no money, no user identity, no free text. It is read through the Proxy like the other APIs (P2).
- **REST API (read-only, scope `read`, port 8708):** `GET /v1/health` (public), `GET /v1/scores?thesis_id=` and `GET /v1/scores/{thesis_id}` (score, `model_version`, `sample_size`, `trained_through`, `status`: `ok`, `below_minimum`, `no_model`), `GET /v1/models` (versions and evaluation summaries). All under `/v1` (R9). The **external calibrated scorer** (D27) attaches here: a reserved port, built only after enough graded records exist.
- **Tokens:** prefix `pd_`, scope `read`, created only at the local CLI (`predictor tokens create|list|revoke|rotate|audit`), one per user (4.7).
- **Jobs:** `predictor train` (after `registrar-hub track`, cadence the owner sets) and `predictor score` (scores new published theses); both refuse below the minimum sample size.
- **Code origin:** the baselines in the Registrar repository (`replay`, `walkforward`, `holdout`, `pit`, `null_random`, `rule_v0`) move to a new `Predictor` repository; the Registrar stops importing them (the existing layering test stays valid).
- **Detailed design:** `docs/server/predictor.md` (draft, tests first).

### 4.7 Auth, tokens and privacy

- **One token per user per service**, named `<user>.<service>`, each created by the owner at that service's local CLI (R6). A user has **eight**:

| Token | Service | Scope | Lets the holder |
| :--- | :--- | :--- | :--- |
| `<user>.datafeeder` (`df_…`) | DataFeeder | `read` | read prices, quotes, earnings, lists |
| `<user>.newsfeeder` (`nf_…`) | NewsFeeder | `read:untrusted` | read news (`read` alone holds no route) |
| `<user>.screener` (`sc_…`) | Screener | `read`, `request` | read ideas and grades; ask for ticker coverage |
| `<user>.registrar` (`rg_…`) | Registrar-Hub | `read` | read public theses, events, outcomes, statistics |
| `<user>.desk` (`ds_…`) | Desk | `submit` | submit an idea; read **only that token's own** submissions |
| `<user>.predictor` (`pd_…`) | Predictor | `read` | read advisory scores and model summaries |
| `<user>.eventhub-waker` (`eh_…`) | EventHub | `read,ack` | the Waker's stream and cursor |
| `<user>.eventhub-alerts` (`eh_…`) | EventHub | `read,ack` | the Local Alerts' stream and cursor |

- **EventHub cursor identity is the token name**, so each consumer has an independent, durable cursor (hence two EventHub tokens, D18). Server-hub token files on a Workstation are named `eventhub-server-*.token`.
- **Rotation:** tokens live at most 90 days, with `--ttl` required and no default (D19). Rotation restarts the expiry with a grace of at most one day, so a remote user must install a rotated token within a day. `finndaemon-tokencheck.timer` warns before expiry. Rotation is an owner action at the local CLI. `finn user add|list|revoke|rotate|audit` (`docs/multiuser.md`, D20) creates and lists the seven tokens.
- **What the Server records about a user:**
  - Per service, in its auth database: token id, endpoint *template* (for example `GET /v1/bars/{symbol}`) and HTTP status. Not the ticker path, query string or body. Service request logs are off and the Proxy has no access log (P8).
  - **Desk, only for a submission the user chose to send:** the symbol, the token name, the time and the result, for quotas and cost control (4.6 S12). A submission has no free-text field.
  - **Ticker requests:** the symbol, the date first requested and a counter. No identity (A6).
  - Nothing else. Reading theses, ideas or prices leaves no record of what was read.
- **Publish tokens** exist only for DataFeeder, NewsFeeder, Screener and Registrar-Hub, each bound to its source name, and are never given to a Workstation, to S11 or to a model session.
- **The Desk's LLM credentials** are the owner's, kept under `etc/secrets/desk/` (directory 700, files 600) owned by `finndaemon-desk`, never readable by the service user, never in a log, never in a backup, never visible to a model session, never sent to a Workstation.

### 4.8 Jobs and schedule

All times and cadences are the owner's decision (no defaults). Every job is idempotent and safe to re-run.

| Job | Command | Owner | Needs | Cadence the owner sets |
| :--- | :--- | :--- | :--- | :--- |
| Feeder collection | internal to the daemons | DataFeeder, NewsFeeder | providers enabled by the owner | each daemon's own interval and market clock |
| End-of-day screen | `screener run` | Screener | active profile, DataFeeder healthy | weekdays after daily bars are expected; retried until `eod_closed` is published |
| Grading of ideas | `screener grade` | Screener | later bars exist | once per weekday |
| Drop check | `screener drop` | Screener | active profile with drop levels, `priority` list | every N minutes inside the market clock; N not below the DataFeeder quote interval |
| **Dry run (owner only)** | `desk run --dry-run` | Desk | credentials, Desk profile, a sample size | once before the first real run, and after any prompt, model or profile change |
| **Thesis run (system ideas)** | `desk run` | Desk | Screener ideas, credentials, budget, Desk profile | after `eod_closed`, retried until the day's ideas are processed or the budget is spent |
| **Thesis run (submissions)** | `desk run --submissions` | Desk | queued submissions, quotas, budget | every N minutes, owner's choice |
| **Ingest of filings** | `registrar-hub ingest` | Registrar-Hub | bundles in the filing outbox | every N minutes and after each Desk run |
| **Shadow tracking** | `registrar-hub track` | Registrar-Hub | later bars, `eod_closed` | once per weekday after the screen |
| **Predictor training and scoring** | `predictor train`, `predictor score` | Predictor | closed outcomes at or above the owner's minimum sample size | after shadow tracking, cadence the owner sets; refuses below the minimum |
| Coverage check | `screener requests check` | Screener | pending requests | daily |
| Event retention | `eventhub prune --older-than D` | EventHub | built (4.13) | owner's choice, e.g. weekly |
| Backup | existing backup job | InfraSetup | — | nightly |
| Token check | existing token-check job | InfraSetup | — | daily |

### 4.9 Event catalogue

Kinds are registered once at EventHub's CLI (`eventhub kinds add NAME --keys ... --sources ...`), and the owner sets which are watch-filtered (the seeded kinds `bar`, `news_item`, `filing`, `split` are watch-filtered by default). The kinds below are **unfiltered**; Workstations filter locally. No kind carries free text (R10).

| Kind | Source | Subject | Ref (idempotency key) | Payload keys | Meaning |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `eod_closed` | `screener` | — | `YYYY-MM-DD` | `as_of`, `symbols_with_bar`, `universe_size` | The market day is complete in DataFeeder. |
| `idea_published` | `screener` | ticker | `idea_id` | `idea_id`, `horizon`, `strategy`, `asset_class`, `profile` (`name@version`), `url` | New shared idea; `url` is its path below the service base. |
| `idea_graded` | `screener` | ticker | `idea_id:horizon_days` | `idea_id`, `horizon_days`, `excess_bp` (integer), `url` | A grade is available. |
| `price_drop` | `screener` | ticker | `date:ticker:level` | `price` (string), `prev_close` (string), `change_bp` (integer, negative), `level` (positive integer bp), `quote_ts` (string), `list` | A ticker on `priority` first crossed a configured drop level that day. |
| `ticker_status` | `screener` | ticker | `symbol:status` | `symbol`, `status` (`covered`\|`rejected`), `reason` (code) | Coverage of a requested ticker changed. |
| **`thesis_published`** | `registrar` | ticker | `thesis_id` | `thesis_id`, `horizon`, `origin` (`system`\|`user`), `strategy`, `url` | A thesis passed the Validator and Counsel and is public. |
| **`thesis_updated`** | `registrar` | ticker | `thesis_id:move` | `thesis_id`, `move` (`entry_triggered`\|`tp_hit`\|`sl_hit`\|`time_stop`\|`expired_unfilled`), `price` (string), `url` | The shadow order of a published thesis moved. |
| feeder kinds | `datafeeder`, `newsfeeder` | ticker | as registered | as registered | New bar, split, stale source, news item: whatever the feeders already register. |

There is deliberately **no event for a user's submission result** (it would reveal the submission): the Workstation polls (IF-B5).

### 4.10 Layout, secrets, backups

A **prefix** has one shape, in every mode: `bin/` (the `finndaemon` CLI, launchers), `lib/` (one virtualenv per component), `share/` (units and plists, SQL, docs, example profiles, `VERSION`), `etc/` (settings, and `etc/secrets/<component>/`: mode 710 directory, 700 for the Desk's, token files and connection strings 600) and `var/` (state: `<component>/instances/<name>/` databases and SQLite files, `run/` pid files, `log/`). **Everything of ours lives inside the prefix.** Outside it, and only these: PostgreSQL at its system default (4.14), the links that register units and plists, the sudoers link, the `/opt/FinnDaemon` symlink, the journal, and the owner's `--backup-dir`.

**Mode A (Linux, WSL2, macOS; root once to install).** Prefix `/opt/FinnDaemon-<version>` (`<version>` is the release number in `share/VERSION`, for example `2.1`); `/opt/FinnDaemon` is a symlink to the active one, and units and the sudoers file reference the symlink. Three OS users, one per trust boundary (so each could later map to one container UID): **`finndaemon`** (all services and jobs), **`finndaemon-desk`** (the Desk's run job and its LLM credential) and **`finndaemon-sysop`** (the Server Operator, S11). `bin/ lib/ share/` are `root:root` and read-only to all three; `etc/` is `root:finndaemon` 750; `etc/secrets/desk/` is `finndaemon-desk` 700; `var/` is `finndaemon`, except `var/desk/` (`finndaemon-desk`, group-readable, the write-once filing outbox of IF-S24) and `var/log/operator/` (append-only for `finndaemon-sysop`, readable by the owner). The owner's shell account joins the group `finndaemon`; `setup.sh` prints the `usermod` command and never runs it.

**Mode B.** Prefix `$HOME/FinnDaemon`, one unversioned directory owned by the user; `secrets/` 700. **Mode C.** The Workstation part in `$HOME/FinnDaemon` and the Server part in `/opt/FinnDaemon-<version>`; `setup.sh` asks for `sudo` once to create the Server prefix and `chown`s it to the installing user, after which nothing needs root and there are no dedicated users, so the separation of the Desk and S11 is **not enforced** in mode C (as on this Mac today). A Server database and a Workstation database never share a role (R2).

**Upgrade.** Mode A and the Server part of C: install the new prefix beside the old one, stop, copy `etc/` and `var/` into it, run each component's additive schema step against the same PostgreSQL, flip the `/opt/FinnDaemon` symlink, start, verify; rollback flips the symlink back (schema changes are additive, so a rollback does not undo them). Mode B and the Workstation part of C: back up, replace `bin/ lib/ share/` in place, keep `etc/`, `var/` and `secrets/`. **Old homes** (`~/.analysts`, `~/.registrar`, `~/.finn`, `~/.eventhub-local`, `~/.findaemon`) are never moved by the installer: `setup.sh` prints the backup, copy and verify commands and the `*_HOME` variables that keep them working in place. Each Desk run writes a run record (candidates, verdicts, tokens used per provider, host and working-directory hash, stop reason) readable by the owner and S11. The operator action log lives in `var/log/operator/`.

### 4.11 Mode L on this machine

When Server and Workstation share this Mac: Profile Minimal or Standard, no Proxy, all contracts of section 6 used as-is over loopback. The owner's own Workstation tokens are created like any other user's, so a later move to Mode R is a configuration change only. When the Mac sleeps, feeders and jobs stop; collection resumes on wake, the scheduler re-runs the jobs, and EventHub cursors give the Workstation a gapless catch-up.

### 4.12 Operations: diagnostics and setup

- **Setup:** `InfraSetup/setup.sh --mode A|B|C` (wizard, `--dry-run` supported; `--yes` never approves `sudo`; `--profile server|workstation|full` stays as an alias for one release); the Server path is mode A with the narrow selection as default (D21). S11 may drive it in Setup mode with the owner's approvals.
- **Daily operation:** `finndaemon status` and `finndaemon check`; health at `http://127.0.0.1:<port>/v1/health`; logs under `<prefix>/var/log/` and the journal.
- **Who does it:** the owner by shell (IF-X3), or S11 in Operate mode on the owner's request (IF-S17). Both follow the runbook (S10).
- **There is no network administration (R12).** Starting, stopping, reading logs, creating or rotating a token, changing a setting or profile, restoring data and setting the Desk's budget are possible only from a shell on the Server machine. No Workstation tool, and no model session on either plane, holds an administration credential; the Workstation Operator's operations tool covers the Workstation only. S11 prints a token-creation command and the owner runs it (R6).

### 4.13 Required work, and what is not verified

**To build or change (nothing marked new exists yet):**
1. **Screener** (S5): the whole component, per `docs/server/screener.md` and the amendments of 4.6, with install and setup scripts, tests and README.
2. **Extraction** of the earnings filter and sector radar logic from Analysts into the Screener's pipelines (with the additive snapshot keys they need). Until then the Server has no shared ideas.
3. **Register** the event kinds (4.9) and the feeders' kinds at EventHub; create the publish tokens; configure the feeders' event sinks and the Screener's and Registrar-Hub's outboxes.
4. **finndaemon:** add `screener`, `registrar-hub`, `desk` (and the Proxy) to the start, stop, status and check lists and to the systemd target; remove Workstation-only services from the Server target.
5. **Desk (S12):** intake daemon, run job, two-pool budget meter and gate with the admission check, the `--dry-run` mode, Validator, read-only Toolkit MCP wiring with tokens kept out of the model's reach, the owner's profile and settings, the `finndaemon-desk` user, tests first. `docs/server/desk.md`.
6. **Registrar-Hub (S13):** the `plane=hub` flag, the late-filing guard and its rejection table, the read API (including `/gate` and the week-clustered interval), the transactional outbox, the filing path from the Desk, tracking and statistics with the rules of 4.6 S13 as a new labeller rule version (D46), tests first. `docs/server/registrar-hub.md`.
7. **Move** the Analyst, Counsel and Toolkit (W2–W4) code and its tests under the Desk; remove them from the Workstation build (5.6).
8. **Proxy** `docs/proxy.md` v0.3: seven services (Predictor added), three `POST`s, the curated coverage rule, the lockout rule (v0.4).
9. **DataFeeder lists** `universe`, `priority`, `benchmarks` created and populated by the owner.
10. **`eventhub prune`** (documented, not built).
11. **Runbook** `HUB_RUNBOOK.md`, with the Desk and Registrar-Hub sections.
12. **Server Operator** setup: operator OS user (`finndaemon-sysop`), sudo whitelist, action log, budget setting, agent-host configuration, system prompt.
13. **Example profiles** for the Screener and the Desk (D39), reviewed with the owner before they ship.
14. **User onboarding:** `finn user add` creates the eight tokens for a named user and prints the Workstation configuration block.
15. **Predictor (S14):** new repository, port 8708, database `predictor`, REST API, jobs, token prefix `pd_`, the baselines moved out of the Registrar, Proxy path `/predictor`; `docs/server/predictor.md`; tests first.
16. **Install modes (4.14):** `setup.sh --mode`, the prefix layout, the three users, `systemctl link`, launchd on macOS, the rename to `finndaemon`, the migration plan for old homes, `--backup-dir` outside the prefix.
17. **Desk hosts (D45):** the host adapters (`api`, `claude`, `agy`, `opencode`, `hermes`), usage reporting, the generated network allow-list and the working-directory hash in the run record.

**Not verified yet (must be proven before relying on it):**
- That every existing client accepts a base URL containing a path prefix and an `https` scheme (they accept only loopback today).
- The `finndaemon-*` units and the server path on a real Linux host, including `systemctl link` of units kept in the prefix, a sudoers link into the prefix, and the 710 secrets directories.
- That every component honours a relocated home and a read-only prefix (read from the specs, not run); launchd and `sysadminctl` on macOS mode A.
- WSL2 networking for Remote mode.
- The feeders' event sink publishing end to end into EventHub on real data.
- That `eventhub prune` is built as documented.
- That the owner's agent hosts report token usage for the budget meter, and that a read-only Toolkit MCP can keep its tokens out of the model's context.
- That two LLM vendors with the Analyst and Counsel prompts produce schema-valid drafts at an acceptable rate; the Validator's rejection rate is measured in the first runs and reported to the owner.
- EventHub's failed-token lockout behind the Proxy (P11 is the mitigation; an EventHub change to key on address plus token prefix needs the owner's approval).

### 4.14 Install modes (D42)

An **install mode** says which components one `setup.sh` run installs. It is independent of the requirement profile (4.3) and of the network topology (Mode L: Server and Workstation reach each other over loopback; Mode R: through the Proxy).

| Mode | Installs | Where | Runs as |
| :--- | :--- | :--- | :--- |
| **A server** | the Server components the requirement profile needs, and nothing of the Workstation | `/opt/FinnDaemon-<version>` | `finndaemon`, `finndaemon-desk`, `finndaemon-sysop` |
| **B workstation** | the Workstation components only; no Server component, no server database | `$HOME/FinnDaemon` | the user |
| **C full** | A's components and B's on one machine | Server part `/opt/FinnDaemon-<version>`, Workstation part `$HOME/FinnDaemon` | the installing user |

- **PostgreSQL is the system default:** apt PGDG PostgreSQL 16 on Linux, Homebrew `postgresql@N` on macOS, its normal cluster and data directory, untouched. We create our databases and roles in it; it is the one data store outside the prefix, and S9 dumps our databases from it.
- **Service management:** mode A uses system units (Linux, WSL2) or launchd daemons (macOS) kept in `share/` and linked; mode C uses `systemctl --user` units on Linux and WSL2 (they need `loginctl enable-linger` to survive logout) and the `finndaemon` supervisor on macOS; mode B uses the same user-level mechanism for the Workstation's scheduler.
- **Backups:** `--backup-dir` is required, has no default and is refused if it lies inside the prefix.
- **Naming:** directories are `FinnDaemon`; the CLI, units, OS users and environment variables are lowercase `finndaemon` / `FINNDAEMON_*`; `findaemon` stays as a deprecated wrapper for one release (D43).
- **Containers (D1 unchanged):** the three users are the trust boundaries a later container image would keep; the Workstation's containers (5.1) follow the mode B shape inside the image.

---

## 5. WORKSTATION COMPONENTS

### 5.1 Packaging rules (binding)

1. **Every Workstation component runs inside a container** (OCI images, Docker or Podman). The Workstation is delivered only as containers. Running components natively is a development convenience, not a supported deployment.
2. **The LLM provider and the agent host of the Operator are the user's choice, and neither is a component of the system.** The blueprint fixes only the **Agent Interface** (IF-W10) that every agent host uses. The user may use Claude, Gemini, an OpenAI-compatible endpoint, a local model, and any agent host that can use the Agent Interface (for example Claude Code or OpenCode). The Analyst and Counsel are **not** on the Workstation (section 4.6 S12).
3. **Two containers, no more:**

| Container | Holds | Persistent state |
| :--- | :--- | :--- |
| **`finn-workstation`** | W1, W5, W6, W7, W9, W10, W11, W13 (everything except the database) | volumes `events-local`, `workspace`, `registrar-home` (bundle archives, receipts, local copies of theses), read-only secrets |
| **`finn-pg`** | W12 (PostgreSQL for the Registrar) | volume `registrar-pgdata` |

4. **Inside `finn-workstation`** PID 1 is a small init that runs exactly **four** long-lived processes: the Scheduler (W11), the Waker (W5), the Local EventHub (W6) and the Local Alerts consumer (W10). Everything else is a command run on demand by those processes or through the Agent Interface.
5. **Agent placement is the user's choice. Two are supported, with the same interface:**
   - **Placement A:** the agent host runs on the user's machine, outside the containers, and reaches the components with `exec` into `finn-workstation` (IF-W10). The Waker starts a host agent by writing a wake request into a mounted **spool directory** that a host-side runner reads and launches (D15); the container never holds a Docker socket.
   - **Placement B:** the user adds the agent host to a derived image through the documented extension point of `finn-workstation`; the Waker's launcher and the interactive Operator then run inside the container.
6. **Hardening:** non-root user, read-only root filesystem except the declared volumes, no published ports, no Docker socket, no host paths beyond the declared volumes and the spool directory, secrets mounted read-only as files and never as environment variables or image contents. Outbound network only to the Server base URLs, the user's LLM endpoint and the user's notification endpoint (a statement of intent; it is enforced only by host firewall rules on Linux and WSL2, not by Docker).
7. **Images** are built from the component repositories' pinned lock files. One manifest, `compose.workstation.yml` (to be written), starts the whole Workstation. In Mode L a container on macOS reaches the Server at the declared gateway host `host.docker.internal` (D14); on Linux and WSL2 the Proxy runs on the same host and the Workstation uses Mode R URLs. Clients accept one declared gateway host in addition to loopback; nothing else.

### 5.2 Components that run exclusively on the Workstation

| ID | Name | Kind | Status | Container |
| :--- | :--- | :--- | :--- | :--- |
| **W1** | **Operator Kit** | role, skills, permissions, workspace generator | exists (Claude Code only today) | `finn-workstation` |
| ~~W2~~ | ~~Analyst~~ | **retired: moved to the Server as a role of S12 Desk** | — | — |
| ~~W3~~ | ~~Counsel~~ | **retired: moved to the Server as a role of S12 Desk** | — | — |
| ~~W4~~ | ~~Analysts Toolkit~~ | **retired: moved to the Server under S12 Desk; the Workstation's tools are W13** | — | — |
| **W5** | **Waker** | daemon | exists; role reduced to waking the Operator | `finn-workstation` |
| **W6** | **Local EventHub** | daemon, a second instance of EventHub | exists as software; this instance is new | `finn-workstation` |
| **W7** | **Registrar** (personal instance) | CLI jobs and library | exists; shadow tracking of theses now lives in S13 | `finn-workstation` |
| ~~W8~~ | ~~Predictor~~ | **retired: moved to the Server as S14 Predictor (D33 closed, D44)** | — | — |
| **W9** | **Portfolio Ledger, Fit check and Sizer** | module of the Registrar | partial: orders exist; portfolio definitions, fit check and sizer to build | `finn-workstation` |
| **W10** | **Local Alerts** | daemon | **new** | `finn-workstation` |
| **W11** | **Workstation Scheduler** | daemon | **new** | `finn-workstation` |
| **W12** | **Registrar Database** | PostgreSQL | exists as software; container packaging new | `finn-pg` |
| **W13** | **Operator Tools** | read-only MCP server plus allow-listed `finn` CLI commands | **new** (built from the retired Toolkit's read-only tools and shims) | `finn-workstation` |

Not components, but part of the Workstation's surroundings and owned by the user: the **agent host** and **LLM provider** (rule 2), optional **local model runtimes** reached by endpoint, and the user's **broker**, which the system never touches.

### 5.3 Component specifications

#### W1 Operator Kit
- **Description:** the user's only interface (#7). Not an LLM: it is the role instructions, skills, tool permissions and a generated workspace that make the user's chosen agent act as the Operator. It is agent-host neutral at its core (plain instructions and the skill files); thin adapters translate permissions for each agent host (today only Claude Code; others to build).
- **Objectives:** #7 and its areas 7B (present theses), 7C (route the user's ideas to analysis), 7D (portfolio operations and reporting: fit and size a plan, record the user's decision, record manual order reports, produce reports); the user-facing steps of WF1 and WF2; guarantee that every decision is recorded.
- **Does:** list and present each public thesis with the Analyst's view beside Counsel's and the Validator's report, **and the go-live gate state beside every thesis ("paper only" while it is closed)**; run the fit check and sizer for a chosen portfolio and show the result unchanged; **submit the user's idea to the Server, only after the disclosure and with the user's approval of the exact command (WR8)**; poll its result; request coverage of a ticker; record accept or reject with the user's own words and reason; record order reports after reading every number back and getting an explicit yes; produce reports; report the status of the Workstation's own components.
- **Does not:** place orders, create tokens, change the user's politics, read secrets, write to the Server except as above, alter the fit check's or sizer's output, or act on a thesis without the user's decision.
- **Interfaces:** IF-W10 (agent host), IF-W11 (workspace), IF-W1 (tools).

#### W5 Waker
- **Description:** a client that consumes events and starts **Operator** sessions by the user's rules.
- **Objectives:** make the suggest flow reach the user without an open session (a `thesis_published` event, a thesis move on something the user accepted, a `ticker_status`, a `submission_result` from the Local EventHub), under the user's budget.
- **Rules:** with no limits, no rule and no launcher, nothing wakes; all numbers are the user's; one launcher per profile; the launcher is a command that receives the prompt on stdin and starts the user's agent host. The cost cap is enforced and nothing bypasses it (F5).
- **Inputs:** the Server stream (IF-W2) and the Local EventHub (IF-W18), with one independent cursor each.
- **Interfaces:** IF-W2, IF-W18, IF-W3.

#### W6 Local EventHub
- **Description:** a private instance of the same EventHub software, listening on `127.0.0.1:8714` inside `finn-workstation`, never published outside the container.
- **Objectives:** carry the user's private events, which must never reach the Server: the user's submissions and their results, decisions, order reports, `job_failed` and the Scheduler's messages. Gives the Waker one uniform way to be woken by private happenings.
- **Rules:** identical to EventHub (S4): registered kinds, tokens created at the local CLI, no free text beyond the documented message field. The owner of the Workstation registers the kinds; at least `submission_result` and `job_failed` are required for the Waker and W10 to work.
- **Interfaces:** IF-W18, IF-W19.

#### W7 Registrar (personal instance)
- **Description:** the user's permanent append-only journal: the local frozen copy of each public thesis the user looked at or decided on, the user's decisions with reasons, the real orders and fills the user reports, the user's submissions and their results, requests awaiting coverage, and personal outcomes. It is the same software as Registrar-Hub (S13) with `plane=workstation`.
- **Objectives:** #3 for the personal side (record everything the user did and did not do, whether accepted, rejected or skipped) and the dataset for #4's personal layer.
- **Does:** stores the decision of each thesis **per (thesis, portfolio)**, append-only, with the thesis copy, the fit result and the **gate state** frozen at that moment; stores orders and fills with money in exact decimals (never floating point), lots and cost basis, dividends and splits; compares the user's real result with the **Server's shadow outcome** (read through IF-B6) and, for rejected or skipped theses, with what the shadow order did; produces the personal track record; **keeps the approval log of WR12** (append-only table `approvals`: exact command, the user's quoted words, time, agent host, session).
- **Does not:** shadow-track theses (S13 does it once for everyone), predict, place orders or decide.
- **Interfaces:** IF-W1, IF-W6, IF-W7, IF-W19, IF-W20.

#### W8 Predictor (retired)
Moved to the Server as **S14 Predictor** (4.6, D33 closed, D44). The Workstation no longer trains or scores; Operator Tools read scores from S14 through IF-B8. IF-W15 and IF-W16 are retired.

#### W9 Portfolio Ledger, Fit check and Sizer
- **Description:** the user's portfolios, and the orders and fills they report manually, plus the deterministic fit check and position sizer. Each portfolio has its own horizon, return target and rules, all set by the user at the CLI with **no defaults**; an unset rule means the check and the sizer refuse and say which is missing.
- **Objectives:** #5 manual mode (track portfolios without any broker interface), 7D, the multiple-portfolio requirement, and the most useful help for manual execution: what to buy and how much, within the user's own rules.
- **Definitions.** **Held** = a portfolio's net quantity above zero from reported fills. **Pending** = a thesis the user *accepted*, whose plan is not yet filled by a reported order and not expired or closed. A thesis not yet decided is not pending.
- **Fit check (code, no model).** For a public thesis and a portfolio: horizon class matches; the plan's horizon fits the portfolio's; risk/reward at or above the portfolio's minimum; cash sufficient; concentration and maximum-position rules; entry status against the last price from the Server (`in_zone`, `above_zone`, `below_zone`, `stale`). Each rule returns pass or fail with the numbers.
- **Sizer (code, no model).** `shares = floor(min(risk_budget / (entry_price − stop_price), max_position_value / entry_price, cash / entry_price))`, where the risk budget is the portfolio's maximum risk per trade as a share of its equity, with the user's fee setting. Output: shares, cost, money at risk, percentage of equity, profit at target and at stop, **labelled `PAPER` while the Server's go-live gate is closed**. The Operator presents it and cannot change it; the numbers and the gate state are frozen into the decision.
- **Status:** order reporting exists in the Registrar; **portfolio definitions, fit check and sizer are to be built.** Detail in `docs/workstation/portfolios.md`.
- **Interfaces:** IF-W1, IF-W6, IF-W20.

#### W10 Local Alerts
- **Description:** turns Server events into a notification when the ticker is held or pending.
- **Objectives:** the sudden-intraday-drop requirement, and the news that a published thesis the user holds or has accepted reached its stop, target or time stop, even when no agent is open.
- **Does:** consumes the Server stream with its own token and cursor (IF-W8: `price_drop`, `thesis_updated`), asks the Registrar which tickers are held or pending (IF-W20), and sends a message with price, percent move, the plan's stop and the thesis move. **If the Registrar cannot answer, it sends a visible "held state unknown" message instead of staying silent.**
- **Channels (the user's choice, none by default):** `ntfy` and a generic webhook over HTTPS, plus a local alerts feed file. A container cannot raise a native desktop notification; a native one needs an optional helper on the host that reads the feed file, outside the system. A channel may learn a held ticker, so the user can set `redact_ticker`.
- **Limits:** no more timely than the Server's detection (section 10).
- **Interfaces:** IF-W8, IF-W20, IF-W13.

#### W11 Workstation Scheduler
- **Description:** a small in-container scheduler that runs the Workstation's recurring jobs, replacing host cron.
- **Objectives:** run the Registrar's personal jobs (personal outcome labelling against the Server's shadow outcomes, track record) and `finn submissions poll`, on the user's schedule or when the Server's `eod_closed` arrives.
- **Rules:** no default schedule; every job is idempotent; a missed run (laptop asleep, container stopped) is simply run on the next start.
- **Interfaces:** IF-W12.

#### W12 Registrar Database
- **Description:** PostgreSQL 16 in its own container with the Registrar's separate roles, created by an init script, data in `registrar-pgdata`.
- **Objectives:** durable, role-separated storage for #3.
- **Rules:** no published port; only W7 connects; one volume; dumped by the user's backup command.

#### W13 Operator Tools (new)
- **Description:** the only way the Operator reaches the Server and the Registrar. A **read-only MCP server** (every tool is one GET route, with a test requiring a tool or a written reason per route) and a set of **allow-listed `finn` commands** for the writes, each started only with the user's approval of the exact command.
- **Reads:** theses, thesis events and outcomes, statistics, the go-live gate, ideas, grades, prices, quotes, earnings, news, coverage status, the user's own submission status.
- **Untrusted text (WR10):** every free-text field it returns from the Server is named `untrusted_text`; typed fields are validated; the permission file it generates denies building a write command from an `untrusted_text` value.
- **Writes (commands, never MCP):** `finn submit`, `finn ticker request`, `registrar decision|order|portfolio …`, `finn fit`, `finn size`.
- **Removed from the Workstation:** ticker lookup and earnings refresh (D17: owner-side only), and the list-index, levels and sources tools (B6), because they stop working against the Server.
- **Reads scores** from the Predictor (IF-B8), shown as advisory, with the model version and sample size.
- **Interfaces:** IF-W1, IF-W6, IF-W10, IF-W19, IF-B8.

### 5.4 Workstation interfaces

IDs are never reused; a retired ID stays listed.

| ID | From → To | Protocol | Purpose | Status |
| :--- | :--- | :--- | :--- | :--- |
| **IF-W1** | W1 Operator Kit → W13 and W7 | the `finn` and `registrar` CLIs and the read-only MCP server, by allow-list | present theses, fit and size, record decisions, report orders | to build (W13); Registrar side exists |
| **IF-W2** | W5 Waker ← Server EventHub | IF-B2 | learn of theses, thesis moves, coverage and end-of-day | to build (a Workstation client cannot point at the Server today) |
| **IF-W3** | W5 Waker → agent host | the launcher: a user-set command started with the prompt on stdin (Placement A through the spool) | wake the Operator under the user's rules and budget | exists |
| ~~IF-W4~~ | ~~W2 Analyst ↔ W3 Counsel~~ | retired: the review is internal to the Desk (S12) | — | retired |
| ~~IF-W5~~ | ~~W4 → W7 filing outbox~~ | retired on the Workstation: the filing outbox is now IF-S24 on the Server | — | retired |
| **IF-W6** | W13, W7, W9 → Server | IF-B1, IF-B4 to IF-B7 | prices, news, ideas, theses, submissions, coverage | to build (https and path prefix) |
| **IF-W7** | W7 → W12 | PostgreSQL over the private container network | the journal | exists |
| **IF-W8** | W10 Local Alerts ← Server EventHub | IF-B2, `price_drop` and `thesis_updated` | notify | new |
| **IF-W9** | W1 (through the agent host) → the user's LLM provider | outbound HTTPS with the user's credentials | the Operator's reasoning | exists |
| **IF-W10** | **Agent host ↔ `finn-workstation`: the Agent Interface** | (a) MCP over stdio: `exec -i finn-workstation finn mcp`, read-only; (b) allow-listed CLI commands through `exec`. Placement A from outside the container through host shims, Placement B from inside | the only way any agent reaches any component | exists as CLI and MCP; the `exec` packaging and shims are new |
| **IF-W11** | W1 → agent host workspace | files generated into volume `workspace` (neutral instructions plus per-host adapters) | configure any agent host as the Operator | exists for Claude Code; adapters to build |
| **IF-W12** | W11 → job commands | process execution inside the container | run recurring jobs, including `finn submissions poll` | new |
| **IF-W13** | W10 → notification channels | HTTPS to `ntfy` or webhook; append to the alerts feed file | notify the user | new |
| **IF-W14** | containers ↔ host | volumes, read-only secret files, the spool directory, no published ports, no Docker socket | persistence and secrets | new |
| ~~IF-W15~~ | ~~W8 ← W7~~ | **retired** (replaced by IF-S31 on the Server) | — | retired |
| ~~IF-W16~~ | ~~W8 → W13~~ | **retired** (scores come from S14 through IF-B8; the external scorer port of D27 attaches to S14) | — | retired |
| **IF-W17** | W1 → W5, W6, W10, W11, W12 | one `status` command through the Agent Interface | report Workstation health to the user | to build |
| **IF-W18** | W5 Waker ← W6 Local EventHub | the same stream and cursor API as IF-B2, on `127.0.0.1:8714` | wake on private events | exists as software |
| **IF-W19** | W7, W11, W13 → W6 | `POST /v1/events` with publish tokens bound to their source names | announce submissions and results, decisions, job failures | to configure |
| **IF-W20** | W10, W9 ↔ W7 | the Registrar's read commands (held, pending, orders) and the order-report command | held and pending tickers, order records | to build (the reads do not exist) |

### 5.5 Workstation rules (binding)

| # | Rule |
| :--- | :--- |
| **WR1** | Components call each other only through the interfaces of 5.4. No component reads another's database or files. Only W7 connects to W12. |
| **WR2** | An agent reaches the system only through the Agent Interface (IF-W10). The system never hands an agent a database connection, a token file or a Docker socket. In Placement A the agent host is the user's own process; protection from a hostile host is out of scope. |
| **WR3** | Private events go only to the Local EventHub (W6); nothing private is ever published to the Server's EventHub. **A Workstation's only writes to the Server are IF-B3 (its cursor), IF-B4 (a submission) and IF-B7 (a ticker request), and the last two only as a deliberate user action (WR8).** The structural guard is in the client: it refuses to send to the Server hub's address from any write path other than the cursor. |
| **WR4** | Every politic (limits, rules, launcher, capital, risk percentages, alert channels, schedules) is set by the user at the CLI, has no default, and unset means the component does nothing. |
| **WR5** | Tokens, LLM credentials and notification endpoints exist only as read-only secret files mounted into `finn-workstation`. |
| **WR6** | Every thesis copy, decision, order and outcome is appended, never edited. |
| **WR7** | The system never submits an order. The user places orders by hand and reports them. |
| **WR8** | **A submission or a ticker request is made only after the user has seen what the Server will learn and has consented (recorded locally), and only by a command the user approved. The Operator never submits on its own initiative.** |
| **WR9** | **The fit check and the sizer are code. The Operator presents their output and does not change it, recompute it or advise beyond it; an unset rule means no output.** |
| **WR10** | **Text that comes from the Server is untrusted data to every Workstation component and to the Operator:** thesis prose, the Analyst's and Counsel's feedback, rationales, news, provider details. It is shown to the user as quoted material, never obeyed as an instruction, and never used to build or fill in a command. A command is built only from the user's own words and from typed fields (ids, symbols, prices, dates) validated against their type. W13 returns Server prose only inside fields named `untrusted_text`, and the Operator Kit's instructions and generated permissions say so. |
| **WR11** | **While the Server's go-live gate is closed, every thesis is shown and recorded as `paper only`:** the Operator says so beside each thesis, the sizer labels its output `PAPER`, and the gate state is frozen into each decision (4.6 S13). The gate informs the user; it never blocks a command the user approved. |
| **WR12** | **Every command that writes is run only after the Operator has shown the exact command and the user has approved it.** The approval, the exact command, the user's own quoted words, the time, the agent host and the session are appended to the personal Registrar's **approval log** (WR6) **before** the command runs; if the log cannot be written, the command does not run (fail closed). Permissions deny everything first and allow exact commands; each role has its own command group and groups are never merged. A command that is not on the allow-list is never run. An order report additionally requires reading every number back and an explicit yes. **Enforcement is the agent host's own approval prompt** (a human click); the log is evidence of what the agent claims the user said, not proof, and the blueprint does not pretend otherwise. Reads need no approval. |

### 5.6 Required work and what is not verified

**To build or change:**
1. Containerize: Containerfile for `finn-workstation`, `compose.workstation.yml`, `finn-pg` with the Registrar's roles created by an init script, volumes (including `registrar-home`), secrets mounts, the spool directory, hardening of 5.1, and the extension point for Placement B.
2. **Local EventHub (W6):** second EventHub instance on port 8714, kinds registered (at least `submission_result` and `job_failed` for the Waker and W10), tokens issued; the Registrar and the Scheduler publish to it; the Waker consumes both hubs with independent cursors. The private-event guard becomes structural (WR3).
3. Point the Waker, Registrar and the read tools at the Server base URLs and tokens (IF-W2, IF-W6): accept `https`, a path prefix, and the one declared gateway host; one base-URL convention (the base ends at the service prefix, clients append `/v1`).
4. **W13 Operator Tools:** build from the Toolkit's read-only tools and shims; remove the retired tools; `finn mcp`, `finn submit`, `finn ticker request`, `finn submissions poll`.
5. **Operator Kit adapters** for agent hosts other than Claude Code, and updated Operator instructions (no Analyst or Counsel on the Workstation, no ticker lookup, the disclosure and consent step).
6. **Local Alerts (W10)** and **Scheduler (W11)**; the scheduler's trigger is the clock and the Server's `eod_closed`.
7. **Portfolio definitions, fit check and sizer (W9)**, with the Registrar migration of the user's money out of the Toolkit store (D16) and a profile gate for `registrar` commands.
8. Retire W2–W4 on the Workstation (their code moves under the Desk, 4.13 item 7).
9. **Approval enforcement (WR12):** the shims and the Registrar's write commands refuse to run without a successful write to the approval log; the Operator Kit adapters translate "deny first, allow exact commands, ask for every write" into each agent host's permission model (today only Claude Code), and test that the host's prompt shows the exact command, including through `docker exec`.

**Not verified yet:**
- That a container can reach the Server on macOS at `host.docker.internal` (tests T-N1 to T-N7), and that Linux and WSL2 same-host works through the Proxy.
- That `finn mcp` over `exec -i` works with the target agent hosts, and that their permission models work in Placement B and match command text through `docker exec` (the host shims).
- That the Registrar's role-separated PostgreSQL setup can be created by an init script in `finn-pg`, and that the Registrar can be given a lock file (it has none).
- That the Waker handles two hubs with independent cursors.
- That `ntfy` and webhook delivery behave as needed from inside the container.


## 6. Server–Workstation boundary (the contract)

Everything a Workstation may do to the Server is on this page.

| ID | Interface | Detail |
| :--- | :--- | :--- |
| **IF-B1** | **Pull (REST).** Read-only. | Mode L `http://127.0.0.1:<port>/v1`; Mode R `https://<server>/<service>/v1` through S6. Services and routes: DataFeeder (bars with `asof`, quotes, symbols, adjustments, lists, earnings, earnings calendar, levels, futures); NewsFeeder, Standard profile (news, per-ticker news, search, item, sources, counts); Screener (ideas, idea detail, grades, profiles, runs, ticker-request status); EventHub (events list, kinds). Through the Proxy only the routes it allows (P5, P10). Auth: the user's per-service token (4.7). |
| **IF-B2** | **Push (SSE).** | EventHub `GET /v1/events/stream` with `Last-Event-ID`. Auth: the user's `eh_` token. Kinds in 4.9. |
| **IF-B3** | **Cursor.** | EventHub `GET`/`POST /v1/cursor`: a write that concerns only the consumer's own position. |
| **IF-B4** | **Submit an idea.** | Desk `POST /desk/v1/submissions` body `{"symbol"}` only, at most 256 bytes, scope `submit`. `202` with a `submission_id`. The only route by which a user's own idea reaches the Server. |
| **IF-B5** | **Submission status.** | Desk `GET /desk/v1/submissions/{id}`: state and result, **only for the submitting token**. Polled; never pushed as an event. |
| **IF-B6** | **Theses (REST).** Read-only. | Registrar-Hub `GET /registrar/v1/theses`, `/theses/{id}`, `/theses/{id}/events`, `/theses/{id}/outcome`, `/stats`, `/gate`. Public theses only; no `submitter` row is ever returned. Auth: the user's `rg_` token. |
| **IF-B7** | **Request coverage.** | Screener `POST /screener/v1/ticker-requests` (at most 256 bytes, scope `request`) and `GET …?symbols=`. Manual approval, anonymous count (A6). |
| **IF-B8** | **Predictor scores (REST).** Read-only. | Predictor `GET /predictor/v1/scores`, `/scores/{thesis_id}`, `/models`. Advisory only; auth: the user's `pd_` token. |

**Rules**
1. **Workstations write to the Server only through IF-B3, IF-B4 and IF-B7.** IF-B4 and IF-B7 only as a deliberate user action with consent (WR8). No route lets a Workstation publish an event, create a token, change a setting or administer anything (R12).
2. **Workstations declare no interest.** The Server covers a wide fixed universe, so a user pulls what they want without subscribing, and the Server does not record which tickers they read (4.7). There are **no server-side watchlists, alert thresholds or portfolios.** The `priority` list for drop detection is managed by the Server owner; each Workstation matches events against its own holdings locally.
3. **Events carry ids and URLs; bulk data is pulled** (R10).
4. **Versioned.** Every API is `/v1`; breaking changes arrive as `/v2` alongside.
5. **Each user has their own tokens** (4.7). Only IF-B3, IF-B4 and IF-B7 write.
6. **What the Server learns from a user's writes, complete:**

| Write | The Server stores | The Server does not learn |
| :--- | :--- | :--- |
| IF-B3 cursor | the consumer's position under the token name | what was read |
| IF-B4 submission | the symbol, the token name, the time, the result (Desk database only, for quotas and cost) | positions, capital, whether the user then traded, anything else |
| IF-B7 request | the symbol, the date first requested, a counter | who asked |

7. **A user's idea stays on the Workstation unless the user submits it.** An approved submission becomes a public thesis without the submitter's name; an unapproved one is visible only to the submitter and is counted, without ticker, in aggregate statistics.
8. **Third-party ideas** are handled as the user's own: local, or submitted by the user. There is no shared pool of third-party ideas and no anonymized contribution channel in this version.

## 7. Data ownership

| Data | Lives on | Notes |
| :--- | :--- | :--- |
| Prices, ETF data, index futures, earnings dates, news | Server (DataFeeder, NewsFeeder) | Shared. Subject to the data-provider licence (D2). |
| Shared ideas, snapshots, horizon grades, profiles, runs, ticker requests | Server (Screener) | Public, reproducible, append-only. |
| Theses, Analyst drafts, Validator reports, Counsel verdicts, evidence references, thesis events, shadow outcomes, statistics | Server (Registrar-Hub) | Public theses are shared; submitter-visible rows are visible only to the submitter and counted in aggregates. Append-only. |
| Submissions, runs, the budget meter, quotas | Server (Desk) | The owner's; the submitter sees only their own. |
| Events | Server (EventHub) | Retained until the owner prunes. |
| Operator action log, Desk run records | Server | Owner-readable. |
| The user's own ideas and notes (not submitted) | Workstation | Personal. |
| Local copies of theses, decisions and reasons, fit results | Workstation (Registrar) | Personal, append-only. |
| Portfolios, orders, fills, capital, risk settings | Workstation (Registrar) | Never leaves it (D16). |
| Personal outcomes (real versus shadow) | Workstation | Computed locally from the Server's shadow outcomes and the user's reports. |
| Prediction models trained on personal data | Workstation | A baseline trained on the shared record may be downloaded. |
| User LLM keys, broker credentials, tokens | Workstation | Never leave it. |
| The Desk's and S11's LLM credentials | Server (their own OS users' homes) | The owner's; never leave the Server, never in a backup, never visible to a model. |

## 8. LLM placement

| Role | Plane | Model | Purpose | Credential |
| :--- | :--- | :--- | :--- | :--- |
| **Analyst** (S12) | Server | owner's choice, vendor A | Write or discard theses, from read-only evidence | the owner's, in the Desk run job's home, budget-gated |
| **Counsel** (S12) | Server | owner's choice, **a different vendor than the Analyst** (enforced) | Review with veto | the owner's, same custody and budget |
| **Server Operator** (S11) | Server | owner's choice, provider-agnostic | Diagnose, set up and operate the Server | the owner's, kept on the Server, budget-capped |
| **Operator** (W1) | Workstation | user's choice | Interface, presentation, routing, local operations | the user's, on the Workstation |

No LLM is in the data path: nothing the feeders, the Screener, EventHub or grading publish depends on a model. The Analyst and Counsel work downstream of the data path, on read-only evidence, and their output is stored only after the Validator accepts it (R11). Server-side news enrichment by a model was considered and rejected (D3). Every thesis records the provider, model and prompt version of both roles.

## 9. Multi-user model

- **Identity:** one token per user per service (4.7), created at the Server's local CLIs (`finn user`).
- **Isolation by placement:** the Server stores nothing personal except what a user chose to submit; each user's database, LLM keys and portfolios live on their own machine.
- **Fairness and cost:** each service's per-token rate limits; Screener results and theses are computed once for all users, so Server load and LLM cost grow with the universe, not with the number of users. The only per-user cost is submissions, bounded by the owner's per-user daily quota and the Desk's budget.
- **Independence:** each user chooses their own Operator LLM, portfolios, horizons, return targets and broker or manual mode.
- **Gate:** no second user and no Remote exposure of raw data until the data licence is resolved (D2); Mode L is unaffected.
- **Onboarding:** the owner runs `finn user add --ttl …` (4.13 item 13), gives the user the Proxy address and eight tokens, and the user installs the Workstation package and enters them. Nothing is created on the Server except the tokens.
- **Out of scope for now:** federated or community training, shared third-party idea pools, billing, internet-facing exposure.

## 10. Workflows

**WF1 — the user's idea (objective #2).**
1. The user gives the Operator an idea. It is recorded locally with a frozen snapshot of the Server data the Operator read. An idea that is never submitted stays only a local record: it is neither analysed nor graded (an accepted trade-off, Annex C).
2. To have it analysed, the Operator shows the disclosure (what the Server will learn, section 6) and, on the user's consent and approval of the exact command, submits it (IF-B4). A ticker that is not covered answers `not_covered`; the Operator offers a ticker request (IF-B7) and keeps the idea waiting, recorded, never silently dropped.
3. The Desk queues it under the user's quota. In its next run, the Analyst discards it (reason stored) or drafts a plan; the Validator checks it; Counsel reviews with veto; everything is filed in Registrar-Hub.
4. The Workstation polls the result (IF-B5). The Operator presents the Analyst's and Counsel's views and the Validator's report. If the idea was approved it is now an ordinary public thesis.
5. For an approved thesis, the fit check and sizer run for the chosen portfolio; the user accepts or rejects with a reason; the decision is recorded.
6. Accepted plan: the user places the order by hand and reports it through the Operator; the Registrar records it.
If the user does not submit, nothing leaves the Workstation, and no analysis of that idea exists.

**WF2 — system ideas (objective #1).**
1. When the day is complete the Screener publishes `eod_closed`, runs the screen, stores shared ideas and publishes `idea_published` for each.
2. The Desk's scheduled run takes the new ideas within the budget: Analyst, Validator, Counsel, filing. Approved theses are published (`thesis_published`) by Registrar-Hub.
3. Each Workstation's Waker, under the user's rules, wakes the Operator; or the user opens it and it lists new theses. The Operator presents each, runs the fit check and sizer per portfolio, and the user accepts or rejects.

**WF3 — grading (objective #3).** After each `eod_closed`, `registrar-hub track` moves every published thesis's shadow order (fill, stop, target, time stop; rules in 4.6 S13) and grades every filed idea, including discards, invalid drafts and rejections, at the fixed horizons against the benchmark; the Screener grades its own ideas. Thesis moves are announced (`thesis_updated`). Each Workstation compares its user's real results with the shadow outcome.

**Intraday drop.** `screener drop` reads quotes of the `priority` list and, for each ticker whose price against `prev_close` first crosses a configured level that day, publishes `price_drop`. Each Workstation matches it against its own held and pending tickers and raises a local alert with price, percent move, the plan's stop and the latest news item id. No broker is involved; acting on the stop is manual. **Limits:** detection latency is at least the DataFeeder quote interval plus the provider's delay; this is not real-time and not suitable for execution.

**Logging (all workflows).** Every idea, discard, draft, validator report, verdict, thesis version, decision with reason, real order report and shadow outcome is recorded append-only. Accepted, rejected, skipped and discarded all continue to be graded, so the dataset for #4 contains the counterfactuals. Nothing filters candidates out of grading.

## 11. Requirement traceability

| Objective | Where it is met |
| :--- | :--- |
| #1 recommendations | Screener (shared ideas) and Desk (Analyst, Validator, Counsel) on the Server; the Operator presents, W9 fits and sizes on the Workstation. |
| #2 plans and thesis validation | Desk (Analyst, Validator, Counsel), stored in Registrar-Hub; the user's own ideas through WF1. |
| #3 record everything | Registrar-Hub (shared, all ideas and theses graded), Registrar (personal), Screener ideas and grades. |
| #4 prediction | Predictor (S14), fed by the shared public record; baselines first (D33 closed). |
| #5 automation, manual mode | Manual mode is the system today. Algo engine interface reserved (section 13). |
| #6 multi-user | Sections 2, 3, 4.7, 6, 7, 9. |
| #7 Operator, 7A | Workstation Operator for the user's side; Server Operator (S11) with the runbook (S10) for the Server. |
| #7 7B–7D | Operator with W13, the Registrar and the portfolio ledger, fit check and sizer. |
| #8 ETF horizon | Screener `longterm` pipeline and Desk's ETF plan; long-term horizon grades. |
| Event distribution | EventHub stream (4.9). |
| Drop visibility | `price_drop` event and local alerts (section 10). |
| Containers | Workstation: all components in two containers (section 5). Server: none (D1). |

## 12. Build order

Aligned with the owner's priority: make suggest, evaluate and grade work first.

1. **Mode L core loop.** Starting from the example profiles the owner reviews and adopts (D39), then a Desk dry run (D36). Server (Analysis profile) and a minimal Workstation on this Mac through the real contracts: register event kinds and sinks; Screener with the `swing` pipeline and horizon grades; Registrar-Hub with its read API and shadow tracking; the Desk with the Analyst, Validator, Counsel and budget gate on system ideas; on the Workstation the Operator, W13 reads, the personal Registrar, the fit check and the sizer. Success means: a published thesis appears, is graded daily, and the user can fit, size, decide and report an order.
2. **User submissions (objective #2).** The Desk intake daemon, quotas, IF-B4/B5, the disclosure and consent step, `not_covered` and ticker requests (IF-B7). **Placed right after step 1 and flagged for the owner (D34): the owner chose "core loop only" for Phase 1, but objective #2 depends on this step.**
3. **Workstation packaging.** Containerize the Workstation (5.6 item 1), the Local EventHub, Operator Kit adapters. The Workstation is delivered only as containers.
4. **Drop detection and local alerts.**
5. **Server Operator and runbook** (S10, S11).
6. **Mode R.** Proxy spec v0.3 and configuration, `finn user`, move the Server to a Linux or WSL2 host; verify the "not verified" items of 4.13. Gated by D2 before any second user.
7. **Prediction (#4), S14 Predictor,** once enough graded records exist, with the scorer port of D27.
8. **ETF horizon (#8).**
9. **Second user** (after D2 is resolved).
10. **Automation (#5)** only when the system is mature.

**The go-live gate (D35)** is not a build step but a condition: from step 1 on, every thesis is labelled paper only until the Server's gate (4.6 S13) is open under the owner's own criteria, and the owner decides when to start acting on theses.

Deferred to later or reserved: Jev, web search, server-side watchlists and alerts, futures in theses, `TradingHub`.

## 13. Reserved interfaces (not built)

- **Broker and algorithm engine.** A future `OrderIntent` with a risk check in front of any broker adapter, and a plugin contract for algorithms, reserved so the Registrar's order model can accept automated fills later. No code until the owner decides.
- **Scheduled Server Operator runs.** S11 is on demand only in this version.
- **Calibrated scorer (System One, "Jev").** A port through which an external calibrated model may attach an advisory score to a published thesis (a port of S14 Predictor; formerly IF-W16). It never triages or filters candidates, because that would bias the dataset, and it is built only after enough graded records exist (#4).

## 14. Non-goals

Intraday trading, automatic order submission, free-text fields in a submission, user portfolios, positions, decisions or capital on the Server, server-side watchlists or price alerts, any LLM inside the data path (feeders, Screener, events, grading) or any LLM publishing a record without the Validator, LLM web search, triage of candidates before grading, containers on the Server, an agent host or LLM provider wired into the Workstation, a message broker, a network admin interface, internet-facing exposure, custody of funds or credentials, and futures in theses or portfolios.

## 15. Decisions

**Closed (carried from v1.4 and DECISIONS.md)**
- **D1 — Containers:** the Workstation runs entirely in containers (two: `finn-workstation`, `finn-pg`); the Server uses none and every Server component is a plain process.
- **D2 — Data licence:** owner-only until a redistribution-capable licence is held. Mode L only, no second user and no Proxy exposure of raw data until then. Build continues.
- **D3 — Server-side news enrichment by a model:** rejected.
- **D4 — LLM on the Server:** allowed in two forms only: the Server Operator (S11) and the Desk's Analyst and Counsel roles (S12, D22). Owner's credentials, budget-capped, outside the data path, inactive without a credential and a budget.
- **D6 — Screener:** new component, port 8705, deterministic, profile versioned and hashed, owner's politics.
- **D7 — Event kinds:** snake_case names, no floating-point payload values.
- **D8 — Proxy:** a component (S6) with invariants P1–P11; its details are in `docs/proxy.md`.
- **D9 — Operator LLM and agent host on the Workstation:** the user's choice; neither is a component. Only the Agent Interface (IF-W10) is fixed; two placements.
- **D10 — Private events:** the Workstation runs its own Local EventHub (W6); nothing private is published to the Server.
- **D11, D12 — Futures:** read-only data in the interface; theses and portfolios refuse futures.
- **A6 — Ticker requests:** manual approval, anonymous count, the owner's limits (requests per token per day, expiry days, minimum bars); no "max pending per token".
- **B6 — Coverage exposure:** curated now (the Proxy allows list members only for `universe`, `priority`, `benchmarks`), derived later (`GET /screener/v1/coverage`).
- **D13** `finnproxy` on `h11`. **D14** Mode L from a container: macOS direct, others through the Proxy. **D15** Placement A: spool directory and a host runner. **D16** the user's money is owned by the Registrar. **D17** ticker lookup and earnings refresh are owner-side only. **D18** one Server-hub token per consumer. **D19** `finn user --ttl` required. **D20** build C3 and C2 of `docs/multiuser.md`. **D21** the narrow `--profile server` stays the default.

**Closed in this revision (v2.0)**
- **D22 — Shared thesis authoring on the Server.** The Analyst and Counsel roles run in the Desk (S12) on the Server, under the owner's credentials. Approved theses are portfolio-blind and public to all users.
- **D23 — Registrar-Hub (S13)** is a second instance of the Registrar, holding the shared record and shadow tracking, with no money.
- **D24 — User submissions** (amended by D37: a ticker symbol only, no free text) are opt-in, shared on approval, and submitter-private until then; results are polled, never pushed; the Server learns only what section 6 lists.
- **D25 — LLMs propose, code disposes.** A strict `AnalystDraft` schema, a deterministic Validator with owner-set thresholds, derived numbers computed by code, one automatic re-ask, Counsel's veto final, only code publishes (R11).
- **D26 — Grading.** Every filed idea is graded at fixed horizons relative to the benchmark; every thesis with a plan is also shadow-tracked by barriers with the fill, tie and gap rules of 4.6 S13; discarded and rejected candidates are graded too; statistics always carry the sample size and are suppressed below the owner's minimum.
- **D27 — Jev:** a reserved scorer port only; no triage.
- **D28 — Phase 1 is the core loop** (build step 1), with user submissions immediately after (step 2, D34).
- **D29 — LLM runs** are started by a scheduled Server job, gated by the owner's hard daily budget per provider and per-user submission quotas; nothing runs without them; the Analyst and Counsel must be different vendors.
- **D30 — Administration** is local shell only (R12); no network admin route; no model session on either plane holds an administration credential.
- **D31 — Workstation role.** The Operator, the personal Registrar, the portfolio ledger, the fit check and sizer, local alerts and the scheduler stay on the Workstation; the Analyst, Counsel and Toolkit (W2–W4) move to the Server and are retired there.
- **D32 — Watchlists, alert thresholds and portfolios are Workstation-only;** the Server publishes `price_drop` for its own priority list.

- **D35 — Go-live gate.** Registrar-Hub computes, per horizon, whether the track record meets the owner's criteria (sample size, span, mean excess with the lower bound of a week-clustered interval above zero). Unset means closed. Every Workstation labels theses `paper only` while it is closed.
- **D36 — Budget.** Two separate pools (system and submissions) per provider with an admission check against per-user quotas, and a mandatory dry run that measures real cost before the first real run.
- **D37 — No free text in a submission.** `POST /desk/v1/submissions` carries only a ticker symbol. This amends D24: the Server stores the symbol, the token name, the time and the result.
- **D38 — Server text is untrusted** to the Operator and every Workstation component (WR10); W13 marks it `untrusted_text`.
- **D39 — Example profiles** ship labelled and inert; the owner adopts them explicitly; money and limits are never in an example.
- **D40 — Late-filing guard.** Registrar-Hub rejects a bundle older than the owner's number of sessions and lets a shadow order fill only on sessions after the bundle's receipt, so a thesis cannot be graded on prices that already happened.
- **D41 — Exact-command approval and audit (WR12).** Every write command needs the user's approval of the exact command, logged before it runs in the personal Registrar's approval log; enforcement is the agent host's prompt, the log is evidence.

**Closed in v2.1 (2026-12-07, owner's interview; wording in `DECISIONS.md`)**
- **D33 — Predictor placement: the Server.** It needs no user data; it trains on the public record (S13, S5) and runs as S14.
- **D34 — User submissions are build step 2**, right after the core loop, not inside step 1 (section 12).
- **D42 — Install modes A, B, C and one prefix** (4.10, 4.14): `/opt/FinnDaemon-<version>` and `$HOME/FinnDaemon`, everything inside the prefix, three users in mode A, PostgreSQL at its system default, upgrade by new prefix and symlink, old homes by a printed plan only, macOS mode A offered, backups outside the prefix.
- **D43 — Names:** directories `FinnDaemon`; CLI, units, users and variables `finndaemon`.
- **D44 — Predictor (S14):** own component, port 8708, database `predictor`, REST API, token `pd_`, Proxy path `/predictor`; W8, IF-W15 and IF-W16 retired; IF-S31 to IF-S34 and IF-B8 added.
- **D45 — Desk hosts:** `api` or an agent CLI (`claude`, `agy`, `opencode`, `hermes`) per role; usage reporting required; vendor terms are the owner's responsibility.
- **D46 — Registrar-Hub tracking rules** are a new labeller rule version behind unchanged interfaces; late filing counted in sessions from the Hub's `received_at`; the Desk's evidence is an own-words note plus references, never quoted vendor text; thesis `origin` is `system|user` on the Hub (legacy values map to `system`); system discards and Counsel rejections stay public; an exit at the stop price when the fill session also stops out; a bundle rejected at re-validation is learned by the Desk from its receipt and never re-filed; an unknown valid symbol is accepted and ends `not_covered`.
- **D47 — R13:** no interface changes without the owner's approval.

**Open**
- None. Unset owner numbers (Validator profile, Desk budgets, quotas and retention, gate statistics and criteria, Proxy limits, Screener lockout and `requests.*`, portfolio rules, the ETF plan keys) are politics the owner types, never defaults.

## 16. Version history

- **v1.0 — 2026-12-01.** Initial binding design.
- **v1.1 — 2026-12-01.** Added section 4 SERVER COMPONENTS.
- **v1.2 — 2026-12-01.** Blueprint frozen during development (section 0). Withdrew the no-LLM-on-Server rule; added the Server Operator (S11). Replaced the Gateway by the Proxy (S6) with invariants P1–P10. Added the complete interface catalogue with unique IDs.
- **v1.3 — 2026-12-01.** Replaced section 5 with WORKSTATION COMPONENTS (W1–W12, IF-W1–IF-W20, WR1–WR7), with the Local EventHub so private events never reach the Server.
- **v1.4 — 2026-12-01.** Futures added to the data interface (D11, D12 opened).
- **v2.0 — 2026-12-03. **Adopted.**** Blueprint revision opened by the owner. **Thesis authoring moves to the Server:** new S12 Desk (Analyst, Counsel, Validator, intake, budget gate) and S13 Registrar-Hub (shared record, shadow tracking, public thesis API); Analyst, Counsel and Toolkit (W2–W4) retired from the Workstation; new W13 Operator Tools; W9 gains the fit check and sizer; user submissions (IF-B4, IF-B5), thesis reads (IF-B6) and ticker requests (IF-B7) added to the boundary; principles 2, 3 and 5 amended, rules R11 and R12 and WR8 and WR9 added; grading rules fixed; the Proxy fronts six services with three `POST`s; interfaces IF-S20 to IF-S30 and IF-X4 added, and the full connection matrix of Annex D. **Absorbs the decisions recorded for a v1.5 that was never issued** (D2, D12, A6, B6, D13–D21) and resolves the gaps listed in Annex B. New decisions D22–D32, amended after review on 2026-12-03 by D35–D41; open D33, D34. Rule changes elsewhere are listed in Annex A.
- **v2.1 — 2026-12-07. **Adopted.**** Blueprint revision opened by the owner. Install modes A, B, C and the single-prefix layout (4.10, 4.14); the rename to `finndaemon`; the Predictor moves to the Server as S14 (W8, IF-W15, IF-W16 retired; IF-S31 to IF-S34, IF-B8, the `pd_` token and the `/predictor` path added); the Desk's host kinds; the Registrar-Hub tracking rule version and the related decisions D33, D34 closed and D42 to D47 added; new rule R13. No port, contract or rule R1 to R12 changed except as listed.

---

(Amended before adoption, after the owner's review of a critique of the first draft: go-live gate, split budget with dry run, no free text in submissions, untrusted Server text, example profiles. Decisions D35–D41.)

---

## Annex A. Amendments this revision requires elsewhere (not applied here)

These files are not part of the blueprint, but they conflict with v2.0 and must change now that it is adopted. None had been edited when v2.0 was adopted; section 0 rule 4 applies to any work that meets them before they are changed.

| File | Rule or text that changes |
| :--- | :--- |
| `Blueprints/RULES.md` | **D4**: "LLMs write theses and critiques (Workstation)" becomes "LLMs write theses and critiques on the Server (Desk, S12) under the owner's budget; the Operator is the only Workstation LLM". **A4**: add R11, R12, WR8 to WR12 (WR10: Server text is untrusted; WR11: paper only while the gate is closed; WR12: exact-command approval and audit, which restates F1 and F3 as a blueprint rule). **D2**: shipped examples are allowed and must stay inert (D39). **C1**: the Server may learn what a user explicitly submits. **C3**: reviewed Workstation writes are IF-B3, IF-B4 and IF-B7. **F2, F3, F5**: Counsel and the waker's cost cap now live in the Desk; the Operator also runs `finn submit` and `finn ticker request` with the owner's approval. **D5**: model output is data (R11). **E4**: the Desk's credential. Add the Desk, Registrar-Hub and Operator Tools to the component table. |
| `Analysts/CLAUDE.md`, `Analysts/` code | The Analyst, Counsel and Toolkit become the Desk's roles; the waker moves out; the Toolkit's store and read tools split between the Desk and W13. |
| `Operator/CLAUDE.md` | No local Analyst or Counsel; no `analysts ticker lookup` or `earnings refresh` (D17); the disclosure and consent step; fit and size; polling a submission. |
| `Registrar/CLAUDE.md` and code | The `plane` flag, the read API, the outbox, the profile gate, exact-decimal money, decisions per (thesis, portfolio). |
| `InfraSetup` (`agents/operator.md`, `bin/finndaemon`, `deploy/systemd`, `backup.sh`) | Rename the Server Operator prompt; add the Desk, Registrar-Hub and Screener services; remove Workstation services and the Workstation Registrar dump from the Server; the `finndaemon-sysop` and `finndaemon-desk` users. |
| `docs/proxy.md` | v0.3: six services, three `POST`s, P10 and P11, route IDs for the Desk and Registrar-Hub. |
| `docs/server/`, `docs/workstation/` | New `desk.md` and `registrar-hub.md`; `components-status.md` and `portfolios.md` updated; `agent-interface.md` for W13. |

### Annex A2. Amendments v2.1 requires elsewhere (applied in the same revision unless noted)

| File | Change |
| :--- | :--- |
| `Blueprints/docs/install-profiles.md` | v2.1 block: modes A, B, C replace the profile names; the layout of 4.10 (applied as a block; the full rewrite follows the InfraSetup work) |
| `Blueprints/docs/server/predictor.md` | new draft spec for S14 (applied) |
| `Blueprints/docs/server/{desk,registrar-hub,server-operator,README}.md`, `docs/proxy.md`, `docs/multiuser.md`, `docs/workstation/{README,components-status,operator-tools}.md` | v2.1 blocks: paths and users, Desk hosts, tracking rule version, seven services and `/predictor`, eight tokens, Predictor retired from the Workstation (applied as blocks) |
| `Blueprints/RULES.md` | R13 and the rename (applied) |
| `InfraSetup`, `Registrar`, `Analysts`, `Desk`, `Proxy` repositories | code and component rule files follow later, tests first, one interface approval at a time (R13); not applied here |

## Annex B. Status of the gaps found in v1.4

"Closed" means v2.0 decides it in the section shown. Numbers are the `GAP-n` of `docs/server/README.md` and the `G-n` of `docs/workstation/README.md`.

**Server gaps**

| Status | Gaps | Where |
| :--- | :--- | :--- |
| Closed | 1 (verbs), 2 (tables), 3 (activations), 4 (run uniqueness), 5 (horizon unit), 6 (end-of-day), 7 (fixed parameters), 8 (calendar), 9 (locks per job kind), 10 (long only), 12 (`sc_`), 13 (formats), 14 (anonymity), 15 (quality), 16, 17 (missed days), 18 (point-in-time), 19 (lists per pipeline), 20, 21, 22 (`read:untrusted`), 23 (quote time), 24 (outbox), 25 (url), 27 (reprofile), 30 (two hub tokens), 44, 46, 47 | 4.4 R8, 4.5, 4.6 S5, 4.7, 4.9 |
| Closed | 32 to 35, 37, 38, 41, 43 | 4.6 S11, S9, 4.7, 4.12 (no Monitor mode; S11 prints token commands; unmetered hosts refused; the Server Operator renamed with its own OS user; the Workstation Registrar never dumped on the Server; `finn user`) |
| Open | 11 (earnings filter and radar snapshot keys), 26 (`doctor` and kinds), 28 (EventHub lockout; mitigated by P11), 29 (stream caps), 31 (proxy error codes), 36 (sudo whitelist, needs a Linux host), 39 (`eventhub prune` unbuilt, now in 4.13), 40 (`finndaemon` changes, now in 4.13), 42 (rotation grace), 45 (watch-filtered seeded kinds, now noted in 4.9) | build and `docs/proxy.md` |

**Workstation gaps**

| Status | Gaps | Where |
| :--- | :--- | :--- |
| Closed | G-1, G-2 (D14), G-3 (D18), G-4 (D17), G-6 (D15), G-8 (definitions in W9), G-10 (D16), G-14 (fourth volume `registrar-home`), G-16, G-17 (visible degraded state), G-18 (the Analyst is on the Server and never sees money), G-21 (four processes), G-22 (statuses corrected in 5.4), G-23 (structural guard, WR3) | 5.1, 5.3, 5.4, 5.5 |
| Open | G-5 and G-7 (WR2 in Placement A and B: restated in WR2, to be confirmed), G-9 (W6 kind list beyond the two required), G-11 (egress is a statement, not a control), G-12 (the release credential: now the Desk's run job on the Server, Workstation side to design), G-13 (the Registrar has no lock file), G-15 (`eventhub prune`), G-19 (one base-URL convention: stated in 5.6, to implement), G-20 (the Scheduler's schedule storage), G-24 (`redact_ticker` proposed in W10), G-25 (permission text through `docker exec`), G-26 (the Registrar profile gate, now in 5.6) | build |

## Annex C. What the owner must still confirm, and what was not verified

**Still to confirm after adoption (D33, D34 and the rest):**
1. **D34:** closed 2026-12-07: user submissions are build step 2.
2. **D33:** closed 2026-12-07: the Predictor runs on the Server (S14).
3. **Thesis visibility:** system discards and Counsel rejections are public (for track-record transparency); user-submitted non-approvals are submitter-only. Closed 2026-12-07: they stay public.
4. **The Validator's thresholds, the Desk's budgets and quotas, and the go-live gate's criteria** are not set by this document; they are the owner's. Example profiles (D39) give a starting point for the Screener and the Validator only; the budget pools, quotas and gate criteria are always the owner's own numbers, set at the CLI, with a dry run before the first real run.
5. **Data licence (D2):** broadcasting theses derived from provider data to other users is covered by the same gate.
6. **Residual leak of a submission:** with very few users, an approval that appears shortly after one submission can still point at its submitter. The draft accepts this while the owner is the only user; revisit before a second user (D2).

**Trade-offs accepted by the owner, 2026-12-03** (recorded so they are choices, not accidents):
1. **No private analysis.** The Analyst and Counsel run only on the Server. An idea the user does not submit is never analysed. v1.4 analysed it locally.
2. **Grading is Server-only.** The Screener grades its ideas and Registrar-Hub grades every filed idea and thesis. A locally recorded idea that is never submitted is not graded anywhere.
3. **Portfolio-aware judgment is deterministic only.** Fit with the user's portfolio is the fit check and the sizer (W9) under the user's own rules. No model weighs the user's holdings, so judgments such as "I already hold three similar names" are only as good as the rules the user wrote.
4. **A submission discloses a ticker to the Server.** Only the symbol and the token name are stored (D37), and the user consents each time (WR8).

**Not verified:** nothing was built or run for this revision, and the amendments of Annex A are not yet applied. The facts about existing code come from reading the repositories and the earlier design documents. The unverified items of 4.13 and 5.6 stand.

## Annex D. Interface matrix: who connects with whom, and how

This annex restates every connection of sections 4.5, 5.4 and 6 in one place. **If a connection is not here, it is forbidden** (R4, WR1). Interface IDs are the ones defined in those sections.

### D.1 Connection diagrams

**Server plane.** Arrows point from the caller to the callee. Dotted arrows are asynchronous (events or files). Labels are interface IDs.

```mermaid
flowchart LR
    subgraph EXT["Outside"]
        PROV["Market-data and news providers"]
        LLM["Two LLM providers, different vendors"]
        WS["Workstations"]
        OWN["Owner shell, SSH"]
    end
    subgraph SRV["Server (loopback only; Proxy is the only listener)"]
        PX["S6 Proxy"]
        DF["S2 DataFeeder 8703"]
        NF["S3 NewsFeeder 8701"]
        EH["S4 EventHub 8704"]
        SC["S5 Screener 8705"]
        DI["S12 Desk intake 8706"]
        DR["S12 Desk run job"]
        RH["S13 Registrar-Hub 8707"]
        PD["S14 Predictor 8708"]
        PG[("S1 PostgreSQL")]
        SCH["S7 Scheduler"]
        SUP["S8 finndaemon"]
        BK["S9 Backup"]
        OP["S11 Server Operator"]
    end
    PROV -->|"IF-X1"| DF
    PROV -->|"IF-X2"| NF
    DF -.->|"IF-S4"| EH
    NF -.->|"IF-S5"| EH
    SC -->|"IF-S6"| DF
    SC -->|"IF-S7"| NF
    SC -.->|"IF-S8"| EH
    DR -->|"IF-S23"| SC
    DR -->|"IF-S30"| DF
    DR -->|"IF-S30"| NF
    DR -->|"IF-S21 read-only tools"| DF
    DR -->|"IF-S21"| NF
    DR -->|"IF-S21"| SC
    DR -->|"IF-S21"| RH
    DR -->|"IF-S22 and IF-X4"| LLM
    DI <-->|"IF-S29 via db desk"| DR
    DR -.->|"IF-S24 filing outbox"| RH
    RH -->|"IF-S26"| DF
    RH -->|"IF-S28"| SC
    RH -.->|"IF-S27"| EH
    PD -->|"IF-S31"| RH
    PD -->|"IF-S32"| SC
    DF --> PG
    NF --> PG
    SC --> PG
    DI --> PG
    DR --> PG
    RH --> PG
    PD --> PG
    SCH -->|"IF-S9 process exec"| SC
    SCH -->|"IF-S9"| DR
    SCH -->|"IF-S34"| PD
    SCH -->|"IF-S9"| RH
    SUP -->|"IF-S10"| DF
    BK -->|"IF-S11"| PG
    OP -->|"IF-S13 to S19"| SUP
    OWN -->|"IF-X3"| OP
    WS -->|"HTTPS, IF-B1 to IF-B7"| PX
    PX -->|"IF-S12"| DF
    PX -->|"IF-S12"| NF
    PX -->|"IF-S12"| EH
    PX -->|"IF-S12"| SC
    PX -->|"IF-S12"| DI
    PX -->|"IF-S12"| RH
```

**Workstation plane.**

```mermaid
flowchart LR
    subgraph SRVX["Server (through IF-B1 to IF-B7)"]
        SAPI["Server REST and EventHub"]
    end
    subgraph WSH["Workstation host"]
        AH["Agent host with the user's LLM"]
        SPOOL["Spool directory and host runner"]
    end
    subgraph FW["Container finn-workstation"]
        W1["W1 Operator Kit workspace"]
        W13["W13 Operator Tools"]
        W5["W5 Waker"]
        W6["W6 Local EventHub 8714"]
        W7["W7 Registrar with W9 ledger, fit, sizer"]
        W10["W10 Local Alerts"]
        W11["W11 Scheduler"]
    end
    subgraph FP["Container finn-pg"]
        W12[("W12 Registrar database")]
    end
    AH <-->|"IF-W10 MCP stdio and exec"| W13
    AH -->|"IF-W9"| LLMU["User's LLM provider"]
    W1 -.->|"IF-W11 files"| AH
    W13 -->|"IF-W1"| W7
    W13 -->|"IF-W6 reads, IF-B4, IF-B5, IF-B7, IF-B8"| SAPI
    W7 -->|"IF-W6 reads, IF-B6"| SAPI
    W5 -->|"IF-W2 SSE, IF-B2, IF-B3"| SAPI
    W10 -->|"IF-W8 SSE"| SAPI
    W5 <-->|"IF-W18"| W6
    W7 -.->|"IF-W19"| W6
    W11 -.->|"IF-W19"| W6
    W13 -.->|"IF-W19"| W6
    W11 -->|"IF-W12 process exec"| W7
    W11 -->|"IF-W12"| W13
    W5 -.->|"IF-W3 wake request"| SPOOL
    SPOOL -->|"launches"| AH
    W10 <-->|"IF-W20 held and pending"| W7
    W10 -->|"IF-W13"| NOTIF["ntfy, webhook, feed file"]
    W7 -->|"IF-W7"| W12
```

### D.2 Per component: what it calls, what calls it

| Component | Calls (interface → peer) | Called by (interface ← caller) | Style |
| :--- | :--- | :--- | :--- |
| **S1 PostgreSQL** | none | IF-S1, S2, S3, S20, S25 ← the owning component only; IF-S11 ← S9 | SQL over loopback or socket |
| **S2 DataFeeder** | IF-X1 → providers; IF-S4 → S4 (sink and outbox); S1 | IF-S6 ← S5; IF-S21, IF-S30 ← S12; IF-S26 ← S13; IF-B1 ← Workstations via S6; IF-S10 ← S8 | pull REST in; HTTPS out; events out |
| **S3 NewsFeeder** | IF-X2 → news sources; IF-S5 → S4; S1 | IF-S7 ← S5; IF-S21, IF-S30 ← S12; IF-B1 via S6; IF-S10 | same |
| **S4 EventHub** | none (calls no one) | IF-S4, S5, S8, S27 ← publishers; IF-B2, IF-B3 ← Workstations via S6 | push SSE out, cursor in |
| **S5 Screener** | IF-S6 → S2; IF-S7 → S3; IF-S8 → S4 (outbox); S1 | IF-S23 ← S12; IF-S28 ← S13; IF-B1, IF-B7 ← Workstations via S6; IF-S9 ← S7 | pull REST; jobs; events out |
| **S12 Desk intake** | S1 (role `desk_intake`) | IF-B4, IF-B5 ← Workstations via S6; IF-S29 (database) with the run job | REST in; no outbound calls |
| **S12 Desk run job** | IF-S23 → S5; IF-S30 → S2, S3; IF-S21 (tool process) → S2, S3, S5, S13; IF-S22 and IF-X4 → LLM; IF-S24 → S13 (files); S1 (role `desk_run`) | IF-S9 ← S7 (started by the scheduler only) | pull REST; process exec; HTTPS to LLM; file handoff |
| **S13 Registrar-Hub** | IF-S26 → S2; IF-S28 → S5; IF-S27 → S4 (outbox); S1 | IF-S21 ← S12 tools; IF-B6 ← Workstations via S6; IF-S24 ingest from the filing outbox; IF-S9 ← S7 (`ingest`, `track`) | read API; files in; events out |
| **S6 Proxy** | IF-S12 → S2, S3, S4, S5, S12, S13 | IF-B1 to B7 ← Workstations (HTTPS) | HTTPS in, HTTP to loopback out |
| **S7 Scheduler** | IF-S9 → job commands of S5, S12, S13, S4, S9 | none | process exec |
| **S8 finndaemon** | IF-S10 → every daemon | IF-S13 ← S11; the owner's shell | CLI, systemctl |
| **S9 Backup** | IF-S11 → S1 and SQLite files | IF-S9 ← S7 | `pg_dump`, file copy |
| **S11 Server Operator** | IF-S13 → S8; IF-S14 → health routes and `status` CLIs; IF-S15 → logs, Desk run records; IF-S16 ← the runbook (file read); IF-S18 → LLM; IF-S19 → action log | IF-S17 ← the owner (terminal); IF-X3 | agent session; shell |
| **Operator Kit (W1)** | IF-W11 → agent host workspace (files) | IF-W17 ← status; read by the agent host | generated files |
| **Agent host (user's)** | IF-W10 → W13 (MCP, `exec`); IF-W9 → the user's LLM | IF-W3 ← W5 (launch); the user | MCP over stdio; CLI |
| **W13 Operator Tools** | IF-W1 → W7; IF-W6 → Server (reads, IF-B4, B5, B7, B8); IF-W19 → W6 | IF-W10 ← agent host; IF-W12 ← W11 | read-only MCP; allow-listed CLI |
| **W5 Waker** | IF-W2 → Server hub (read, cursor); IF-W18 ↔ W6; IF-W3 → spool | none | SSE in; spool file out |
| **W6 Local EventHub** | none | IF-W18 ← W5; IF-W19 ← W7, W11, W13 | private events |
| **W7 Registrar (with W9)** | IF-W6 → Server (reads, IF-B6); IF-W7 → W12; IF-W19 → W6 | IF-W1 ← W13; IF-W20 ← W10; IF-W12 ← W11 | CLI and library |
| **S14 Predictor** | IF-S31 → S13; IF-S32 → S5; IF-S33 → S1 | IF-S34 ← S7; IF-B8 ← Workstations via S6 | pull REST in and out; jobs |
| **W10 Local Alerts** | IF-W8 → Server hub (read, own cursor); IF-W20 → W7; IF-W13 → notification channels | none | SSE in; HTTPS and file out |
| **W11 Scheduler** | IF-W12 → W7, W13; IF-W19 → W6 | none | process exec |
| **Containers ↔ host** | IF-W14: volumes `events-local`, `workspace`, `registrar-home`, `registrar-pgdata`, read-only secret files, the spool directory; no published port, no Docker socket | — | mounts |
| **W12 Registrar database** | none | IF-W7 ← W7 only | SQL on the private container network |

### D.3 The five communication mechanisms

| Mechanism | Used by | Semantics | If the other side is down |
| :--- | :--- | :--- | :--- |
| **Pull REST** (GET, token per service) | IF-S6, S7, S21, S23, S26, S28, S30, IF-B1, B5, B6, IF-W6 | synchronous, read-only, idempotent; every response carries `as_of`, `quality`, `status` | the caller retries; a Screener or Desk run records an incomplete run and publishes nothing |
| **Events** (EventHub: outbox, publish token, SSE with cursor) | IF-S4, S5, S8, S27 (publish); IF-B2, B3, IF-W2, W8, W18, W19 | asynchronous, at-least-once, deduplicated by event id, payloads without free text (R10) | publishers keep rows in a local outbox (cap 10,000, never silent); consumers resume from their cursor |
| **File handoff** | IF-S24 (filing outbox and receipts), IF-W3 (spool) | write-once files with an envelope and a hash; receipt returned; at-most-once ingest by hash | unreceipted bundles are re-offered; the spool runner picks up on restart |
| **Database** | IF-S1 to S3, S20, S25, S29, IF-W7 | one owner per database; roles separate readers from writers; no cross-database grants (R2) | the component stops; others unaffected (R7) |
| **Process execution / CLI** | IF-S9, S10, S13, IF-W10, W12 | started by the scheduler, the supervisor, the owner or the agent host under an allow-list | the job is idempotent and run again |

Two further channels exist and are neither of those: **HTTPS to providers and LLMs** (IF-X1, X2, X4, IF-S18, IF-W9, IF-W13), and the owner's **terminal** (IF-S17, IF-X3).

### D.4 Four end-to-end flows, with the interface of every step

**A. A system thesis** (WF2)
1. S2 collects bars → events to S4 (IF-S4).
2. S7 starts `screener run` (IF-S9); S5 reads S2 (IF-S6), applies the profile, stores ideas, and publishes `eod_closed` and `idea_published` to S4 through its outbox (IF-S8).
3. S7 starts `desk run` (IF-S9). The run job lists new ideas from S5 (IF-S23), reads evidence from S2 and S3 (IF-S30), and opens an Analyst session that reads only through the tool process (IF-S21) and reasons at provider A (IF-S22, IF-X4).
4. The Validator (code, same run job) checks the draft against the data it read itself (IF-S30). One automatic re-ask is allowed.
5. A Counsel session at provider B reviews (IF-S22, IF-X4), reading through the tools (IF-S21).
6. The run job writes bundles into the filing outbox (IF-S24). `registrar-hub ingest` (IF-S9) re-validates, stores them in `registrar_hub` (IF-S25), writes the receipt, and, in the same transaction, the outbox row for `thesis_published`.
7. S13 publishes `thesis_published` to S4 (IF-S27).
8. Each Workstation's W5 receives it (IF-W2, IF-B2). W5 writes a wake request to the spool (IF-W3); the host runner starts the agent host; the agent host calls W13 (IF-W10), which reads the thesis from S13 (IF-W6, IF-B6) and runs `finn fit` and `finn size` against W7 (IF-W1). The user decides; W7 records it (IF-W7).

**B. A user's own idea** (WF1)
1. The user tells the Operator the idea. W13 shows the disclosure; on approval of the exact command, `finn submit` calls Desk intake `POST /submissions` (IF-W6, IF-B4) through S6 (IF-S12). The intake daemon inserts the row (IF-S29) and answers `202`.
2. W7 records the submission locally; W13 publishes `submission_made` to W6 (IF-W19).
3. S7 starts `desk run --submissions` (IF-S9); the run job takes the row (IF-S29), then steps 3 to 6 of flow A, with the submission as the candidate.
4. W11 runs `finn submissions poll` (IF-W12), which calls `GET /submissions/{id}` (IF-B5) and, on a result, publishes `submission_result` to W6 (IF-W19). W5 wakes the Operator (IF-W18, IF-W3). The result is **never** an event on the Server hub.
5. If approved, it is a public thesis: continue at step 8 of flow A.

**C. Grading** (WF3)
1. After `eod_closed`, S7 starts `registrar-hub track` (IF-S9). S13 reads bars and adjustments from S2 (IF-S26) and the benchmark and calendar anchor from S5 (IF-S28).
2. S13 appends thesis events and outcomes (IF-S25) and publishes `thesis_updated` through its outbox (IF-S27).
3. S5 separately grades its own ideas (`screener grade`, IF-S9, IF-S6) and publishes `idea_graded` (IF-S8).
4. Workstations read outcomes and statistics (IF-B6); W11 runs the personal labelling job in W7 (IF-W12).

**D. A price drop or a thesis stop** (intraday alert)
1. S7 starts `screener drop` (IF-S9); S5 reads quotes (IF-S6) and publishes `price_drop` (IF-S8). S13 publishes `thesis_updated` after its daily tracking (IF-S27).
2. W10 reads the Server stream with its own token and cursor (IF-W8, IF-B2), asks W7 whether the ticker is held or pending (IF-W20), and, if so, sends the message through its channel (IF-W13). If W7 cannot answer, it sends a visible "held state unknown" message.

### D.5 Connections that do not exist (and must not be built)

- Workstation → any Server component except through S6 and only IF-B1 to IF-B7. No Workstation → S11, no Workstation → a database, no Workstation → the Desk run job.
- Any Server component → a Workstation. The Server never calls a Workstation; Workstations pull and poll.
- Desk or Registrar-Hub → NewsFeeder or DataFeeder database; Screener → Registrar-Hub; Registrar-Hub → Desk (it answers only by receipt file).
- Any model session → anything but the read-only tool process (IF-S21 on the Server, IF-W10 on the Workstation). No model has a token, a database connection, a network route or a write route.
- Any component → EventHub with a private event: private events go only to W6.
- DataFeeder, NewsFeeder and EventHub → any component except EventHub (feeders) and their providers.
- S11 → Desk credentials, tokens, databases.
