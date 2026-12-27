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
- **7 (beyond the list), first live run:** "Checklist, run on this Mac (Recommended)": after the macOS test, write `docs/first_live_run.md` (every owner number and credential in the order the system asks, with the exact command for each and no value supplied by the agent; Desk dry run on a few tickers; then one real run), on this Mac in mode C on loopback with the live DataFeeder on 8703. The owner types the numbers when ready; none is invented. The Ubuntu server stays for later.
- **7 (beyond the list), Operator render:** "Keep held; render beside it later (Recommended)": stays held until the macOS test is done and `finn` and a token exist; then render into a NEW folder (for example `~/FinnDaemon/operator-new`), try it, and swap with the live folder only on the owner's word, keeping `Operator.bak-20261206`. The live Operator is never overwritten in place.
- **Still to show the owner before building (R13):** (a) the exact role names, DSN file names and database name of the personal Registrar (`registrar_personal`, `registrar_personal_*`; five roles); (b) the exact eight lines of the Workstation config block that `finn user add` prints; (c) the exact text of `--min-disk-gb` messages is not an interface and needs no approval.
- **Interview closed 2026-12-08.** No code was changed in this session. Code work starts only when the owner says so, on the feature branches, with subagents.

## 2026-12-08 build session: names shown and approved (R13)
- **Personal Registrar (approved as shown):** database `registrar_personal`; five roles `registrar_personal_owner`, `registrar_personal_app`, `registrar_personal_ro`, `registrar_personal_release`, `registrar_personal_predictor` (replaces `predictor_app` for this database); files `~/FinnDaemon/var/registrar/secrets/db.env` (`REGISTRAR_OWNER_DSN`, `REGISTRAR_DSN`, `REGISTRAR_RO_DSN`, `REGISTRAR_PREDICTOR_DSN`) and `release.env` (`REGISTRAR_RELEASE_DSN`); variable names unchanged. The role script takes a prefix; the default stays the plain names (Hub and old installs unchanged).
- **`finn user add` config block (approved: "eight info lines, no config change"):** one line per token: service name (token suffix), base URL (no `/v1`), absolute token file path; never a token value. Ports: datafeeder 8703, newsfeeder 8701, screener 8705, registrar 8707, predictor 8708, eventhub-waker and eventhub-alerts 8704, desk 8706. The lines are for the owner to copy by hand; `finn` config reading (`config.json` `bases`, `secrets/<service>.token`) is unchanged.

## 2026-12-08 decide session: open questions after the build (owner chose the recommended option each time; interface items approved under R13)
1. **Personal Registrar database:** option (a). Registrar becomes role-name aware: new setting `role_prefix` (default empty = plain names; personal DB uses `registrar_personal_`), read by `registrar migrate`, `doctor`, `RO_ROLE`/`OWNER` and migrations 0021, 0022, 0027, 0028, 0030-0032. Exact setting name shown at build time.
2. **`--ttl`:** required (no default) on DataFeeder, NewsFeeder, EventHub and Screener `tokens create`. E1 stands. Scripts and docs that omit it are fixed; four xfail tests become normal tests.
3. **EventHub `quality`:** add the field to every pull-REST response. Values and meaning for events are shown to the owner before building.
4. **Desk:** (a) add `desk schema install` (idempotent, owner role). (b) keep the admission check: token creation is refused until a dry run exists; measured against the latest dry run's p95 per role and provider on submission-pool candidates. (c) drop the ETF "not built" bullet; re-add when O3 is decided. (d) settings read at intake start; accept restart; `desk settings set` prints "restart intake to apply". (e) minimum for `price_in_per_mtok` / `price_out_per_mtok`: **owner number, LATER, unset**; listed in `first_live_run.md`.
5. **`personal-track`:** keeps the v1.4 `registrar track` on the personal database; Hub tracking stays a Server job. Document the difference.
6. **`finn user`:** refuses a digit-first name with a one-line error; services unchanged.
7. **Predictor "Proxy installed":** file marker written by the installer (`etc/proxy.installed`, name shown again at build time); replaces `FINNDAEMON_PROXY_INSTALLED=1`.
8. **NewsFeeder `tokens create --file`:** add a `deliver` hook inside the transaction, as DataFeeder.
9. **Desk fixes, one commit:** no partial secret file after a failed write (temp file, rename, delete on failure); `desk tokens audit --user` accepts the same names as `create`; deny-list adds `SSL_CERT_FILE`, `REQUESTS_CA_BUNDLE`, `CURL_CA_BUNDLE`, `OPENSSL_CONF`, `JAVA_TOOL_OPTIONS`, `ZDOTDIR` and similar.
10. **Manifest and merge order confirmed:** manifest names `v2.1-token-flags` for DataFeeder, NewsFeeder, EventHub, Screener until merge, then `main`. Order: Registrar, Predictor, Desk, Screener, Analysts, Proxy, InfraSetup, DataFeeder, NewsFeeder, EventHub, manifest. Nothing merges before the macOS test passes.
11. **B2 vs `LONG_TERM`:** B2 is rewritten for v2.2: SWING horizon is three weeks or less; `LONG_TERM` (30/90/180/365 days, ETF first) is a second class, built later. Text edit in the revision session; `design.md` untouched.
12. Nothing else pending.

## 2026-12-08 decide session, follow-ups (owner answers during the fix round)
13. **EventHub `quality`:** always `"n/a"` on every pull-REST body (events are not provider market data); SSE frames unchanged.
14. **Library `ttl`:** `AuthStore.create` requires `ttl` (keyword-only, `None` refused) in DataFeeder, NewsFeeder, EventHub, Screener; no 30-day default anywhere.
15. **Proxy is mode A only:** no Proxy in mode C; the dead mode-C marker code and the `macos_c.sh --include proxy` path are removed.
16. **Installer TTL:** new required installer flag `--token-ttl D` (whole days `1d` to `90d`, no default, wizard asks without a preset); passed as `--ttl D` to every `tokens create` the installer runs.
17. **Gate numbers:** all stay unset ("later"). The old `TUTORIAL.md` line (radar scoreboard needs n >= 30 and a bootstrap interval above zero) is a candidate only, NOT recorded as `min_sample_size`.
18. **Shutdown request:** "shutdown the system" was read as end of this session's work (no agents left running); the Mac and the live daemons (8701, 8703, 8704) were not touched.


## 2026-12-09 macOS prep and merge (owner's words during the session; recorded as given)
19. **Uninstaller before the real macOS install.** Owner: "Write an uninstaller. The uninstaller must stop all processes, remove the files and all. Backup whatever we need previously." Built as `InfraSetup/deploy/uninstall_macos.sh` + `bin/finndaemon-uninstall` (new interface, approved by the request): dry run by default, `--execute`/`--yes` to run, `--backup-dir` required, backup first, stops only its own processes (pid files, supervisor, launchd jobs naming our prefix), removes only the installer's prefixes, `sudo` only with `--approve-sudo`, PostgreSQL untouched by default; `--drop-databases` drops only what the install receipt (`<prefix>/etc/install.receipt`, written by `deploy/macos_pg.sh`, format 2) proves was created by the install.
20. **Live daemons stopped, backed up first.** Owner: "Back up, then stop live daemons". Backup `~/FinnBackups/live-20261209-212916` (`.findaemon` tarball, `pg_dump` of `datafeeder`, `newsfeeder`, `registrar`, `pg-globals.sql`, `restart-live.txt`; mode 700/600, verified). Stopped: EventHub 8704, NewsFeeder 8701, DataFeeder 8703. The EventHub on 8714 belonged to another macOS user (`s7pilot`); the owner stopped it with `sudo kill`; it was not backed up (home unreadable). PostgreSQL stays up. Not restarted.
21. **Proposed, NOT confirmed by the owner:** test the macOS install on a throwaway PostgreSQL cluster (port 55433, data dir `~/FinnTestPG`, started by hand) with `--pg-version 17 --pg-port 55433`, because the live Homebrew cluster already holds databases `datafeeder`, `newsfeeder`, `registrar` and the installer's role scripts reset passwords and attributes of same-named roles. `pgdemand.sh` was fixed (`d203eb9`) so it never starts the Homebrew cluster for another port.
22. **Merge ordered.** Owner: "commit, merge branches and push all. I will continue tomorrow in the WSL machine." This is the owner's word to merge, BEFORE the macOS test passed (decision 10 had said nothing merges before it). Done 2026-12-10: all repos merged `--no-ff` to `main`, pushed, feature branches kept. Order deviation: DataFeeder, NewsFeeder, EventHub were merged before InfraSetup (they do not depend on it). Screener and Proxy had an add/add conflict in `README.md` (kept the branch version; main's README was not diffed first).
23. **Manifest to `main`.** `share/stack.manifest` now names `main` for all nine components (was `v2.1-token-flags`, `v2.1-hub-rules`, `v2.1-hosts`, `build-predictor`, `v2.1-proxy`, `v2.1-operator-tools`). InfraSetup `main` `f2dfda1`.
24. **Next machine:** the owner continues on the WSL (Linux) machine on 2026-12-10.

## 2026-12-10 installer prompts (owner's words condensed; items 25 to 29 approved "yes, proceed" with docs, commit and merge)
25. **Daemons and daily job:** all daemons stay down ("Dont start those yet"). The 17:30 job on the Mac is paused (execute bit removed from `~/.analysts/bin/refresh_then_daily.sh`). The uninstaller was run with `--execute`: nothing was installed, nothing removed.
26. **EODHD key prompt and login report** in the installer (`claude auth status`; `agy` has no status command, reminder only). Built, merged.
27. **Analyst and Counsel hosts asked by the installer** (A: API with the owner's key; B: agent program found on the machine), macOS mode C first; WSL and server later. Built as `InfraSetup/deploy/deskhosts.sh` (new interface, R13).
28. **The installer may write a model key** typed at its hidden prompt, at a terminal only (an exception to "never write a model credential from a script"). The key stays out of every backup, the uninstaller's included.
29. **`codex` and `muse`** as Desk hosts wait for blueprint v2.2: they need a Desk adapter and a design change (D45), and a host must report token usage (not checked for either).



## 2026-12-11 macOS install test and installer improvements (owner's words condensed; InfraSetup `48ed4e9`)
30. **macOS install test on a throwaway PostgreSQL 17 cluster, port 55433** (`~/FinnTestPG`), chosen by the owner (this confirms the "proposed" decision 21). The Homebrew PostgreSQL on 5432 is never used by the installer.
31. **`--generate-passwords` (opt-in).** Owner: typing a password for every role "is annoying". Each database role gets a random 32-character password, set as a SCRAM-SHA-256 verifier through psql stdin; only the mode-600 DSN files hold it; `desk_owner` gets none (it is the owner's). macOS and Ubuntu/WSL.
32. **Model menus.** Owner: the installer must show the detected programs and, for the chosen one, a model menu. Numbered, nothing preselected, Enter skips, last entry "other: type a model id". `agy models` and `opencode models` are listed live; `claude` uses the catalog `share/desk-models.claude`. The Counsel must be another vendor than the Analyst (entries of the peer's vendor are marked not allowed). macOS: the Desk host questions. Linux/WSL (owner chose "Fill the model flags"): the menus fill `--analyst-model` / `--counsel-model`; programs stay fixed (claude Analyst, agy Counsel). The Desk host questions on a Linux server stay for v2.2.
33. **Skip finished steps.** Owner: "check each section/component and skip if it already is configured, installed and running". A step is recorded in `install.steps` as `NAME FINGERPRINT` (fingerprint of the command line without `--dry-run`, `--yes`, `--approve-*`) and skipped only when the same command ran before, the program still answers `--help`, its token files exist, and (Linux) `--start` was not asked. "Running" is only reported: the installer never starts daemons. `--registrar-seed-examples` never skips the Registrar step. To redo a step, delete its line. macOS mode C and Linux/WSL.
34. **Standing rule: every change goes to all supported platforms** unless the feature or request is platform specific; no more "for Ubuntu/WSL also?" questions.
35. **Fix:** DataFeeder/NewsFeeder `--token-file` on macOS now passes the physical path (services refuse a symlink ancestor).
36. **Commit and push of all repositories** ordered by the owner; only InfraSetup had changes. Nothing reviewed with `agy`.
37. **The real macOS install completed and started (2026-12-11 night, owner ran it in their Terminal).** All 10 steps recorded; the first real `finndaemon start` found two bugs the stub tests could not: see 38 and 39.
38. **A Screener with no active profile counts as up.** A fresh Screener answers 200 `no_active_profile`; the supervisor wanted `ready`, unloaded it and skipped every service after it. Now `start`, `status`, `finndaemon check`, `smoke_macos.sh` and Linux `verify.sh` accept it as up and show WARN "no active profile yet". InfraSetup `e38a00d`.
39. **Each daemon's own "up" word.** The Registrar-Hub answers `analysis_not_advice` (+ `healthy: true`), the Desk answers `ok`; both map to `ready` for those two services only (the same words on any other service stay down). InfraSetup `530a3cc`. The stub daemons all said `ready`, which is why no test saw it.
40. **Post-install guide on both platforms (owner request).** The install ends with `deploy/postinstall_help.sh` output: start (Server, Workstation, one service, PostgreSQL on demand), status and check, logs, stop and restart, backup, uninstall, by mode, with the real paths. Text only. `e38a00d`.
41. **`tests/test_roles.sh` guard changed.** It pinned `bin/finndaemon` byte-identical to commit 17e386c; that is no longer true on purpose (decisions 38, 39). It now checks that `finndaemon` does not know the role scripts (they stay thin wrappers). The skip-line tests in `test_macos.sh` and `test_setup.sh` no longer assume nothing listens on the real ports 87xx.
42. **Installed copies refreshed by hand.** After the fixes, `finndaemon`, `supervisor.sh`, `verify.sh` and `smoke_macos.sh` under `/opt/FinnDaemon` were refreshed with `install -m 755` (the prefix is owned by the owner in mode C; no sudo). The daemons were started by the owner's order and left running.
43. **Owner is continuing on WSL** (2026-12-12). Only commit and push were asked at that point.

## 2026-12-14 WSL session interview (owner's words condensed; recorded as answered)
44. **Standard questionnaire format (standing preference).** Every future interview/questionnaire must explain each question carefully, provide a brief explanation per option, and recommend the best option.
45. **Immediate next focus on WSL:** verify Linux test suites and WSL setup first, then move to first live ideas.
46. **WSL install path:** v2.1 Mode C (`--mode C`: `/opt/FinnDaemon-2.1` + `~/FinnDaemon`), not the legacy `--profile wsl` layout.
47. **Blueprint v2.2 revision:** defer cutting v2.2 until after WSL verification and the first live run.
48. **Desk hosts on WSL (LLM host API):** no agent CLI used on WSL. Use the LLM host OpenAI-compatible provider (models and bearer token per `the owner's provider notes`) through the Desk's `api` host alternative, and test it. (Compatibility of Desk's `api` adapter with LLM host's self-signed CA cert and Rule F2 different-vendor check to be verified first; no interface change without approval under R13.)
49. **First live run & ETF plan:** write `docs/first_live_run.md` next; keep the `LONG_TERM` ETF plan (Desk O3) deferred to step 8.
50. **Old Mac `401 hub_unreadable` & Operator workspace render:** leave the old v1.4 `401` retired; hold the Operator workspace render until a v2.1 Server and read token exist, then render side-by-side.
51. **Housekeeping fixes:** fix all three (`InfraSetup/deploy/operator/__pycache__/policy.cpython-312.pyc` untracking, `InfraSetup/deploy/backup.sh` path quoting with spaces, and Integration `test_price_drop_event` market-window dependency) in one cleanup pass right after running the WSL test suites.
52. **Owner policy numbers:** run a dedicated Owner Numbers interview right after `docs/first_live_run.md` is ready (no numbers invented or set yet).

### 2026-12-14 follow-up interview after WSL Linux test & LLM host analysis (owner chose every recommended option)
53. **Linux/WSL `--mode C` parity:** port full 9-component Mode C parity (all components in `share/stack.manifest`, `registrar_personal` with `registrar_personal_*` roles, `deploy/deskhosts.sh`, and receipt-driven uninstaller behind the existing `bin/finndaemon-uninstall` CLI interface) to Linux/WSL under the existing approved flags (`--mode C`, `--backup-dir`, `--token-ttl`, `--generate-passwords`, `--pg-version`, `--pg-port`, `--approve-sudo`; no new CLI flags or interface changes under R13).
54. **PostgreSQL 17 on WSL:** use standard system `postgresql-17` via `apt` (from PGDG, with sudo shown and approved) on default port 5432, started on demand via `finndaemon pg start` (aligns with decision 119: use standard system database setup; port 5432 is free on this WSL host).
55. **Linux/WSL Mode C daemon supervision:** generate `systemctl --user` units in `share/systemd-user/` when systemd is active (manual start only, nothing enabled at login), with automatic portable pidfile-supervisor fallback (`supervisor.sh`-style) when systemd is absent, behind the unchanged `bin/finndaemon-server` and `bin/finndaemon-workstation` wrappers.
56. **LLM host private CA certificate trust for Desk:** install `<LLM_HOST_CA>.crt` into Ubuntu's system CA trust store (`sudo update-ca-certificates`); no Desk interface or `settings.py` change.
57. **Linux `pid_alive()` zombie (`Z`) handling:** verify daemon-stop tests outside the sandbox first, and also update Linux `pid_alive()` (internal behavior behind the unchanged function in DataFeeder, EventHub, Analysts, InfraSetup) to treat `/proc/<pid>/stat` state `Z` as stopped so suites pass inside containers and non-reaping sandboxes too.
58. **Fixer AI staging & git policy:** execute in **two staged rounds on feature branches** per repository (Round 1: Linux test hermeticity/regression fixes, `pid_alive()` zombie check, and the 3 housekeeping fixes -> review; Round 2: Linux/WSL Mode C 9-component parity + uninstaller -> review), failing tests first, local commits only, **no merge to `main` and no push without the owner's approval**.

### 2026-12-14 Owner Numbers interview (owner's explicit policy choices, recorded verbatim/condensed)
59. **Install / token lifetime, disk floor, and market benchmark:** `--token-ttl 30d`, `--min-disk-gb 15`, `calendar_symbol = SPY` (also Screener EOD and grading benchmark `SPY`).
60. **Desk LLM host model pair, timeouts, and revision cap:** `analyst_host = api`, `analyst_vendor = mistral`, `host.analyst.model = mistral-large-4`; `counsel_host = api`, `counsel_vendor = nvidia`, `host.counsel.model = nemotron-3.5-super-vl` (distinct vendors, Rule F2); `host.analyst.endpoint` and `host.counsel.endpoint = https://<LLM_HOST>/v1/chat/completions`; `time_limit_seconds = 300` each; `revision_rounds_max = 1`.
61. **Desk notional token pricing, budget pools, candidate caps, quotas, and retention:** notional `$1/Mtok` (`price_in_per_mtok.mistral = "1.00"`, `price_out_per_mtok.mistral = "1.00"`, `price_in_per_mtok.nvidia = "1.00"`, `price_out_per_mtok.nvidia = "1.00"`, so cost units equal millions of tokens); `per_call_max_cost = "0.10"`, `per_run_cap = "5.00"`; `cap.system.mistral = "10.00"`, `cap.submission.mistral = "10.00"`, `cap.system.nvidia = "10.00"`, `cap.submission.nvidia = "10.00"`; `max_candidates_system = 10`, `max_candidates_submission = 5`; `quota_per_user = 10`, `quota_window_hours = 24`; `retention_days = 90`.
62. **Desk deterministic Validator profile (`V1`–`V12`):** `max_entry_valid_sessions = 3`, `max_entry_dist_pct = "5.0"`, `stop_atr_min = "0.75"`, `stop_atr_max = "2.50"`, `min_risk_reward = "2.0"`, `min_avg_dollar_volume = "20000000"`, `text_max_chars = 600`, `list_max_items = 6` (`V3 = 15` sessions fixed by blueprint).
63. **Screener EOD, grading, intraday drop alerts, and client limits:** `eod` (`benchmark = "SPY"`, `completeness_pct = 95`, `not_before_ny = "16:45"`, `min_bars = 252`); `pipelines.swing.horizons = [5, 10, 15]`; `grade` (`benchmarks = {"STOCK": "SPY", "ETF": "SPY"}`, `split_tolerance_bp = 50`, `max_wait_sessions = 5`); `drop` (`levels_bp = [300, 500, 800]`, `window = {"tz": "America/New_York", "open": "09:30", "close": "16:15"}`, `max_quote_age_min = 30`); config `http.timeout_s = 15`, `http.max_calls_per_minute = 90`, `outbox.cap = 5000`. (Ticker lists `universe`/`priority` and strategy filter sets remain the owner's to populate at Stage 2/4.)
64. **Registrar-Hub late-filing guard, bootstrap stats, and go-live gate:** `calendar_symbol = SPY`, `max_filing_lag_sessions = 1`; `min_sample_size = 30`, `confidence_level = 0.95`, `bootstrap_seed = 42`, `bootstrap_resamples = 10000`; `gate_min_closed_filled = 50`, `gate_min_span_days = 90`, `gate_min_mean_excess_pct = 0.50`.
65. **Predictor walk-forward & holdout settings:** `min_sample_size = 100`, `evaluation.train_months = 12`, `evaluation.test_months = 3`, `evaluation.step_months = 3`, `holdout.start = 2027-01-01`, `holdout.end = 2027-03-31`, `http.timeout_s = 15`.
66. **Personal Workstation portfolio rules (`$FINN_HOME/portfolios/main.json`):** `max_risk_per_trade_bp = 100` (1%), `max_position_pct_bp = 1000` (10%), `max_sector_pct_bp = 2500` (25%), `min_risk_reward = "2.0"`, `horizon_class = "SWING"`, `max_horizon_sessions = 15`, `instruments = ["STOCK", "ETF"]`, `quote_stale_after_minutes = 30`, with `$10,000` paper-notional (`currency = "USD"`, `equity = "10000"`, `cash = "10000"`, `max_position_value = "1000"`, `fee_per_order = "1.00"`) while the go-live gate is `paper only`.

## 2026-12-15 owner decision: macOS constraint scope (portability only)

**Owner clarification (verbatim intent):** "Don't break macOS" means changes
must remain portable and must NOT break the macOS build/code. It does NOT
mean emulating macOS or running macOS-emulation tests. Do not emulate macOS
at any level. On Linux/WSL sweeps, run Linux-relevant suites only; macOS
test suites run only on real macOS.

67. **macOS constraint scope — portability only.** `InfraSetup` shell suites
   that target macOS (`test_macos.sh`, `test_uninstall_macos.sh`, and any
   `macos_pg`/brew-stub suites) are excluded from Linux/WSL Gate 1 and Gate 2
   sweeps; they run on macOS hosts only. "macOS-safe" means portable code,
   not emulated tests.

## 2026-12-17 owner decision: wsl-mode-c merged to main by explicit override

69. **`wsl-mode-c` merged into `InfraSetup` `main` — LOCAL ONLY, NOT pushed.**
   On 2026-12-17 the owner was shown the recorded Gate 2 hold (D68 /
   CONTINUE_HERE 00000000001/00000000004: "do NOT merge `wsl-mode-c` to
   `main` until Gate 2 is green on a real Linux server") and explicitly
   overrode it ("merge it. now"). `InfraSetup` `main` fast-forwarded from
   `0cc048b` to `wsl-mode-c` @ `bbe2438` (fast-forward, no merge commit).
   `origin/main` is still `0cc048b` — **nothing was pushed**. The Phase C
   Linux uninstaller (`bin/finndaemon-uninstall`, `deploy/uninstall_linux.sh`,
   `tests/test_uninstall_linux.sh`) remains **UNVERIFIED on a real Linux
   server**: PROMPT 1 / Gate 2 (`Blueprints/docs/owner_prompts_2026-12-16.md`)
   is still required before pushing `main` or relying on Phase C. No tests
   were run for this merge (D68 third-failure rule: no local suite runs on
   this WSL sandbox). Same session: owner handed off — "leave all as it is
   now, Claude will take charge from now on, continue on the Mac" (memory:
   `handoff-2026-12-17-wsl-session-ends-claude-takes-over-on-mac`).

### 2026-12-20 owner decisions: screener autonomy, ticker fetch, news, schedules

Recorded 2026-12-20 from the owner's explicit requests on the WSL box
("Screener should not be restricted to work hours or days...", "the feeders
must get data for my ticker even if it is not in any list", "FIX THE NEWS
FEEDER. NOW.", "Schedule the job yourself, that should be included in the
installer"). Blueprint texts (design.md EOD rule, screener.md 7.1) are
revised in the same pass; code follows.

70. **Screener time policy (amends the EOD rule, design.md 4.6 / screener.md
    7.1):** `eod.not_before_ny` is no longer a hard gate. `screener run` uses
    the most recent benchmark-bar day D at any hour and any day of the week;
    the completeness threshold stays the only close gate. The run prints a
    warning when D < today ("today has no benchmark bar: weekend/holiday;
    using most recent day D") and when D == today before `not_before_ny`
    ("the D bar may be provisional"). `grade` warns the same way; `drop`
    keeps its profile window and already reports "outside window".
71. **Ticker requests (A6 follow-up): fetch-only, manual approval.** A
    scheduled installer-owned job reads `screener requests list` and runs
    `datafeeder lookup SYM` + `newsfeeder watch add SYM` + `newsfeeder
    lookup SYM` for pending symbols, then `screener coverage` settles them
    (`covered` at `requests.min_bars`). No new REST routes: both feeder APIs
    stay GET-only and the Screener stays REST-only. Adding a covered symbol
    to a screened list remains the owner's manual act (no auto-add).
72. **NewsFeeder live config:** contact = the owner's git email
    (<owner-email>) for NewsFeeder and DataFeeder User-Agent; enable the
    shipped free source set (SEC EDGAR/press/8-K/litigation, central-bank
    and agency RSS) plus EODHD news using the existing `eodhd.token`;
    `watch` = universe symbols + requested tickers.
73. **Installer default schedules (no longer "owner supplies or none"):**
    WSL/mode-C cron (system tz America/Mexico_City): screener run
    `0 18 * * 1-5`, grade `30 18 * * 1-5`, drop `*/30 9-17 * * 1-5`,
    ticker-fetch `0 * * * *`. Server systemd OnCalendar: run
    `Mon..Fri 17:30 America/New_York`, grade `Mon..Fri 17:45
    America/New_York`, drop `Mon..Fri 09:30-16:15/0:30 America/New_York`,
    ticker-fetch `hourly`. Existing flags still override; entries are
    tagged `findaemon:*` and visible in `crontab -l` / `systemctl`.

### 2026-12-21 owner decisions: ticker-request limits (A6 numbers) + list-first fetch

70b/71 follow-ups, recorded 2026-12-21. NOT yet applied to the running
system — the owner said "we wont do the updates and check right now";
the exact commands are in `NEXT_SESSION_PROMPT_2026-12-21.md`.

74. **A6 request limits (owner's numbers, verbatim):** `requests.per_token_
    per_day = 10`, `requests.max_pending = 50`, `requests.expiry_days = 7`,
    `requests.min_bars = 60`. Apply with four `screener config set` calls
    (one KEY VALUE pair each, optional `--reason`). Until set,
    `POST /v1/ticker-requests` answers 503 not_configured
    (`Screener/src/screener/api.py:419-423`) and `screener coverage` refuses
    (`coverage.py:17`). `requests.allowed_types` stays unset (no default).
    Applied 2026-12-21 (team run): config set x4 done /
    list-first check implemented in deploy/ticker_fetch.sh
75. **List-first fetch for one-ticker requests (new requirement, NOT yet
    implemented):** before fetching from a source, the fetch path must check
    whether the ticker is already in some list / already stored: read-only
    REST first (`GET /v1/lists`, `GET /v1/lists/{name}`, `GET /v1/symbols`
    for the bars count on DataFeeder; the NewsFeeder lists route). If the
    symbol is already in a list (or already has >= requests.min_bars bars),
    do NOT stop the daemons and do NOT call `lookup` — just use the stored
    data and let `screener coverage` settle it. Only when it is in no list
    and lacks bars does `deploy/ticker_fetch.sh` do the stop ->
    `datafeeder lookup SYM` + `watch add` / `newsfeeder watch add` +
    `lookup SYM` -> start batch (writer lock: one stop/start per run).
    Candidate place: `InfraSetup/deploy/ticker_fetch.sh` (the
    `grep -qxF "$sym" "$STATE"` short-circuit exists; extend it with the
    REST list/symbols check before queueing the fetch).
    Applied 2026-12-21 (team run): config set x4 done /
    list-first check implemented in deploy/ticker_fetch.sh

### 2026-12-21 owner approval: Operator-only workflow (R1-R4)

The owner stated his workflow 2026-12-21 and approved the proposal
same day ("proceed. Do it now."):

76. **Operator is the only interface (R1-R4).** Verified no change
    needed for R1 (owner sees only the `finn` CLI + read-only MCP
    server), R2 (MCP `datafeeder_quote`, `datafeeder_bars[_batch]`;
    ETFs work, feeders carry no instrument type, GAP-19) and R4
    (`finn submit` + `finn submissions poll` / MCP `submission_get`).
    The R3 gap is closed by this decision: (a) Screener `GET
    /v1/ideas` gains an optional `status` query filter (`all`
    default, plus `graded` / `ungraded`) and embeds each idea's
    newest grade in the summary (additive within /v1, scope `read`);
    (b) MCP tool `screener_ideas` passes `status` through and
    includes `grade` in each summary; (c) Registrar-Hub `GET
    /v1/theses` implements the optional `status`, `ticker`, `since`
    filters that MCP `theses_list` already sends (today they answer
    422 unknown_parameter), status values from the thesis lifecycle
    (published/entered/terminal kinds; discarded and rejected listed
    publicly per decision 130). Proposal:
    `docs/proposal_2026-12-21_operator_only_interface.md`.

### 2026-12-21 owner requirement: day trading (recorded verbatim intent)

77. **"I want to include day trading."** Recorded 2026-12-21 as the
    owner's stated direction. NOT yet a blueprint change: `design.md`
    is frozen (rule A1) and currently says the opposite — line 26
    "No intraday trading. The cadence is end-of-day plus intraday
    drop alerts for the Server's priority list", and line 890 lists
    "intraday trading" among the out-of-scope items. Adopting day
    trading therefore needs a blueprint-revision session the owner
    opens. Open questions to answer there (current state in
    parentheses): (a) scope — intraday signals only (drop alerts
    already exist) or full same-session strategies with entries and
    exits? (b) data — DataFeeder stores only `1d` bars today
    (`TIMEFRAMES = ("1d",)`; quotes are last-price only), so intraday
    bars need a new timeframe and a provider path (EODHD intraday?),
    a new interface; (c) Screener — `horizon_class` is
    `SWING|LONG_TERM` only (schema CHECK), a same-session horizon
    changes schema, the profile and grading (GAP-5); (d) grading —
    same-session close grade vs intraday exit; (e) orders — unchanged:
    the system never places orders, the owner trades by hand; (f)
    cost/quota — intraday pulls multiply EODHD API calls. D12 (futures
    data-only) is unaffected unless the owner says otherwise.

### 2026-12-21 merge: the proposal docs are folded into this file

Owner 2026-12-21: "DECISIONS.md and PROPOSALS.md can be merged, and we
can deal with the design later." The three proposal documents are
recorded here as decisions; applying them to `design.md` (frozen, rule
A1) is deferred to a later blueprint-revision session. The proposal
files are removed/marked accordingly.

78. **Component self-check behind one status command** (merged from
    `docs/proposal_2026-12-21_finn_status_component_selfcheck.md`).
    Every component gets a read-only `doctor` with the Screener's
    exit-code convention (0 ok, 1 check failed, 2 usage, 3 own
    database unreachable); DataFeeder, NewsFeeder, EventHub and Desk
    lack one today (verified 2026-12-21). `finndaemon status` shows
    each installed service's process row plus its doctor result
    (already done for Screener/Registrar; extend to all), with an
    opt-in `--deep` that runs doctors even when the process is down;
    `finn status` does the same for Workstation components locally
    and shows Server health read-only over REST (optional per-service
    `GET /v1/doctor` for Server self-checks on the Workstation).
    Doctor reports only — never writes, never prints secrets
    (presence + mode only). Interface names fixed at build time under
    R13. Design application deferred.

79. **Provider ticker ratings as raw data, shown in the Operator**
    (merged from `docs/proposal_2026-12-20_operator_ticker_ratings.md`).
    Collect the provider's analyst ratings (strong buy ... strong
    sell) per ticker and period as raw stored data and display them in
    the Operator (W13). New route + new MCP tool; exact names to be
    fixed in the blueprint revision (R13). Ratings are vendor input,
    never facts (same tagging as news). Design application deferred.

80. **Operator list-group writes (`finn list add|rm LIST SYMBOL`)**
    (2026-12-22, owner: "Operator should have access for add and
    remove tickers to and from my watchlist"; "by watchlist I refer
    to reuse the existing lists functionality"; "a group named
    `watchlist` and a group named `favorites`"). The feeders stay
    GET-only over REST, so the write runs the DataFeeder's own CLI
    (`lists add|remove NAME SYMBOL...`, a plain settings write — no
    writer lock, no daemon stop) named in the Workstation's
    `config.json` `local_clis` block (Mode C only; Mode R refuses).
    Any feeder-valid list name is accepted (`^[a-z][a-z0-9_-]{0,31}$`)
    including the owner's `watchlist` and `favorites` groups; the
    reserved `default` (legacy flat watchlist) is refused. Same
    WR8/WR12 order as the other writes: disclosure -> approval row ->
    consent row -> subprocess, fail closed; W7 `list_changes` table.
    Reads: the REST list route already served any valid name, but the
    MCP `path:list` kind was public-only — fixed in Analysts
    `6f57735` (`datafeeder_list_members`/`newsfeeder_list_members`
    now take any feeder-valid list name; `publist` query params stay
    public-only). Analysts `3f1b71c` + `6f57735`; live-verified
    2026-12-22 (add/rm QQQ in `watchlist` via REST before/after,
    consent gate, role gate, `default` refused). Design application
    deferred.

81. **"watchlist"/"favorites" mean the ticker list groups, never an
    idea** (2026-12-22, owner: "When the user says 'watchlist' he/her
    refers to tickers list in sw infrastructure. Not to send ideas.").
    Prompt rule in the operator skill and workspace CLAUDE.md, plus a
    code guard: `finn submit` refuses a `--said` quote naming
    `watchlist`/`favorites` and points at `finn list add|rm` (the
    guard is on submit only — a ticker request is coverage, not an
    idea). Analysts `2de17ff`; tests cover both sides. Design
    application deferred.

82. **Operator runs the write commands itself; OpenCode permissions fixed
    (2026-12-22, owner: "My objective #2 is not working" — the Operator
    answered "they run in your terminal, not from me").** Root causes:
    OpenCode resolves permissions last-match-wins and the live
    `opencode.json` had `deny finn *` AFTER the write `ask` rules, so every
    `finn` CLI command resolved to deny; and the v1.4 prompt text still said
    "never run a shell, give him the command". Fixed: writes (`finn submit`,
    `finn ticker request`, `finn list add|rm`, `registrar decision record`,
    `registrar order report`) are `ask` after the catch-all, injection denies
    last; AGENTS.md + skill say the Operator runs them here and the host's
    approval of the exact command is the enforcement (WR12). Template
    committed at `Analysts/deploy/operator_workspace_opencode/`, resolution
    table pinned by tests (Analysts `dd9a0ea`); live workspace fixed in
    place. Server side of objective 2 still needs Desk admission (D60 hosts,
    D62 profile, D64 gate numbers, dry run, submissions_enabled) — open
    owner-session items, unchanged by this decision.

(The Operator-only workflow R1-R4 is decision 76; day trading is
decision 77.)

### 2026-12-22 owner decisions: thesis evidence and coverage (pending_to_fix review)

83. **Thesis evidence and coverage fixes** (2026-12-22, owner, by
    interview over `docs/fix_plan_pending_2026-12-22.md`).
    (a) The Desk prompt evidence gets a compact table of the snapshot's
    daily bars (oldest first, all bars frozen this run, default 60) and
    each news item's `published_at`. The role files stop claiming tools.
    This changes behaviour behind an unchanged interface: no route, CLI,
    bundle or schema changes. Wiring the Toolkit into hosts (IF-S21)
    stays a known build gap.
    (b) `host.analyst.time_limit_seconds` and
    `host.counsel.time_limit_seconds` = 600 (was 300; settles
    pending_to_fix B6).
    (c) The NewsFeeder watch list = the DataFeeder `universe` list (57
    symbols) plus the existing 5. One EODHD `newsfeeder lookup` per
    universe symbol as a one-time backfill.
    (d) EODHD earnings calendar: a one-time
    `datafeeder earnings collect --list universe --days-back 7
    --days-ahead 120`, plus a new weekly job
    `InfraSetup/deploy/earnings_collect.sh` (new script, interface
    approved here) with the cron line `# finndaemon:earnings-collect`.
    Adding it to the installer's default schedules is NOT approved yet.
    (e) B4/B5: docs only. No `restart` verb for `finndaemon-server`, and
    no install of `deskhosts.sh` into `share/libexec`.

84. **Earnings calendar provider switched to Nasdaq
    (--provider nasdaq)** (2026-12-22, owner, amending D83d after EODHD
    /api/calendar/earnings returned HTTP 403 on the account's
    EOD-prices subscription tier). Allow domain api.nasdaq.com in
    DataFeeder (`datafeeder domains allow api.nasdaq.com`; eodhd
    remains the sole enabled bars/quotes provider — nasdaq is NOT
    enabled as a bars provider). Both the one-time WP2 earnings
    collection and `InfraSetup/deploy/earnings_collect.sh` pass
    `--provider nasdaq` (`earnings collect --list universe
    --provider nasdaq --days-back 7 --days-ahead 120 --json`).

## 2026-12-26 owner decision: Desk dual-horizon evaluation

85. **Desk evaluates every idea for both short-term and mid-term
    horizons (2026-12-26).** Ideas evaluated by the Desk must be graded
    for BOTH horizons: the short-term DAY/SHORT class (1-3 trading
    sessions) and the mid-term SWING class (5/10/15 sessions). The Desk
    prompt, the deterministic Validator, and the frozen daily-bar
    evidence must emit two horizon grades per idea, and Registrar-Hub
    stores `idea_grade` rows for both horizons per idea. The actual
    Desk-repo code change is a follow-up in the Desk repo (out of scope
    for Blueprints). Cross-refs the DAY/SHORT 1-3-session horizon class
    (owner decision 2026-12-26) and the SWING 5/10/15 class (design.md;
    grading D26).

## 2026-12-26 owner decision: provider ticker ratings (W-01, W-02, W-21)

86. **Ratings scale and mapping (2026-12-26).** Scale: strong buy, buy,
    neutral, hold, sell, strong sell. The provider's "regular" rating
    maps to hold/neutral. Ratings are vendor input, never facts (same
    tagging as news). Cross-refs D79.

87. **Ratings provider, windows, retention, exposure, ETFs (2026-12-26).**
    Provider is pluggable: schema and enum fixed now, live binding later.
    Windows: current plus 30, 90 and 365 sessions. Retention: append-only,
    keep all raw rows. Exposure: Proxy Remote AND Mode L. ETFs included.
    Answers D79 / A10 open questions (provider endpoint, retention,
    windows, exposure, ETFs). Design applied in
    docs/ratings_design_2026-12-26.md; code deferred (R13).

## 2026-12-26 owner decision: ETF plans in scope this round (H3)

88. **ETF plans/horizons in scope now (2026-12-26).** ETF plans and
    horizons are included THIS round (H3), not deferred to v2.2;
    this supersedes the earlier "defer to step 8" deferral (6b(ii),
    D49) for planning. ETF plan keys and horizon numbers are
    sourced from the owner backups found 2026-12-26 (InfraSetup
    branch origin/wsl-backup-find-status profiles/owner/*.json;
    finnbackups.12252026/postgres-all/*.sql;
    FinnancialDaemon-backup-2026-12-16 home-install
    .../var/finn/portfolios/main.json; finnbackup.2026-12-18
    homes-config .trading .../portfolios.toml); spec applied in
    docs/etf_plans_2026-12-26.md. Ratings cover ETFs (D87) with
    Proxy Remote exposure (owner decision D-2026-12-26-4);
    dual-horizon DAY/SHORT + SWING grading per D85. Code
    follow-ups stay in the Desk/Screener/Registrar repos.
