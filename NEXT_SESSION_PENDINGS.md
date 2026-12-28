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
