# Owner decisions awaiting blueprint revision

**Update 2026-12-03.** The revision is now v2.0, not v1.5: the decisions below (D2 to D21) are absorbed into `design_v2.0_DRAFT.md`, together with the new decisions D22 to D32 at the end of this file. **Adopted 2026-12-03: all of these are now in `design.md` v2.0.** D33 and D34 remain open (section 15).

Recorded 2026-12-02 from the owner's interview answers. These are **decided by the owner but not yet in `design.md`** (frozen). They are applied only in a session the owner opens as a blueprint revision. Until then, designs in `docs/` use them as the stated direction.

| ID | Question | Decision | Consequence |
| :--- | :--- | :--- | :--- |
| D2 | Data licence for serving others | **Owner-only until licensed.** | Mode L only, no second user, no Proxy exposed, until a redistribution-capable licence is held (EODHD terms to check). Build continues. |
| D12 | Futures in theses and portfolios | **Data only for now.** | Theses and portfolios keep refusing futures symbols. Nothing to build. |
| A6 | Ticker requests | **Manual approval, anonymous count.** | Screener stores symbol, first-requested date and a counter only: no user, no per-request timestamp. The "max pending per token" limit is dropped. Owner sets: requests per token per day, expiry days, minimum bars for covered. |
| B6 | Coverage exposure | **Curated now, derived later.** | Proxy allows list members only for `universe`, `priority`, `benchmarks`; refuses list index, `levels`, `sources`; inspects the `list` news filter. Later `GET /screener/v1/coverage` replaces it. Proxy refuses to start unless `coverage.mode` is set (`curated` chosen). |
| D13 | Proxy implementation | **`finnproxy` on `h11`.** | One new pinned dependency (`h11`). Allow-list, query rule, no path logs, error shapes are our code and tests. |
| D14 | Mode L from a container | **Mac direct, others via Proxy.** | Docker Desktop for Mac uses `host.docker.internal` (to verify by tests T-N1..T-N7). Linux and WSL2 run the Proxy on the same host and use Mode R URLs. Clients get one declared gateway host. |
| D15 | Placement A | **Spool directory plus host runner.** | The Waker writes wake requests to a mounted spool directory; a host-side runner launches the user's agent. No Docker socket in the container. Shims named `analysts` and `registrar` needed. |
| D16 | Owner of the user's money | **Registrar.** | Portfolio definitions and positions move to the Registrar (migration, person-only TTY CLI, JSON reads for held and pending). Analyst and Counsel stay money-blind. |
| D17 | Ticker lookup and earnings refresh | **Owner-side only, removed from the Workstation.** | Moves to the Server owner's CLI. Workstations use ticker requests. Operator instructions updated. |
| D18 | Server-hub tokens per user | **Five tokens, one per consumer.** | `<user>.datafeeder`, `.newsfeeder`, `.screener`, `.eventhub-waker`, `.eventhub-alerts`. Server-hub token files named `eventhub-server-*.token`. |
| D19 | `finn user --ttl` | **Required, no default.** | `finn user add` refuses without `--ttl`. |
| D20 | Multi-user service changes | **Build C3 and C2.** | C3: `--user`, `--since`, `--json` on list and audit, EventHub `--limit` keeps newest. C2: DataFeeder and NewsFeeder `--file` safety as EventHub. C1, C4, C5 not built. |
| D21 | Install `--profile server` | **Narrow stays the default.** | Old bundle only with `--include analysts|registrar|trading`. |
| Dep | New dependency approvals | `h11` approved (see D13). | |

## Still open
Server-design gaps needing a decision (docs/server/README.md): G1 CLI verb for the daemon, G6 end-of-day time, G18 point-in-time instant, G22 `read:untrusted` scope, G28 EventHub lockout behind the Proxy, G3/G4 profile table and run uniqueness, G5 `horizon_days` unit, G8 trading calendar source, G11 snapshot keys, G19 STOCK vs ETF, G24 Screener outbox, G35 R6 vs Setup mode, G46 earnings calendar route. Workstation gaps: docs/workstation/README.md (G-1..G-26).

## Decisions taken 2026-12-03 (blueprint revision v2.0 session, draft only)

Recorded from the owner's interview answers. They are in `design_v2.0_DRAFT.md` and **not yet in `design.md`**.

| ID | Question | Decision | Consequence |
| :--- | :--- | :--- | :--- |
| D22 | Where are theses authored? | **On the Server**, by the Analyst and Counsel roles inside a new Desk (S12). | Approved theses are portfolio-blind and public. W2 to W4 retired on the Workstation. |
| D23 | Where does the shared record live? | **A second Registrar instance** (S13 Registrar-Hub, `plane=hub`). | Reuses code; new read API; no money on the Server. |
| D24 | User-submitted ideas | **Opt-in, shared on approval, submitter-private until then.** | IF-B4 and IF-B5; results polled, never pushed; the Server stores symbol, note, token name only for quotas; consent and disclosure on the Workstation (WR8). |
| D25 | LLM output | **LLMs propose, code disposes.** | Strict draft schema, deterministic Validator with owner thresholds, derived numbers computed by code, Counsel veto final, only code publishes (R11). |
| D26 | Grading | **Both, kept separate.** | Benchmark-relative horizon grades for every filed idea; barrier shadow tracking for every plan; stop-first ties; discards and rejections graded; statistics always with sample size. |
| D27 | Jev (System One) | **Reserved scorer port only.** | No triage; built after enough graded records exist. |
| D28 | Phase 1 | **Core loop only.** | Flagged D34: user submissions placed right after as step 2. |
| D29 | LLM runs and cost | **Scheduled Server job, owner's hard budget, per-user quotas.** | Nothing runs without them; Analyst and Counsel must be different vendors. |
| D30 | Administration | **Local shell only.** | R12: no network admin route; no model session holds an admin credential. |
| D31 | Workstation role | Operator, personal Registrar, ledger, **deterministic fit check and sizer**, alerts, scheduler. | W13 Operator Tools added. |
| D32 | Watchlists and alerts | **Workstation-only.** | No server-side lists, thresholds or portfolios; the Server publishes `price_drop` for its priority list. |
| D2 to D21 | Earlier decisions | Carried unchanged into v2.0. | See the table above. |

**Amended after review, 2026-12-03** (the owner applied five fixes from a critique of the first draft):

| ID | Question | Decision | Consequence |
| :--- | :--- | :--- | :--- |
| D35 | When may the owner trust and act on theses? | **A go-live gate** computed by Registrar-Hub from the owner's criteria. | Sample size, span, mean excess with the lower bound of a week-clustered interval above zero; unset means closed; every Workstation labels theses `paper only` while closed (WR11). New route `GET /registrar/v1/gate`. |
| D36 | LLM cost control | **Two budget pools** (system, submissions) per provider, an admission check, and a **mandatory dry run**. | `desk run --dry-run` measures real cost; no real run before one exists; `desk settings check` compares quotas with the pool. |
| D37 | Free text in a submission | **None.** The note field is dropped. | `POST /desk/v1/submissions` carries only a ticker symbol (256 bytes); no user-authored text reaches the Server. Amends D24. |
| D38 | Server text on the Workstation | **Untrusted data** (WR10). | W13 returns prose only in `untrusted_text`; commands are built from typed fields and the user's own words. |
| D39 | Setup burden of "no defaults" | **Labelled, inert example profiles** for the Screener and the Validator. | Adopted explicitly with `profile use`; budgets, quotas and gate criteria are never in an example. |
| D40 | Can a thesis be filed after the fact? | **No.** Late-filing guard. | Registrar-Hub rejects bundles older than the owner's `max_filing_lag_sessions` (no default) and lets a shadow order fill only on sessions after receipt; rejections are append-only. |
| D41 | Approval of write commands | **Exact-command approval and audit (WR12).** | Approval, exact command and the user's quoted words are logged in the personal Registrar before the command runs (fail closed); enforcement is the agent host's prompt, the log is evidence; the Operator Kit adapters must implement it per host. |

**Trade-offs accepted by the owner (2026-12-03):** no private analysis (Analyst and Counsel only on the Server); grading is Server-only, so an idea never submitted is not graded; portfolio-aware judgment is deterministic only (fit check and sizer); a submission discloses a ticker. Dismissed: a note about the `yahoo` futures adapter's terms (the owner will use it regardless).

**Open:** D33 Predictor placement (decide at build step 7). D34 confirm user submissions as build step 2. Also confirm that system discards and Counsel rejections are public (draft Annex C).

## 2026-12-06 interview (answers recorded verbatim; owner's words, not agent decisions)
### Radar port (Screener)
- Snapshot keys: "All four (Recommended), excess_20/60 only, excess + move_3d_atr, Later" (all four options ticked, contradictory; clarification asked, see below).
- ATR: "Keep mean-15 (Recommended)".
- Earnings styles: "Filter sets (Recommended)".
- Radar rest: "Confirmed-earnings rule (Recommended), Market cap filter, Scoreboard statistics". Sector job: not selected.
- Clarification, snapshot keys: "All four keys (Recommended)".
- Market cap source: "Dollar-volume floor instead (Recommended)" (market cap dropped; use avg_dollar_volume).
- Scoreboard statistics numbers (seed, resamples, min sample): "I will give them (Recommended)" (numbers still to be typed by owner; none set).
### Hub
- Gate stats (bootstrap_seed, bootstrap_resamples, min_sample_size, confidence_level): "I will type them (Recommended)" (no values typed yet; unset).
- Gate rules (gate_min_closed_filled, gate_min_span_days, gate_min_mean_excess_pct, max_filing_lag_sessions, calendar_symbol): "I will type them (Recommended)" (no values typed yet; unset).
- outbox_done deviation and relay=registrar_tracker / reader=registrar_ro: "Accept both (Recommended)".
- strategy field and /v1/theses listing: "Defaults I propose (Recommended)" = strategy is the Screener pipeline name; listing filters ticker, status, origin, since; newest first; limit/after paging as built.
### Desk
- LLM host and credential: "Later (Recommended)".
- Desk numbers (budgets, quotas, caps, retention_days): "Later (Recommended)".
- Desk proposals (DB bootstrap owner, run-job allow-list, secrets scheme, submissions before ideas, DISCARD placeholder, cap period mismatch): "Accept as proposed (Recommended)" = DB role script in InfraSetup; allow-list DataFeeder, NewsFeeder, Screener, Hub, LLM host only; secrets 710 group dir.
- LONG_TERM ETF plan key set: "Later (Recommended)".
### Proxy and Screener
- Proxy limits, timeouts, coverage.mode: "Later (Recommended)".
- Proxy O1-O4, h11, certificate source: "Accept as proposed (Recommended)" = health routes public; P11 blocks rest of the minute; stream cap per address; no coverage route yet; stdlib only (no h11); certificates from the reverse proxy, not the Proxy.
- Screener numbers (lockout, requests.*, allowed_types source, Validator profile): "Later (Recommended)".
- Screener code choices (doctor exit codes, no_prev_close reuse, reject reason format, coverage semantics, drops.run_id FK left as is, failed runs not pruned, news_unavailable per run): "Accept as built (Recommended)".
### W13/Operator, InfraSetup, remotes
- W13 proposals (fit/size, FINN_AGENT_ROLE fail-closed least privilege, base URL, disclosure wording, O3 user-typed symbol): "Accept as proposed (Recommended)".
- Apply Operator render to live folder: "Yes, after backup (Recommended)".
- InfraSetup/S11: "Opt-in, 200 lines, systemd only (Recommended)".
- Git remotes (Screener, Desk, Proxy) and DataFeeder read token (8703): "Not now (Recommended)".
### Still unset after this interview (never invent)
Gate stats and gate rules (owner said "I will type them", nothing typed), scoreboard seed/resamples/min sample, Desk numbers, Proxy numbers, Screener lockout/requests.*, Validator profile, portfolio rules, ETF plan keys, LLM host. Not asked this round: EventHub kind registration, portfolio rules, raw-bars rescaling rule, Hub/Desk D33/D34 older items.
### Radar port follow-up (Screener branch radar-port, head 301003f)
- Earnings entry without `confirmed` flag treated as unconfirmed; 52w/60d windows strict (null on short history); minimum 252 bars read per run; `sma50_over_sma200` is a plain ratio (above = greater than 1): "Accept all four recommended choices".
- Operator render: "hold the render" (not applied; backup Operator.bak-20261206 exists; revisit when a Server and read token exist, or setuptools wheel is approved).

## 2026-12-07 owner decisions: InfraSetup install modes and layout (owner's words condensed; not yet applied to code)
1. **Install modes:** A server, B workstation (no server), C full. Server installs only server components; workstation only workstation components; full installs all on a single machine.
2. **Operating user:** server components run as the `finndaemon` user (or the current user). Workstation: the user's own username. Full install: everything runs with user privileges.
3. **Server layout:** prefix `/opt/finndaemon-[version]`, installed like traditional Unix/Linux software with subdirectories `bin`, `share`, `etc` and more. **Workstation layout:** everything under `$USER/.FinnDaemon`.
- **Conflicts with current text (not resolved, owner to confirm):** `design.md` line 92 and `docs/install-profiles.md` say systemd system units `findaemon-*` under a dedicated non-login account and a fixed `/opt/findaemon`; the profile names today are `server|workstation|full`, and the owner earlier kept the narrow `--profile server` as default. The new text renames them A/B/C, versions the prefix, and moves workstation state to `.FinnDaemon`. `design.md` is frozen: an amendment needs a blueprint-revision session.
- **Open questions this raises:** (a) does `/opt/finndaemon-[version]` get a `current` symlink and where do data, secrets and logs live (`/var/lib`, `/etc` vs inside the prefix)? (b) how is a version upgrade done (new prefix next to the old, switch, keep data)? (c) full install with user privileges: user-level systemd units or no service manager, and no `/opt` (it needs root), so where does its prefix go, `$HOME/.FinnDaemon` too? (d) `$USER/.FinnDaemon` means `$HOME/.FinnDaemon`? (e) existing homes `~/.analysts`, `~/.registrar-hub`, `~/.finn` and their migration.

## 2026-12-07 owner decision: Desk agent execution (not yet applied to docs or code)
The Desk may run the Analyst and Counsel roles in either of two ways, chosen in configuration by the user: (1) **API tokens**: direct calls to model APIs, or an OpenRouter-style API ("APIs OR" as written; confirm OR = OpenRouter); (2) **any agent CLI** such as Claude Code, agy, Codex or OpenCode, started in a configured directory with the skills, MCP servers, system prompt and other parameters it needs.
- **Constraints from the blueprint that still hold (not changed by this decision):** R11 LLMs propose and code disposes (strict draft schema, Validator, only code publishes); R12 no model session holds an admin credential; the tool process exposes no write route and the model session has no network beyond the allow-list; credential file mode 600, absent from logs, backups and the tool process environment; Analyst and Counsel must be different vendors; the budget gate and mandatory dry run need the host to report usage.
- **Open:** how usage is metered for an agent CLI that does not report tokens (subscription logins vs API keys); how the "no network" rule applies when an agent CLI needs its own vendor endpoint; the working-directory contents (skills, MCP, prompt) must be versioned and hashed into the run record. `desk.md` and `design.md` S12 need an amendment (blueprint revision) before this is built; `design.md` is frozen.

### 2026-12-07 owner answers on Desk hosts (verbatim, condensed)
- Hosts: "is LLM API, like OpenAI, or use directly claude, agy, opencode or hermes"; the aim is that paying users of Claude, Gemini or ChatGPT plans can use their plans instead of paying API tokens.
- Usage metering: "Agent CLI on subscription can get the number of tokens used in the conversations."
- Network allow-list for the vendor endpoint: "Yes, correct."
- Blueprint: "Put the plans in the blueprint and we will review that in another session." Written as `docs/plan_desk_agent_hosts_and_install_modes.md` (not applied to design.md).
- Repos: Screener, Proxy and Desk exist under github.com/FinnancialDaemon. Screener (`build-pure-core`, `radar-port`) and Proxy (`build-proxy`) branches pushed 2026-12-07. Desk NOT pushed: the GitHub repo uses SHA-256 object format and the local repo SHA-1.

## 2026-12-07 interview: install modes (corrects the "install modes and layout" entry above; owner's words condensed)
- Prefix: `/opt/FinnDaemon-[version]` is the PREFIX; state, etc, lib, everything inside it. Nothing of ours outside the prefix. Mode C: workstation in `$HOME/FinnDaemon`, server in `/opt/FinnDaemon-[version]`.
- Mode C /opt: "One-time sudo, then user-owned (Recommended)". Upgrade: "Install new, copy state, flip symlink (Recommended)".
- Outside-prefix exceptions: first answered "Own PG cluster inside prefix; units linked", then corrected: "I dont want weird configs for existing software infrastructure like databases. Use what is it by default." (PostgreSQL system default; units linked; sudoers).
- Naming: "Dirs FinnDaemon, all else finndaemon (Recommended)".
- Workstation dir: "Single $HOME/FinnDaemon (Recommended)". Old homes: "Printed plan, never automatic (Recommended)".
- Users in A: first "One user for all of A", then corrected: "Thinking better, yes, we will use user separation, and the three users proposed previously. We really need that. Think in the users that will be needed if the infra runs in containers." Final: "Three users as before" (finndaemon, finndaemon-desk, finndaemon-sysop).
- macOS mode A: "launchd daemons, same users, Homebrew PG binaries (Recommended)". Backups and version: "--backup-dir outside prefix; version = blueprint X.Y (Recommended)".
- Draft: `docs/amendment_install_modes_draft.md` (not applied to design.md). Its four open points were accepted the same day (next bullet).
- Accepted 2026-12-07 ("Accept all four"): mode C service management (user units on Linux/WSL, supervisor on macOS); secrets in `<prefix>/etc/secrets/<component>/`; owner joins group `finndaemon` (setup.sh prints `usermod`, never runs it); symlink `/opt/FinnDaemon`.

## 2026-12-07 interview: closing the blueprint (owner's words; recorded verbatim or condensed)
- **D33 Predictor:** "Lets go with 2. The predictor does not need to have user data anyway." = Predictor runs on the Server (not the Workstation); no user data. Details asked next.
- **D34:** "Confirm step 2 (Recommended)" (user submissions are build step 2).
- **Registrar-Hub O3, O4, O5:** "Accept all three (Recommended)" (exit price = stop when the fill session also stops out; system discards and Counsel rejections public; receipt `rejected:<reason>`, never re-filed).
- **Desk O2:** "Confirm (Recommended)" (unknown valid symbol accepted at POST, resolved as `not_covered`).
- **License of Blueprints:** "GPL v3 for code, CC BY-SA 4.0 for docs (Recommended)".
- **Tracking rules (Registrar-Hub):** "Do the best, but make sure the interface remains the same. In fact this should be a rule: Not update interfaces, without approvals." (STANDING RULE.)
- **Late filing:** "Approve as designed (Recommended)". **Evidence:** "Desk's own-words note plus references (Recommended)". **Origin:** "system|user on the Hub, old values mapped (Recommended)".
- Owner: "Dont use W13. Use names of the components" (use component names in questions).

### 2026-12-07 blueprint v2.1 (owner: "Cut v2.1 and merge without review")
- **D33** Server (S14 Predictor, own REST API, port 8708, database `predictor`, token `pd_`, Proxy path `/predictor`: "New Server component with its own REST API (Recommended)"). **D34** step 2. **D42** install modes and single prefix. **D43** naming. **D44** Predictor. **D45** Desk hosts: "API plus claude, agy, opencode, hermes". **D46** Hub rules as one new rule version, interfaces unchanged. **D47** R13 (no interface changes without approval).
- Operator Tools stay in the Analysts repository: "Stay in the Analysts repo (Recommended)".
- Authority given: the agent may cut and merge `design.md` v2.1 and push Blueprints `main` without review; v2.0 archived at `archive/design_v2.0.md`.
- License: GPL v3 (`LICENSE`) for code and CC BY-SA 4.0 (`LICENSE-DOCS`) for docs.

## 2026-12-07 interview after the autonomous build session (owner chose every recommended option; answers recorded as approved interfaces under R13)
- **Desk hosts:** approved settings `analyst_host`, `counsel_host`, `host.<role>.endpoint|command|workdir|time_limit_seconds|credential_file|credential_env|model`, `feeder_url.<DataFeeder|NewsFeeder|Screener|Registrar-Hub>`, and column `run.hosts` (jsonb) in the Desk's own `run` table. Unset = refuse and name the key.
- **Desk cost caps:** price settings `price_in_per_mtok.<vendor>`, `price_out_per_mtok.<vendor>` (owner's numbers, unset by default); caps stay in cost.
- **`unmetered_ok` removed:** a host that cannot report usage is refused for real runs (fixes the conflict inside `docs/server/desk.md`, line 108 vs 203).
- **Subscription login:** `credential_env` read from a mode-600 file under `etc/secrets/desk/`, passed only to the agent child.
- **Predictor:** `predictor config set|unset|show` with history; keys `min_sample_size`, `hub.url`, `hub.token_file`, `screener.url`, `screener.token_file`, `evaluation.train_months|test_months|step_months`, `holdout.start|end`, `http.timeout_s`; `score` = share of closed filled outcomes with excess return above zero (baseline); anchor = Hub `received_at` (additive field on the Hub's thesis summary); `rule_v0` stays inert; rate limit and lockout are owner settings, no default, unset = off.
- **Registrar-Hub:** token CLI aligned with the feeders (`--ttl` required with no default, `--file`, `rotate`, `audit`); `origin` accepts only `system|user` (no aliases); tracking rule `hub-shadow-1` stays as built (fill at or below the stop exits at the fill price; fill-session MAE does not use the day's low).
- **Install:** `etc/` mode 751; the Desk intake gets its own folder `etc/secrets/desk-intake/` (710, `finndaemon`) read through `DESK_PG_DSN_INTAKE`; `etc/secrets/desk/` stays 700 for the run job; Server Operator folder `etc/secrets/sysop` (700) and log `var/log/operator`; mode C one code checkout under the Server prefix; `setup.sh upgrade|rollback`; mode-less `--yes` runs the old install for one release. design.md 4.10 needs the matching text fix in the next blueprint revision (not edited now).
- **Names:** Proxy route IDs PD1 to PD4; Operator tools `predictor_scores|score|models` with an advisory `label`; no `finn scores` command.

## 2026-12-08 interview: macOS test and the open questions (owner's words condensed; recorded as they are answered)
- **1a. Personal Registrar database (mode C, one Mac):** same PostgreSQL service (the Homebrew cluster), a **separate database** for the personal Registrar (proposed name `registrar_personal`), with its **own five role names** (prefix, for example `registrar_personal_*`), because roles are cluster-wide and the Registrar-Hub already owns the plain names. No second cluster, no `--pg-port` for this purpose. Owner: "If thats your suggestion, lets go with it. Agree definitely." The owner had read "separate database" as another service on another server; clarified that it is another database inside the same service. **Interface note (R13):** the new role names and DSN file names are an interface change in the Registrar's role script; the exact names are shown to the owner for approval before any code changes. On a real two-machine install (Server and Workstation on different hosts) the personal database stays in the Workstation's own database service (W12), unchanged.
- **1b. New InfraSetup names (approved as built, R13):** "Approve all six (Recommended)": `setup.sh --prefix DIR`; `--calendar NAME=EXPR` (repeatable; job names `screener-run screener-grade screener-drop predictor-train predictor-score hub-ingest hub-track desk-run backup`; no default schedule); `--include proxy`; `--pg-port N` and `--pg-version N` (select the installed system or Homebrew PostgreSQL and its port; not a second cluster, see 1a); `finndaemon logs SERVICE -n N`; the file `<prefix>/etc/postgres.env` (mode 600, `PGPORT=`, `PG_VERSION=`). Goes into the v2.2 revision text as an amendment list (topic 6).
- **1c. Daemon start (macOS mode C):** "Manual start only." Daemon plists stay loaded by path only, not linked into `~/Library/LaunchAgents`; only `--calendar` jobs are linked. Owner added: "include start/stop/status scripts for launch, stop, and see status of all the required services. Do a set of scripts for servers and another set for workstation, clearly identified." (New interface: script names pending approval, asked next.)
- **1c (names, approved R13):** "Two scripts, three verbs (Recommended)": new `bin/finndaemon-server` and `bin/finndaemon-workstation`, each `start|stop|status [SERVICE...]` (plus `check` and `logs`), thin wrappers over the unchanged `finndaemon`; first output line `SERVER` or `WORKSTATION`. Server set: PostgreSQL on demand, EventHub 8704, DataFeeder, NewsFeeder, Screener, Registrar-Hub, Predictor, Desk, Proxy if installed. Workstation set: private EventHub 8714, personal Registrar database, Waker, Operator Tools. Mode A installs the server script, B the workstation script, C both (`/opt/FinnDaemon/bin`, `~/FinnDaemon/bin`).
- **1d. Disk minimum:** "Warn below a number you type (Recommended)": new `--min-disk-gb N` on `finndaemon doctor` and `setup.sh`, no default; unset = report only; set = WARN (never FAIL) below N GB on the prefix and on the PostgreSQL data disk. The owner types no number yet. **Health wait:** "Keep 30 s, overridable (Recommended)": 30 s default, override `FINNDAEMON_WAIT_S`; on timeout print the last log lines and the exact command to wait longer.
- **1e. Desk feeder read tokens:** "You create, new setting, but also add documentations for the user." The owner creates each token with the feeder's own CLI (`--ttl` theirs, `--file` under `etc/secrets/desk/`); new Desk setting family `feeder_token_file.<DataFeeder|NewsFeeder|Screener|Registrar-Hub>` (a file path, never the token), approved as an interface addition (R13). Unset or unreadable file: the run refuses and names the key. The runbook (`docs/macos_setup.md`, server runbook) gets the exact four commands and the four `desk settings set` lines.
- **2a. Desk prices:** "Greater than zero only (Recommended)": `price_in_per_mtok.<vendor>` and `price_out_per_mtok.<vendor>` refuse 0 (stricter validation, same setting names); a flat-fee subscription uses a notional price so the cost cap still binds. **2b. `credential_env`:** "Longer deny-list (Recommended)": add BASH_ENV, ENV, NODE_OPTIONS, NODE_PATH, PERL5*, RUBY*, GIT_*, SSH_*, *_PROXY, TMPDIR, USER, LOGNAME, PWD, CDPATH, FINNDAEMON_* to the refused names (existing: PATH, HOME, SHELL, IFS, LD_*, DYLD_*, PYTHON*, DESK_*); every other name stays allowed. **2c. Desk tokens:** "Align: --file on both (Recommended)": `desk tokens create NAME --ttl N --file PATH` and `desk tokens rotate SELECTOR --grace N --file PATH`; `--ttl` required with no default; the value goes only to the file, never printed.
- **3a. Token commands (approved R13 for every service):** "Add to all services (Recommended)": each service's token CLI gets `rotate SELECTOR --grace D --file PATH` (secret only to the file) and `audit --user NAME --json`. Order: Registrar-Hub, Predictor, Desk first, then DataFeeder, NewsFeeder, Screener, EventHub in their own repos. Then `finn user rotate|audit USER` is built; until a service has the flags `finn user rotate|audit` refuses and names the service. **3b. `finn user revoke USER --out DIR`:** "Yes, delete named files (Recommended)": revokes, then deletes only the eight files finn created in DIR (known names, checked by token prefix), prints each; without `--out` no file is touched. **3c. User-name length:** "24 characters (Recommended)": pattern becomes 1 to 24 (`<user>.eventhub-alerts` must fit the services' 40-character token-name limit). **3d. Reserved user names:** "Add predictor, proxy, hub (Recommended)".
- **3e. EventHub token files:** "Keep as built (Recommended)": `eventhub-server-waker.token`, `eventhub-server-alerts.token` (file names only; the eight names are datafeeder, newsfeeder, screener, registrar, predictor, desk plus those two). **3f. Workstation config block:** "Print it after add (Recommended)": `finn user add` ends with eight lines (service URL and absolute token file path, never a token value) in the format the Workstation config reads; the exact lines are shown to the owner before the build (R13). **3g. Subprocess timeout:** "Required flag, no default (Recommended)", with the option text corrected here because it was garbled when asked: new opt-in flag `--timeout S` (seconds per service call); unset = no timeout, exactly as today; when it fires, stop, run the existing rollback and name the service that hung. The owner types S only when wanted.
- **4a. Predictor lockout:** "Keep as built, document it (Recommended)": a locked address blocks every token from it. For use when the Predictor is reached directly; behind the Proxy leave it unset and use the Proxy's per-client limits (assumption stated in the question, not verified against the Proxy code: that the Proxy sees the real client address). `doctor` warns if lockout is set while the Proxy is installed. **4b. Late-filed theses:** "Add a leak guard (Recommended)": anchor stays the Hub's `received_at` session; a record whose feature day is on or after its outcome's `as_of` is dropped and counted as `leak_guard` in the build counts and in `doctor`. No interface change. **4c. Hub outcome `as_of`:** "Fix it in the Hub docs (Recommended)": `as_of` of a closed outcome is the session day it closed and is never rewritten (a later change is a new row, D7); stated in `registrar-hub.md` and held by a Hub golden test; no field or route change.
- **5a. Predictor jobs on Linux:** "Add two flags (Recommended)": `setup.sh --predictor-train-calendar EXPR` and `--predictor-score-calendar EXPR` (systemd OnCalendar, no default, need `--include predictor`). **5b. `var` mode:** "Keep 751 (Recommended)": `<prefix>/var` 751 `finndaemon:finndaemon`; component data folders and `etc/secrets` keep their stricter modes. **5c. Off-box command file:** "etc/secrets/backup/offbox.cmd (Recommended)": new folder `<prefix>/etc/secrets/backup/` (700, owned by the user that runs the backup job), file 600, never created by the installer; default of `FINNDAEMON_OFFBOX_CMD_FILE`; deliberately not in `etc/secrets/sysop`; `--offbox-cmd CMD` stays but warns that it shows in the process list. **5d. Mode-less `--yes`:** "One release, with a warning (Recommended)": runs the old install in v2.1 after a DEPRECATED line naming `--mode A|B|C`; from v2.2 it refuses and names the three modes.
- **6a. design.md v2.2 text fix:** "Approve as written (Recommended)": `docs/amendment_v2.2_draft.md` (six blocks: prefix shape and `postgres.env`; mode A permissions with etc 751, secrets 710, `desk/` 700, `desk-intake/` 710, `sysop/` 700, `backup/` 700, var 751; mode C personal database `registrar_personal`; `finndaemon-server|workstation` scripts; 4.14 plists by path, flag list, mode-less `--yes`, 30 s wait; section 16 entry) is approved. `design.md` is NOT edited now: the edit (v2.2, v2.1 archived, hashes) waits for a blueprint revision session the owner opens (rule A1).
- **6b (i). Workstation scheduler:** "OS timers now, daemon later (Recommended)": until the Workstation containers exist, setup.sh `--calendar` creates user-level timers or launchd agents for the Workstation jobs (new job names `personal-label`, `personal-track`, `submissions-poll`; calendars are the owner's, no default); the in-container W11 daemon (design 5.2) is built with the containers and runs the same commands. **6b (ii). ETF plan horizons:** "Defer to step 8, keys open (Recommended)": nothing built for the ETF plan now; the Desk refuses an ETF plan with a clear "not built" reason; ETFs go through the swing plan (up to 15 sessions); O3 and the horizon numbers are decided when step 8 starts. The contradiction between scope rule B2 (three weeks or less) and the `LONG_TERM` grades (30/90/180/365 calendar days) goes on the list for the next blueprint revision.
- **7 (beyond the list), merging the v2.1 branches:** "After the macOS test passes (Recommended)". First the macOS mode C test on the branches as they are (fixes stay on branches). Then, only on the owner's word, merge in dependency order: Registrar, Predictor, Desk, Screener, Analysts, Proxy, InfraSetup last; Desk, Proxy and Screener have an unrelated `main` (initial commit only), so merge with `--allow-unrelated-histories` keeping the existing LICENSE; switch `share/stack.manifest` to `main`; rerun every suite after each merge.
