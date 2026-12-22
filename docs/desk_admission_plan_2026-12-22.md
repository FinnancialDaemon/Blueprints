# Desk Admission Plan — Objective 2 (2026-12-22)

**Purpose:** take the Desk (8706) from "daemon up, nothing configured" to
admitted, so the Operator's `finn submit SYMBOL` produces a real Desk
evaluation and a public thesis (objective 2 of `first_live_run.md`).
**This is a PLAN only — nothing here has been run.** Executor: a future
session with the owner present; every owner-only value is listed in
section 4.

**Out of scope:** opening the go-live gate (needs 50 closed fills over 90
days — D64, applied; the screenshot's "closed: 0 vs 50" is correct),
day trading (D77, design conflict, deferred), screener schedule changes.

---

## 1. Current state (verified 2026-12-22, read-only)

| Item | State |
| :--- | :--- |
| Desk daemon | running, pid 637916, `127.0.0.1:8706` listening |
| PG schema (`desk` db, `desk_owner`) | installed — 7 tables in `public` |
| `desk settings show` | only 4 `feeder_token_file.*` set; `feeder_url.*`,
  hosts, budgets all unset |
| `missing_for_run` | `quota_per_user`, `quota_window_hours`,
  `analyst_vendor`, `counsel_vendor`, `max_candidates_system`,
  `max_candidates_submission`, `revision_rounds_max`,
  `per_call_max_cost`, `per_run_cap` |
| Validator profile | `no active profile` |
| `submissions_enabled` | not set (false) |
| `etc/secrets/desk/` | 4 feeder tokens + `pg_run.dsn` — **no
  `analyst.token`/`counsel.token`, no `pg_owner.dsn`** |
| `etc/secrets/desk-intake/` | `pg_intake.dsn` present |
| Registrar-Hub gate settings (D64/A.3) | **already applied**: `gate_min_
  closed_filled=50`, `gate_min_span_days=90`, `gate_min_mean_excess_pct=
  0.50`, `min_sample_size=30`, `bootstrap_seed=42`,
  `bootstrap_resamples=10000`, `calendar_symbol=SPY`,
  `confidence_level=0.95`, `max_filing_lag_sessions=1` |
| Operator client side (D82) | fixed 2026-12-22: writes are `ask` in
  `opencode.json`; Operator runs them itself |
| Operator desk token | `~/.analysts/secrets/desk.token` (`ds_…`);
  re-verify after admission |

## 2. Recorded owner values to use (do not invent)

From `first_live_run.md` Appendix A.4/A.5 (Decisions 60–62):

- **Hosts (D60/61):** `analyst_host=api`, `counsel_host=api`,
  `analyst_vendor=mistral`, `counsel_vendor=nvidia` (F2: two distinct
  vendors), `host.analyst.model=mistral-large-4`,
  `host.counsel.model=nemotron-3.5-super-vl`, both endpoints
  `https://<LLM_HOST>/v1/chat/completions`,
  credential files `$PFX/etc/secrets/desk/{analyst,counsel}.token`,
  `time_limit_seconds=300` each.
- **Notional prices (D2a, must be > 0):** `price_in_per_mtok.mistral=1.00`,
  `price_out_per_mtok.mistral=1.00`, same for `.nvidia`.
- **Caps/budgets (D61, confirm against dry-run measurements — D36):**
  `per_call_max_cost=0.10`, `per_run_cap=5.00`, `cap.system.mistral=10.00`,
  `cap.submission.mistral=10.00`, `cap.system.nvidia=10.00`,
  `cap.submission.nvidia=10.00`, `max_candidates_system=10`,
  `max_candidates_submission=5`, `revision_rounds_max=1`,
  `quota_per_user=10`, `quota_window_hours=24`, `retention_days=90`.
- **Validator profile (D62/A.4):** `text_max_chars=600`,
  `list_max_items=6`, `max_entry_valid_sessions=3`,
  `max_entry_dist_pct="5.0"`, `stop_atr_min="0.75"`, `stop_atr_max="2.50"`,
  `min_risk_reward="2.0"`, `min_avg_dollar_volume="20000000"`.
- **Dry run (D36):** `desk run --dry-run --sample 3` — mandatory before
  enabling submissions.

## 3. Step-by-step (each step ends with a verification command)

Variables: `PFX=/opt/FinnDaemon-2.1` (physical),
`DK="$PFX/lib/Desk/.venv/bin/desk --home $PFX/var/desk --instance default"`,
`PGPORT=5432`, owner DSN passed
once per command via env (never stored):
`DESK_PG_DSN_OWNER="postgresql://desk_owner@127.0.0.1:$PGPORT/desk"`.

- **P1 — Schema (verify only).** `DESK_PG_DSN_OWNER=… $DK schema install`
  (idempotent) → expect "already installed" or ok; verify
  `psql "$DESK_PG_DSN_OWNER" -tAc "select count(*) from
  information_schema.tables where table_schema='public'"` → 7.
- **P2 — Validator profile.** Write the A.4 JSON to a scratch file (mode
  600, outside the repo), then `$DK profile set /path/profile.json` →
  `VHASH`; `$DK profile use "$VHASH"`; **verify** `$DK profile show` lists
  all 8 keys active.
- **P3 — Hosts + credentials (OWNER at terminal).** Preferred:
  `sudo -u <you> ~/FinnancialDaemon/InfraSetup/deploy/deskhosts.sh`
  interactive —
  types both LLM host keys at the hidden prompt, writes
  `$PFX/etc/secrets/desk/{analyst,counsel}.token` mode 600. Then the
  `settings set` lines from section 2. **Verify:** files exist with mode
  600 (path/mode only — never print contents); `$DK settings check` no
  longer lists host keys as unset.
- **P4 — Feeder wiring.** The 4 `feeder_url.*` + 4 `feeder_token_file.*`
  lines (token files already set — verify only).
- **P5 — Prices.** The 4 `price_*_per_mtok.*` lines (> 0, D2a).
- **P6 — MANDATORY DRY RUN (GATE — stop and read output with the owner).**
  `$DK run --dry-run --sample 3`. Files nothing; measures real token usage
  and p95 cost. Owner reviews measured p95 vs the A.5 caps; adjust caps
  only by an explicit owner decision (record it as a new D-number).
- **P7 — Budgets/caps/quotas/retention.** The A.5 `settings set` lines
  (possibly adjusted at P6). **Verify:** `$DK settings show` →
  `missing_for_run` empty.
- **P8 — Admission check + enable submissions (GATE).**
  `DESK_PG_DSN_OWNER=… $DK settings check` → must pass (this is the
  admission check `finn user add` uses for the desk token);
  then `DESK_PG_DSN_OWNER=… $DK settings set submissions_enabled true`;
  `finndaemon restart desk`; **verify** `curl 127.0.0.1:8706/v1/health` →
  200 and `settings show` has `submissions_enabled=true`. (Note:
  `finndaemon-server` has no `restart` verb; on this install the
  supervisor helper only knows start|stop|status|check|logs, so
  `restart desk` may need stop + start — see `fix_run_2026-12-22.md`.)
- **P9 — Operator desk token.** Either reuse the existing
  `~/.analysts/secrets/desk.token` (verify: `POST /v1/submissions` with a
  test symbol returns 200/202, not 401/403) or re-mint the full user set:
  `FINN_AGENT_ROLE=owner FINN_HOME=~/.finn DESK_PG_DSN_OWNER=… finn user add
  <USER> --ttl <D> --out …` (multiuser.md 5). Never print token values.
- **P10 — E2E objective-2 test via the Operator (the screenshot flow).**
  In the Operator session: owner says "send COST to the Desk…" → Operator
  runs `finn submit COST --said '…'` (host ask approves) → disclosure →
  owner yes → rerun `--consent yes` → `{"submission_id": …}`; then
  `finn submissions poll`; Desk runs; verify `theses_list {ticker:"COST"}`
  on 8707 eventually shows a thesis with `status: analysis_not_advice` and
  `paper only` (gate closed). **Expected while gate closed: thesis exists,
  labeled paper-only — that IS objective 2 working.**
- **P11 — Gate report.** `gate_report` via MCP still `closed`
  (0 closed fills vs 50 — correct until D64 criteria are met over time).

## 4. What the executor needs from the owner (nothing else)

1. The two LLM host API keys (typed at `deskhosts.sh`'s hidden prompt — never
   in chat, never in a file the repo sees).
2. `DESK_PG_DSN_OWNER` (the `desk_owner` password lives in the owner's
   password manager / env; pass per command).
3. Confirmation of the A.5 caps after the P6 dry-run measurements (or an
   explicit new value → new D-number).
4. The submit test symbol for P10 (COST per the screenshot, or any listed
   ticker, e.g. MRVL/MU already in `priority`).
5. `finn user add` username + TTL if P9 re-mints.

## 5. Guardrails (hard rules)

- No secrets printed, logged, committed or echoed (path + mode only); token
  files mode 600 via `umask 077` hidden reads; `pg_owner.dsn` only via env.
- Dry run before any live run (D36); `settings check` before
  `submissions_enabled true`; one change per command, verify after each.
- Feeders stay GET-only; no screener cron changes; no git commits from the
  run except docs; leave all daemons running at the end.
- Fail closed: any failed verification → stop, use rollback below, report
  (D68: max 2 retries per step).
- The gate stays closed; everything produced is `paper only` /
  `analysis_not_advice`.

## 6. Rollback

`submissions_enabled false` + `finndaemon restart desk` disables intake;
`profile use` another hash or `profile set` a prior file to revert the
validator; individual `settings unset <key>` reverts one setting;
`finndaemon restart desk` after. Schema is additive — no drops.

## 7. Done criteria

`missing_for_run` empty; `submissions_enabled=true`; desk 8706 health 200
after restart; Operator can run `finn submit <SYM>` through the ask+consent
flow; `finn submissions poll` shows a terminal state; a thesis for the
symbol appears via `theses_list` (paper-only); `gate_report` still closed;
all 8 daemons up; cron lines intact (4 `finndaemon:screener-*`).
