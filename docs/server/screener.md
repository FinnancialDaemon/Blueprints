# Screener (S5), component design

**Authority:** `design.md` v2.0 section 4.6 S5, 4.4 (R1-R10), 4.5 (IF-S3, S6-S9), 4.8, 4.9, section 10 (WF2, drop). This document adds detail and changes nothing there. Where the blueprint is silent, ambiguous or contradicted by a real repo, the item is listed in `README.md` ("Gaps") and marked **[GAP-n]** here.
**Status:** design v0.1, 2026-12-02. Nothing is built. No repo exists yet.
**Marks:** **PENDING A6** (ticker requests, `docs/plan_ticker_requests_and_coverage.md` Part A), **PENDING D2** (data licence), **[GAP-n]** (see README). Every PENDING item states the recommended default; nothing marked PENDING may be built before the owner answers.
**Evidence convention:** `repo/path:line` are read-only checks made on 2026-12-02 against the repos under `/Users/<user>/FinnancialDaemon/`.

**v2.0 amendment (Annex A, 2026-12-04).** Read these points with the sections below; where they differ, `design.md` v2.0 wins.
1. **Consumers.** The Desk (S12) reads `GET /v1/ideas` and `/v1/ideas/{id}` with a `read` token (IF-S23) and processes each idea at most once per profile hash; Registrar-Hub reads `/v1/grades` and `/v1/runs` for the benchmark list and calendar anchor (IF-S28). Neither is a Workstation, and neither crosses the Proxy.
2. **Ideas are not theses.** The Screener grades **its own** ideas (D9); barrier-based grading of a concrete plan and every thesis is the Hub's job. The Screener never writes a thesis, a plan or a verdict, and calls no model.
3. **Ticker requests (IF-B7) are adopted, not PENDING A6.** `POST /v1/ticker-requests` (scope `request`, at most 256 bytes) and `GET /v1/ticker-requests?symbols=` are in the blueprint; the Proxy lets exactly these through (`docs/proxy.md` SC8 and SC9). The token id is never written or audited on this route.
4. **Not exposed through the Proxy:** the Screener's coverage route (B6 "derived later") is not defined yet.
5. **Extraction from Analysts** (earnings filter, sector radar; design 4.13 item 2) is still required, but the Analysts code it comes from moves to the Desk/W13 under Annex A; extract by copy first, never by import.
6. **Profiles.** Example profiles must stay inert (D39): shipped with unset thresholds or clearly labelled and not active by default.

---

## 1. Purpose and boundary

The Screener decides when the market day is complete, screens the `universe` list deterministically, stores shared ideas with a frozen quantitative snapshot, grades every idea against realized prices, detects drops on the `priority` list, and serves all of it read-only. It is the only Server component that is a consumer of two other data components (DataFeeder always, NewsFeeder in the Standard profile) and a publisher to EventHub.

| It does | It never does |
| :--- | :--- |
| read DataFeeder and NewsFeeder through REST with its own `read` tokens (IF-S6, IF-S7, R2) | open another component's database or files |
| write its own database `screener` (IF-S3) | know a user, a position, a thesis, a plan; call an LLM; place orders |
| publish `eod_closed`, `idea_published`, `idea_graded`, `price_drop` (and `ticker_status`, PENDING A6) with its own EventHub publish token, source `screener` (IF-S8) | publish free text (R10) or floats (4.6 S4 payload limits) |
| serve `/v1/...` read-only on loopback 8705 | serve any write route except, if A6 is approved, the single ticker request (IF-B4) |
| apply an owner-set, versioned, hashed profile | have any default rule, threshold, level or schedule (RULES D2) |

Design consequence of R7: the Screener is the only component on DataFeeder's critical path. DataFeeder down means `run`, `grade` and `drop` record an incomplete run and publish nothing; EventHub down means the Screener's own outbox (section 8.6) holds the facts.

## 2. Process model, layout, conventions

Verified conventions the Screener copies (DataFeeder and EventHub):

| Convention | Evidence |
| :--- | :--- |
| `--home DIR`, `--instance NAME`, `--port N`; home default chain `*_HOME`, else `$FINDAEMON_HOME/<component>`, else `~/.<component>` | `EventHub/src/eventhub/cli.py:232-234` |
| port default from env, else fixed number, else +100 for instance `live` (8704 / 8804, 8703 / 8803, 8701 / 8801) | `EventHub/src/eventhub/cli.py:234`, `DataFeeder/docs/datafeeder_api.md:17`, `NewsFeeder/src/newsfeeder/cli.py:792` |
| loopback bind only; non-loopback refused without TLS and no TLS option exists | `DataFeeder/docs/datafeeder_api.md:19` |
| stdlib `ThreadingHTTPServer`, `HubApp.handle(method, path, headers, body, client)` as a testable function | `EventHub/src/eventhub/api.py:1-4, 201-235` |
| tokens `<prefix>_<id>_<secret>`, SHA-256 of secret stored, scopes per route, max TTL 90 days, `--ttl` required (no default; decision 2026-12-08), `tokens create\|list\|revoke\|rotate\|audit`, `rotate --grace` at most 1 day, every authenticated call audited as endpoint template + status | `EventHub/src/eventhub/auth.py:29-37, 198-222`, `EventHub/src/eventhub/cli.py:278-293`, `DataFeeder/docs/datafeeder_api.md:340-341` |
| error body has `code`, `reason`, `rule`, plus `as_of` | `DataFeeder/docs/datafeeder_api.md:314-320`, `EventHub/src/eventhub/api.py:58-59` |
| unknown query parameter is 422 `unknown_parameter`; request body over 4096 bytes is 413 | `DataFeeder/docs/datafeeder_api.md:52,60-61` |
| request logging off so headers never reach a log | `EventHub/src/eventhub/api.py:488-489` |

**Names.** Component `Screener`, package `screener`, CLI `screener`, repo `Screener/` (proposed; the blueprint fixes only the component name and port). Token prefix `sc_` proposed **[GAP-12]** (the blueprint says only "the Screener's" token, 4.7).

**CLI verb collision [GAP-1].** Blueprint 4.6 S5 writes `screener ... run|start|stop|status` as the daemon verbs "mirroring" the feeders, where `run` means "run the daemon in the foreground" (`DataFeeder/src/datafeeder/cli.py:1265`, `EventHub/src/eventhub/cli.py:236`). Blueprint 4.8 and IF-S9 use `screener run` for the end-of-day job. Both cannot hold. **Recommended:** daemon verbs `serve` (foreground), `start`, `stop`, `status`; job verbs `run`, `grade`, `drop` exactly as 4.8. The systemd unit and `findaemon` call `screener serve`. This document uses that.

**Processes.**

| Process | What | Writes |
| :--- | :--- | :--- |
| `screener serve` (daemon, 8705) | REST API only. No scheduler thread. | tokens, token audit, ticker requests (PENDING A6) |
| `screener run \| grade \| drop \| coverage` | short-lived jobs started by S7 (cron / systemd timers) or by hand | ideas, grades, runs, drops, eod marks, outbox |

Jobs are separate processes (the blueprint says the Scheduler runs "job commands", IF-S9), so the daemon does not host a scheduler. Each job takes a PostgreSQL session advisory lock named for its kind (`screener:run`, `screener:grade`, `screener:drop`, `screener:coverage`) and exits `3` if another process of that kind holds it. This differs from the feeders' single-writer lock model (RULES E2 "one writer per database") because two job kinds and the daemon legitimately write at once **[GAP-9]**.

**Layout** (4.10): `$FINDAEMON_HOME/screener/instances/<name>/{run/screener.pid, logs/screener.log}`, `$FINDAEMON_HOME/screener/secrets/` (mode 700) holding `pg.dsn`, `datafeeder.token`, `newsfeeder.token` (optional), `eventhub-publish.token` (EventHub token, scope `publish`, source `screener`), all mode 600. The DSN is created by InfraSetup's `deploy/mkdsn.py` flow like the feeders'. PostgreSQL only (4.6 S1: database `screener`, role `screener`). Tests use a throwaway `screener_test` database named by `SCREENER_TEST_PG_DSN`, the same mechanism as `DATAFEEDER_TEST_PG_DSN` (`InfraSetup/deploy/verify.sh:12-14`).

**Findaemon integration** (4.13 item 4): service name `screener`, unit `findaemon-screener.service`, `After=` EventHub and DataFeeder, `PartOf=findaemon.target`, port 8705. Today `findaemon` knows only `events data news waker` (`InfraSetup/bin/findaemon:101,126-128`) and the target wants four units (`InfraSetup/deploy/systemd/findaemon.target:4`); both need the new entries. Unit template: copy `findaemon-datafeeder.service` (hardening block, `UMask=0077`, journald), `ExecStart=@CODE_DIR@/Screener/.venv/bin/screener --home @FINDAEMON_HOME@/screener serve`.

## 3. Settings (the owner's politics outside the profile)

Stored in table `settings` (+ `settings_history`), changed only by `screener config set|unset` at the local CLI, actor `user:cli`, every change a history row. **No code default** except the loopback URLs' conventional ports (mechanism, like the daemons' own port defaults), which `config show` labels "convention".

| Key | Meaning | Unset means |
| :--- | :--- | :--- |
| `datafeeder.url`, `datafeeder.token_file` | base URL (loopback, `http`), path of a mode-600 token file | jobs refuse (exit 4) |
| `newsfeeder.url`, `newsfeeder.token_file` | optional | **Basic** profile: `news_count_3d` is null and said so |
| `eventhub.url`, `eventhub.token_file` | publish target | events accumulate in the outbox, `status` warns |
| `http.timeout_s`, `http.max_calls_per_minute` | client behaviour; the cap must be below the read token's 120/min (`DataFeeder/docs/datafeeder_api.md:339`) | jobs refuse |
| `outbox.cap` | maximum queued events | jobs refuse |
| ticker-request keys (section 9) | PENDING A6 | route refuses |

Tokens used by the Screener are read from files, never stored in the database, never in argv or logs (RULES E1). A token file that is not mode 600 is refused.

## 4. The profile (screening politics)

A profile is a JSON body, `screener profile set FILE` validates it, hashes it and appends a row. Nothing is adopted by default: with no active profile `run`, `grade` and `drop` do nothing and say so (exit 4; blueprint "do nothing and say so").

**Hash.** `sha256(json.dumps(body, sort_keys=True, separators=(",", ":")))`, the same function the Analysts radar already uses (`Analysts/src/analysts/radar.py:190-191`). The hash covers the body only (including `name`, excluding `version`). Setting a body whose hash already exists is a no-op that prints the existing version. Versions are per name, 1, 2, 3, assigned in a transaction.

**Activation is a separate append-only table [GAP-3].** Blueprint 4.6 gives `profiles` an `active` column and also says "Append-only". Flipping a flag is an update. **Recommended:** `profile_activations` (append-only); the API's `active` is derived from the newest activation. This matches the radar's separate `radar_adopted` table (`Analysts/src/analysts/radar.py:RADAR_TABLES`).

**Body schema (every key required unless marked optional; unknown keys refused; numbers that are decimals are strings; the validator rejects floats).**

```
{
  "name": "swing_a",                       # ^[A-Za-z][A-Za-z0-9_.-]{0,39}$
  "note": "free text, optional, <=200",
  "eod": {
    "benchmark": "SPY",                    # must be a member of list `benchmarks`
    "completeness_pct": 95,                # int 1..100, owner's threshold (4.6 "End-of-day rule")
    "not_before_ny": "17:00",              # HH:MM America/New_York; advisory only (D70): running before it warns, never blocks
    "min_bars": 60                         # symbols with fewer bars up to D are skipped `insufficient_history`
  },
  "snapshot": {                            # parameters named by the closed snapshot keys; v1 accepts only these values [GAP-7]
    "ema_fast": 20, "ema_slow": 50, "atr_window": 15,
    "adv_window": 20, "relvol_window": 20,
    "holidays": ["2026-12-25"]             # optional: dates the owner treats as non-sessions, for session counting ahead [GAP-8]
  },
  "pipelines": {
    "swing":    { "enabled": true,  "universe_list": "universe", "horizons": [5, 10, 15], "strategies": [ STRATEGY, ... ] },   # universe_list: required (GAP-19)
    "longterm": { "enabled": false, "universe_list": "universe", "horizons": [30, 90, 180, 365], "strategies": [ ... ] }
  },
  "grade": {
    "benchmarks": { "STOCK": "SPY", "ETF": "SPY" },   # per asset class, members of list `benchmarks`
    "split_tolerance_bp": 50,
    "max_wait_sessions": 5                 # a due grade whose end bar is still missing after this many extra sessions is recorded `ungradable`
  },
  "drop": {
    "levels_bp": [300, 500, 1000],         # ints > 0, strictly ascending; "drop of at least N bp from prev_close"
    "window": {"tz": "America/New_York", "open": "09:30", "close": "16:15"},
    "max_quote_age_min": 45
  }
}
STRATEGY = {
  "name": "pullback_uptrend",              # appears as ideas.strategy; unique within the profile
  "asset_class": "STOCK",                  # STOCK | ETF; the pipeline fixes the horizon_class (swing=SWING, longterm=LONG_TERM)
  "direction": "long",                     # only "long" accepted in v1 [GAP-10]
  "filters": [ {"field": "avg_dollar_volume", "op": ">=", "value": "20000000"}, ... ],
  "rank_by": {"field": "rel_volume", "order": "desc"},
  "max_ideas": 10
}
```

*Filter vocabulary (closed, declarative, no expressions, no code).* `op` is one of `>= <= > < == !=`. `field` is one of the numeric snapshot keys (`close`, `adjusted_close`, `atr_pct_15`, `avg_dollar_volume`, `ema20`, `ema50`, `rel_volume`, `news_count_3d`), the derived numbers `close_over_ema20_bp`, `ema20_over_ema50_bp`, `close_over_sma200_bp`, `sma50_over_sma200`, `excess_20_pp`, `excess_60_pp`, `range_52w_pos`, `drawdown_60d_pct`, `drawdown_52w_pct`, `return_5d_pct`, `move_3d_atr`, `sessions_to_earnings` (null when no known report), or the boolean `earnings_within_15_sessions` (`op` `==` / `!=` with `true` / `false`). A filter on a null value is false (the symbol is not a candidate; never an error). The nine keys added on 2026-12-06 (radar-port, section 7.2) are windowed and strict: a short history gives null, so a filter on them is false. Derived fields are pure functions of snapshot values and `as_of`, so any idea can be re-derived from its stored snapshot.

*Mapping to the existing Analysts logic (4.13 item 2).* The earnings run-up filter's window and floor map to `sessions_to_earnings` filters and an `avg_dollar_volume` floor. Its market-cap floor has no snapshot key; the closed snapshot set has no market cap **[GAP-11]**, and market cap is dropped (2026-12-06, radar-port): use `avg_dollar_volume`. The sector radar's relative-strength signal is covered by `excess_20_pp` and `excess_60_pp` (return minus benchmark). Adding keys stays additive within `/v1` (blueprint "Adding a key is additive").

## 5. Tables (database `screener`, PostgreSQL 16)

Columns marked **(blueprint)** are exactly those of design 4.6. Columns and tables marked **(added)** are needed by this design and are additive; they are the list to confirm with the owner **[GAP-2]**. Types: `timestamptz` stores UTC; `date` is a market date (R8).

```sql
-- politics ---------------------------------------------------------------------------------
CREATE TABLE profiles (                                  -- append-only (trigger aborts UPDATE and DELETE)
  name        text        NOT NULL,                      -- (blueprint)
  version     integer     NOT NULL,                      -- (blueprint)
  hash        char(64)    PRIMARY KEY,                   -- (blueprint)
  body        jsonb       NOT NULL,                      -- (blueprint)
  created_at  timestamptz NOT NULL DEFAULT now(),        -- (blueprint)
  UNIQUE (name, version)
);
CREATE TABLE profile_activations (                       -- (added) append-only; "active" of the blueprint is derived from the newest row
  id          bigserial   PRIMARY KEY,
  hash        char(64)    NOT NULL REFERENCES profiles(hash),
  activated_at timestamptz NOT NULL DEFAULT now(),
  actor       text        NOT NULL                       -- 'user:cli'
);
CREATE TABLE settings (key text PRIMARY KEY, value text NOT NULL, updated_at timestamptz NOT NULL);          -- (added)
CREATE TABLE settings_history (id bigserial PRIMARY KEY, at timestamptz NOT NULL, key text NOT NULL,
                               old text, new text, actor text NOT NULL, reason text);                         -- (added) append-only

-- runs -------------------------------------------------------------------------------------
CREATE TABLE runs (
  run_id           bigserial   PRIMARY KEY,              -- (blueprint) text id allowed; bigserial proposed
  kind             text        NOT NULL CHECK (kind IN ('screen','grade','drop')),     -- (blueprint)
  profile_hash     char(64)    NOT NULL REFERENCES profiles(hash),                     -- (blueprint)
  as_of            date        NOT NULL,                 -- (blueprint) market date of the run
  started_at       timestamptz NOT NULL,                 -- (blueprint)
  finished_at      timestamptz,                          -- (blueprint) NULL while running; a crashed run stays NULL and is shown as such
  complete         boolean     NOT NULL DEFAULT false,   -- (blueprint)
  symbols_expected integer     NOT NULL DEFAULT 0,       -- (blueprint)
  symbols_read     integer     NOT NULL DEFAULT 0,       -- (blueprint)
  error            text,                                 -- (blueprint) code from a fixed vocabulary (section 10), never provider text
  bars_as_of       timestamptz,                          -- (added) the asof instant used for every read (section 7.2)
  skipped          jsonb       NOT NULL DEFAULT '[]'     -- (added) [{"symbol": "...", "reason": "no_data"}], reasons from a fixed set
);
-- "One atomic run per (kind, profile version, as_of)" holds for COMPLETE screen/grade runs only [GAP-4]:
CREATE UNIQUE INDEX runs_one_complete ON runs (kind, profile_hash, as_of) WHERE complete AND kind IN ('screen','grade');

CREATE TABLE eod_marks (                                 -- (added) the end-of-day state per market date
  as_of              date        PRIMARY KEY,
  state              text        NOT NULL CHECK (state IN ('waiting','closed','missed')),
  symbols_with_bar   integer     NOT NULL,
  universe_size      integer     NOT NULL,
  last_checked_at    timestamptz NOT NULL,
  closed_at          timestamptz                         -- set once; never changes after
);

-- ideas and grades (append-only, triggers) ---------------------------------------------------
CREATE TABLE ideas (
  seq             bigserial    UNIQUE,                   -- (added) page cursor
  idea_id         text         PRIMARY KEY,              -- (blueprint) 'i_' || first 16 hex of sha256(as_of|ticker|strategy|profile_hash)
  as_of           date         NOT NULL,                 -- (blueprint)
  ticker          text         NOT NULL,                 -- (blueprint)
  asset_class     text         NOT NULL CHECK (asset_class IN ('STOCK','ETF')),         -- (blueprint)
  horizon_class   text         NOT NULL CHECK (horizon_class IN ('SWING','LONG_TERM')), -- (blueprint)
  strategy        text         NOT NULL,                 -- (blueprint)
  profile_hash    char(64)     NOT NULL REFERENCES profiles(hash),                      -- (blueprint)
  reference_price numeric(18,6) NOT NULL,                -- (blueprint) close of `as_of`, as read at bars_as_of
  snapshot        jsonb        NOT NULL,                 -- (blueprint) frozen, closed key set (section 7.2)
  run_id          bigint       NOT NULL REFERENCES runs(run_id),                        -- (blueprint)
  created_at      timestamptz  NOT NULL DEFAULT now(),   -- (blueprint)
  UNIQUE (as_of, ticker, strategy, profile_hash)         -- (blueprint)
);
CREATE INDEX ideas_asof ON ideas (as_of, seq);

CREATE TABLE grades (
  seq                  bigserial    UNIQUE,              -- (added) page cursor
  idea_id              text         NOT NULL REFERENCES ideas(idea_id),                 -- (blueprint)
  horizon_days         integer      NOT NULL,            -- (blueprint) unit per horizon_class, see 7.3 [GAP-5]
  as_of_end            date         NOT NULL,            -- (blueprint) the session whose close ends the horizon
  return_pct           numeric(14,4) NOT NULL,           -- (blueprint) percent, 4 decimals
  benchmark_ticker     text         NOT NULL,            -- (blueprint)
  benchmark_return_pct numeric(14,4) NOT NULL,           -- (blueprint)
  excess_pct           numeric(14,4) NOT NULL,           -- (blueprint) return_pct - benchmark_return_pct, computed in Decimal
  mfe_pct              numeric(14,4) NOT NULL,           -- (blueprint) max favourable excursion from the base, >= 0 or the best (possibly negative) high
  mae_pct              numeric(14,4) NOT NULL,           -- (blueprint) max adverse excursion from the base
  graded_at            timestamptz  NOT NULL DEFAULT now(),                              -- (blueprint)
  run_id               bigint       NOT NULL REFERENCES runs(run_id),                    -- (added) which grade run wrote it
  PRIMARY KEY (idea_id, horizon_days)                    -- (blueprint) unique on (idea_id, horizon_days)
);

-- drops ------------------------------------------------------------------------------------
CREATE TABLE drops (
  ticker      text        NOT NULL,                      -- (blueprint)
  date        date        NOT NULL,                      -- (blueprint) market date of the quote
  level       integer     NOT NULL,                      -- (blueprint) threshold in bp, positive magnitude [GAP-13]
  price       numeric(18,6) NOT NULL,                    -- (blueprint)
  prev_close  numeric(18,6) NOT NULL,                    -- (blueprint)
  change_bp   integer     NOT NULL,                      -- (blueprint) negative
  quote_ts    text        NOT NULL,                      -- (blueprint) provider time text, as read
  event_id    bigint,                                    -- (blueprint) EventHub id once published; NULL until the outbox delivers
  run_id      bigint      REFERENCES runs(run_id),       -- (added)
  PRIMARY KEY (ticker, date, level)                      -- (blueprint) unique
);

-- publishing (added): the Screener's local outbox, R3/R7 -------------------------------------
CREATE TABLE outbox (
  id        bigserial   PRIMARY KEY,
  kind      text        NOT NULL,
  subject   text        NOT NULL,                        -- ticker or ''
  ref       text        NOT NULL,                        -- the idempotency key of 4.9
  event_time timestamptz NOT NULL,
  payload   jsonb       NOT NULL,                        -- strings, ints, bools only (checked before insert)
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (kind, ref, subject)
);

-- tokens (added), same shape as the feeders' token store ------------------------------------
CREATE TABLE tokens (id char(16) PRIMARY KEY, name text UNIQUE NOT NULL, scopes text NOT NULL,
                     secret_sha256 char(64) NOT NULL, prev_sha256 char(64), prev_valid_until timestamptz,
                     created_at timestamptz NOT NULL, expires_at timestamptz NOT NULL, revoked_at timestamptz);
CREATE TABLE token_audit (id bigserial PRIMARY KEY, at timestamptz NOT NULL, token_id char(16),
                          action text NOT NULL, endpoint text, status integer);   -- endpoint = TEMPLATE only (4.7)

-- ticker requests (added, PENDING A6) -----------------------------------------------------------
CREATE TABLE ticker_requests (
  symbol            text        PRIMARY KEY,             -- ^[A-Z][A-Z0-9.-]{0,9}$ (stocks, ETFs; futures and _INDEX refused)
  state             text        NOT NULL CHECK (state IN ('pending','covered','rejected','expired')),
  reason            text,                                -- code for rejected/expired
  first_requested_on date       NOT NULL,                -- DATE only, not a timestamp (anonymity, GAP-14)
  count             integer     NOT NULL DEFAULT 1,
  decided_on        date
);
```

Append-only enforcement: `BEFORE UPDATE OR DELETE` triggers on `profiles`, `profile_activations`, `settings_history`, `ideas`, `grades`, `token_audit` (same device as EventHub's `events_no_update`, `EventHub/src/eventhub/store.py:54`). `runs`, `eod_marks`, `outbox`, `drops.event_id`, `ticker_requests` are updated by the Screener by design and not claimed append-only. The role `screener` has no grants outside its database; the `backup` role is read-only (4.6 S1).

`runs` growth: a `drop` job runs every N minutes, so `runs` gets about 30 rows per market day for it. Recommended: a `drop` run with nothing found and no error is recorded in `runs` (it proves liveness) and manual `screener runs prune --kind drop --older-than 30d` exists; nothing is deleted automatically (RULES D7).

## 6. REST API (read-only, scope `read`, `/v1`, loopback 8705)

**Envelope** on every JSON response, success or error: `as_of` (server time, ISO UTC with `Z`), `provider: "screener"`, `quality`, `status`. **[GAP-15]** Blueprint says every response carries `as_of`, `quality`, `status` but defines neither. Definitions used here:
- `quality`: the worst `quality` among the DataFeeder answers the returned rows were built from (`unofficial` over `delayed` over `n/a`; `official` ranks with `n/a`, `DataFeeder/docs/datafeeder_api.md:309`); `n/a` for health, profiles, runs and errors. Each idea carries it inside its snapshot as the additive key `quality` (the closed snapshot set has no place for it, and D6 requires it).
- `status`: `"ready"` normally; `"no_active_profile"` when no profile is active (the route still answers, with its stored rows).

**Rules common to all routes** (copied from the feeders): GET only (others 405 `method_not_allowed`, `Allow: GET`); unknown parameter 422 `unknown_parameter`; a request body is never read, `Content-Length` over 4096 is 413 `body_too_large`; unknown path 404 `not_found`; unexpected error 500 `internal_error` with reason `internal error` and nothing else; every response `Cache-Control: no-store`; bearer token required except `health`; per-token limit 120 requests per sliding minute (429 `rate_limited`); failed-token counting per (client address, first 24 characters of the presented token) so loopback or Proxy callers cannot lock each other out (`DataFeeder/src/datafeeder/api.py:313-318`; EventHub keys on address only, see README gap on Proxy lockout).

| Route | Parameters | Response body (besides envelope) |
| :--- | :--- | :--- |
| `GET /v1/health` (public) | none (query ignored) | `{"version": "0.1.0", "last_complete_as_of": "2026-12-01" \| null, "active_profile": {"name": "swing_a", "version": 3, "hash": "<64 hex>"} \| null, "waiting_for": {"as_of": "2026-12-02", "symbols_with_bar": 410, "universe_size": 500} \| null}`. 503 `not_ready` if the database cannot be opened. No symbol, no error text. |
| `GET /v1/ideas` | `since` (ISO instant, filters `created_at >=`), `as_of` (`YYYY-MM-DD`), `horizon` (`SWING`\|`LONG_TERM`), `ticker` (symbol), `limit` (1-200, default 50), `after` (the previous `next_after`) | `{"ideas": [IDEA_SUMMARY...], "next_after": "123" \| null}`, ordered by `seq` ascending. `IDEA_SUMMARY` = `idea_id, as_of, ticker, asset_class, horizon_class, strategy, profile_hash, reference_price, created_at`. |
| `GET /v1/ideas/{idea_id}` | none | `{"idea": IDEA_SUMMARY + {"snapshot": {...}, "run_id": n}}`. 404 `not_found` for an unknown or malformed id. |
| `GET /v1/ideas/{idea_id}/grades` | none | `{"idea_id": "...", "grades": [GRADE...]}`; empty list when none yet (idea exists), 404 when the idea does not. |
| `GET /v1/grades` | `since` (ISO instant on `graded_at`), `horizon_days` (int), `limit` (1-200, default 50), `after` | `{"grades": [GRADE + {"idea_id"}...], "next_after": ...}`. `GRADE` = `horizon_days, as_of_end, return_pct, benchmark_ticker, benchmark_return_pct, excess_pct, mfe_pct, mae_pct, graded_at`; percentages are JSON numbers with at most 4 decimals (REST has no float ban; the Decimal-computed value is serialised from its string). |
| `GET /v1/profiles` | none | `{"profiles": [{"name", "version", "hash", "created_at", "active": bool, "body": {...}}]}` (bodies included, blueprint). |
| `GET /v1/runs` | `kind` (`screen`\|`grade`\|`drop`), `limit` (1-200, default 50) | `{"runs": [{"run_id", "kind", "profile_hash", "as_of", "started_at", "finished_at", "complete", "symbols_expected", "symbols_read", "error", "skipped_count"}]}` newest first. Skipped symbol lists are not served (they name no user, but are noisy). |

*Validation details.* `ticker` is normalised (trim, upper-case) and must match `^[A-Z][A-Z0-9.-]{0,9}$` else 422 `invalid_field`; dates are exactly `YYYY-MM-DD` and real; `since` is an ISO instant with zone; `after` is digits; `limit` outside 1-200 is 422. `limit` has default 50 (feeders have no default; page size is mechanism, not politics).

| Status | `code` | When |
| :--- | :--- | :--- |
| 401 | `unauthenticated` | no, malformed, unknown, wrong, revoked or expired token |
| 403 | `forbidden` | token lacks `read` |
| 404 | `not_found` | unknown route, idea id |
| 405, 413 | `method_not_allowed`, `body_too_large` | as above |
| 422 | `invalid_field`, `unknown_parameter` | as above |
| 429 | `rate_limited`, `too_many_failures` | per token / per presented token |
| 500, 503 | `internal_error`, `not_ready` | as above |

**PENDING A6 additions** (IF-B4, only after the blueprint revision):

| Route | Scope | Body | Answers |
| :--- | :--- | :--- | :--- |
| `POST /v1/ticker-requests` | `request` | `{"symbol": "XYZ"}`, at most 256 bytes, no other field | 200 `{"symbol", "status": "covered"\|"pending"}`; 422 `invalid_field` (bad syntax), 422 `refused` with `reason: "futures_not_requestable"` or `"index_not_requestable"`; 429 `rate_limited` (per-token daily limit, counted in memory by token id and never written) or `refused` with `reason: "pending_cap_reached"`. |
| `GET /v1/ticker-requests?symbols=A,B` | `read` | 1 to 20 symbols, no "list all" | `{"requests": [{"symbol", "status": "pending"\|"covered"\|"rejected"\|"expired"\|"unknown", "reason": code\|null}]}`; a symbol never requested is `unknown`, so a user cannot enumerate others' requests. |

The plan lists "not on the provider's coverage" among the POST refusals; the Screener cannot know provider coverage without a lookup (a DataFeeder CLI action, `DataFeeder/src/datafeeder/cli.py:1314`), so that reason can only arise on owner rejection (`reason` code at `requests reject`) **[GAP-16]**.

## 7. Algorithms (deterministic; pseudocode is normative for tests)

Conventions: all money and percent arithmetic is `decimal.Decimal` built from the JSON text of the feeder's number (`Decimal(repr(x))` of the parsed float is acceptable, never binary float arithmetic); rounding is `ROUND_HALF_EVEN`. A **session** is a date on which the profile's benchmark has a daily bar (DataFeeder has no REST trading calendar, so the benchmark's bars are the calendar **[GAP-8]**). `D` is a market date.

### 7.1 `screener run`: end-of-day decision, then screen

```
run(as_of_override=None):
  P = active_profile() or exit(4, "no active profile")
  require settings: datafeeder.*, eventhub.*, http.* ; else exit(4)
  lock('screener:run') or exit(3)
  T0 = utc_now()                                     # the asof instant for every read of this run
  bench = P.eod.benchmark
  universe  = GET df /v1/lists/universe   -> symbols (404 -> incomplete 'list_missing')
  benchmarks= GET df /v1/lists/benchmarks -> symbols ; assert bench in benchmarks and all grade.benchmarks in benchmarks
  # 1. which day
  if as_of_override: D = as_of_override
  else:
    bars = GET df /v1/bars/{bench}?limit=30           # newest benchmark bars, current view
    D = max(ts in bars)  or exit(3, "no benchmark bars")
    mark every benchmark session date in (last_marked, D) not yet marked as 'missed'   # no ideas, no event; owner may run --as-of D' later
  if eod_marks[D].state == 'closed' and a complete screen run exists for (P, D): exit(0, "already done")
  if D < today_NY: print warning "today has no benchmark bar (weekend/holiday); using most recent day D"   # D70
  if D == today_NY and now_NY < P.eod.not_before_ny: print warning "bar for D may be provisional"          # D70: advisory, never blocks
  # 2. completeness
  have = 0
  for chunk in chunks(universe, 100):                 # route cap 100 symbols
    r = GET df /v1/bars?symbols=chunk&start=D&end=D   # one call per chunk
    have += count(sym for sym in chunk if any(bar.ts == D for bar in r.bars[sym]))
  if have*100 < P.eod.completeness_pct * len(universe) or bench bar for D missing:
     upsert eod_marks(D, 'waiting', have, len(universe), now); exit(3)
  # 3. publish eod_closed exactly once
  if eod_marks[D].state != 'closed':
     tx: eod_marks(D) := 'closed', closed_at=now ; outbox += eod_closed(D, have, len(universe))
     drain_outbox()                                   # best effort; failures leave rows queued
  # 4. screen (7.2)
  screen(P, D, T0, universe)
```

Exit codes: `0` done or already done (idempotent), `1` unexpected failure, `2` usage, `3` waiting or lock held or dependency down (retry; the timer unit sets `SuccessExitStatus=3`), `4` politics or settings unset. A run that fails mid-way records its `runs` row with `complete=false` and `error` from the fixed vocabulary (section 10).

Why the latest benchmark date only, not the oldest unprocessed one: processing strictly in date order would let one date that never reaches the completeness threshold block every later day forever **[GAP-17]**. Skipped dates are marked `missed` and can be screened by the owner with `screener run --as-of D`, which is point-in-time safe because reads use `end=D` and the stored `bars_as_of`.

### 7.2 `screen(P, D, T0, universe)`

Point-in-time rule: **`asof` is `T0`, the run's start instant, not "the close of D"** **[GAP-18]**. DataFeeder's `asof` filters on `ingest_time`, the moment the feeder first stored a version (`DataFeeder/docs/datafeeder_api.md:123-128`), and the bar for D is stored after the close; `asof = close of D` would hide D itself. All reads add `end=D` and `asof=T0` (format `YYYY-MM-DDTHH:MM:SSZ`, `DataFeeder/docs/datafeeder_api.md:59`), so no bar after D and no version stored after the run began can enter. `T0` is stored in `runs.bars_as_of` and in `snapshot.bars_as_of`, so a later re-derivation reads the same instant.

```
screen(P, D, T0, universe):
  run = insert runs(kind='screen', profile_hash=P.hash, as_of=D, started_at=T0, bars_as_of=T0, symbols_expected=len(universe)+len(benchmarks))
  fail(code): update run complete=false, error=code ; no ideas, no outbox rows ; exit(3 if code is a dependency error else 1)
  # reads: ALL must succeed, else fail('feeder_unavailable'); HTTP 429/5xx/timeout/401/403 are failures, never skips
  bars = {}                                           # symbol -> list of bars ascending, last N = P.eod.min_bars + slack
  for chunk in chunks(universe + benchmarks, 100):
     r = GET df /v1/bars?symbols=chunk&end=D&limit=LOOKBACK&asof=T0       # LOOKBACK = max(min_bars, ema_slow+10, 60, 252)
     bars.update(r.bars)
  # empty bars list is 200 with [] in DataFeeder (not 404): record skipped 'no_data'
  earnings = GET df /v1/earnings/calendar?from=D+1&to=D+W&limit=5000      # W = 40 calendar days, <= 93. NOT in IF-S6's route list [GAP-46]
     if earnings.truncated: fail('earnings_truncated')                    # a partial calendar would make "no earnings" false
     keep only rows with confirmed == true (an entry without a confirmed flag is unconfirmed); just count the rest
  next_earn[sym] = min(report_date) among kept rows            # earliest confirmed date; null when none; NOT proof there is no report (stored data only)
  quality = worst(r.quality for every response used)
  candidates = []
  for sym in universe:
     b = bars[sym]
     if not b:                                   skip(sym,'no_data');             continue
     if b[-1].ts != D:                           skip(sym,'no_bar_for_day');      continue
     if len(b) < P.eod.min_bars:                 skip(sym,'insufficient_history');continue
     snap = snapshot(sym, b, D, next_earn, P, T0, quality)               # pure, below
     for S in strategies of enabled pipelines whose asset_class == class_of(sym):
         if all(passes(f, snap) for f in S.filters): candidates.append((S, sym, snap))
  # news (Standard only): only for candidates that passed all other filters (rate budget, 120 calls/min)
  if newsfeeder configured:
     for each distinct candidate sym: snap.news_count_3d = count_news(sym, D, T0)   # below; then re-evaluate filters on news_count_3d
  rank each strategy's candidates by (rank_by.field order, then ticker ascending as the tie-break); keep max_ideas
  # asset_class: from list membership? the universe has no class field: see below
  tx:
     for each kept (S, sym, snap): INSERT ideas ... ON CONFLICT (as_of,ticker,strategy,profile_hash) DO NOTHING
       idea_id = 'i_' + sha256(f"{D}|{sym}|{S.name}|{P.hash}")[:16]
       outbox += idea_published(idea_id, ...)                            # same transaction as the idea
     update run complete=true, symbols_read=..., finished_at=now, skipped=[...]
  drain_outbox()
```

*Asset class.* DataFeeder lists have no instrument type, and `GET /v1/symbols` has none either. **[GAP-19]** Recommended: the profile maps class by additional DataFeeder lists, `pipelines.<p>.universe_list` naming a list (for example `universe` for `swing` and the owner's ETF list for `longterm`) and the pipeline fixes `asset_class` (swing: STOCK, longterm: ETF). The ETF list must still be a subset of the blueprint's `universe`; otherwise the blueprint's single wide `universe` cannot distinguish stocks from ETFs.

*Snapshot (closed key set, 4.6; decimals are strings with fixed decimal places so the stored JSON and any hash of it are stable).*

```
bars_as_of            = T0 as 'YYYY-MM-DDTHH:MM:SSZ'
close                 = b[-1].close                       (str, 4 dp)
adjusted_close        = b[-1].close                       # DataFeeder serves provider-adjusted bars and does no adjustment of its own
                                                          # (DataFeeder/docs/datafeeder_api.md:374); kept as the blueprint's key [GAP-20]
atr_pct_15            = mean(TR[-15:]) / close * 100      (str, 4 dp)   TR_i = max(h-l, |h-c_prev|, |l-c_prev|)
avg_dollar_volume     = mean(close_i*volume_i for last adv_window)  (str, 0 dp)
ema20, ema50          = EMA(close, n): alpha=2/(n+1), seeded with SMA of the first n closes of the window, then iterated   (str, 4 dp)
rel_volume            = volume_D / mean(volume of the relvol_window sessions before D)   (str, 3 dp; "0" if the mean is 0)
next_earnings_date    = next_earn[sym] or null            (ISO date)
earnings_within_15_sessions = next_earn is not null and sessions_between(D, next_earn) <= 15   # weekdays after D, minus P.snapshot.holidays [GAP-8]
news_count_3d         = int or null (Standard only, 7.2 news)
data_refs             = the DataFeeder and NewsFeeder URLs read, as paths with query strings (no host, no token), at most 8
quality               = additive key (see section 6)
# nine keys added 2026-12-06 (radar-port, Screener branch radar-port, head 301003f). All stored as strings; each is null on short history (windows strict).
# Runs read at least 252 bars per symbol. The profile hash is unchanged (no new profile field).
excess_20_pp          = (return of the symbol over the last 20 sessions) - (benchmark return over the same sessions), percentage points   (str, 2 dp)
excess_60_pp          = same over 60 sessions                                                                                             (str, 2 dp)
                        # sessions are the ones both series share; null if there is no benchmark, the benchmark lacks the symbol's last bar,
                        # or fewer than N+1 joined sessions
close_over_sma200_bp  = (close / SMA(close, 200) - 1) * 10000   (str, 2 dp)   needs 200 bars
sma50_over_sma200     = SMA(close, 50) / SMA(close, 200)        (str, 4 dp)   plain ratio, above means > 1; needs 200 bars
range_52w_pos         = (close - low52) / (high52 - low52)      # bar highs and lows over 252 bars; null when high52 == low52; needs 252 bars
drawdown_60d_pct      = (1 - close / high60) * 100              # bar highs over 60 bars
drawdown_52w_pct      = (1 - close / high52) * 100              # bar highs over 252 bars
return_5d_pct         = (close / close[-6] - 1) * 100           # needs 6 bars
move_3d_atr           = (close - close[-4]) / mean(TR[-15:])    # signed; current mean true range, ATR stays the simple mean, window 15
```

*News count (Standard).* NewsFeeder has no per-ticker count route; `/v1/counts` is a vendor mention count with other semantics (`NewsFeeder/src/newsfeeder/api.py:429-461`). The Screener counts stored items: `GET nf /v1/news?ticker={sym}&since=<D-3 calendar days>T00:00:00Z&until=<D>T23:59:59Z&fetched_until=<T0>&limit=200` (the `ticker` parameter of `/v1/news`, which is the route IF-S7 lists; `/v1/tickers/{symbol}/news` is not in IF-S7), paging with `before=<next_cursor>` up to 2 pages; the value is capped at 400 and `400` means "400 or more" **[GAP-21]**. `fetched_until` is the news point-in-time cut-off (`NewsFeeder/docs/feeds_api.md`, parameter table), mirroring `asof`. The NewsFeeder token scope is `read:untrusted`, not `read` (`NewsFeeder/src/newsfeeder/api.py:38`, `NewsFeeder/src/newsfeeder/auth.py:7,24`) **[GAP-22]**. Only news counts reach the snapshot; titles and bodies are never read into a stored value (R10, RULES D5).

*Budget.* Chunked bars: `ceil((N+B)/100)` calls (500 symbols: 6). Calendar: 1. News: at most 2 per candidate. All inside the read token's 120/min; the client sleeps to keep below `http.max_calls_per_minute` and treats a 429 as a failed read.

### 7.3 `screener grade`

```
grade():
  P = active_profile() or exit(4) ; lock('screener:grade') or exit(3)
  D_today = latest benchmark bar date (GET /v1/bars/{bench}?limit=1)
  run = insert runs(kind='grade', profile_hash=P.hash, as_of=D_today, started_at=now)
  pending = ideas i, horizons h in P.pipelines[class(i)].horizons  where (i.idea_id,h) not in grades
  bench series for each benchmark ticker used: GET /v1/bars/{bk}?start=min(i.as_of)           # current view, no asof: grading uses LATER bars only
  due = []
  for (i,h) in pending:
     if i.horizon_class == 'SWING':      end = the h-th session (benchmark bar date) strictly after i.as_of ; due if exists
     else /* LONG_TERM */:               end = first session on or after i.as_of + h calendar days ; due if exists          # [GAP-5]
  batch-read bars of every ticker in `due` (start=min as_of, chunks of 100)
  for (i,h,end) in due:
     s = bars[i.ticker]
     if no bar at end: still_missing; if sessions since end > P.grade.max_wait_sessions: skip 'ungradable' else skip 'end_bar_missing' ; continue
     base = s[as_of].close                                    # the CURRENT series' close on the idea's as_of date
     # split safety: a provider split rewrites the whole history; compare to the frozen reference_price
     if abs(base/i.reference_price - 1)*10000 > P.grade.split_tolerance_bp:
         adj = GET df /v1/adjustments?symbol=i.ticker
         if no adjustment with detected_at > i.created_at: skip 'base_mismatch'; continue      # unexplained: never guess
         # explained by a split: the rebased current series is the right base
     bbase = bench[bk][as_of].close ; bend = bench[bk][end].close
     ret  = (s[end].close / base - 1) * 100
     bret = (bend / bbase - 1) * 100
     window = bars of i.ticker with as_of < ts <= end
     mfe  = (max(w.high for w in window) / base - 1) * 100
     mae  = (min(w.low  for w in window) / base - 1) * 100
     excess = ret - bret                                       # all quantised to 4 dp, ROUND_HALF_EVEN
  any read failure other than the per-symbol skips above: fail('feeder_unavailable') -> complete=false, NO grades stored
  tx: INSERT grades ... ON CONFLICT (idea_id, horizon_days) DO NOTHING ; outbox += idea_graded for each inserted row ; run complete=true
  drain_outbox()
```

Reference and base: the grade is a **close-to-close baseline from the signal day's close**, not an executable plan (barrier grading of a concrete plan is the Registrar's job, 4.6 "Does not"). Long only **[GAP-10]**. `excess_bp = int(round_half_even(excess_pct * 100))` for the event. A grade once written is never revised, even if a later split would change its base (append-only; the `skipped` list of a run is the only trace of an ungradable pair).

### 7.4 `screener drop`

```
drop():
  P = active_profile() or exit(4) ; P.drop present or exit(4, "no drop levels") ; lock('screener:drop') or exit(3)
  now_NY = now in P.drop.window.tz ; if now_NY.time not in [window.open, window.close] or weekday>4: record run complete, exit(0, "outside window")
  watch = GET df /v1/lists/priority -> symbols
  run = insert runs(kind='drop', as_of=today_NY, ...)
  for sym in watch (sequential, paced under http.max_calls_per_minute):
     q = GET df /v1/quotes/{sym}                     # 404 -> skip 'no_quote'; other errors -> run incomplete
     if q.prev_close is null or q.price is null:    skip 'no_prev_close'; continue
     qdt = parse(q.ts) : aware -> convert to NY ; naive -> interpret in America/New_York (DataFeeder: "the exchange's local time without a zone", datafeeder_api.md:171) ; unparseable -> skip 'quote_ts_unparsed'  [GAP-23]
     if qdt.date != today_NY or now - qdt > P.drop.max_quote_age_min: skip 'stale_quote'; continue     # holidays and dead feeds produce no alert
     change = (price - prev_close) / prev_close * 10000           # exact Decimal, not rounded
     for L in sorted(P.drop.levels_bp):
        if change <= -L and (sym, today_NY, L) not in drops:
           tx: INSERT drops(sym, today_NY, L, price, prev_close, change_bp=int(round_half_even(change)), quote_ts=q.ts, run) ;
               outbox += price_drop(...)
  run complete = (no read error) ; drain_outbox()
```

*First crossing* is exactly "no `drops` row yet for (ticker, date, level)". A quote that jumps past several levels at once records and publishes one event per newly crossed level (the uniqueness and the ref `date:ticker:level` both say level is the unit). `event_id` is filled when the outbox delivers. Resolution is bounded by the DataFeeder quote interval and the provider delay (design section 10; not real time).

### 7.5 `screener coverage` and ticker requests (PENDING A6)

Recommended default: always manual approval. The job runs after `run` (or on its own daily timer):

```
coverage():
  for each ticker_requests row with state = 'pending':
     uni = GET df /v1/lists/universe ; if symbol in uni:
        s = GET df /v1/symbols -> that symbol's `bars` count ; if bars >= settings.requests.min_bars:
           tx: state='covered', decided_on=today ; outbox += ticker_status(symbol, 'covered', 'in_universe')
     elif age(first_requested_on) > settings.requests.expiry_days: state='expired' ; outbox += ticker_status(symbol,'rejected','expired')
```

CLI `screener requests list` shows pending symbols with `count`; `screener requests reject SYM --reason CODE` sets `rejected` and queues `ticker_status(symbol, 'rejected', CODE)`. Approval itself is `datafeeder lists add universe SYM`, `newsfeeder lists add universe SYM`, then backfill (`datafeeder collect backfill`, which needs the writer lock: `InfraSetup/docs/deploy_ubuntu.md:278`), done by the owner or by S11 in Setup mode with each command approved (R2/R4: the Screener never calls another component's CLI). **D71 (2026-12-20): the data fetch is automated, the approval is not.** An installer-scheduled job (InfraSetup `deploy/ticker_fetch.sh`, hourly; D73) reads pending requests via `screener requests list` and runs `datafeeder lookup SYM` plus `newsfeeder watch add SYM` / `newsfeeder lookup SYM` for each, so the symbol's bars and news are stored in the feeder DBs even before any list membership; `screener coverage` then settles the request as soon as the bars exist. Owner politics, all `screener config set`, no defaults: `requests.per_token_per_day`, `requests.max_pending`, `requests.expiry_days`, `requests.min_bars`, `requests.allowed_types` (`stock,etf`). Anonymity: the row keeps `symbol`, `first_requested_on` (a date), `count`; the per-token daily counter lives in process memory. **Residual leak [GAP-14]:** the token audit table records token id + endpoint template + status + time for the POST (`EventHub/src/eventhub/api.py:278-298` pattern), so a new pending symbol can be correlated in time with a token. Recommended mitigation: do not audit `POST /v1/ticker-requests` rows with the token id (audit status only), or accept it explicitly in the A6 answer.

### 7.6 Publishing and the outbox

Every event is inserted into `outbox` **in the same transaction** as the fact it announces (idea, grade, drop, eod mark, request state). `drain_outbox()` (end of every job, and `screener outbox drain`) posts the oldest rows in batches of at most 100 as `POST {eventhub.url}/v1/events {"events": [fact...]}` with the publish token, deletes them only after a 200, and backs off on any failure; a 4xx refusal of a fact (400, 413, 422) is bisected to the one fact, which is moved to `outbox_rejected` count and logged by code only. The cap is `outbox.cap`; beyond it the newest facts are not queued and counted, and `status` shows it (the feeders' rule, `DataFeeder/src/datafeeder/sink.py:15-22`). A duplicate answer (`duplicates` in the reply, `EventHub/src/eventhub/api.py:_h_publish`) counts as delivered: EventHub dedupes on `(source, kind, ref, subject)` (`EventHub/src/eventhub/store.py:52`), so re-sending is harmless. The blueprint specifies an outbox for the feeders only (4.5 IF-S4) and is silent for the Screener **[GAP-24]**.

## 8. Events (registered once at EventHub's CLI, owner action; 4.13 item 3)

All kinds `source: screener`, **not** watch-filtered. A payload key is registered per kind (`EventHub/src/eventhub/cli.py:243-247`); payload values are strings of at most 512 characters, integers or booleans; a float or an unregistered key is a 422 for the whole batch (`EventHub/src/eventhub/store.py:342-360`); the key `text` is reserved for `message` (`store.py:31,351`); at most 16 keys; `event_time` is mandatory, ISO with zone (`store.py:335-339`); `subject` matches `^[A-Za-z0-9][A-Za-z0-9._=^/:-]{0,63}$` or is empty.

| Kind | `subject` | `ref` | `event_time` | Payload (exact keys, types) |
| :--- | :--- | :--- | :--- | :--- |
| `eod_closed` | `""` | `YYYY-MM-DD` | the instant the mark closed | `as_of` str `YYYY-MM-DD`, `symbols_with_bar` int, `universe_size` int |
| `idea_published` | ticker | `idea_id` | idea `created_at` | `idea_id` str, `horizon` str `SWING`\|`LONG_TERM`, `strategy` str, `asset_class` str `STOCK`\|`ETF`, `profile` str `name@version`, `url` str `/v1/ideas/<idea_id>` |
| `idea_graded` | ticker | `<idea_id>:<horizon_days>` | grade `graded_at` | `idea_id` str, `horizon_days` int, `excess_bp` int, `url` str `/v1/ideas/<idea_id>/grades` |
| `price_drop` | ticker | `YYYY-MM-DD:<ticker>:<level>` | quote instant in UTC (parsed `quote_ts`) | `price` str, `prev_close` str, `change_bp` int (negative), `level` int (positive bp magnitude), `quote_ts` str (provider text), `list` str `priority` |
| `ticker_status` (**PENDING A6**) | symbol | `<symbol>:<status>` | decision instant | `symbol` str, `status` str `covered`\|`rejected`, `reason` str code |

Registration commands (to be run by the owner, shown here for the runbook):
```
eventhub kinds add eod_closed      --keys as_of,symbols_with_bar,universe_size --sources screener
eventhub kinds add idea_published  --keys idea_id,horizon,strategy,asset_class,profile,url --sources screener
eventhub kinds add idea_graded     --keys idea_id,horizon_days,excess_bp,url --sources screener
eventhub kinds add price_drop      --keys price,prev_close,change_bp,level,quote_ts,list --sources screener
eventhub kinds add ticker_status   --keys symbol,status,reason --sources screener      # PENDING A6
eventhub tokens create screener-publish --scopes publish --source screener --file <secrets/eventhub-publish.token>
```
`url` is the path **below the service prefix** (`/v1/ideas/...`): a Workstation prepends its configured Screener base (`https://<server>/screener` in Mode R, `http://127.0.0.1:8705` in Mode L) **[GAP-25]**.

## 9. CLI

Politics have no defaults; every command that stores politics prints what it stored. Output is JSON with `--json`, else a short table. No command accepts a secret as an argument.

| Command | Does |
| :--- | :--- |
| `screener [--home DIR] [--instance NAME] [--port N] serve\|start\|stop\|status` | the daemon (section 2). `status` prints instance, port, pid, health, active profile, last complete `as_of`, outbox depth, rejected count. |
| `screener run [--as-of D] [--dry-run]` | 7.1. `--dry-run` reads and computes, writes and publishes nothing, prints the candidate list and counts. |
| `screener grade [--dry-run]`, `screener drop [--dry-run]`, `screener coverage` (PENDING A6) | 7.3, 7.4, 7.5 |
| `screener profile set FILE \| validate FILE \| use REF \| show [REF] \| list \| example` | `REF` is `name`, `name@version` or a hash prefix. `example` prints a profile labelled "example, not a recommendation", never adopted. `use` appends an activation row and prints name, version, hash. |
| `screener config set KEY VALUE \| unset KEY \| show` | section 3 keys. `show` never prints a token, only whether a file exists and is mode 600. |
| `screener tokens create NAME [--scopes read[,request]] --ttl 30d [--file PATH] \| list \| revoke NAME \| rotate NAME [--grace 1h] \| audit [--failed]` | the feeders' tool; scope `request` exists only after A6; `rotate` prints the new secret to stdout (redirect it, `InfraSetup/docs/deploy_ubuntu.md:99-105`) |
| `screener runs list [--kind K] [--limit N]`, `screener ideas show ID`, `screener runs prune --kind K --older-than D` | read-mostly conveniences; `prune` refuses unless `--kind drop` |
| `screener requests list \| show SYM \| reject SYM --reason CODE` (PENDING A6) | owner's queue |
| `screener outbox status \| drain` | publish backlog |
| `screener doctor` | **exit codes (proposed, owner to confirm): 0 all checks ok, 3 database or DataFeeder unreachable, 1 any other failed check** (the code does this). Read-only checks: DB reachable, schema version, token files modes, DataFeeder reachable, lists `universe`, `priority`, `benchmarks` present and non-empty, EventHub kinds registered (via `GET /v1/kinds` with the Screener's own read token? it has none: reports "not checked" **[GAP-26]**), active profile present |

## 10. Failure modes (what happens, what is recorded, what is published)

| Situation | Behaviour | `runs.error` code | Published |
| :--- | :--- | :--- | :--- |
| No active profile / settings unset | nothing runs, message on stderr, exit 4 | none (no row) | nothing |
| DataFeeder unreachable, 5xx, 429, 401, 403, timeout | run recorded `complete=false`, exit 3 | `feeder_unavailable` | nothing for `screen`/`grade`; for `drop` events found before the failure stay |
| `universe`, `priority` or `benchmarks` list missing (404) | incomplete | `list_missing` | nothing |
| symbol has no bars (200 with `[]`), or no bar for D, or too little history | symbol skipped, run can still be complete | skip reasons `no_data`, `no_bar_for_day`, `insufficient_history` | run proceeds |
| earnings calendar truncated | incomplete | `earnings_truncated` | nothing |
| NewsFeeder down in Standard | news value null for candidates, **run still complete**, `skipped` notes `news_unavailable` (the Standard profile degrades to Minimal for that run; R7 says no component is on another's critical path) | none | run proceeds |
| completeness below threshold | `eod_marks` waiting, exit 3 | none | nothing |
| EventHub down | rows stay in `outbox`; the job exits 0; `status` and `doctor` warn; next job drains | none | later, at least once, deduped by ref |
| PostgreSQL down (macOS on-demand) | exit 3 with `database_unavailable` on stderr; nothing recorded | none | nothing |
| process killed mid-run | `runs.finished_at` NULL, `complete=false`; the transaction of ideas/outbox never committed; next run retries | NULL | nothing |
| provider split between screen and grade | grade uses the rebased current series if `/v1/adjustments` explains it, else skip | skip `base_mismatch` | nothing |
| clock skew / Mac sleep | jobs re-run; screen targets the latest benchmark date; older dates become `missed` | none | nothing for missed dates |

Error vocabulary is fixed (no provider text ever stored): `feeder_unavailable`, `list_missing`, `earnings_truncated`, `database_unavailable`, `profile_invalid`, `internal_error`.

## 11. Idempotency matrix

| Operation | Key | Re-run effect |
| :--- | :--- | :--- |
| `run` for D with a complete screen run | `runs_one_complete (kind, profile_hash, as_of)` | exit 0, nothing written |
| idea insert | `UNIQUE (as_of, ticker, strategy, profile_hash)` and deterministic `idea_id` | `ON CONFLICT DO NOTHING` |
| `idea_published` event | EventHub `(source, kind, ref=idea_id, subject)` | duplicate counted, no new event |
| `eod_closed` | `eod_marks.state='closed'` + ref `D` | never re-published |
| grade insert | `PRIMARY KEY (idea_id, horizon_days)` | `ON CONFLICT DO NOTHING` |
| `idea_graded` | ref `idea_id:horizon_days` | as above |
| drop | `PRIMARY KEY (ticker, date, level)` + ref `date:ticker:level` | no second row, no second event |
| profile set | hash | existing version returned |
| a second profile version run for an already screened `as_of` | blueprint allows it (unique includes `profile_hash`) | **[GAP-27]** recommended safeguard: refuse unless `--allow-reprofile`, because screening the same day under many profiles is tuning that the radar's "looks per version" counter already guards (`Analysts/src/analysts/radar.py` docstring) |

## 12. Tests to write first (failing first, offline, RULES G2)

1. **Contract tests of the blueprint**: the event kinds. Build each payload and pass it through a copy of EventHub's `_validate_payload` rules: no float, 16 keys at most, strings at most 512, registered keys only. One test per kind with the exact keys of section 8.
2. **Allowed-call test**: an AST/grep test that the package opens no database but its own and imports no other component (RULES D1), and that its HTTP client issues only the IF-S6/S7/S8 routes (read: bars, quotes, earnings, lists, symbols, adjustments, news, plus `earnings/calendar` once the blueprint list includes it, GAP-46; write: `POST /v1/events`).
3. **Profile**: validator accepts the schema, refuses floats, unknown keys, descending levels, benchmark not in `benchmarks`; hash is stable across key order and equals the radar's function on the same JSON; set-twice is idempotent; no profile means jobs exit 4 and write nothing.
4. **Snapshot functions** against hand-computed fixtures: ATR, EMA seeding, `rel_volume` with a zero mean, `sessions_between` with a holiday, the closed key set (an extra key fails).
5. **EOD**: benchmark bar present but completeness below threshold waits; threshold exactly met closes (integer arithmetic at the boundary: 95 of 100); `not_before_ny` only warns (D70) and a stale D (weekend/holiday) warns and proceeds; `eod_closed` published once across two runs.
6. **Point-in-time**: a fake DataFeeder that honours `asof` on `ingest_time`; a revision stored after `T0` does not change the idea; the stored `bars_as_of` re-derives the same snapshot.
7. **Atomic and honest runs**: a feeder 500 on the last chunk leaves no ideas, no outbox rows and `complete=false`; a 200 with `[]` is a skip, not a failure; the same code path for `grade`.
8. **Grading**: horizon sessions counted on benchmark bars; LONG_TERM calendar rule; MFE/MAE from highs and lows of the window; excess in Decimal; the split case (base differs, `/v1/adjustments` explains it, and the unexplained case skips); `excess_bp` rounding half-even; a grade never overwritten.
9. **Drop**: first crossing only; two levels at once; stale quote; naive timestamp read as New York; `prev_close` null; no quote 404 skipped; per-minute pacing; exact Decimal threshold at the boundary (`-500.0` bp crosses, `-499.99` does not).
10. **Outbox**: EventHub 503 keeps rows and the job exits 0; a duplicate reply counts delivered; a 422 on one fact is bisected; cap reached is counted and shown.
11. **API**: every route with and without token, scope, unknown parameter, 405, 413, paging with `after`, `since`, 429 after 120 calls, failed-token window keyed by (address, token prefix); no response contains a token, DSN or exception text.
12. **Append-only**: UPDATE and DELETE on `ideas`, `grades`, `profiles` fail at the database level (PostgreSQL test database).
13. **Privacy** (A6 only, written with it): the request path stores no token id and no timestamp finer than a date; `GET` of an unrequested symbol returns `unknown`; futures and index symbols refused.

Build order inside the component, following 4.13 and 12 step 1: (a) profile and settings, (b) snapshot functions, (c) `run` with eod and screen, (d) outbox and event kinds, (e) REST read routes and tokens, (f) `grade`, (g) `drop`, (h) findaemon and unit files, (i) A6 pieces last.

## 13. Build status, 2026-12-06 (local branch `build-pure-core`, head `08b8686`, not merged, no remote)

333 tests with PostgreSQL, 302 without. Smoke on 2026-12-06 ran the daemon and jobs on a throwaway PostgreSQL with a fake DataFeeder and a fake EventHub. The live DataFeeder (port 8703; 8701 is NewsFeeder) was not exercised beyond health; `drop` was untested (Sunday).

**Built beyond section 9 as first drafted:** `doctor`, `tokens rotate|audit`, `runs list`, `ideas show`, `requests list|show|reject`, `coverage` job (owner numbers from settings; refused when unset), event `ticker_status`, TRUNCATE statement triggers on the append-only tables.

**GAP status in the code** (the authority on closed gaps stays `design.md` v2.0 Annex B and `README.md`):

| GAP | State |
| :--- | :--- |
| 1 (verb collision) | built as recommended: daemon `serve|start|stop|status`, jobs `run|grade|drop` |
| 19 (asset class) | built: the profile requires `pipelines.<p>.universe_list` (profile body schema above). **This changes the profile hash** of every profile written before it. |
| 26 (doctor and kinds) | built as "not checked": the Screener holds no EventHub read token, so `doctor` prints `not checked` for kinds |
| 27 (second profile on a screened day) | built: `screener run` refuses unless `--allow-reprofile` |
| 42 (rotation grace) | built: `tokens rotate` grace at most 1 day, lifetime kept |

**Added later on 2026-12-06:** the `requests.allowed_types` setting (stored only, no enforcement); a NewsFeeder client and the news filters in `run`, with a `news_unavailable` note when the feed cannot be read; `runs prune --kind drop --older-than Nd`, which keeps every run still referenced by a drop.

**Not built:** the REST coverage route (the spec does not define it); `allowed_types` enforcement (DataFeeder carries no instrument type, GAP-19); `drops.event_id` stays unfillable; the failed-token lockout number is unset (owner).

**Open for the owner (new):** source for `allowed_types` enforcement; `drops.run_id` FK (leave as is or `ON DELETE SET NULL`); pruning of failed runs; `news_unavailable` per candidate or per run.

**Choices made in code, pending owner confirmation:** `doctor` exit codes (section 9); `no_prev_close` reused for a price of zero or less (no new skip reason); `requests reject --reason` is a code (lowercase letters, digits and `_`, starting with a letter); semantics of `coverage` as built.

**Update 2026-12-06 (Screener branch `radar-port`, head `301003f`, radar logic ported into the snapshot and filters):**
- Nine snapshot keys and filter fields added (section 7.2, filter vocabulary in section 4): `excess_20_pp`, `excess_60_pp`, `close_over_sma200_bp`, `sma50_over_sma200`, `range_52w_pos`, `drawdown_60d_pct`, `drawdown_52w_pct`, `return_5d_pct`, `move_3d_atr`. Windows are strict, null counts false in filters, runs read at least 252 bars, values are stored as strings, the profile hash is unchanged.
- Confirmed-earnings rule: calendar entries without a confirmed flag are unconfirmed; `next_earnings_date` is the earliest confirmed date; `earnings_truncated` is unchanged.
- Market cap is dropped; use `avg_dollar_volume`.
- Earnings styles are expressed as filter sets in a profile. There is no composite score.
- Not built: the sector job and the scoreboard statistics (owner numbers unset).
- Tests: 311 passed, 31 skipped (the skips need PostgreSQL).
- Not verified against the real DataFeeder.
