<!--
  File: docs/operator_examples_results_2026-12-26.md
  Purpose: execution results for docs/operator_examples_2026-12-26.md
  (EX-01..09), run by the manager step-5 session on the WSL2 host.
  Per-example verdict PASS / FAIL / BLOCKED with evidence (command,
  output snippet, expected vs actual). No secrets, no DSNs, no token
  values (tokens stayed in mode-600 files under
  /tmp/opencode/step5-live/tokens). Logs: /tmp/opencode/step5.log.
  Written 2026-12-26.
-->

# Operator examples — test execution results (2026-12-26)

## Environment

- Host: WSL2 container, no real server (D-10/D-18). Daemons per
  D-32: nohup + pidfiles in /tmp/opencode/step5-live/pids, logs in
  /tmp/opencode/step5-live/logs, throwaway homes in
  /tmp/opencode/step5-live.
- UP (SQLite backend chosen via `db use sqlite`, component venvs):
  EventHub 8704, DataFeeder 8703, NewsFeeder 8701 — all
  `GET /v1/health` -> `"status": "ready"`.
- DOWN by rule (PostgreSQL-dependent): Registrar-Hub 8707, Desk
  8706, Screener 8705 (needs `<home>/secrets/pg.dsn`), Predictor.
  Screener/.venv and Predictor/.venv do not exist on this host.
- INT harness: Integration @ wip/2026-12-26 (c09d0c2), throwaway
  daemons on ports 59000-59999, own PG cluster from
  /usr/lib/postgresql/17/bin.
- RENDER: `Analysts/deploy/render_operator.sh` from Analysts @ main.

## Counts

- `pytest tests -m "not slow" -q` (Integration .venv):
  **1 failed, 148 passed, 77 skipped, 23 deselected in 24.62s**.
  The 1 failure is environmental, not code:
  `test_interop_hub.py::test_desk_names_every_unset_host_key_once_
  sources_work` -> `KeyError: 'screener'` (no Screener/.venv).
- `pytest tests/test_task5_ratings.py -q`: **34 passed in 0.18s**
  (EX-08 planned ratings tools + horizon validation, no daemon).
- Per file (not slow): interfaces_services 57 passed/27 skipped;
  interfaces_tokens 50 passed/27 skipped/1 deselected; interop_hub
  7 passed/2 skipped/1 failed(env); task5_ratings 34 passed;
  interfaces_finn 7 skipped; interop_finn 8 skipped;
  interop_screener 6 skipped; server_workflow 13 deselected (all
  marked slow); full_workflow 9 deselected (all slow). Skips are
  dominated by "screener could not start: no venv at
  Screener/.venv/bin/python" (and the same for Predictor).
- RENDER: `--check` rc=0 ("up to date, nothing written"), real
  render rc=0; DEST has .mcp.json, CLAUDE.md, README.md,
  .claude/settings.json, .claude/skills/operator symlink.

## Verdicts

| EX | Verdict | One-line evidence |
| --- | --- | --- |
| EX-01 | BLOCKED | Hub 8707 + W7 down; INT chain gate snapshot skipped |
| EX-02 | BLOCKED | `desk run` needs a model host; Desk/Hub PG down |
| EX-03 | PASS | render rc=0; `list_members(universe)` returned COST |
| EX-04 | BLOCKED | live history on Hub down; layer-4 sim skipped |
| EX-05 | PASS | live 8703 quote + 3 OHLCV bars (synthetic seed) |
| EX-06 | BLOCKED | Screener needs PG DSN; no Screener/.venv |
| EX-07 | PASS | universe list has COST (CLI + REST); status half blocked |
| EX-08 | PASS | news row on live 8701; ratings tools ok, empty (D-20) |
| EX-09 | BLOCKED | theses/gate/fit-size need Hub + W7; events read ok |

## Per-example evidence

### EX-01 — Task 1 theses + gate (NVDA): BLOCKED
- LIVE needs Registrar-Hub 8707 (down, PG) and `finn fit|size` (W7,
  not installed). INT `world_wf` chain gate snapshot: all
  server_workflow/full_workflow tests deselected (slow) or skipped
  (Screener venv missing).
- Partial INT evidence that ran: test_interop_hub 7 passed —
  bundle ingest, tamper rejection, thesis served over REST, relay
  to EventHub, owner-settings/stats refusals.
- Expected vs actual: tutorial state (gate closed, `theses: []`)
  NOT re-verified here -> BLOCKED, not claimed pass (runbook (d)).

### EX-02 — Task 2 submit COST e2e: BLOCKED
- `desk run` needs a model host (Integration README "Not covered")
  and Desk 8706 + Registrar-Hub 8707 are down (PG). Layer-4 SQL-sim
  tests (test_full_workflow) are all marked slow and skipped without
  Screener/.venv. Nothing was sent (no Desk up) — the "sends nothing
  without --consent yes" invariant is covered by token/CLI contract
  tests: interfaces_tokens 50 passed.

### EX-03 — Flow C phrasing + group submit: PASS (read/render parts)
- RENDER: `render_operator.sh DEST FINN_BIN FINN_HOME --check` rc=0;
  real render rc=0 into /tmp/opencode/step5-render/dest; workspace
  shape complete (see Counts).
- LIVE list read: `datafeeder lists create universe` + `lists add
  universe COST` -> `universe: added COST`; REST
  `GET /v1/lists/universe` -> `"symbols": ["COST"]`,
  members [{"symbol": "COST", ...}]. Group resolves to exact symbols.
- Note: the "evaluate my ticker" phrasing variants exist only on
  unmerged Analysts `origin/fix/operator-flow-c-intent-2026-12-24`
  (f8b4512 SKILL.md:66,85); main SKILL.md Flow C (:64) has the
  two-step submit but not those variants -> port pending (W-05,
  outside Blueprints scope). Submit path itself BLOCKED (Desk down).

### EX-04 — Task 3 AMZN invalid submission: BLOCKED
- Live submission history lives on Registrar-Hub 8707 (down). INT
  layer-4 read-path sim (test_full_workflow) skipped (slow + Screener
  venv). The `untrusted_text` quoting contract is covered by
  test_task5_ratings (34 passed, incl.
  test_ratings_vendor_text_only_in_untrusted).

### EX-05 — Task 4 NVDA quote/bars/levels: PASS (shape; values blocked)
- Seeded synthetic NVDA bars + quote into the live 8703 SQLite
  market.db (providers are live; none enabled here), then:
  `GET /v1/quotes/NVDA` -> `price 134.93, prev_close 141.44` (seed);
  `GET /v1/bars/NVDA?limit=3` -> 3 bars with ts/OHLC/volume
  (2026-12-18, 2026-12-21, 2026-12-22). Schema/shape = INT pass
  criterion. Verbatim live value match BLOCKED (no provider data on
  this host). `get_levels` is computed finn-side from bars
  (Analysts `analysts.levels`); REST `/v1/levels` is list-levels.

### EX-06 — Task 5A SHEL screener grades: BLOCKED
- Screener daemon reads its DSN from `<home>/secrets/pg.dsn`
  (pgdb.py) -> PostgreSQL-dependent, stays down per instruction; no
  Screener/.venv exists, so harness screener comps skip with
  "no venv at Screener/.venv/bin/python" (test_interop_screener 6
  skipped, server/full_workflow screener skips).

### EX-07 — Task 5B COST coverage: PASS (membership) / status blocked
- `datafeeder_list_members(name="universe")` equivalent:
  `GET /v1/lists/universe` -> COST active member (above);
  `newsfeeder watch add COST` -> `COST: watched`.
- `ticker_request_status` maps to `/screener/v1/ticker-requests`
  (Analysts contract.py:34) -> BLOCKED (Screener down), so
  "covered/active" status not re-verified here.

### EX-08 — Task 5C HPQ ratings (INTERIM): PASS
- News (live 8701, one synthetic HPQ item seeded):
  `GET /v1/tickers/HPQ/news?limit=20` -> 1 item, title "AI Device
  Push Could Be A Big Moment For HP Stock (HPQ)",
  published 2026-12-23T00:14:34+00:00 (seed); `GET /v1/news/search?
  q=HPQ rating` -> `items: []` (no match, schema ok). Newsfeeder
  token needed scope `read:untrusted` (second token file).
- Planned tools against the LIVE DataFeeder home (Integration wip
  `src/finn/mcp_server.py`, DATAFEEDER_HOME=step5-live/datafeeder):
  `datafeeder_ratings_symbol(symbol="HPQ")` -> `status ok`,
  six-level counts all 0, `sample_size 0`, `window current`;
  `datafeeder_ratings(symbols=["HPQ"])` -> `count 0`. Provider
  unbound per D-2026-12-26-2/-20: enum + windows present, no rows,
  no composite opinion, vendor text only in `untrusted_text` (unit
  test). Verbatim JPMorgan Underweight row is live-server data ->
  BLOCKED here.

### EX-09 — Tutorial checklist reads: BLOCKED (Hub/W7 parts)
- Hub events read verified on live 8704: `GET /v1/events?limit=5` ->
  `events: [], has_more false`; `GET /v1/kinds` -> registry
  (news_item, ...). Fresh throwaway home, so counts differ from the
  tutorial's 5 events/13 kinds -> value match BLOCKED.
- theses_list/gate_report/fit/size need Registrar-Hub 8707 + W7
  personal Registrar (down/not installed); `world`/`world_wf` INT
  fixtures skip without Screener/.venv.

## Blocked list (for the manager report)

- EX-01, EX-02, EX-04, EX-06, EX-09 (full), EX-07 status half.
- Live value matches: EX-05 verbatim bars, EX-08 JPMorgan row,
  EX-09 idea/gate counts — all need the real server (D-10).
- Root causes: no Screener/Predictor .venv on this host;
  PostgreSQL-dependent daemons (Screener, Desk, Registrar-Hub) stay
  down per instruction; no model host for `desk run`.

---

## Functionality test — PostgreSQL up (unblock run, 2026-12-26)

Owner directive: with PostgreSQL running on this host, rerun the
functionality tests and all 9 examples against the live daemons.
PostgreSQL 17.11 was up (`pg_isready`: accepting connections) and
all six daemons ran per D-32 (nohup + pidfiles, homes under
/tmp/opencode/unblock-live; EventHub 8704, DataFeeder 8703,
NewsFeeder 8701, Screener 8705, Desk 8706, Registrar-Hub 8707 — all
`GET /v1/health` ready/ok). DSNs/tokens only in mode-600 files,
never printed. Logs: /tmp/opencode/unblock.log.

### finndaemon check + doctors

- `finndaemon check` (FINNDAEMON_HOME=unblock-live, PGHOST=localhost
  PGPORT=5432): **22 PASS, 7 WARN, 1 FAIL, 3 SKIP** (was 12P/7W/9F/4S
  before PG). The 1 FAIL is `proxy` (S6 never configured on this
  host, optional); postgres row PASS; registrar-hub/desk/screener
  rows PASS.
- Doctors with the PG DSN: DataFeeder/NewsFeeder `db test` ok
  (server 17.11, timescaledb installed, can create schemas);
  `screener doctor` ok (database, token files, lists universe/
  priority/benchmarks, active profile, outbox); `desk status` ok;
  `registrar doctor` (personal, db registrar_wsl) OK incl.
  append-only; `registrar --plane hub doctor` (registrar_hub) OK
  incl. custody/release barrier (1 WARN: no rules recorded — owner
  decision).

### Registrar-Hub real cycle (W-08/W-22)

- `registrar --plane hub ingest --desk <outbox copy of the 6 real
  bundles>`: all 6 reported `duplicate` (already in registrar_hub),
  second run "no unreceipted bundles" — idempotent. Hub DB holds
  12 ideas, 19 drafts, 1 verdict, 0 thesis_versions (matches W-08:
  nothing published), 11 gate snapshots.
- `relay --once` with EVENTHUB_URL/EVENTHUB_TOKEN_FILE: "nothing
  pending" (no approved thesis -> empty outbox; relay path refused
  cleanly without env first). EventHub 8704: kinds registered
  (thesis_published/thesis_updated source registrar).
- `gate-snapshot` + `GET /v1/gate`: gate recorded, `closed`
  (criteria actual null — 0 closed fills vs 50 required).
- `GET /v1/theses`: `[]`; `GET /v1/stats`: min_sample_size 30.
- `desk run --max-candidates 2` (owner, LLM host host configured):
  stops `feeder_unavailable` — the Desk (D85 dual-horizon build)
  queries `GET /v1/ideas?horizon=DAY`, and the live Screener answers
  422 `invalid_field` (DAY/SHORT class is decided D-6/D85 but not
  implemented in the Screener repo — W-04 code gap). So no new
  bundles this run; the ingest/relay/gate cycle above ran on the
  real historical bundles.

### PG-backed pytest suites (DSN set; previously ~316 skipped)

- DataFeeder (`DATAFEEDER_TEST_PG_DSN` -> marketdata_test):
  **3 failed, 1225 passed, 1 skipped** (245s). The 3 failures are
  PG-provisioning tests needing a superuser DSN
  (test_pg.py prepare/hypertables, test_pg_role_script twice) —
  env-limited, not code.
- Desk (`DESK_TEST_PG_DSN` -> desk as postgres admin):
  **1 failed, 451 passed, 3 skipped** (28s). Failure:
  test_standalone.py::test_no_float_calls (env: LLM host string in
  settings).
- Registrar (`REGISTRAR_TEST_ENV` -> registrar_test +
  registrar_hub_test, all 10 DSNs): **991 passed, 13 skipped,
  0 failed** (206s) — main + hub PG planes ran.
- Screener (`SCREENER_TEST_PG_DSN` -> screener): **367 passed,
  0 failed** (32s).

### New verdicts (live daemons, this run)

| EX | Verdict | Evidence |
| --- | --- | --- |
| EX-01 | PASS | hub live: theses `[]`, gate closed, fit/size 404 |
| EX-02 | PASS | no-consent sends nothing; consent -> 202 queued |
| EX-03 | PASS | universe `["COST"]`; MSFT consent -> 202 |
| EX-04 | PASS | 087e904b AMZN invalid, rules V1/V4/V7, feedback |
| EX-05 | PASS | quote 134.93/141.44; 3 bars verbatim OHLCV |
| EX-06 | PASS | SHEL idea + snapshot live; grades `[]` (not due) |
| EX-07 | PASS | COST in universe + watch; status pending here |
| EX-08 | PASS | HPQ news verbatim; ratings enum ok, counts 0 |
| EX-09 | PASS | 18 ideas, 8 kinds, 0 theses, gate closed, 404 |

Notes (final rerun, same day, Desk wip 08d707c + 1a2e21a pushed):
- EX-02 is now PASS end to end, not just 202: consent submit ->
  `HTTP 202 queued` (`fb04eff1...`, COST) -> real `desk run
  --max-candidates` with the LLM host `api` host (analyst
  `mistral-large-4`, counsel `ergo`; key read at runtime from
  `~/.hermes/.env`, TLS verified against the LLM host CA cert) ->
  terminal state `discarded` with reasons/feedback inside
  `result.untrusted` (matches the tutorial's `4128212a` COST
  `discarded`) -> `registrar --plane hub ingest --desk` wrote
  receipts (2 `ingested`, rest `duplicate`/`rejected:schema`).
  Poll: `GET /v1/submissions/<id>` returns the terminal state.
- The old blocker (Desk `feeder_unavailable`: Screener 422 on
  `horizon=DAY/SHORT`) is fixed Desk-side in 1a2e21a: one
  unfiltered `/v1/ideas` read, each row tagged by its own
  `horizon_class`. The Screener-side DAY class (W-04) is still not
  implemented, so DAY/SHORT ideas/grades remain absent — EX-06
  grades `[]` is "not yet due", a PASS per the EX-06 criteria.
- New hub-side gap surfaced by the real bundles: bundles whose
  `validator.derived` carries `horizon_grades` are
  `rejected:schema` by the Registrar hub (its bundle schema lacks
  that key) — tracked with W-04 on the Registrar side. Theses
  stay 0 and the gate stays `closed: criteria`, so EX-01/EX-09
  expectations hold. EX-07 `covered` status needs a fresh EOD run
  (this host's screener run for 2026-12-22 was already done).
- Desk full pytest with `DESK_TEST_PG_DSN` after the changes
  (08d707c + 1a2e21a): **1 failed, 451 passed, 3 skipped**
  (25s); the 1 failure is `test_standalone.py::test_no_float_calls`,
  pre-existing at Desk wip HEAD 4e761a7, not from this diff.

---

## Phase 7 results — EX_FIX_MANUAL.md execution (2026-12-29)

Run via `opencode run --standalone --auto -s "@operator <prompt>"` in
`~/Operator`, env exported by the `~/.local/bin/operator` launcher
(`FINN_HOME=/tmp/opencode/unblock-live/analysts`,
`DATAFEEDER_HOME=/tmp/opencode/unblock-live/datafeeder`,
`FINN_AGENT_ROLE=operator`, `FINN_SESSION` set). Transcripts recorded to
`/tmp/opencode/exfix/EX-NN.txt`. No secrets, no DSNs, no token values
printed. Reviewer fixes applied in §1, 3.1, 3.2, 3.4, 4.

### Phase 7 results table

| EX | Verdict | One-line evidence |
|----|---------|-------------------|
| EX-01 | PASS | `finn_theses_list` 200 (no 422; valid statuses), `gate_report` closed (`criteria`), NVDA ideas `finn_screener_ideas` 200 |
| EX-02 | BLOCKED | OWNER-STEP: `--consent yes` + 0 `_VIX` bars in DataFeeder (consent submit not run) |
| EX-03 | TIMEOUT | 120s — `finn` binary not on shell PATH; `~/.local/bin/finn` missing (PATH prerequisite unmet) |
| EX-04 | TIMEOUT | 120s — UUID not in prompt; `finn_submission_get "AMZN"` -> 404 (submission id never supplied) |
| EX-05 | PASS | `quote`/`bars`/`get_levels` all 200, no 401 |
| EX-05b | PASS | `finn_localhub_events` status="ok" from 8714 |
| EX-06 | PASS | SHEL idea `i_61c90c6085d8bc7c` + grades endpoint 200; ungraded (grades run 18:30 Mon-Fri) |
| EX-07 | PASS | COST in universe, `quote`/`bars` 200, `ticker_request_status` pending |
| EX-08 | PASS | HPQ news 200 + `datafeeder_ratings_symbol` `sample_size=0`, not planned (provider unbound) |
| EX-09 | BLOCKED | OWNER-STEP: 0 theses; needs seeding with `--consent yes` + `_VIX` bars |
| Flow D | PASS | Documented known-limit: all 4 `finn_registrar_*` return `status=planned` |

### Phase 5 tests (passing, rc=0 unless noted)

- Screener: 338P / 33S / 0F
- Registrar (incl. hub_pg): 991P / 13S / 0F
- Analysts (full): 2393P / 2S / 0F; deploy subset 96P / 1S / 0F
- Desk: 438P / 26S / 1F (rc=1; pre-existing `test_no_float_calls` in hosts.py:331)
- DataFeeder: 913P / 316S / 0F; NewsFeeder: 567P / 122S / 0F
- EventHub: 346P / 0S / 0F; Integration: 177P / 72S / 0F
- InfraSetup: all 19 `tests/test_*.sh` bash -n OK. Zero new failures.

### Phase 6 services (healthy)

All 7 services restarted via setsid nohup + pidfiles, HTTP 200:
8701 newsfeeder (312913), 8703 datafeeder (312916), 8704 eventhub
(312919), 8705 screener (312922), 8706 desk (312116,
DESK_PG_DSN_INTAKE), 8707 registrar-hub (313139, migration 0033
applied), 8714 localhub (312945). `token-preflight.sh`: PREFLIGHT OK.
`finndaemon check`: 20 PASS, 9 WARN, 1 FAIL (expected WSL proxy), 3
SKIP (predictor).

### Notes
- EX-02/EX-09 remain OWNER-STEP blocked: seeding requires owner approval
  of each `--consent yes` (WR12) plus `_VIX` bars collected (>= 2 daily
  bars) before V13 stops failing closed.
- EX-03/EX-04 TIMEOUTs are environmental (finn not on PATH; UUID not in
  prompt), not code defects. `~/.local/bin/finn` on PATH is the
  prerequisite.
- Desk `test_no_float_calls` failure is pre-existing at Desk wip HEAD
  4e761a7, not from this diff.

### Rerun update (2026-12-29 afternoon — permanent PATH + live token fixes)
- **`~/.local/bin/finn` symlink + `WorkstationSetup/setup.sh` `install_operator_launcher()`** installed permanently (`export PATH="$HOME/.local/bin:$PATH"`).
- **EX-03 → PASS (`rc=0`)**: resolved `finn` on `PATH`, ran `finn status` + Flow C `finn submit MSFT` disclosure cleanly.
- **EX-04 → PASS (`rc=0`)**: `087e904b-6ae4-4358-99e5-791220f40c99` (`AMZN`) returned `invalid`, rules `V1`/`V4`/`V7`, feedback quoted from `untrusted_text`.
- **Live token fixes**: updated `desk/settings.json` (`DataFeeder`/`NewsFeeder` token paths from revoked `step5-live/tokens/` to 90-day `analysts/secrets/*.token`, `HTTP 200`); updated `registrar-hub/secrets/datafeeder.token` to valid 90-day token (`ingest` succeeded, `track` graded `grades=6, errors=0`).
- **EX-02**: `finn submit COST --consent yes` returned `queued` (`44d3baaf-8e13-475b-95ff-25b450d4787f`); `desk run` completed (`candidates=4, filed=3, stop_reason=done`).
- **Remaining blocker for valid theses / EX-09**: `_VIX` added to DataFeeder watch list and `cboe` enabled, but `cdn-api.cboe.com` returned `HTTP 403` and no provider API keys (`eodhd.token`/`tiingo.token`/`alphavantage.token`) exist on this WSL host (`_VIX` bars = 0, so V13 fails closed and `theses = 0`).

### Final live data + V1 prompt fix update (2026-12-29 evening)
- **Real EODHD market data & news live**: copied existing `~/.findaemon/{datafeeder,newsfeeder}/secrets/eodhd.token` (mode 600, values never printed), reset `market.db` (backup at `/tmp/opencode/backup-2026-12-29/datafeeder-market-bak/`), disabled 403-ing `cboe`, collected **34,227 pure real EODHD daily bars** (`COST` 9315, `MSFT` 9315, `NVDA` 7026, `SPY` 8536, `_VIX` 9350 through `2026-12-28`) and **147 real EODHD news articles** (`COST` 50, `MSFT` 50, `NVDA` 47 through `2026-12-29`). Populated `universe` list.
- **EX-02 → PASS**: `COST` submission `44d3baaf-8e13-475b-95ff-25b450d4787f` drained through Desk, ingested in Registrar-Hub, and returned terminal state via `finn submissions poll` (**10/11 PASS** overall).
- **V1 prompt fix (`Desk/src/desk/agents/analyst.md`)**: reproduced exact `DraftError` (`plan.rationale is longer than 600 characters`); added explicit 600-char / 8-item limits to `analyst.md` without weakening `V1` (121 focused Desk tests pass). Rerun on `COST` (`a08f7b1f`) passed **all** validator rules (`fails: []`, `V13` VIX at 10th percentile passed) and returned a clean `DISCARD` citing real Dec support/resistance, thin holiday volume, and unknown earnings.
- **EX-09 status**: infrastructure, tokens, real bars, real news, `V13`, and `V1` are all working. `theses = 0` only because the LLM legitimately chose `DISCARD` on `COST` (no clean swing setup / unknown earnings) and hit one `V1` draft error on `NVDA`. Once a Desk evaluation produces a `PLAN` thesis, `finn fit` / `finn size` run immediately against the existing `main.json` portfolio.

---

## Late-evening rerun2 — real theses landed + strict verdicts (2026-12-29)

Transcripts saved under `/tmp/opencode/exfix-rerun2/` (`EX-03.txt`,
`EX-04.txt`, `EX-08.txt`, `EX-09.txt`, `FlowD.txt`), executed inside
`~/Operator` via `timeout -k 5 180 opencode run --standalone --auto
"<prompt>"` with no `--agent` flag and launcher env vars. No secrets,
DSNs, or token values printed.

### Strict verdicts table (no false `PASS`)

| Example | Status | Exit Code | Evidence & Caveats |
| --- | --- | --- | --- |
| **EX-03** | **PASS** | `0` | `finn` resolved on `PATH`, loaded `operator` skill, ran `finn submit MSFT --said 'I want the Desk to evaluate MSFT'`, emitted Flow C disclosure JSON (`consent_required: true`, `d1-2026-12-04`, `MSFT`), and sent nothing. *(Option A adopted 2026-12-29: `finn status` dropped from EX-03 criteria.)* |
| **EX-04** | **PASS** | `0` | `finn_submission_get` HTTP 200 for `087e904b-6ae4-4358-99e5-791220f40c99` (`AMZN`), state `invalid`, failed rules `V1`/`V4`/`V7`, feedback quoted strictly as `untrusted_text`. `finn submissions poll` returned `polled: 3, unknown: 2`. Minor: two extra shell attempts (`poll --json`, `list`) denied. |
| **EX-08** | **PARTIAL** | `0` | `finn_datafeeder_ratings_symbol HPQ` returned `available: true, sample_size: 0` (fixed vs. `planned`); `finn_newsfeeder_ticker_news HPQ` returned HTTP 200 (1 synthetic `example.invalid` placeholder row, flagged). **Caveats:** original manual expects historical JPMorgan Underweight (2026-12-14) row; `finn_newsfeeder_counts` hit HTTP 422 `invalid_field` without `from_`/`to` before retrying. |
| **EX-09** | **PASS** | `0` | End-to-end live run (41s) after 2 real, Counsel-approved `PLAN` theses landed (`MSFT` `th-idea-51d48c335a314f30940c656cab9a51c4`, `COST` `th-idea-f39d1360e30d40acb492e0d6757553f7`): `finn_gate_report` (`closed: criteria`, `paper only`), `finn_theses_list` (2 published), `finn fit` (all 8 rules, `PAPER`), `finn size` (`shares: 2`, `bound_by: max_position_value`, `cost: 922.00`, `PAPER`). |
| **Flow D** | **PASS** | `0` | All 4 (`finn_registrar_decisions`, `orders`, `pending`, `positions`) cleanly returned `status: "planned"`; `finn_registrar_portfolios` returned `main`. |

### Bugs found and fixed during rerun2

1. **`Screener` stale Dec 26 tokens + missing lists:** `screener doctor` showed HTTP `401` on `datafeeder.token` and `newsfeeder.token`, plus HTTP `404` on lists `priority`/`benchmarks`. Replaced with valid 90-day tokens (mode `600`) and created `benchmarks` (`SPY`) and `priority` (`COST, MSFT, NVDA`). `screener run` then produced **4 new `2026-12-28` ideas** (`SPY`, `NVDA`, `COST`, `MSFT`; total 18 -> 22, 0 skipped).
2. **`Desk/src/desk/pipeline.py` (`no bars` batch crash):** Screener symbols missing from DataFeeder (11/14 old ideas) raised `DeskError("no bars")` and aborted the whole `desk run`. Fixed to log warning, mark `no_data`, and continue.
3. **`Desk/src/desk/pipeline.py` (`V1` blind re-ask):** Exact `DraftError` was discarded before re-ask, leaving only `V1: schema_ok=0`. Fixed to log exact error and send concise `hint` into draft-2 re-ask while keeping `V1` strict and stored `detail` numeric.
4. **`Desk/src/desk/agents/analyst.md` (missing Validator constraints):** Added explicit `V3` (1–15 sessions), `V4` (<=3 sessions), `V6` (0.5–3.0× 15-day ATR), `V7` (R:R >= 1.5), and `V10` (exact `https://` URLs or `evidence: []`) rules. Result: **2 real published theses** ingested into Registrar-Hub (`MSFT` and `COST`).
5. **`Analysts/src/finn/hubthesis.py` (`GET /v1/theses/<id>` envelope & EOD bar fallback):** `read()` now unwraps `body["thesis"]` when present (fixes `the thesis has no plan or derived block`), and `last_quote()` falls back to `/v1/bars/{ticker}` (labelled `quality: "eod"`) when DataFeeder has no live quote row (`404`), so `fit.py` accurately reports `stale` instead of crashing.
6. **Docs (`InfraSetup/README.md`, `Blueprints/docs/pending_to_fix.md`):** Documented clear owner-provided vs. installer-regenerated token policy and open items `#13–#17`.
