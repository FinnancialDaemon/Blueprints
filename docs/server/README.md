# Server component designs (S5, S6, S10, S11, S12, S13): index, order, gaps

> **v2.1 amendment (2026-12-07, `design.md` v2.1).** Adds **S14 Predictor** (port 8708; spec `docs/server/predictor.md`), the rename to `finndaemon`, and the single-prefix layout. Rule R13: no interface change without the owner's approval.


**Status:** v0.2, 2026-12-04 (amended for blueprint v2.0, Annex A; v0.1 was 2026-12-02). Detailed designs of the Server components that are not built yet. They add detail to `design.md` v2.0 (frozen, not edited) and to `docs/proxy.md` v0.3; where they differ, the blueprint wins and the difference is listed under "Gaps". Nothing here is applied to the blueprint.

| File | Component | What it fixes |
| :--- | :--- | :--- |
| `screener.md` | S5 Screener, port 8705 | process model, settings, hashed profile schema, full DDL, REST routes with shapes and errors, the `run` / `grade` / `drop` algorithms in pseudocode, outbox, exact event payloads, CLI, failure and idempotency tables, tests first. Ticker requests marked **PENDING A6** |
| `proxy.md` | S6 Proxy | product (recommended: small Python `finnproxy`), `proxy.toml`, allow-list implementation and matching algorithm, `list` query rule, TLS, token pass-through, SSE, rate limits, error shapes, process model, Mac / Ubuntu / WSL without containers, tests first. Coverage exposure **PENDING B6** (required config key) |
| `server-operator.md` | S11 Server Operator | modes (Operate, Setup), command tiers and the sudo whitelist, approval flow, budget cap, credential custody, provider-agnostic host interface (`sysop-exec`), hash-chained action log, "never" list, prompt and skill outline, tests |
| `desk.md` | **S12 Desk, port 8706 (new in v2.0)** | two-process model, the `desk` database and roles, intake routes and quota, the run pipeline, budget gate, admission check and dry run, closed `AnalystDraft` and verdict schemas, Validator rule table V1 to V12, the filing outbox, credential custody, tests first |
| `registrar-hub.md` | **S13 Registrar-Hub, port 8707 (new in v2.0)** | the `plane=hub` flag, roles, append-only tables, ingest with the late-filing guard, shadow tracking in pseudocode, statistics and the week-clustered go-live gate, read API, outbox, tests first |
| `runbook-outline.md` | S10 Runbook | structure and content rules of `InfraSetup/docs/HUB_RUNBOOK.md`: per-component sections (Desk and Registrar-Hub added in v2.0), start/stop, backup/restore, seven tokens, `finn user` onboarding, Remote mode, 30 incident cases |

## v2.0 status of the gap list

The numbers below are the `GAP-n` of the table after this section, written against v1.4. `design.md` v2.0 Annex B is the authority on which are closed; this table does not restate each row.

| Status in v2.0 | Gaps |
| :--- | :--- |
| Closed in `design.md` | 1 to 10, 12 to 25, 27, 30, 32 to 35, 37, 38, 41, 43, 44, 46, 47 (section references in Annex B) |
| Open, for the build | 11 (earnings filter and radar snapshot keys), 26 (`doctor` and kinds), 28 (EventHub lockout, mitigated by P11), 29 (stream caps), 36 (sudo whitelist, needs a Linux host), 39 (`eventhub prune`), 40 (`findaemon` changes), 42 (rotation grace; now **seven** tokens), 45 (watch-filtered seeded kinds) |
| Closed by this amendment | 31 (proxy error codes: recorded in `docs/proxy.md` v0.3 section 6 rule 7) |
| New open items | `desk.md` section 12 (O1 to O5), `registrar-hub.md` section 11 (O1 to O5), `docs/proxy.md` section 10 (O1 to O4) |

## Dependency order (follows `design.md` section 12)

```
owner actions (no code): lists universe/priority/benchmarks in DataFeeder; EventHub kinds + publish token `screener`;
                         screener profile and settings when the Screener exists
   1. Screener S5   needs: DataFeeder (exists), EventHub (exists; kinds registered), NewsFeeder (optional)
        build inside it: profile+settings -> snapshot functions -> run(eod+screen) -> outbox+kinds -> REST+tokens -> grade -> drop -> units
        (A6 pieces last, only after the blueprint revision)
   2. findaemon + units for `screener` (4.13 item 4)           needs 1
   3. Runbook S10 (sections for existing components first)     needs only existing repos; Screener/Proxy sections need 1 and 5
   4. Server Operator S11                                      needs 3 (the runbook it reads) and 2 (`findaemon` it drives)
   5. Desk S12 (step 5 of design 12; after the Screener) and Registrar-Hub S13 (step 6): see `desk.md` and `registrar-hub.md`;
      the Desk needs the Hub's filing path (IF-S24), so build the ingest side of the Hub first
   6. Proxy S6 + `finn user` onboarding script                 needs 1 (final Screener route set and idea_id format), B6 and A6 answers,
                                                               D2 resolved before a second user is served
```
S11 and the Proxy depend on nothing in the data path and nothing depends on them (R7). The Screener is the only new component on a critical path (DataFeeder).

## Owner decisions that gate these designs

| Decision | Effect on these documents | Recommended default (used as the design, marked PENDING) |
| :--- | :--- | :--- |
| **A6** ticker requests (approval policy, anonymity, four limits, backfill batching) | `screener.md` sections 5, 6, 7.5, 8, 9 carry the `ticker_requests` table, two routes, `coverage` job, `ticker_status`; `proxy.md` needs one more allowed `POST` (body at most 256 bytes) | manual approval; count-only, date-only anonymity; limits are the owner's numbers (no default); batch backfill nightly |
| **B6** coverage exposure | `proxy.md` section 5.4: required key `coverage.mode` = `all` / `curated` / `derived` | `curated` now (option 2: three public lists), `derived` later (option 3 `GET /screener/v1/coverage`) |
| **D2** data licence for serving other users | blocks onboarding a second user (`runbook-outline.md` section 7 step 1); if the answer is "no", the Screener and Proxy serve derived data only, which means `proxy.md` mode `derived` plus removing DataFeeder bar routes for users | no second user and no Remote exposure of raw bars until D2 is answered; Mode L is unaffected |
| **D12** futures in theses and portfolios | none on the Server: futures stay read-only data, never in `universe`, never screened (4.6 S2); the Screener's symbol regex and the request route refuse futures symbols | data only |
| New, from this work | **PENDING-DEP**: Proxy dependency `h11` (RULES G1); **PENDING-CERT**: certificate source for Remote mode; budget metering policy for S11 (`unmetered_ok`) | `h11`; private CA; refuse unmetered hosts |

## Verified against the real repos (read-only, 2026-12-02)

| Claim used in the designs | Evidence |
| :--- | :--- |
| Ports 8701 NewsFeeder, 8703 DataFeeder, 8704 EventHub; +100 for instance `live` | `NewsFeeder/src/newsfeeder/cli.py:792`, `DataFeeder/docs/datafeeder_api.md:17`, `EventHub/src/eventhub/cli.py:234` |
| DataFeeder routes (health, symbols, bars, bars/{symbol}, quotes/{symbol}, adjustments, lists, lists/{name}, levels, futures, lookup, earnings, earnings/calendar) | `DataFeeder/src/datafeeder/api.py:154-166` |
| NewsFeeder routes (health, news, news/search, news/{id}, tickers/{symbol}/news, sources, lists, lists/{name}, counts, lookup) | `NewsFeeder/src/newsfeeder/api.py:146-155` |
| EventHub routes (`POST /events`, `GET /events`, `GET /events/stream`, `GET`/`POST /cursor`, `GET /kinds`, `GET /watch`, health) | `EventHub/src/eventhub/api.py:139-146` |
| Bars: unknown symbol is 200 with `[]` (not 404); `asof` filters `ingest_time`; `limit` returns the last N | `DataFeeder/docs/datafeeder_api.md:120-130, 58` |
| Quotes: `ts` is the provider's text, no zone; 404 when none stored | `DataFeeder/docs/datafeeder_api.md:170-171` |
| Earnings: 404 when none stored; calendar `truncated`, `confirmed`, 93-day cap | `DataFeeder/docs/datafeeder_api.md:244, 271` |
| Rate limits: 120/min per token (feeders, EventHub), 600/min publish | `DataFeeder/src/datafeeder/api.py:43`, `EventHub/src/eventhub/api.py:40-41` |
| Failed-token window: feeders per (address, token prefix); EventHub per address only | `DataFeeder/src/datafeeder/api.py:313-318`, `EventHub/src/eventhub/api.py:266-270, 310` |
| Event rules: payload strings (512), ints, bools, no floats, 16 keys, registered keys only, `event_time` with zone required, unique on (source, kind, ref, subject), `text` key reserved | `EventHub/src/eventhub/store.py:21-31, 52, 313-367` |
| Kind registration and publish tokens bound to a source; CLI shapes | `EventHub/src/eventhub/cli.py:240-293`, `EventHub/src/eventhub/auth.py:29-37, 198-222` |
| Token rotation restarts the expiry, grace at most 1 day (all three auth stores) | `EventHub/src/eventhub/auth.py:299-318, 32`, `DataFeeder/src/datafeeder/auth.py:26, 291`, `NewsFeeder/src/newsfeeder/auth.py:27, 290` |
| NewsFeeder routes need scope `read:untrusted`; `read` holds no route | `NewsFeeder/src/newsfeeder/api.py:38`, `NewsFeeder/src/newsfeeder/auth.py:7, 24` |
| Event sink: outbox cap 10,000, batches of 100, bisect on 4xx, only FINAL bars announced | `DataFeeder/src/datafeeder/sink.py:15-24, 46-47` |
| `eventhub prune` is documented but not built | `EventHub/docs/eventhub.md:265, 296, 307` |
| EventHub SSE: 32 streams, heartbeat 15 s, `Connection: close`, `X-Accel-Buffering: no` | `EventHub/src/eventhub/api.py:43, 45, 399, 407-435, 511-514` |
| `findaemon` knows services `events data news waker`, ports, units `findaemon-eventhub/-datafeeder/-newsfeeder/-waker`; target wants the same four | `InfraSetup/bin/findaemon:101, 126-128`, `InfraSetup/deploy/systemd/findaemon.target:4` |
| Units: hardened template, journald, `UMask=0077`, timers with owner-supplied calendar | `InfraSetup/deploy/systemd/findaemon-datafeeder.service`, `findaemon-scan.timer` |
| Backup/restore behaviour, no secrets in a backup, restore never deletes | `InfraSetup/docs/deploy_ubuntu.md:145-211`, `InfraSetup/deploy/restore.sh:2-11` |
| Existing OpenCode operator prompt and permission matrix | `InfraSetup/agents/operator.md`, `InfraSetup/deploy/opencode/README.md` |
| Profile hash function already used by the Analysts radar | `Analysts/src/analysts/radar.py:190-191` |
| `docs/multiuser.md` and a `finn user` command do **not** exist | `find` over `/Users/<user>/FinnancialDaemon` and `grep` of the blueprint, repos and RULES |

## Gaps found in the blueprint (do not fix `design.md`; list for the owner)

Severity: **H** blocks a correct build, **M** needs an owner choice, **L** wording or cleanup. "Ref" is the section of `design.md` (or the repo file) where the problem sits. The numbers are the `[GAP-n]` tags used in the four documents.

### Screener (design 4.6 S5, 4.8, 4.9)

| # | Sev | Ref | Gap and recommended resolution |
| :--- | :--- | :--- | :--- |
| 1 | H | 4.6 S5 CLI line vs 4.8 and IF-S9 | `screener ... run\|start\|stop\|status` (daemon verbs mirroring the feeders, where `run` is the foreground daemon) collides with `screener run` as the end-of-day job. Recommended: daemon verbs `serve\|start\|stop\|status`, jobs `run\|grade\|drop` |
| 2 | M | 4.6 S5 tables | The listed tables lack what the design needs: `settings`, `settings_history`, `profile_activations`, `eod_marks`, `outbox`, `tokens`, `token_audit`, columns `ideas.seq`, `grades.seq`, `grades.run_id`, `runs.bars_as_of`, `runs.skipped`, `drops.run_id`. All additive; confirm |
| 3 | M | 4.6 S5 `profiles` | `profiles` is "Append-only" and has an `active` column; changing `active` is an update. Recommended: append-only `profile_activations`, `active` derived (the radar already does this, `radar_adopted`) |
| 4 | M | 4.6 S5 `runs` | "One atomic run per (kind, profile version, as_of)" conflicts with `drop` runs repeating every N minutes and with retries of an incomplete run. Recommended: uniqueness only for **complete** `screen` and `grade` runs (partial unique index) |
| 5 | M | 4.6 S5 `grades` | Unit of `horizon_days` unspecified: 5, 10, 15 are sessions ("up to 15 sessions"), 30 to 365 look like calendar days. Recommended: SWING in sessions, LONG_TERM in calendar days; owner to confirm |
| 6 | H | 4.6 S5 "End-of-day rule" | "The benchmark's daily bar for D exists" is not proof the day is final: DataFeeder stores provisional bars mid-session and announces only final ones (`DataFeeder/src/datafeeder/sink.py:18`), and no REST field says final. Recommended: profile `eod.not_before_ny` (owner's time) and, if a REST finality flag is ever added, use it |
| 7 | L | 4.6 S5 snapshot | Key names `ema20`, `ema50`, `atr_pct_15` fix the parameters, which contradicts "politics are the owner's". Recommended: v1 accepts only 20/50/15; changing needs new keys (additive) |
| 8 | M | 4.6 S5, 4.6 S2 | No REST trading calendar: "15 sessions", holiday handling and "inside the market clock" have no source, because DataFeeder's `market` settings and holidays are CLI-only. Recommended: sessions = benchmark bar dates; forward counts use weekdays minus an owner list `snapshot.holidays` in the profile |
| 9 | L | 4.4 R2, RULES E2 | "One writer per database (advisory lock)" does not fit separate job processes plus a daemon writing at once. Recommended: per-job-kind advisory locks |
| 10 | M | 4.6 S5 | Direction is unspecified; grading and drops assume long. Recommended: `direction: long` only in v1, stated |
| 11 | M | 4.13 item 2 | The Analysts earnings filter uses a market-cap floor and the radar uses relative strength; neither has a snapshot key, so they cannot be extracted as specified. Additive keys needed |
| 12 | L | 4.7 | The Screener's token prefix is not named. Proposed `sc_` |
| 13 | L | 4.9 `price_drop`, `idea_published` | `level` has no type or sign; `profile` has no format. Proposed `level` = positive integer bp, `profile` = `name@version` |
| 14 | M | plan A4 vs 4.7 | Anonymous ticker requests: the token audit table records token id, endpoint template, status and time for the POST, so a new pending symbol can be correlated with a token. Recommended: do not audit the token id for that route, store a date not a timestamp, or accept it explicitly in the A6 answer |
| 15 | M | 4.6 S5 "Every response carries as_of, quality, status" | `status` and `quality` are not defined for the Screener, and the closed snapshot set has no quality key although RULES D6 requires it. Proposed definitions and an additive `quality` snapshot key |
| 16 | L | plan A4 | The POST can answer "not on the provider's coverage" only if the Screener can know it; it cannot (lookups are a DataFeeder CLI action). That reason arises only on owner rejection |
| 17 | M | 4.6 S5 "End-of-day rule", 4.8 | Several missed days (Mac asleep) or one day that never completes can block later days if processed in order. Recommended: screen the latest benchmark date, mark earlier ones `missed`, owner screens them with `--as-of` |
| 18 | H | 4.6 S5 "Point-in-time" | "Reads bars with `asof` set to the close of D": DataFeeder's `asof` filters on `ingest_time` (when first stored), and the bar for D is stored after the close, so this would hide D itself (`DataFeeder/docs/datafeeder_api.md:123-128`). Recommended: `asof` = the run's start instant, stored as `bars_as_of`, with `end=D` |
| 19 | M | 4.6 S2/S5 | Nothing says which `universe` members are STOCK and which ETF. Recommended: per-pipeline list names in the profile (`universe_list`), ETF list a subset of `universe` |
| 20 | L | 4.6 S5 snapshot | `close` vs `adjusted_close`: DataFeeder does no adjustment (`datafeeder_api.md:374`) so both are the provider's adjusted close |
| 21 | M | 4.6 S5 snapshot, IF-S7 | `news_count_3d`: NewsFeeder has no per-ticker count route (`/v1/counts` is a vendor mention count, `NewsFeeder/src/newsfeeder/api.py:429-461`); page limit 200. Proposed: count stored items via `/v1/news?ticker=`, capped at 400, only for candidates |
| 22 | H | 4.6 S3, 4.7 | Blueprint says NewsFeeder tokens have scope `read`; the code accepts only `read:untrusted` and `read` holds no route (`NewsFeeder/src/newsfeeder/auth.py:7,24`). Onboarding and the Screener's own token must use `read:untrusted` |
| 23 | M | R8 | Quote `ts` is the provider's text, no zone (Cboe local time). The drop day and staleness check need a rule. Proposed: naive time read as America/New_York, unparseable skipped |
| 24 | M | R3, R7, IF-S8 | The blueprint specifies an outbox for the feeders only; if EventHub is down the Screener's facts would be lost or stored unannounced. Proposed Screener outbox, same rules |
| 25 | L | 4.9 `url` | `url` is "its Screener API path" but a Workstation's base differs per mode (`/screener` prefix in Mode R). Proposed: path below the service base |
| 26 | L | 4.5 | The Screener holds no EventHub read token, so `doctor` cannot verify the kinds are registered |
| 27 | L | 4.6 S5 `ideas` unique key | Uniqueness includes `profile_hash`, so a new profile version can screen the same day again; that is tuning. Recommended safeguard `--allow-reprofile` |
| 46 | M | 4.5 IF-S6, IF-S7 | R4 says the listed calls are the complete list. IF-S6 omits `GET /v1/earnings/calendar` (the only efficient market-wide earnings read, 93-day window) and IF-S7 lists `/v1/news`, `/v1/counts` only. The design uses the calendar; the list needs it |

### Proxy (design 4.6 S6, P1-P10, docs/proxy.md)

| # | Sev | Ref | Gap and recommended resolution |
| :--- | :--- | :--- | :--- |
| 28 | H | 4.7, IF-S12, EventHub `api.py:266-270` | All Proxy traffic reaches the services from `127.0.0.1`. EventHub's failed-token lockout is per address only (feeders key on address plus token prefix), and a request with no token counts as a failure, so one source can lock out every user and the Server's consumers. Recommended: EventHub keys on (address, token prefix) (an existing-component change, owner approval) and the Proxy stops forwarding a source after 5 upstream 401s a minute |
| 29 | M | 4.6 S4, 5.4 | EventHub allows 32 streams in total; each user's Waker and Local Alerts each need one: about 14 users. Dead-client slots are freed only at the next write. Proxy caps and write timeouts proposed |
| 30 | H | 4.7, IF-W2, IF-W8 | "Cursor identity is the token name" and "one token per user per service": the Waker and Local Alerts both read the Server stream with the user's one `eh_` token, so they share one cursor and one can acknowledge events the other has not processed. Needs an owner decision (two tokens per user, or one consumer, or per-consumer cursor names) |
| 31 | L | docs/proxy.md section 6 | Proxy-originated errors need codes for malformed requests, rate limiting, stream caps and internal faults (`bad_request`, `rate_limited`, `too_many_streams`, `internal_error`); the table lists four |
| 45 | L | 4.9, `EventHub/src/eventhub/store.py:36-43` | The seeded kinds `bar`, `news_item`, `filing`, `split` are watch-filtered by default; 4.9 says kinds are "all unfiltered". The feeders' kinds are "as registered", so this is a documentation mismatch to settle when kinds are registered |

### Server Operator and runbook (design 4.6 S8, S9, S10, S11, 4.13)

| # | Sev | Ref | Gap and recommended resolution |
| :--- | :--- | :--- | :--- |
| 32 | L | task text vs 4.6 S11 | The blueprint has two modes, Operate and Setup. There is no Monitor mode; scheduled runs are reserved (13) |
| 33 | L | 4.6 S11 Operate vs `InfraSetup/agents/operator.md` | The existing prompt allows `tokens list\|audit`; the blueprint's Operate forbids reading token stores. Resolved by reading the token-check journal |
| 34 | L | 4.6 S11 Operate vs `agents/operator.md` | Blueprint lets Operate run `start/stop/restart` without approval; the existing matrix asks. This design asks for stop and restart |
| 35 | M | R6 vs 4.6 S11 Setup | R6: "S11 may not create" tokens; Setup row: "install, configure ... any privileged command". Read literally these conflict for token creation. Recommended: S11 prints the command, the owner runs it |
| 36 | M | IF-S13 | The sudo whitelist for `findaemon` must also cover its internal `sudo -n -u findaemon` reads (`InfraSetup/bin/findaemon:171`) or `check` degrades; the exact list is not derived and nothing ran on Linux |
| 37 | M | 4.6 S11 Budget | "Maximum cost or token budget per session" needs a meter; agent hosts differ and none was checked for usage reporting. Recommended: refuse hosts that cannot report usage unless the owner opts in |
| 38 | M | 4.6 S11, `InfraSetup/agents/operator.md`, `docs/role_separation.md` | Both predate the Hub/Workstation split: they describe an Operator that presents Analyst theses and runs `analysts waker`, and agent identities (`findaemon-operator`, `-analyst`, `-counsel`) of a single-box design. The name "Operator" now means the Workstation W1 and the Server S11 and the old prompt. A narrowed `server-operator.md` prompt and a distinct OS user (proposed `findaemon-sysop`) are needed |
| 39 | M | 4.8 "Event retention", 4.13 | `eventhub prune` is documented and **not built** (`EventHub/docs/eventhub.md:296, 307`), but 4.8 schedules it and 4.13 lists it as unverified only |
| 40 | M | 4.6 S8, `InfraSetup/bin/findaemon`, `findaemon.target` | `findaemon` and the target manage `waker` (a Workstation component) and not Screener or Proxy; its modes are named `workstation`/`server`, not Local/Remote; `findaemon-scan.timer` runs the Analysts scan on the same Server infrastructure. Needs the 4.13 item 4 change and a Hub-only cut |
| 41 | M | 4.6 S9 | S9 lists only the Server databases; `InfraSetup/deploy/backup.sh` also dumps the Registrar first, a Workstation component whose data must never be on the Hub (principle 1, section 7) |
| 42 | M | 4.7 | Rotation grace is at most one day in all three stores, so each remote user must install a rotated token within a day, at least every 90 days, four tokens each |
| 43 | M | 4.13 item 9, 9 | No `docs/multiuser.md` and no `finn user` command exist; the blueprint names only "the onboarding script". Proposed shape in `runbook-outline.md` section 7 |
| 44 | L | 4.6 S5 "feeders' shape `{code, reason}`" | The real error body is `{code, reason, rule, as_of, provider, quality}` (`DataFeeder/docs/datafeeder_api.md:314-320`); `{code, reason}` is a subset |
| 47 | L | 4.6 S2, section 10 | The blueprint names Cboe as the 15-minute-delay provider; the feeder docs list `eodhd` and `tiingo` as `official` and the repo notes say EODHD is now primary. Provider and delay are the owner's setting; the text is stale |

## What was not verified

Nothing was run: no daemon started, no network call, no Linux host. All repo facts above are from reading code and docs. Not verified: that existing Workstation clients accept an `https` base URL with a path prefix (design 4.13); that `findaemon-*` units work on a real Ubuntu or WSL host; host adapters' usage reporting for the budget; the PostgreSQL restore procedure; `chattr +a` for the action log; WSL2 reachability of the Proxy's private address.
