# First Live Run Checklist (Mode C: WSL Ubuntu 24.04 & macOS)

**Purpose:** Every owner credential, token, profile, and policy number required to take a fresh **v2.1 Mode C** install (`/opt/FinnDaemon-2.1` + `~/FinnDaemon`) from zero settings to:
1. Screener generating and grading ideas (**Objective 1**),
2. Desk evaluating Screener ideas and your submitted tickers via LLM host or another configured host (**Objective 2**), and
3. Registrar-Hub shadow-tracking, grading, and computing the go-live gate (**Objective 3**).

**Rule D2 (Mechanism vs Politics):** No value is supplied or defaulted by this document. Every `<PLACEHOLDER>` below is **your** choice; unset keys cause the owning component to refuse and name the missing key.

> **Physical paths required for `--file`:** Every service refuses a `--file` path that contains `..` or a symlink in any ancestor. Because `/opt/FinnDaemon` is a symlink to `/opt/FinnDaemon-<VERSION>`, always pass the physical versioned directory (`PFX=/opt/FinnDaemon-2.1`) to `--file` and `*_token_file` settings.

---

## Stage 0. Prerequisites, Prefix Variables & Daemon Health

```bash
export PFX="/opt/FinnDaemon-2.1"          # physical Server prefix (never /opt/FinnDaemon for --file)
export WS="$HOME/FinnDaemon"              # Workstation prefix
export PATH="/opt/FinnDaemon/bin:$WS/bin:$PATH"
```

1. **(WSL / Ubuntu with LLM host only — Decision 56)** Install the private LLM host CA certificate into Ubuntu's system trust store so Python `urllib` inside the Desk verifies TLS without disabling certificate checks:
   ```bash
   sudo cp ~/.config/opencode/certs/<LLM_HOST_CA>.crt /usr/local/share/ca-certificates/<LLM_HOST_CA>.crt
   sudo update-ca-certificates
   ```
2. **Start all Mode C daemons and verify health:**
   ```bash
   finndaemon start
   finndaemon check
   ```
   Expected before configuration: PostgreSQL and all 8 daemons (`8704`, `8714`, `8703`, `8701`, `8705`, `8707`, `8708`, `8706`) are up; Screener shows `WARN: no active profile yet`.

---

## Stage 1. EventHub Kinds & Publish Tokens (`8704` & Private `8714`)

Register the event kinds before Screener or Registrar-Hub attempt to drain their outboxes (`<TTL>` is whole days `1d`..`90d`):

```bash
# 1. Server EventHub (port 8704): Screener kinds + publish token
eventhub --home "$PFX/var/eventhub" kinds add eod_closed     --keys as_of,symbols_with_bar,universe_size --sources screener
eventhub --home "$PFX/var/eventhub" kinds add idea_published --keys idea_id,horizon,strategy,asset_class,profile,url --sources screener
eventhub --home "$PFX/var/eventhub" kinds add idea_graded    --keys idea_id,horizon_days,excess_bp,url --sources screener
eventhub --home "$PFX/var/eventhub" kinds add price_drop     --keys price,prev_close,change_bp,level,quote_ts,list --sources screener
eventhub --home "$PFX/var/eventhub" kinds add ticker_status  --keys symbol,status,reason --sources screener

eventhub --home "$PFX/var/eventhub" tokens create screener-publish \
  --scopes publish --source screener --ttl <TTL> \
  --file "$PFX/etc/secrets/screener/eventhub-publish.token"

# 2. Server EventHub (port 8704): Registrar-Hub kinds + publish token
eventhub --home "$PFX/var/eventhub" kinds add thesis_published --keys thesis_id,ticker,horizon_class,strategy,origin,url --sources registrar
eventhub --home "$PFX/var/eventhub" kinds add thesis_updated   --keys thesis_id,ticker,status,url --sources registrar

eventhub --home "$PFX/var/eventhub" tokens create registrar-hub-publish \
  --scopes publish --source registrar --ttl <TTL> \
  --file "$PFX/etc/secrets/registrar-hub/eventhub-publish.token"
```

---

## Stage 2. DataFeeder (`8703`) & NewsFeeder (`8701`) Sources, Lists & Backfill

*(Stop a feeder daemon around `collect once` / `collect backfill` if it holds the single-writer lock, then start it again.)*

1. **Provider keys (mode 600, typed or copied by you — never on a command line):**
   - `$PFX/etc/secrets/datafeeder/eodhd.token` (and optional `tiingo.token`)
   - `$PFX/etc/secrets/newsfeeder/eodhd.token` (and optional `finnhub.token`)

2. **NewsFeeder contact, domains & sources:**
   ```bash
   newsfeeder --home "$PFX/var/newsfeeder" contact set <YOUR_CONTACT_EMAIL>
   newsfeeder --home "$PFX/var/newsfeeder" domains allow <NEWS_HOST>
   newsfeeder --home "$PFX/var/newsfeeder" sources enable <SOURCE_NAME> --interval <SECONDS>
   ```

3. **DataFeeder domains, providers, levels & required Screener lists (`benchmarks`, `universe`, `priority`):**
   ```bash
   datafeeder --home "$PFX/var/datafeeder" domains allow <PRICE_HOST>
   datafeeder --home "$PFX/var/datafeeder" providers enable <PROVIDER> --interval <SECONDS> --backfill-days <DAYS>

   datafeeder --home "$PFX/var/datafeeder" levels adopt scan
   datafeeder --home "$PFX/var/datafeeder" levels set scan --interval <SECONDS>

   for L in benchmarks universe priority; do
     datafeeder --home "$PFX/var/datafeeder" lists create "$L"
     datafeeder --home "$PFX/var/datafeeder" lists set-level "$L" scan
   done
   datafeeder --home "$PFX/var/datafeeder" lists add benchmarks <BENCHMARK_SYMBOL>
   datafeeder --home "$PFX/var/datafeeder" lists add universe <SYM_1> <SYM_2> ...
   datafeeder --home "$PFX/var/datafeeder" lists add priority <SYM_1> <SYM_2> ...
   ```
   Run an initial collection/backfill so `<BENCHMARK_SYMBOL>` and covered symbols have at least **252 daily bars** (required by Screener's strict 52-week window keys).

---

## Stage 3. Inter-Service Read Tokens (Physical Paths Only)

Create any read tokens not already created by the installer (`--ttl <TTL>` is required, `1d`..`90d`):

```bash
# Screener's DataFeeder & optional NewsFeeder read tokens
datafeeder --home "$PFX/var/datafeeder" tokens create screener --ttl <TTL> \
  --file "$PFX/etc/secrets/screener/datafeeder.token"
newsfeeder --home "$PFX/var/newsfeeder" tokens create screener --scopes read:untrusted --ttl <TTL> \
  --file "$PFX/etc/secrets/screener/newsfeeder.token"

# Registrar-Hub's & personal Registrar's DataFeeder read tokens
datafeeder --home "$PFX/var/datafeeder" tokens create registrar-hub --ttl <TTL> \
  --file "$PFX/etc/secrets/registrar-hub/datafeeder.token"
datafeeder --home "$PFX/var/datafeeder" tokens create registrar-personal --ttl <TTL> \
  --file "$WS/etc/secrets/registrar/datafeeder.token"

# Desk's four feeder read tokens (Decision 1e)
datafeeder --home "$PFX/var/datafeeder" tokens create desk --ttl <TTL> \
  --file "$PFX/etc/secrets/desk/datafeeder.token"
newsfeeder --home "$PFX/var/newsfeeder" tokens create desk --scopes read:untrusted --ttl <TTL> \
  --file "$PFX/etc/secrets/desk/newsfeeder.token"
screener --home "$PFX/var/screener" tokens create desk --ttl <TTL> \
  --file "$PFX/etc/secrets/desk/screener.token"
REGISTRAR_HOME="$PFX/var/registrar-hub" registrar --plane hub token create desk --ttl <TTL> \
  --file "$PFX/etc/secrets/desk/registrar-hub.token"

# Predictor's Registrar-Hub & Screener read tokens
REGISTRAR_HOME="$PFX/var/registrar-hub" registrar --plane hub token create predictor --ttl <TTL> \
  --file "$PFX/etc/secrets/predictor/hub.token"
screener --home "$PFX/var/screener" tokens create predictor --ttl <TTL> \
  --file "$PFX/etc/secrets/predictor/screener.token"
```

---

## Stage 4. Screener Settings & Profile (`8705`)

1. **Client & outbox settings:**
   ```bash
   screener --home "$PFX/var/screener" config set datafeeder.url http://127.0.0.1:8703
   screener --home "$PFX/var/screener" config set datafeeder.token_file "$PFX/etc/secrets/screener/datafeeder.token"
   screener --home "$PFX/var/screener" config set newsfeeder.url http://127.0.0.1:8701
   screener --home "$PFX/var/screener" config set newsfeeder.token_file "$PFX/etc/secrets/screener/newsfeeder.token"
   screener --home "$PFX/var/screener" config set eventhub.url http://127.0.0.1:8704
   screener --home "$PFX/var/screener" config set eventhub.token_file "$PFX/etc/secrets/screener/eventhub-publish.token"
   screener --home "$PFX/var/screener" config set http.timeout_s <TIMEOUT_S>
   screener --home "$PFX/var/screener" config set http.max_calls_per_minute <MAX_CALLS_PER_MIN>
   screener --home "$PFX/var/screener" config set outbox.cap <OUTBOX_CAP>
   ```

2. **Author and activate your Screener profile JSON** (`screener profile example` shows structure only — never adopt an example without setting your own thresholds; decimals are strings, no JSON floats):
   - Required sections:
     - `name`: profile identifier
     - `eod`: `benchmark`, `completeness_pct` (`1..100`), `not_before_ny` (`HH:MM`), `min_bars`
     - `snapshot`: `ema_fast` (`20`), `ema_slow` (`50`), `atr_window` (`15`), `adv_window` (`20`), `relvol_window` (`20`), optional `holidays`
     - `pipelines.swing`: `enabled`, `universe_list`, `horizons` (e.g. session counts `<= 15`), `strategies` (each: `name`, `asset_class`, `direction: "long"`, `filters`, `rank_by`, `max_ideas`)
     - `pipelines.longterm`: `enabled: false`, `universe_list`, `horizons`, `strategies: []`
     - `grade`: `benchmarks` (`{"STOCK": "<SYM>", "ETF": "<SYM>"}`), `split_tolerance_bp`, `max_wait_sessions`
     - `drop`: `levels_bp` (ascending positive ints), `window` (`tz`, `open`, `close`), `max_quote_age_min`
   ```bash
   screener --home "$PFX/var/screener" profile validate /path/to/my_screener_profile.json
   HASH="$(screener --home "$PFX/var/screener" profile set /path/to/my_screener_profile.json)"
   screener --home "$PFX/var/screener" profile use "$HASH"
   screener --home "$PFX/var/screener" doctor
   screener --home "$PFX/var/screener" run --dry-run
   screener --home "$PFX/var/screener" run
   ```

---

## Stage 5. Registrar-Hub Owner Settings (`8707`)

All 9 keys in `registrar.hub_settings` have no defaults; unset keys keep the go-live gate closed (`paper only`) and block `ingest` / `stats`:

```bash
export REGISTRAR_HOME="$PFX/var/registrar-hub"

registrar --plane hub settings set calendar_symbol           <BENCHMARK_SYMBOL>
registrar --plane hub settings set max_filing_lag_sessions   <WHOLE_NUMBER_GE_0>
registrar --plane hub settings set min_sample_size           <WHOLE_NUMBER_GE_1>
registrar --plane hub settings set confidence_level          <DECIMAL_0.5_TO_LT_1>
registrar --plane hub settings set bootstrap_seed            <WHOLE_NUMBER_GE_0>
registrar --plane hub settings set bootstrap_resamples       <WHOLE_NUMBER_100_TO_200000>
registrar --plane hub settings set gate_min_closed_filled    <WHOLE_NUMBER_GE_1>
registrar --plane hub settings set gate_min_span_days        <WHOLE_NUMBER_GE_1>
registrar --plane hub settings set gate_min_mean_excess_pct  <DECIMAL_PCT>

registrar --plane hub settings show
registrar --plane hub doctor
```

---

## Stage 6. Desk Schema, Validator Profile, LLM host Hosts & Dry Run (`8706`)

1. **Install the Desk PostgreSQL schema as `desk_owner`** (`pg_owner.dsn` is intentionally never stored on disk; pass the owner DSN once in the environment):
   ```bash
   DESK_PG_DSN_OWNER="postgresql://desk_owner@127.0.0.1:<PGPORT>/desk" \
     desk --home "$PFX/var/desk" schema install
   ```

2. **Create and activate your Validator profile JSON** (exact 8 keys in `Desk/src/desk/profile.py`; money/ratios/percentages as decimal strings, no JSON floats; V3 max time-stop of 15 sessions is fixed by the blueprint):
   ```json
   {
     "text_max_chars": <INT_GE_1>,
     "list_max_items": <INT_GE_1>,
     "max_entry_valid_sessions": <INT_GE_1>,
     "max_entry_dist_pct": "<DEC_GE_0>",
     "stop_atr_min": "<DEC_GE_0>",
     "stop_atr_max": "<DEC_GE_STOP_ATR_MIN>",
     "min_risk_reward": "<DEC_GE_0>",
     "min_avg_dollar_volume": "<DEC_GE_0>"
   }
   ```
   ```bash
   VHASH="$(desk --home "$PFX/var/desk" profile set /path/to/my_validator_profile.json)"
   desk --home "$PFX/var/desk" profile use "$VHASH"
   desk --home "$PFX/var/desk" profile show
   ```

3. **Configure Analyst & Counsel hosts (LLM host `api` mode, Rule F2 requires two distinct vendor IDs):**
   Either run `/opt/FinnDaemon/share/libexec/deskhosts.sh` interactively (writes `analyst.token` and `counsel.token` at mode 600), or configure explicitly:
   ```bash
   # Write bearer token files at mode 600 (never echo a real key in shell history; read hidden from tty):
   ( umask 077; IFS= read -rs -p "Analyst API key: " K && printf '%s\n' "$K" > "$PFX/etc/secrets/desk/analyst.token"; echo )
   ( umask 077; IFS= read -rs -p "Counsel API key: " K && printf '%s\n' "$K" > "$PFX/etc/secrets/desk/counsel.token"; echo )

   desk --home "$PFX/var/desk" settings set analyst_host api
   desk --home "$PFX/var/desk" settings set counsel_host api
   desk --home "$PFX/var/desk" settings set analyst_vendor <VENDOR_A>
   desk --home "$PFX/var/desk" settings set counsel_vendor <VENDOR_B>
   desk --home "$PFX/var/desk" settings set host.analyst.model <MODEL_A>
   desk --home "$PFX/var/desk" settings set host.counsel.model <MODEL_B>
   desk --home "$PFX/var/desk" settings set host.analyst.endpoint https://<LLM_HOST>/v1/chat/completions
   desk --home "$PFX/var/desk" settings set host.counsel.endpoint https://<LLM_HOST>/v1/chat/completions
   desk --home "$PFX/var/desk" settings set host.analyst.credential_file "$PFX/etc/secrets/desk/analyst.token"
   desk --home "$PFX/var/desk" settings set host.counsel.credential_file "$PFX/etc/secrets/desk/counsel.token"
   desk --home "$PFX/var/desk" settings set host.analyst.time_limit_seconds <SECONDS_A>
   desk --home "$PFX/var/desk" settings set host.counsel.time_limit_seconds <SECONDS_B>
   ```

4. **Wire the four Server services into the Desk:**
   ```bash
   desk --home "$PFX/var/desk" settings set feeder_url.DataFeeder    http://127.0.0.1:8703
   desk --home "$PFX/var/desk" settings set feeder_url.NewsFeeder    http://127.0.0.1:8701
   desk --home "$PFX/var/desk" settings set feeder_url.Screener      http://127.0.0.1:8705
   desk --home "$PFX/var/desk" settings set feeder_url.Registrar-Hub http://127.0.0.1:8707

   desk --home "$PFX/var/desk" settings set feeder_token_file.DataFeeder    "$PFX/etc/secrets/desk/datafeeder.token"
   desk --home "$PFX/var/desk" settings set feeder_token_file.NewsFeeder    "$PFX/etc/secrets/desk/newsfeeder.token"
   desk --home "$PFX/var/desk" settings set feeder_token_file.Screener      "$PFX/etc/secrets/desk/screener.token"
   desk --home "$PFX/var/desk" settings set feeder_token_file.Registrar-Hub "$PFX/etc/secrets/desk/registrar-hub.token"
   ```

5. **Set notional token prices (`> 0` required even on a flat-fee farm so budget caps bind — Decision 2a) and run the mandatory Dry Run (D36):**
   ```bash
   desk --home "$PFX/var/desk" settings set price_in_per_mtok.<VENDOR_A>  "<DEC_GT_0>"
   desk --home "$PFX/var/desk" settings set price_out_per_mtok.<VENDOR_A> "<DEC_GT_0>"
   desk --home "$PFX/var/desk" settings set price_in_per_mtok.<VENDOR_B>  "<DEC_GT_0>"
   desk --home "$PFX/var/desk" settings set price_out_per_mtok.<VENDOR_B> "<DEC_GT_0>"

   # Mandatory shell-only dry run: files nothing, measures real token usage & p95 cost on <SAMPLE_N> candidates
   desk --home "$PFX/var/desk" run --dry-run --sample <SAMPLE_N>
   ```

6. **Set Desk budgets, caps, candidate limits, quotas & retention from your measured dry-run figures:**
   ```bash
   desk --home "$PFX/var/desk" settings set per_call_max_cost           "<DEC_GE_0>"
   desk --home "$PFX/var/desk" settings set per_run_cap                 "<DEC_GE_0>"
   desk --home "$PFX/var/desk" settings set cap.system.<VENDOR_A>       "<DEC_GE_0>"
   desk --home "$PFX/var/desk" settings set cap.submission.<VENDOR_A>   "<DEC_GE_0>"
   desk --home "$PFX/var/desk" settings set cap.system.<VENDOR_B>       "<DEC_GE_0>"
   desk --home "$PFX/var/desk" settings set cap.submission.<VENDOR_B>   "<DEC_GE_0>"
   desk --home "$PFX/var/desk" settings set max_candidates_system       <INT_GE_0>
   desk --home "$PFX/var/desk" settings set max_candidates_submission   <INT_GE_0>
   desk --home "$PFX/var/desk" settings set revision_rounds_max         <INT_0_TO_2>
   desk --home "$PFX/var/desk" settings set quota_per_user              <INT_GE_1>
   desk --home "$PFX/var/desk" settings set quota_window_hours          <INT_GE_1>
   desk --home "$PFX/var/desk" settings set retention_days              <INT_GE_1>

   DESK_PG_DSN_OWNER="postgresql://desk_owner@127.0.0.1:<PGPORT>/desk" \
     desk --home "$PFX/var/desk" settings check

   # Enable user submissions once admission check passes, then restart intake to apply:
   DESK_PG_DSN_OWNER="postgresql://desk_owner@127.0.0.1:<PGPORT>/desk" \
     desk --home "$PFX/var/desk" settings set submissions_enabled true
   finndaemon restart desk
   ```

---

## Stage 7. Workstation User Tokens (`finn user add`) & Personal Portfolio Rules

1. **Provision your 8 Workstation tokens** (requires `DESK_PG_DSN_OWNER` for Desk's token admission check against your dry-run p95):
   ```bash
   export FINN_HOME="$WS/var/finn"
   FINN_AGENT_ROLE=owner \
   DESK_PG_DSN_OWNER="postgresql://desk_owner@127.0.0.1:<PGPORT>/desk" \
     finn user add <USERNAME> --ttl <TTL> --out "$FINN_HOME/secrets"
   ```

2. **Write `$FINN_HOME/config.json` (Mode L loopback URLs, without `/v1`):**
   ```json
   {
     "bases": {
       "datafeeder": "http://127.0.0.1:8703",
       "newsfeeder": "http://127.0.0.1:8701",
       "screener":   "http://127.0.0.1:8705",
       "eventhub":   "http://127.0.0.1:8704",
       "desk":       "http://127.0.0.1:8706",
       "registrar":  "http://127.0.0.1:8707",
       "predictor":  "http://127.0.0.1:8708"
     }
   }
   ```

3. **Define your personal portfolio rules** in `$FINN_HOME/portfolios/<PORTFOLIO_NAME>.json` (mode 600, stays on Workstation, never sent to Server; decimals as strings, basis points/sessions as integers):
   ```json
   {
     "currency": "<ISO_4217>",
     "equity": "<DEC>",
     "cash": "<DEC>",
     "fee_per_order": "<DEC>",
     "max_risk_per_trade_bp": <INT>,
     "max_position_value": "<DEC>",
     "max_position_pct_bp": <INT>,
     "max_sector_pct_bp": <INT_OPTIONAL>,
     "min_risk_reward": "<DEC>",
     "horizon_class": "SWING",
     "max_horizon_sessions": <INT>,
     "instruments": ["STOCK", "ETF"],
     "quote_stale_after_minutes": <INT>
   }
   ```

4. **After a Server reinstall, re-mint every Workstation token (fixed
   2026-12-22).** A Mode C reinstall recreates each service's auth store,
   so tokens minted against the old install answer `401 invalid token`
   (first symptom: `theses_list` unauthenticated). Re-mint each one
   against the new instance home; EventHub caches tokens at startup, so
   restart it after minting (the others read per call):
   ```bash
   PFX=/opt/FinnDaemon-2.1                    # physical prefix, see note above
   REGISTRAR_HOME="$PFX/var/registrar-hub" \
     registrar --plane hub token create op-hub \
       --ttl 30d --file "$PFX/etc/secrets/registrar/op-hub.token"
   eventhub --home "$PFX/var/eventhub" --instance default tokens create op-eh \
     --scopes read --ttl 30d --file "$PFX/etc/secrets/eventhub/op-eh.token"
   finndaemon restart eventhub                # 8704 caches tokens at startup
   # copy the new token values into $FINN_HOME/secrets/<service>.token
   # (mode 600, single value per file); keep the dead ones as
   # <service>.token.dead-<YYYYMMDD> — never delete live tokens
   ```
   The legacy `~/.analysts/secrets/*.token` from a pre-reinstall home are
   dead the same way; the running Operator on this box reads `~/.analysts`,
   so re-mint there too when the Operator still uses that home.
5. **Scope check (fixed 2026-12-22):** the Operator's screener token must
   carry `read,request` (exactly what `finn user add` mints, see
   `Analysts/src/finn/users.py` SERVICES). A `read`-only token answers
   `403 missing scope: request` on `POST /v1/ticker-requests` — that is
   the Operator's only ticker-list write (`finn ticker request SYM`,
   IF-B7); list membership itself stays CLI-only with the writer lock
   (D32), requests are the Operator path (D71/D75). Symptom before the
   fix: `finn ticker request` exits 1 with "the Server answered HTTP
   403 (forbidden)". Verified after re-mint: `finn ticker request QQQ`
   -> {"requested": "QQQ"}, then the hourly `screener-fetch` cron pulled
   QQQ bars (`/v1/bars/QQQ` answers; request stays `pending` until an
   owner approves it into a list — manual approval is D71).
6. **Named list groups for the Operator (D80, added 2026-12-22).** The
   owner's "watchlist"/"favorites" are DataFeeder lists with exactly
   those names; create them once at the feeder CLI (owner action):
   ```bash
   datafeeder --home "$PFX/var/datafeeder" --instance default lists create watchlist --description "the owner's watchlist group"
   datafeeder --home "$PFX/var/datafeeder" --instance default lists create favorites --description "the owner's favorites group"
   ```
   To let the Operator add/remove tickers in those groups
   (`finn list add|rm LIST SYMBOL`, D80), add a `local_clis` block to
   the Workstation's `$FINN_HOME/config.json` (Mode C only; the
   feeders stay GET-only over REST, so the write runs the feeder's
   own CLI as an argv list):
   ```json
   "local_clis": {
     "datafeeder": {"bin": "$PFX/lib/DataFeeder/.venv/bin/datafeeder",
                    "home": "$PFX/var/datafeeder", "instance": "default"}
   }
   ```
   (physical `$PFX` paths). On a Mode R Workstation there is no such
   block and the command refuses; use `finn ticker request` there.

---

## Stage 8. Predictor Settings (`8708`)

```bash
predictor --home "$PFX/var/predictor" config set hub.url                  http://127.0.0.1:8707
predictor --home "$PFX/var/predictor" config set hub.token_file           "$PFX/etc/secrets/predictor/hub.token"
predictor --home "$PFX/var/predictor" config set screener.url             http://127.0.0.1:8705
predictor --home "$PFX/var/predictor" config set screener.token_file      "$PFX/etc/secrets/predictor/screener.token"
predictor --home "$PFX/var/predictor" config set min_sample_size          <INT_GE_1>
predictor --home "$PFX/var/predictor" config set evaluation.train_months  <INT_GE_1>
predictor --home "$PFX/var/predictor" config set evaluation.test_months   <INT_GE_1>
predictor --home "$PFX/var/predictor" config set evaluation.step_months   <INT_GE_1>
predictor --home "$PFX/var/predictor" config set holdout.start            <YYYY-MM-DD>
predictor --home "$PFX/var/predictor" config set holdout.end              <YYYY-MM-DD>
predictor --home "$PFX/var/predictor" config set http.timeout_s           <TIMEOUT_S>
predictor --home "$PFX/var/predictor" config show
```

---

## Stage 9. First Real End-to-End Cycle

1. **Optional — Submit one of your own covered ticker ideas from the Workstation (Objective 2):**
   *(Requires your explicit consent after the disclosure that the symbol is sent to the Server and becomes shared if approved — WR8/WR12.)*
   ```bash
   finn submit <COVERED_SYMBOL>
   ```

2. **Run the Desk on Screener ideas + queued submissions:**
   ```bash
   desk --home "$PFX/var/desk" run --max-candidates <MAX_N>
   ```

3. **Ingest Desk bundles into Registrar-Hub, publish events, shadow-track & snapshot the go-live gate (Objective 3):**
   ```bash
   REGISTRAR_HOME="$PFX/var/registrar-hub" registrar --plane hub ingest
   EVENTHUB_URL=http://127.0.0.1:8704 \
   EVENTHUB_TOKEN_FILE="$PFX/etc/secrets/registrar-hub/eventhub-publish.token" \
   REGISTRAR_HOME="$PFX/var/registrar-hub" registrar --plane hub relay

   REGISTRAR_HOME="$PFX/var/registrar-hub" registrar --plane hub track
   REGISTRAR_HOME="$PFX/var/registrar-hub" registrar --plane hub gate-snapshot
   ```

4. **Grade due Screener ideas and update Predictor baseline scores:**
   ```bash
   screener --home "$PFX/var/screener" grade
   predictor --home "$PFX/var/predictor" score
   ```

5. **Inspect theses, fit check, and deterministic position size on the Workstation:**
   ```bash
   finn status
   finn submissions poll
   finn fit  <THESIS_ID> --portfolio <PORTFOLIO_NAME>
   finn size <THESIS_ID> --portfolio <PORTFOLIO_NAME>
   ```
   *(While the go-live gate criteria are unfulfilled, every thesis is labelled `paper only` per WR11.)*

---

## Appendix A. Owner's Chosen Policy Numbers (Recorded 2026-12-14, Decisions 59–66)

> **Note (Rule D2):** The values below are **only** the repository owner's explicitly chosen numbers from the 2026-12-14 Owner Numbers interview (`DECISIONS.md` 59–66), never code defaults. Credentials, contact email, ticker lists (`universe`, `priority`), Screener strategy filter sets, and job schedules remain to be entered by the owner at runtime.

### A.1 Installer & Token Flags (Decision 59)
- `--token-ttl 30d`
- `--min-disk-gb 15`
- Benchmark / session calendar symbol: `SPY`

### A.2 Screener Client Config & Profile Skeleton (Decision 63)
```bash
screener --home "$PFX/var/screener" config set datafeeder.url http://127.0.0.1:8703
screener --home "$PFX/var/screener" config set datafeeder.token_file "$PFX/etc/secrets/screener/datafeeder.token"
screener --home "$PFX/var/screener" config set newsfeeder.url http://127.0.0.1:8701
screener --home "$PFX/var/screener" config set newsfeeder.token_file "$PFX/etc/secrets/screener/newsfeeder.token"
screener --home "$PFX/var/screener" config set eventhub.url http://127.0.0.1:8704
screener --home "$PFX/var/screener" config set eventhub.token_file "$PFX/etc/secrets/screener/eventhub-publish.token"
screener --home "$PFX/var/screener" config set http.timeout_s 15
screener --home "$PFX/var/screener" config set http.max_calls_per_minute 90
screener --home "$PFX/var/screener" config set outbox.cap 5000
```

Screener profile envelope (fill in `pipelines.swing.strategies` with your filter sets before saving):
```json
{
  "name": "owner_swing",
  "eod": {
    "benchmark": "SPY",
    "completeness_pct": 95,
    "not_before_ny": "16:45",
    "min_bars": 252
  },
  "snapshot": {
    "ema_fast": 20,
    "ema_slow": 50,
    "atr_window": 15,
    "adv_window": 20,
    "relvol_window": 20
  },
  "pipelines": {
    "swing": {
      "enabled": true,
      "universe_list": "universe",
      "horizons": [5, 10, 15],
      "strategies": []
    },
    "longterm": {
      "enabled": false,
      "universe_list": "universe",
      "horizons": [30, 90, 180, 365],
      "strategies": []
    }
  },
  "grade": {
    "benchmarks": { "STOCK": "SPY", "ETF": "SPY" },
    "split_tolerance_bp": 50,
    "max_wait_sessions": 5
  },
  "drop": {
    "levels_bp": [300, 500, 800],
    "window": { "tz": "America/New_York", "open": "09:30", "close": "16:15" },
    "max_quote_age_min": 30
  }
}
```

### A.3 Registrar-Hub Settings (Decision 64)
```bash
export REGISTRAR_HOME="$PFX/var/registrar-hub"
registrar --plane hub settings set calendar_symbol           SPY
registrar --plane hub settings set max_filing_lag_sessions   1
registrar --plane hub settings set min_sample_size           30
registrar --plane hub settings set confidence_level          0.95
registrar --plane hub settings set bootstrap_seed            42
registrar --plane hub settings set bootstrap_resamples       10000
registrar --plane hub settings set gate_min_closed_filled    50
registrar --plane hub settings set gate_min_span_days        90
registrar --plane hub settings set gate_min_mean_excess_pct  0.50
```

### A.4 Desk Validator Profile JSON (Decision 62)
```json
{
  "text_max_chars": 600,
  "list_max_items": 6,
  "max_entry_valid_sessions": 3,
  "max_entry_dist_pct": "5.0",
  "stop_atr_min": "0.75",
  "stop_atr_max": "2.50",
  "min_risk_reward": "2.0",
  "min_avg_dollar_volume": "20000000"
}
```

### A.5 Desk LLM host Hosts, Notional Pricing & Caps (Decisions 60–61)
```bash
desk --home "$PFX/var/desk" settings set analyst_host api
desk --home "$PFX/var/desk" settings set counsel_host api
desk --home "$PFX/var/desk" settings set analyst_vendor mistral
desk --home "$PFX/var/desk" settings set counsel_vendor nvidia
desk --home "$PFX/var/desk" settings set host.analyst.model mistral-large-4
desk --home "$PFX/var/desk" settings set host.counsel.model nemotron-3.5-super-vl
desk --home "$PFX/var/desk" settings set host.analyst.endpoint https://<LLM_HOST>/v1/chat/completions
desk --home "$PFX/var/desk" settings set host.counsel.endpoint https://<LLM_HOST>/v1/chat/completions
desk --home "$PFX/var/desk" settings set host.analyst.credential_file "$PFX/etc/secrets/desk/analyst.token"
desk --home "$PFX/var/desk" settings set host.counsel.credential_file "$PFX/etc/secrets/desk/counsel.token"
desk --home "$PFX/var/desk" settings set host.analyst.time_limit_seconds 300
desk --home "$PFX/var/desk" settings set host.counsel.time_limit_seconds 300

desk --home "$PFX/var/desk" settings set price_in_per_mtok.mistral  1.00
desk --home "$PFX/var/desk" settings set price_out_per_mtok.mistral 1.00
desk --home "$PFX/var/desk" settings set price_in_per_mtok.nvidia   1.00
desk --home "$PFX/var/desk" settings set price_out_per_mtok.nvidia  1.00

# Run mandatory dry run first:
#   desk --home "$PFX/var/desk" run --dry-run --sample 3

desk --home "$PFX/var/desk" settings set per_call_max_cost         0.10
desk --home "$PFX/var/desk" settings set per_run_cap               5.00
desk --home "$PFX/var/desk" settings set cap.system.mistral        10.00
desk --home "$PFX/var/desk" settings set cap.submission.mistral    10.00
desk --home "$PFX/var/desk" settings set cap.system.nvidia         10.00
desk --home "$PFX/var/desk" settings set cap.submission.nvidia     10.00
desk --home "$PFX/var/desk" settings set max_candidates_system     10
desk --home "$PFX/var/desk" settings set max_candidates_submission 5
desk --home "$PFX/var/desk" settings set revision_rounds_max       1
desk --home "$PFX/var/desk" settings set quota_per_user            10
desk --home "$PFX/var/desk" settings set quota_window_hours        24
desk --home "$PFX/var/desk" settings set retention_days            90
```

### A.6 Predictor Settings (Decision 65)
```bash
predictor --home "$PFX/var/predictor" config set hub.url                  http://127.0.0.1:8707
predictor --home "$PFX/var/predictor" config set hub.token_file           "$PFX/etc/secrets/predictor/hub.token"
predictor --home "$PFX/var/predictor" config set screener.url             http://127.0.0.1:8705
predictor --home "$PFX/var/predictor" config set screener.token_file      "$PFX/etc/secrets/predictor/screener.token"
predictor --home "$PFX/var/predictor" config set min_sample_size          100
predictor --home "$PFX/var/predictor" config set evaluation.train_months  12
predictor --home "$PFX/var/predictor" config set evaluation.test_months   3
predictor --home "$PFX/var/predictor" config set evaluation.step_months   3
predictor --home "$PFX/var/predictor" config set holdout.start            2027-01-01
predictor --home "$PFX/var/predictor" config set holdout.end              2027-03-31
predictor --home "$PFX/var/predictor" config set http.timeout_s           15
```

### A.7 Workstation Paper Portfolio JSON (`$WS/var/finn/portfolios/main.json`, mode 600 — Decision 66)
```json
{
  "currency": "USD",
  "equity": "10000",
  "cash": "10000",
  "fee_per_order": "1.00",
  "max_risk_per_trade_bp": 100,
  "max_position_value": "1000",
  "max_position_pct_bp": 1000,
  "max_sector_pct_bp": 2500,
  "min_risk_reward": "2.0",
  "horizon_class": "SWING",
  "max_horizon_sessions": 15,
  "instruments": ["STOCK", "ETF"],
  "quote_stale_after_minutes": 30
}
```
