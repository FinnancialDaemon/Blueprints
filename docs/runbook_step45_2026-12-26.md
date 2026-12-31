<!--
  File: runbook_step45_2026-12-26.md
  Purpose: runbook for Step 4 (host install bring-up) and Step 5
  (Operator tutorial review + Task 5 example e2e test) of the
  2026-12-26 work items. Spec only; execution needs a real Linux
  host and owner tokens. No secrets in this file.
  Date: 2026-12-26
-->

# Runbook — Step 4 install + Step 5 verification (2026-12-26)

Scope: Steps 4 and 5 of the 2026-12-26 plan (branch
`wip/2026-12-26-workitems`). Sources: `docs/operator_manual.md`
Tasks 1-5, `docs/server/runbook-outline.md`,
`docs/fix_plan_pending_2026-12-22.md` (WP graph),
`docs/owner_actions_2026-12-26.md`,
`docs/ratings_design_2026-12-26.md` section 8,
`OWNER_DECISIONS_2026-12-26.md` D-2026-12-26-7/-9 (D85 dual
horizon). **SPEC — not executed; owner-blocked items below.**

## (a) Prerequisites — OWNER-BLOCKED checklist

All items from `docs/owner_actions_2026-12-26.md`; nothing in
(b)-(d) runs until these are ticked by the owner:

- [ ] Real Linux host available (Ubuntu), plus Gate 2 PROMPT 1
  run on it (context blocker).
- [ ] DataFeeder live read token issued (blocker B3).
- [ ] op-lh2 operator token reviewed, expiry 2027-01-21 (W-16).
- [ ] D6 `no_dry_run_figures` dry run reached rc=0 (W-18), with a
  submission-pool candidate or one seeded queued row.
- [ ] Owner numbers from `DECISIONS.md:91` recorded (W-19): gate
  stats/rules, Desk/Proxy/Screener limits, Validator profile,
  portfolio rules, ETF plan keys, LLM host.

## (b) Step 4 — install sequence (ordered bring-up)

Follow `InfraSetup/docs/AGENT_PLAYBOOK.md` (setup companion) and
`InfraSetup/bootstrap.sh` + `InfraSetup/deploy/`; per-component
detail lives in `InfraSetup/docs/deploy_ubuntu.md` (tokens,
backups, restore, troubleshooting) and the runbook structure in
`docs/server/runbook-outline.md` section 2. Start order per
design S8 / runbook-outline section 1 item 8:

1. **EventHub** — start service; verify
   `findaemon status eventhub` = ready and
   `curl -s http://127.0.0.1:<port>/v1/health` returns ok.
2. **DataFeeder** — start; verify `findaemon status datafeeder`
   ready, health endpoint ok, and `finn datafeeder --help` lists
   subcommands (incl. planned `datafeeder ratings`).
3. **NewsFeeder** — start; verify status/health and
   `finn newsfeeder --help`.
4. **Registrar-Hub** — start; verify status/health, then
   `finn registrar --help`.
5. **Proxy** — start; verify status/health (remote mode exposure
   per D-2026-12-26-4).
6. **Desk** — start; verify status/health.
7. **Analysts** — bring up agent hosts; verify host adapter loads
   and tools list renders.
8. **Operator workspace render** — final check: `finn` tool list
   shows all Operator MCP tools (`screener_*`,
   `ticker_request_status`, `datafeeder_list_members`,
   `newsfeeder_*`, planned `datafeeder_ratings*`).

External pointers: `InfraSetup/docs/AGENT_PLAYBOOK.md`,
`InfraSetup/bootstrap.sh`, `InfraSetup/deploy/`,
`InfraSetup/docs/deploy_ubuntu.md`, `InfraSetup/docs/linux_smoke.md`.

## (c) Further tests — e2e + Gate 2

- Run `Integration/tests/` (e.g. `test_full_workflow.py`,
  `test_interfaces_finn.py`, `test_interop_finn.py`) with the
  component harness (`Integration/harness.py`, `conftest.py`).
- Gate criteria: each component's `VERIFICATION_GATE2.md`
  (`Integration/`, `EventHub/`, `DataFeeder/`, `NewsFeeder/`,
  `Registrar/`, `Proxy/`, `Desk/`, `InfraSetup/`) must pass;
  anything not run on the real host stays labelled `not verified`.

## (d) Step 5 — spec: tutorial review + Operator Task 5 example

### Tutorial review checklist (operator_manual.md Tasks 1-5)

- [ ] Task 1 — validated theses (`theses` list).
- [ ] Task 2 — evaluate ideas (+ server batch step).
- [ ] Task 3 — considered tickers whose thesis is not fine.
- [ ] Task 4 — ticker value (price, daily bars, levels).
- [ ] Task 5 — ticker qualification: grades, coverage, ratings.

### Operator Task 5 example test (per D-2026-12-26-7)

Ordered MCP calls, example ticker `SHEL` (grades), `COST`
(coverage), `AAPL` (ratings):

1. `screener_ideas(ticker="SHEL")`, then `screener_idea(idea_id=...)`
   and `screener_idea_grades(idea_id=...)`.
2. `datafeeder_list_members(name="universe")` and
   `ticker_request_status(symbols=["COST"])`.
3. Ratings (planned): `datafeeder_ratings` /
   `datafeeder_ratings_symbol(symbol=...)`; INTERIM fallback until
   provider bound: `newsfeeder_ticker_news(symbol="AAPL", limit=20)`
   and/or `newsfeeder_search(q="AAPL rating")`.

Expected outputs / pass criteria:

- Grades: idea with frozen EMA/ATR/volume snapshot; grade enum
  `strong_buy|buy|neutral|hold|sell|strong_sell`, with the owner's
  word "regular" mapping to `hold`/`neutral` (D-2026-12-26-1).
- Ratings windows: `current`, `30`, `90`, `365` sessions
  (D-2026-12-26-3); provider text only inside `untrusted_text`.
- Coverage: symbol confirmed active member of `universe` with bars
  + news watch.
- Desk grades for BOTH horizons per D85 / D-2026-12-26-9:
  DAY/SHORT class 1-3 sessions AND SWING class 5/10/15 sessions.

Failure handling: missing token/host -> stop, report owner-blocked
item from (a); empty ratings -> INTERIM news fallback, flag
provider unbound (D-2026-12-26-2); any Gate 2 failure -> label
`not verified`, do not claim pass.

**Status: SPEC — needs real host and owner tokens to execute.**
