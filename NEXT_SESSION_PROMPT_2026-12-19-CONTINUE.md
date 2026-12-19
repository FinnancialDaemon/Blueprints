# Prompt for the next session — 2026-12-19 continue (live run, Mode C)

Written 2026-12-19 (UTC) after the objectives-manager session
(ses_d701691feffe3sv4TbC0Nn3h9Y) completed. State at handoff: the Mode C
install is LIVE under `$HOME/.findaemon` (not the doc's
`/opt/FinnDaemon-2.1/var/...` paths); all 7 loopback ports answer
(8701 newsfeeder, 8703 datafeeder, 8704 eventhub default, 8705 screener,
8706 desk intake, 8707 registrar-hub, 8714 eventhub local).

Read first, in this order:
1. `Blueprints/CONTINUE_HERE.md` (newest section 00000000005 first)
2. `Blueprints/docs/first_live_run.md` (stages 0-9 + Appendix A; the
   owner's numbered objectives are at lines 3-6)
3. `Blueprints/DECISIONS.md` (D59-66 = Appendix A numbers),
   `Blueprints/RULES.md`
4. Objectives report (cite this for exact wording):
   `/tmp/opencode/finnancialdaemon-objectives-instructions-2026-12-19.md`
   — section 1 = source of the objectives, section 2 = verified live
   state, section 3 = run instructions per objective, section 4 =
   progress percentages, section 5 = remaining owner-only steps
5. Memory notes: `decisions/objectives-1-2-progress-2026-12-19`,
   `decisions/next-prompt-2026-12-19`

## Objectives (the owner's numbered list)

Source: `Blueprints/docs/first_live_run.md:3-6`. The requirements spec
`finn_system_requirements_specification.md` (referenced at
`Blueprints/design.md:17`) is not present on this machine, so the plan
doc's numbered list is the source (report section 1):
- Objective 1 (`first_live_run.md:4`): Screener generating and grading
  ideas.
- Objective 2 (`first_live_run.md:5`): Desk evaluating Screener ideas
  and the owner's submitted tickers via LLM host or another configured
  host.
Cross-checked at `Blueprints/design.md:850-851` (#1 recommendations,
#2 plans and thesis validation) and `Blueprints/NEXT_SESSION_PROMPT.md:10`.

Progress (verified read-only 2026-12-19 ~20:10Z; report section 4;
memory note `decisions/objectives-1-2-progress-2026-12-19`):
- Objective 1: **50.0%** (5.5/11 — DONE=5, PARTIAL=0.5, TODO=5)
- Objective 2: **55.0%** (5.5/10 — DONE=5, PARTIAL=0.5, TODO=4)

## Evidence — verified live state (report section 2)

- All 7 ports answer; each returns a 404 JSON naming its provider,
  which IS the alive answer. `finndaemon check` expects
  9 PASS / 0 FAIL / 1 SKIP (proxy SKIP by design in Mode C).
- Desk settings: `submissions_enabled=true`, `missing_for_run=[]`;
  api hosts analyst=mistral-large-4, counsel=ergo (LLM host endpoint;
  credential files under `~/.findaemon/desk/secrets/`, paths only).
- Screener: profile ACTIVE, 4 ideas (AAPL, MSFT, SPY, NVDA; as_of
  2026-12-18, SWING, run complete 4/4), `screener.grades` = 0.
- Desk DB: 2 queued submissions (SPY, MSFT; token owner.desk),
  3 dry runs all done, 0 real runs, `dry_run_figures`=2, 1 submit
  token (scopes {submit}).
- Registrar-Hub: 0 theses; filings/idea/outcomes/gate_snapshot all 0;
  all 9 hub settings UNSET (gate closed; ingest/stats blocked).
- EventHub 8704: only the 6 default kinds exist; no publish tokens.

## Pending — next step (owner-run; run instructions in report section 3)

1. Report section 3.1 step 1: register the 7 event kinds (eod_closed,
   idea_published, idea_graded, price_drop, ticker_status,
   thesis_published, thesis_updated) + 2 publish tokens
   (screener-publish, registrar-hub-publish) on
   `~/.findaemon/eventhub`.
2. Report section 3.1 step 4: set the 9 registrar-hub owner settings
   (Appendix A D59-66 values) — all UNSET today, blocks `ingest`.
3. Report section 3.1 step 5: the FIRST REAL `desk run` under the
   pty recipe (`script -qec ...` with `SSL_CERT_FILE` = the LLM host CA
   cert, `DESK_PG_DSN_RUN` from
   `~/.findaemon/desk/secrets/pg_run.dsn`, `DESK_STARTED_BY` unset).
   This one run processes both the 4 Screener ideas (Objective 1)
   and the 2 queued submissions SPY/MSFT (Objective 2).
4. Then report section 3.1 step 6 (hub ingest / relay / track /
   gate-snapshot), step 3 (`screener grade` once horizons elapse),
   and section 3.2 steps 2-4 (`finn submit` with the WR8 disclosure
   in the Operator session, then `finn submissions poll`).

## Standing rules (unchanged)

- Subagents for code work: execution `laguna-s-2.1`, review
  `nemotron-3-super-120b`; operational shell steps directly in
  background shells, logs under `/tmp/opencode/`.
- D67: no macOS suites on Linux. D68: a subagent task that fails/dies
  3x is NOT re-run locally — flag it for the real Linux server. Never
  run the real installer, sudo, apt, or the real uninstaller without
  the owner's word.
- Money out of scope (trade-signal data only). R13: no interface
  change without owner approval recorded in DECISIONS.md.
- No merges to `main`, no push, no commits without the owner's word
  (this prompt file itself is intentionally left uncommitted).
- Env discipline: `unset DATAFEEDER_BIN NEWSFEEDER_BIN EVENTHUB_BIN`
  before any component CLI (stale `~/finn/*_BIN` exports are still in
  the shell rc). Live homes: `FD=$HOME/.findaemon`; Operator via the
  `operator` launcher (`FINN_HOME=$HOME/.analysts`,
  `FINN_AGENT_ROLE=operator`).

## Report at session end

Decisions made, what was built, exact test counts, review summary,
what was NOT verified, and the next gate/blocker — per the standing
report rule.
