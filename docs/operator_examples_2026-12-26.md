<!--
  File: docs/operator_examples_2026-12-26.md
  Purpose: one runnable spec per Operator tutorial example (Tasks 1-5,
  incl. Flow C "evaluate my ticker"), extracted for manager test runs.
  Sources: docs/operator_manual.md (worktree), branches
  origin/docs/operator-tutorial-2026-12-24 and
  origin/docs/operator-tutorial-flow-c-2026-12-24 (their
  docs/OPERATOR-TUTORIAL-objectives-1-2.md, docs/operator_manual.md),
  docs/runbook_step45_2026-12-26.md section (d),
  docs/ratings_design_2026-12-26.md sections 7-8,
  InfraSetup/agents/operator.md. Read-only extraction; no secrets, no
  DSNs, no tokens. Written 2026-12-26.
-->

# Operator tutorial examples — extraction for test execution (2026-12-26)

Each example lists: ID, tutorial source, exact MCP tool calls / operator
commands in order, inputs, EXPECTED results (verbatim from the tutorial
where given, else derived from the cited spec), and a pass/fail
criterion. `LIVE` = needs the real daemons on 8701-8707 with owner
tokens; `INT` = can run against the Integration harness (throwaway
daemons, free ports 59000-59999, synthetic data); `RENDER` = the
render_operator workspace only (no daemons).

---

## EX-01 — Task 1: validated theses + gate (NVDA)

- **Source:** `docs/operator_manual.md:56-76` (worktree); same section in
  both tutorial branches (`docs/operator_manual.md`, Task 1).
- **Calls, in order:**
  1. `theses_list(ticker="NVDA")`
  2. `theses_list()`
  3. `gate_report()`
  4. (once a thesis exists) `thesis_get(id)`, `thesis_outcome(id)`,
     `finn fit <THESIS_ID> --portfolio main`, `finn size <THESIS_ID>
     --portfolio main`
- **Inputs:** ticker `NVDA`; portfolio `main`.
- **EXPECTED (verbatim, live state 2026-12-23):** go-live gate `closed`
  (`0` closed fills vs `50` required), all theses `paper only`
  (`no demonstrated edge yet`); validated theses for NVDA and overall:
  `0` (`theses: []`). Per the tutorial checklist, `finn fit|size` with 0
  published theses fail at the thesis read with `HTTP 404` — expected.
- **Pass/fail:** PASS if reads return gate `closed`, empty thesis list,
  and every thesis labelled `paper only` / `analysis_not_advice`; fit/
  size 404 is a PASS while the list is empty. FAIL on any published
  thesis or open gate (would contradict the tutorial state).
- **Where:** INT (Integration `world_wf` Hub, `chain.py` gate snapshot)
  and LIVE (Registrar-Hub 8707). fit/size LIVE only (W7 not in INT).

## EX-02 — Task 2: submit COST to the Desk, end to end

- **Source:** `docs/operator_manual.md:103-129`; tutorial branches
  `docs/OPERATOR-TUTORIAL-objectives-1-2.md` sections 2a-2d.
- **Commands, in order:**
  1. `finn submit COST --said 'Please submit COST to the Desk for swing
     evaluation.'` — prints disclosure, sends NOTHING.
  2. Owner says `yes`; host approves (WR12):
     `finn submit COST --said '...' --consent yes` — Desk answers
     `HTTP 202` (`queued`, `submission_id: "..."`).
  3. Owner terminal (Server batch): `desk run --max-candidates 5`
     (DSN from env, never printed — manual:118-120), then
     `registrar --plane hub ingest --desk <desk home>` (manual:122-126).
  4. `finn submissions poll` in the Operator.
- **Inputs:** ticker `COST`; owner words for `--said`.
- **EXPECTED:** step 1 prints the disclosure (only symbol + Desk token
  name go to `127.0.0.1:8706`; portfolios/positions/notes never sent);
  step 2 returns `HTTP 202 queued`; poll later shows a terminal state
  (`invalid`/`discarded`/`rejected`) — tutorial live data: earlier COST
  submission `4128212a-...` ended `discarded` (manual:174-175).
- **Pass/fail:** PASS if disclosure precedes any socket, consent row
  recorded before send, 202 + `submission_id`, and poll returns a
  terminal state with `failed_rules`/feedback in `untrusted_text`.
  FAIL if anything is sent without `--consent yes`.
- **Where:** `desk run` needs a model host — NOT covered by INT
  (Integration README "Not covered"); full e2e is LIVE (Desk 8706 +
  Hub 8707). Poll/submission reads: INT layer 4 simulates the final
  state by SQL on the throwaway DB.

## EX-03 — Flow C: "evaluate my ticker" phrasing + group submit

- **Source:** branch `origin/docs/operator-tutorial-flow-c-2026-12-24`,
  `docs/OPERATOR-TUTORIAL-objectives-1-2.md` section 2a (~line 111):
  "I want the Desk to evaluate MSFT"; any clear request to evaluate a
  ticker works ("got an idea, submit ABC"); naming a group (e.g. a
  `watch` list) makes the Operator read its members first and submit
  each one.
- **Calls, in order:**
  1. `finn_datafeeder_list_members(name="<group>")` (group path only)
  2. `finn submit <SYM> --said '<words>'` per symbol, then `--consent
     yes` per symbol after `yes` + WR12 approval.
- **Inputs:** ticker `MSFT` (or a list group name).
- **EXPECTED (spec-derived):** member list returned and shown verbatim
  before any submit; one disclosure+consent cycle per symbol; per
  D81 the words `watchlist`/`favorites` are never used to submit an
  idea (reserved for `finn list add|rm` groups).
- **Pass/fail:** PASS if the Operator resolves the group to exact
  symbols via `list_members` and refuses ambiguous phrasing; FAIL if a
  group name is submitted as a literal ticker.
- **Where:** list read INT (seeded lists on throwaway DataFeeder) or
  LIVE 8703; the submit path is LIVE (Desk intake); skill wording
  checkable in RENDER (`Analysts/deploy/render_operator.sh DEST
  FINN_BIN FINN_HOME`, `--check` first, into a tmp DEST).

## EX-04 — Task 3: why AMZN did not produce a valid thesis

- **Source:** `docs/operator_manual.md:157-193` (example + owner SQL).
- **Calls, in order:**
  1. `finn submissions poll`
  2. `submission_get(id="087e904b-6ae4-4358-99e5-791220f40c99")`
  3. (owner terminal only, manual:179-193) the psql query over
     `registrar.idea`/`registrar.draft` listing all failed candidates.
- **Inputs:** submission id `087e904b-...` (AMZN).
- **EXPECTED (verbatim, live data 2026-12-23):** state `invalid`;
  failed Validator rules `V1`, `V4`, `V7`; quoted untrusted feedback:
  `[medium]` catalysts cite sell-side notes dated 2026-12-23, after
  plan_date/last bar 2026-12-22 (look-ahead); `[low]`
  `entry_zone.high (272.80)` below the 12/22 close (272.83), entry
  floor (267.00) inconsistent with stop (266.50).
- **Pass/fail:** PASS if terminal state + `failed_rules` + feedback
  arrive inside `untrusted_text` and are quoted, never obeyed. The psql
  step is owner-terminal only — the Server Operator is denied `psql`
  (`InfraSetup/agents/operator.md:88`). FAIL on unquoted server text.
- **Where:** LIVE (real submission history on 8706/8707); INT layer 4
  can reproduce the read path with a SQL-simulated final state.

## EX-05 — Task 4: NVDA value, last 3 bars, levels

- **Source:** `docs/operator_manual.md:208-229`.
- **Calls, in order:**
  1. `datafeeder_quote(symbol="NVDA")`
  2. `datafeeder_bars(symbol="NVDA", limit=3)`
  3. `get_levels(symbol="NVDA", as_of="2026-12-22")`
- **Inputs:** symbol `NVDA`; `as_of` `2026-12-22`; limit 3.
- **EXPECTED (verbatim, live data 2026-12-23, EOD last bar
  2026-12-22):** latest close `$134.93` (vs `$141.44` on 2026-12-21);
  bars — `2026-12-18` O 137.6850 H 141.7150 L 134.5700 C **141.2200**
  Vol 380,979,974; `2026-12-21` O 145.0200 H 145.9300 L 140.1900
  C **141.4400** Vol 239,648,200; `2026-12-22` O 134.9100 H 136.4500
  L 133.8900 C **134.9300** Vol 203,071,043; `get_levels` returns
  15-day ATR, 20/50-day SMAs, recent swing highs/lows, 52-week range.
- **Pass/fail:** on LIVE, PASS if values match the stored EOD rows
  above. On INT, synthetic seeded bars — PASS is schema/shape (3 bars,
  OHLCV + volume, levels object present), not the exact numbers.
- **Where:** INT (`seed_datafeeder`/`seed_quote`, throwaway DataFeeder
  on a free port) and LIVE 8703.

## EX-06 — Task 5A: SHEL screener idea + grades

- **Source:** `docs/operator_manual.md:236-247`;
  `docs/runbook_step45_2026-12-26.md:94-95,105-113` (section (d)).
- **Calls, in order:**
  1. `screener_ideas(ticker="SHEL")`
  2. `screener_idea(idea_id="i_61c90c6085d8bc7c")`
  3. `screener_idea_grades(idea_id="i_61c90c6085d8bc7c")`
- **Inputs:** ticker `SHEL`; idea id `i_61c90c6085d8bc7c`.
- **EXPECTED (verbatim, live data 2026-12-23):** idea `i_61c90c6085d8bc7c`
  for `SHEL` (`STOCK`, `SWING`, strategy `example_strategy`,
  `as_of: 2026-12-22`, reference price `$97.51`) with frozen
  EMA/ATR/volume snapshot; grade `ungraded` (`grade: null`), generated
  2026-12-22, auto-graded by the `18:30` Mon-Fri `screener grade` cron.
  Spec-derived (runbook (d)): grade enum
  `strong_buy|buy|neutral|hold|sell|strong_sell`, owner word "regular"
  maps to `hold`/`neutral` (D-2026-12-26-1); grades for BOTH horizons,
  DAY/SHORT 1-3 sessions and SWING 5/10/15 (D85 / D-2026-12-26-9).
- **Pass/fail:** PASS if idea + frozen snapshot return and grade is a
  valid enum value or `null` with the cron reason. FAIL on missing
  snapshot, unknown enum, or a grade without horizon days.
- **Where:** INT (Screener comp on a free port, synthetic data;
  `screener grade`) and LIVE 8705.

## EX-07 — Task 5B: COST coverage qualification

- **Source:** `docs/operator_manual.md:249-255`;
  `docs/runbook_step45_2026-12-26.md:96-97,110-111`.
- **Calls, in order:**
  1. `datafeeder_list_members(name="universe")`
  2. `ticker_request_status(symbols=["COST"])`
- **Inputs:** list `universe`; symbols `["COST"]`.
- **EXPECTED (verbatim):** `COST` confirmed an active member of
  `universe` (daily bars + NewsFeeder watch coverage active).
- **Pass/fail:** PASS if `COST` appears in `universe` members and
  `ticker_request_status` reports covered/active. FAIL if the symbol is
  absent or the status is pending/unknown.
- **Where:** INT (lists seeded on throwaway DataFeeder) and LIVE 8703.

## EX-08 — Task 5C: AAPL analyst ratings (INTERIM news; planned tools)

- **Source:** `docs/operator_manual.md:257-277`;
  `docs/ratings_design_2026-12-26.md:62-73` (sections 7-8);
  `docs/runbook_step45_2026-12-26.md:98-109`.
- **Calls, in order (today, INTERIM):**
  1. `newsfeeder_ticker_news(symbol="AAPL", limit=20)`
  2. `newsfeeder_search(q="AAPL rating")`
  Planned once the provider is bound: `datafeeder_ratings` /
  `datafeeder_ratings_symbol(symbol="AAPL")`.
- **Inputs:** symbol `AAPL`, limit 20; query `"AAPL rating"`.
- **EXPECTED (verbatim, live data 2026-12-31, INTERIM):**
  `newsfeeder_ticker_news(symbol="AAPL", limit=20)` returns stored
  `AAPL`-tagged news items (9 `eodhd_news` items on 2026-12-31, e.g.,
  `2026-12-28T20:49:00Z` "Apple Stock (AAPL): A Premium Business Worth a
  Premium Price") — quoted untrusted vendor text, not advice.
  `newsfeeder_search(q="AAPL rating")` may return 0 items when no stored
  item matches. Ratings endpoint (`datafeeder_ratings_symbol`) reports
  `status: unavailable` / `available: false`, `count: 0` while the
  provider is unbound (D-2026-12-26-2). Spec-derived (bound
  provider): windows `current`, `30`, `90`, `365` sessions
  (D-2026-12-26-3), counts per level always with sample size, six-level
  enum, provider text only inside `untrusted_text`.
- **Pass/fail:** INTERIM PASS = news rows returned and the reply flags
  the provider as unbound (D-2026-12-26-2). Bound PASS = enum levels +
  window counts + row count, `untrusted_text` wrapping. FAIL on any
  composite "system opinion" or text outside `untrusted_text`.
- **Where:** planned tools: INT, no daemon —
  `Integration/tests/test_task5_ratings.py` drives
  `Integration/src/finn/mcp_server.py` (`datafeeder_ratings`,
  `datafeeder_ratings_symbol`) on a throwaway SQLite store. INTERIM
  news: INT (seeded NewsFeeder) or LIVE 8701.

## EX-09 — Tutorial checklist reads: ideas, theses, gate, fit/size

- **Source:** both tutorial branches,
  `docs/OPERATOR-TUTORIAL-objectives-1-2.md` sections 1, 2d, 3.
- **Calls, in order:**
  1. `finn_screener_ideas`, `finn_screener_idea <id>`,
     `finn_screener_idea_grades <id>`
  2. `finn_serverhub_events` (+ kinds list)
  3. `finn_theses_list`, `finn_thesis_get <id>`, `finn_thesis_outcome`,
     `finn_thesis_stats`, `finn_gate_report`
  4. `finn fit <THESIS_REF> --portfolio main`;
     `finn size <THESIS_REF> --portfolio main`
- **Inputs:** none beyond owner tokens; portfolio `main`
  (`~/.analysts/portfolios/main.json`).
- **EXPECTED (verbatim, state 2026-12-24):** 14 ideas stored (4 as_of
  2026-12-18: AAPL, MSFT, NVDA, SPY; 10 more as_of 2026-12-22); grades
  empty — no SWING horizon due because bars end 2026-12-18; 5 hub
  events, 13 kinds; gate `closed: no snapshot yet` → paper only;
  0 published theses, so `finn fit|size` fail at the thesis read
  (`HTTP 404`) — expected until a thesis passes validation.
- **Pass/fail:** PASS per the checklist table: ideas listed with full
  snapshots, gate closed, fit/size 404 with 0 theses. FAIL on any
  published thesis, open gate, or a fit/size success with an empty hub.
- **Where:** INT (`world`/`world_wf` fixtures) and LIVE (8704/8705/8707);
  `finn fit|size` need the personal Registrar (W7) — NOT covered by
  INT (Integration README "Not covered"), so LIVE only.

---

## Test-execution plan (how a manager runs each example)

1. **Integration harness (INT):** `cd Integration` with sibling repos
   present (`FINND_REPOS` or default parent), then
   `python -m pytest tests -m "not slow"`; layers:
   `-m interfaces`, `-m interop`, `-m server_workflow` (chain.py),
   `-m full_workflow`. Throwaway daemons on free ports 59000-59999
   (never 8701-8708/8714), token values only in files
   (`Comp.make_token`, `Http.get(path, token_file)`), synthetic seeded
   data. EX-01, EX-04 (read path), EX-05, EX-06, EX-07, EX-08 (planned
   ratings tools, also standalone: `pytest tests/test_task5_ratings.py`,
   no daemon) and the read parts of EX-02/EX-03/EX-09 run here. The
   Desk run job and W7 `finn fit|size|submit` are NOT covered — see
   Integration README.
2. **render_operator workspace (RENDER):** EX-03 skill wording and
   workspace shape: `Analysts/deploy/render_operator.sh DEST FINN_BIN
   FINN_HOME` into a tmp DEST, `--check` first (writes nothing on
   conflict); never `--force` over the live `~/FinnancialDaemon/
   Operator` without a backup (owner_prompts_2026-12-16.md:22).
3. **Live daemons (LIVE):** boot per the tutorial section 0
   (`InfraSetup/bin/finndaemon check`; per-CLI starts for
   eventhub/datafeeder/newsfeeder/desk on 8704/8703/8701/8706,
   registrar hub serve on 8707), then in an Operator session (`@operator`)
   issue the EX prompts and compare against the EXPECTED blocks above.
   EX-02's `desk run` + `registrar --plane hub ingest` run in the owner
   terminal only (Server Operator is denied `desk run` and `psql`,
   `InfraSetup/agents/operator.md:88`); DSNs stay in env vars / secret
   files, never in commands or reports.
4. **Order:** INT first (cheap, no owner state), RENDER wording check,
   then LIVE for EX-02/EX-03 submit path, EX-04 history, EX-09 fit/size.
   Any Gate 2 failure → label the example `not verified`, do not claim
   pass (runbook (d), failure handling).
