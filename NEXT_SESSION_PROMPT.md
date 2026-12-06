Read /Users/<user>/FinnancialDaemon/Blueprints/CONTINUE_HERE.md (section 0b first), then memory files feedback-follow-v2-design and priority-three-objectives.

Standing orders: follow blueprint v2.0 as written (design.md frozen); work without me; feature branches, tests first; push branches only (never merge) unless I say; you may touch this machine's live install but back up first and say what you touched; never invent my numbers (Validator thresholds, Desk budgets, gate criteria, max_filing_lag_sessions, sample size, Proxy limits, lockout); English, short, say what was not verified; use subagents.

Do in order:
1. Full code review of Screener (build-pure-core), Registrar (build-hub), InfraSetup (v2-rules); fix findings; run every suite, with a throwaway PG for PG tests.
2. Live smoke on this machine: start the Screener daemon on a temp home and ports, create tokens, hit REST, run run/grade/drop against the local DataFeeder if it is running; start the Registrar hub plane ingest on a test DB. Report what really ran.
3. Add `screener doctor`, tokens rotate|audit, then Registrar-Hub gate, read API, outbox+relay (registrar-hub.md section 10).
4. Desk (S12, desk.md section 11), then W13 (operator-tools.md section 8), then Proxy.
5. Update docs (install-profiles.md says Screener NOT BUILT; screener.md GAP list; Screener CLAUDE.md status), CONTINUE_HERE, commit, push branches.
Stop and report when a task finishes or is blocked on a decision of mine. Ask me for a Screener git remote.
