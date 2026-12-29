# Next-session pendings — 2026-12-28

- File: Blueprints/NEXT_SESSION_PENDINGS.md
- Purpose: known gaps carried into the next session from the
  2026-12-26/28 sessions; one numbered item per gap with source ref.
- Date: 2026-12-28

1. Registrar-Hub rejects bundles containing
   validator.derived.horizon_grades (rejected:schema). Implement the
   W-04 Registrar side: accept horizon_grades and store idea_grade
   rows for BOTH DAY/SHORT 1-3 and SWING 5/10/15 (D85). Theses stay 0
   and the gate stays closed until then.
   Source: WORK_PLAN_2026-12-26.md W-04, OWNER_DECISIONS D85.
2. Screener returns 422 on horizon=DAY. Implement the W-04 Screener
   side: accept DAY/SHORT 1-3 and emit DAY grades; this blocks
   `desk run` DAY grades.
   Source: WORK_PLAN_2026-12-26.md W-04; Desk wip/2026-12-26 1a2e21a.
3. EX-07 'covered' verdict needs a fresh EOD screener run to hold.
   Source: Blueprints docs/operator_examples_results_2026-12-26.md.
4. finn/W7 fit-size path was only exercised via 404; needs a D6 dry
   run with a submission-pool candidate (D-14) to restore
   no_dry_run_figures.
   Source: WORK_PLAN_2026-12-26.md W-18, D-14.
5. Proxy was never configured on this host — the sole finndaemon
   check FAIL in the 2026-12-26 WSL install report.
   Source: INSTALL_WSL_REPORT_2026-12-26.md.
6. Ratings provider still unbound (D-20): datafeeder_ratings* return
   sample_size 0 until a provider is bound; pick the provider at
   bind time. Source: OWNER_DECISIONS_2026-12-26.md D-20.
7. Finnhub earnings fallback is a note only, not implemented (D-13).
   Source: WORK_PLAN_2026-12-26.md W-07.
8. op-lh2 token must be rotated before 2027-01-21 (D-15).
   Source: WORK_PLAN_2026-12-26.md / owner decisions.
9. A real Linux server plus Gate 2 PROMPT 1 is still required before
   any main push or the v2.2 cut (D-18, W-20); owner numbers to apply
   from the backup paths (D-25).
   Source: WORK_PLAN_2026-12-26.md W-20, INSTALL_REPORT_2026-12-26.md.
10. D34 remains open. Source: OWNER_DECISIONS_2026-12-26.md D34.
11. Pre-existing / environment test failures still to triage: Desk
    test_no_float_calls (red on base), Integration KeyError 'screener'
    without Screener/.venv, DataFeeder superuser-only PG tests,
    Integration weekend-bar env test.
    Source: AGENT_RULES.md notes F/E; 2026-12-26 session logs.

## Operator workspace setup (~/FDOperator) — added 2026-12-28

1. Prereqs: PostgreSQL up (pg_isready 5432); daemons healthy on
   8701/8703/8704/8705/8706/8707; mode-600 token/DSN files under
   $FINN_HOME (= /tmp/opencode/unblock-live here).
2. Render: Analysts/deploy/render_operator.sh --check first, then
   the real render to ~/FDOperator.
3. Verify .mcp.json (mcpServers.finn -> Analysts/.venv/bin/finn mcp,
   env FINN_HOME) + .claude/skills/operator symlink.
4. Run: cd ~/FDOperator && opencode, then @operator.
5. Rules: read-only finn_* tools; writes need disclosure + owner
   'yes' + host approval (WR12); desk run / hub ingest / psql are
   owner-terminal-only.
6. Notes: ~/Operator was also rendered on 2026-12-28; never render
   --force over an existing workspace without a backup.
7. Examples EX-01..EX-09 per docs/operator_examples_2026-12-26.md,
   expected results in operator_examples_results_2026-12-26.md.

## Phase 1–3 OpenCode Operator tutorial audit issues — added 2026-12-28

Observed during the 2026-12-28 live OpenCode (`opencode v2.6.7`) tutorial
run from `/home/<user>/Operator` (`EX-01`..`EX-09`, `EX-05b`,
`Flow D`, `--agent tester`, `--agent reviewer`). Left unfixed per owner
directive (`DONT FIX THE ISSUES`); logs in `/tmp/opencode/phase3-examples/`.

12. `render_operator.sh` and `WorkstationSetup/setup.sh` omit OpenCode
    workspace files. `Analysts/deploy/render_operator.sh` renders only
    Claude Code files (`CLAUDE.md`, `.mcp.json`, `.claude/settings.json`,
    `.claude/skills/operator`), leaving `~/FDOperator` and `~/Operator`
    without `opencode.json`, `AGENTS.md`, or
    `.opencode/skills/operator/SKILL.md` from
    `Analysts/deploy/operator_workspace_opencode/`. Extend
    `render_operator.sh` (or add `render_operator_opencode.sh` called by
    `WorkstationSetup/setup.sh`) to render both layouts. Also note
    `opencode mcp list --standalone` in v2.6.7 prints `No MCP servers
    configured` outside an active project session even when `opencode run`
    loads `mcp.servers.finn`.
13. Rendered `FINN_HOME` path mismatch and stale `~/.local/bin/operator`
    launcher. `~/FDOperator/.mcp.json` (and initial `~/Operator/.mcp.json`)
    set `FINN_HOME=/tmp/opencode/unblock-live`, whereas `config.json`,
    `portfolios/`, `secrets/`, and `w7.db` live in
    `/tmp/opencode/unblock-live/analysts`. Also `~/.local/bin/operator`
    still `cd`s to nonexistent `~/FinnancialDaemon/Operator` with
    `FINN_HOME=~/.analysts`, and `opencode.json` only injects `FINN_HOME`
    into `finn mcp` (not into shell calls like `finn status|fit|size|submit`
    unless exported in the parent shell alongside `FINN_AGENT_ROLE=operator`,
    `FINN_AGENT_HOST=opencode`, `ANALYSTS_WAKE_PROFILE=operator`).
14. Expired short-TTL feeder and EventHub tokens (`HTTP 401` and `desk run`
    `RC=4` `feeder_unavailable`). Read tokens `step5.read`, `step5.read2`,
    and `demo-ratings` on NewsFeeder (`:8701`), DataFeeder (`:8703`), and
    EventHub (`:8704`) expired on `2026-12-28`, causing `HTTP 401:
    unauthenticated` in `EX-03b`, `EX-05`, `EX-05b`, `EX-07`, `EX-08`, and
    `EX-09` sub-check (2), and causing owner `desk run --max-candidates 5`
    in `EX-02` to stop with `RC=4` (`stop_reason: feeder_unavailable`),
    leaving new submissions `MSFT` (`b062eafa-...`) and `COST`
    (`0a66d20e-...`) in `queued`. Additionally,
    `analysts/secrets/newsfeeder.token` used `step5.read` (`scopes=read`
    only, missing `read:untrusted` required for ticker news).
15. Missing background `desk run` queue worker + `@operator` post-submit
    `sleep` polling loop (`EX-03c` 7m55s stall). `desk serve` (`:8706`) is
    HTTP intake only (`202 queued`) with no background queue worker (`desk
    run` is an external owner batch/cron job). After `finn submit MSFT ...
    --consent yes` returned `queued` in `EX-03c` (where `Skill "operator"`
    was not loaded), `@operator` ran a 7m55s `sleep 20/60/90/120/100` +
    `finn submissions poll` loop waiting for an async worker that never
    fires automatically (whereas `EX-02` with `Skill "operator"` loaded
    polled once and returned in 26s). Explicitly forbid post-submit `sleep`
    polling loops in `AGENTS.md`/`SKILL.md` and document/schedule the
    Server `desk run` queue cadence.
16. `opencode.json` broad `shell: "*" -> "ask"` catch-all permits raw shell
    commands (`sleep`, compound `sleep && finn ...`).
    `Analysts/deploy/operator_workspace_opencode/opencode.json` begins with
    `{"action": "shell", "resource": "*", "effect": "ask"}` instead of
    `"deny"`. Under `--auto` (or user approval), unlisted commands (`sleep
    60`, `sleep 120`, and `sleep 20 && finn submissions poll` via OpenCode
    AST sub-command splitting) execute despite `AGENTS.md`/`SKILL.md`
    forbidding raw shell commands. Flip the catch-all `shell: "*"` to
    `"deny"` and rely on explicit `allow`/`ask` patterns (matching
    `.claude/settings.json`).
17. Step-1 disclosure (`finn submit <SYM> --said '...'` without `--consent`)
    is gated as `"ask"` instead of `"allow"`. Because `"finn submit *"` has
    `effect: "ask"`, Step 1 disclosure (which opens zero sockets and returns
    `consent_required`) prompts the host before disclosure and is
    auto-rejected in non-interactive `opencode run` without `--auto`
    (`EX-03c` no-`--auto` probe). Consider allowing no-consent disclosure or
    separating disclosure from `--consent yes` in the permission rules.
18. Unmerged Flow C `"evaluate my ticker"` phrasing (`Analysts`
    `origin/fix/operator-flow-c-intent-2026-12-24` @ `f8b4512`) and
    non-deterministic `@operator` skill loading. Passing `@operator` in
    `opencode run` prompt text did not always trigger `Skill "operator"` on
    Turn 1 (`EX-03c` skipped it; `EX-02` loaded it). In the `EX-03c` probe,
    `"I want the Desk to evaluate MSFT"` initially routed toward
    `finn_ticker_request_status` / `finn ticker request` before reading
    `SKILL.md`. Port `f8b4512` phrasing into both `AGENTS.md` and
    `SKILL.md`.
19. Global `~/.config/opencode/` MCP tools and agent frontmatter leak into
    `~/Operator`. (a) Built-in `* -> allow` plus global MCP servers
    (`memory`, `search`, `fetch`, `markitdown`, `github`) remain callable in
    `~/Operator` (`EX-04` invoked `memory_bm_search` /
    `memory_bm_project_list` and workspace `Read`/`Glob`); deny non-`finn_*`
    MCP tools in `operator_workspace_opencode/opencode.json`. (b) Global
    `~/.config/opencode/agents/{manager,reviewer,explore,fs_explorer,plan}.md`
    append `shell: "*" -> ask` *after* project `opencode.json`
    (last-match-wins), overriding D82 `shell` `deny` rules if invoked with
    `--agent <role>` inside `~/Operator`.
20. Desk token identity mismatch in `EX-04` (`owner.desk` vs
    `<user>.desk`). Tutorial submission
    `087e904b-6ae4-4358-99e5-791220f40c99` (`AMZN`, `invalid`, rules
    `V1/V4/V7`) exists in Desk `public.submission` under
    `token_name='owner.desk'`, whereas `$FINN_HOME/secrets/desk.token`
    authenticates as `'<user>.desk'`, so `finn_submission_get`
    returns `HTTP 404: not_found` by per-token isolation.
21. Missing `localhub.token` and stopped W5 local EventHub (`:8714`) break
    `finn submissions poll`. `$FINN_HOME/secrets/localhub.token` is absent
    and nothing listens on `127.0.0.1:8714` (`config.json` `localhub`), so
    `finn submissions poll` (`EX-04`: `cannot read the localhub token file`;
    `EX-02`/`EX-03c`: `unknown: 8`) and `finn_localhub_events` (`EX-05b`)
    cannot read local receipt events.
22. Planned MCP tools still missing or stubbed on `Analysts` `main`.
    `finn mcp` on `Analysts` `main` does not yet expose
    `datafeeder_ratings` / `datafeeder_ratings_symbol` (implemented only on
    `Integration` `wip/2026-12-26`, `EX-08`), and
    `finn_registrar_{decisions,orders,pending,positions}` (`Flow D` read)
    return `status: planned` (`"not built yet"`). Also `@operator` probed
    invalid `theses_list(status=active|closed|draft|invalidated)` (`HTTP
    422`, `EX-01`/`EX-04`) because valid status enums are not listed in the
    MCP tool schema description.
23. `w7.db` `approvals.session` column records `"unknown"` under OpenCode.
    `finn` write logging (`writes.py:41`, `listcmd.py:56`) reads
    `FINN_SESSION`, which OpenCode does not export to shell subprocesses
    (`w7.db` approval rows #29 and #30 recorded `host="opencode"`,
    `session="unknown"`).
24. OpenCode v2.6.7 CLI `--auto "yes"` boolean parsing quirk and `reviewer`
    (`ergo#high`) 8192-token truncation. (a) `opencode run ... --auto
    "yes"` fails (`Error: You must provide a message`) because `yargs`
    consumes `"yes"` as the boolean value of `--auto` (`--auto` must precede
    `-s <id>` or `--`). (b) `~/.config/opencode/opencode.json` sets
    `limit.output: 8192` on `ergo`, causing `--agent reviewer`
    (`ergo#high`) to hit `Response still truncated after two output token
    limit continuations` (`RC=1`) on single-shot 20-transcript reviews.

## 2026-12-28 — Issues found running Operator tutorial examples via OpenCode in ~/Operator (not fixed)

Evidence dir: `/tmp/opencode/phase3-examples/` (EX-*.txt). Detailed items
12-24 above; this index maps each issue to evidence/example. Owner
directive: do not fix. The ~/Operator workspace was rendered manually
as setup (outside git repos).

- A. ~/Operator and ~/FDOperator had only the Claude layout; OpenCode
  templates (Analysts/deploy/operator_workspace_opencode) unrendered;
  render_operator.sh/WorkstationSetup render only Claude layout;
  `.mcp.json` FINN_HOME=/tmp/opencode/unblock-live instead of
  .../analysts (item 12, 13; EX-08-tester render --check).
- B. Global agents (manager/reviewer/explore/fs_explorer/plan) set shell
  "*": ask after project opencode.json, overriding D82 with --agent
  (item 19b; BATCH-C-reviewer*.txt).
- C. `opencode mcp list --standalone` says "No MCP servers configured"
  though `opencode run` attaches finn MCP (item 12).
- D. @operator sleeps/polls ~6.5-8.5 min after HTTP 202 because
  `desk serve` has no queue worker (item 15; EX-03c-turn2, EX-02-turn2).
- E. EX-02 `desk run --max-candidates 5` rc=4 feeder_unavailable
  (expired feeder token); MSFT/COST stay queued; only the earlier COST
  discard is readable (item 14; EX-02-owner-batch, EX-02-turn3).
- F. Expired read tokens -> HTTP 401 in EX-03b, EX-05, EX-05b, EX-07,
  EX-08, EX-09(2); newsfeeder token lacks read:untrusted (item 14).
- G. Proxy down in `finndaemon check` (setup note; no EX file shows it).
- H. Others: shell catch-all ask (16; EX-03c), disclosure gated ask
  (17; EX-03c-noauto-probe), skill load non-deterministic / Flow C
  phrasing unmerged (18; EX-03c-turn1), global MCP leak (19a; EX-04),
  desk token identity mismatch owner.desk vs <user>.desk (20;
  EX-04, EX-04-owner-psql), localhub token/:8714 missing (21; EX-04,
  EX-05b), planned MCP tools missing/stubbed: ratings, registrar Flow D
  (22; EX-08, EX-FlowD-read), invalid theses_list status enum probe
  (22; EX-01, EX-04), approvals.session "unknown" (23), `--auto "yes"`
  parsing + reviewer 8192 token truncation (24; BATCH-C-reviewer*).
- I. Observations: EX-06 SHEL idea has grades [] (grade runs 36/37 read
  0/14 symbols, runs 28-30 feeder_unavailable); EX-09 fit/size cannot
  run, theses_list empty (th_00000000 404); EX-01 Screener NVDA ideas
  ungraded.

---

## 2026-12-29 — EX_FIX_MANUAL.md execution closed

`Blueprints/EX_FIX_MANUAL.md` executed end to end 2026-12-29 (Phases
0-7; reviewer fixes in §1, 3.1, 3.2, 3.4, 4; verdict PASS). No commit,
no push. Branch `fix/ex-manual-2026-12-28` in all 13 repos; HEADs in
`/tmp/opencode/exfix/base-2026-12-29.txt`.

- **Phase 5 tests (passing):** Screener 338P/33S/0F; Registrar 991P/13S/0F;
  Analysts 2393P/2S/0F (deploy 96P/1S/0F); Desk 438P/26S/1F (pre-existing
  `test_no_float_calls`); DataFeeder 913P/316S/0F; NewsFeeder 567P/122S/0F;
  EventHub 346P/0S/0F; Integration 177P/72S/0F; InfraSetup 19 bash -n OK.
- **Phase 6 services (healthy):** all 7 ports 200 (8701, 8703, 8704, 8705,
  8706, 8707, 8714); `token-preflight.sh` PREFLIGHT OK;
  `finndaemon check` 20 PASS / 9 WARN / 1 FAIL (WSL proxy, accepted) / 3 SKIP.
- **Phase 7 (~/Operator):** EX-01 PASS, EX-05 PASS, EX-05b PASS, EX-06 PASS,
  EX-07 PASS, EX-08 PASS, Flow D PASS (known-limit `status=planned`);
  EX-02 BLOCKED OWNER-STEP (`--consent yes` + 0 `_VIX` bars); EX-09 BLOCKED
  OWNER-STEP (0 theses, needs seeding); EX-03/EX-04 TIMEOUT (finn not on
  `PATH`; UUID not in prompt).
- **Remaining OWNER-STEP items:** VIX 4 threshold numbers; `_VIX` bars
  collection; op-lh2 renewal (expires 2027-01-21); ratings provider binding +
  AV key path; `--consent yes` thesis seeding (>=1 SHORT + >=1 MID thesis);
  portfolio numbers; systemd calendars (real server); `~/.local/bin/finn` on
  `PATH`. See `docs/pending_to_fix.md` section "2026-12-29".

Items 1-11 above and 12-24/A-I are now addressed by the executed manual;
only the OWNER-STEP list remains for the next session.
