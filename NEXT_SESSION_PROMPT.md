Read /Users/<user>/FinnancialDaemon/Blueprints/CONTINUE_HERE.md (section 0b first), then memory files feedback-follow-v2-design and priority-three-objectives.

Standing orders: follow blueprint v2.0 as written (design.md frozen, never edit either copy); work without me; feature branches, tests first; push branches only (never merge) unless I say; you may touch this machine's live install but back up first and say what you touched; never invent my numbers (Validator thresholds, Desk budgets, gate criteria, max_filing_lag_sessions, sample size, confidence level, Proxy limits, lockout, coverage numbers); English, short, say what was not verified; use subagents.

State: everything below is built on local branches, none merged (see CONTINUE_HERE 0b for heads and tests). Screener, Desk and Proxy have no git remote: ask me for them.

Do in order:
1. Ask me for the owner numbers and the open decisions listed in CONTINUE_HERE 0b; do not guess. Apply any I give with the real CLI (`screener config set`, `registrar --plane hub settings set` with the owner DSN, `desk settings set`, `proxy.toml`).
2. Apply the Operator render (`Analysts/deploy/render_operator.sh`) to the live Operator folder after a backup.
3. Remaining unbuilt items: Screener `runs prune`, `requests.allowed_types`, REST coverage route, NewsFeeder filters; Desk real host adapter, HTTP evidence reader, LONG_TERM ETF plan, start|stop|status, tokens rotate/audit; Hub role-level custody and raw-bars reader.
4. Server Operator S11, and `findaemon` entries (with units and InfraSetup profile support) for hub, desk, proxy.
5. W13: test the MCP tools over real stdio.
6. Integration against the real DataFeeder (port 8703; 8701 is NewsFeeder) with a read token: Screener run/grade/drop, Hub tracking, Desk evidence reader. Real EventHub: register kinds first.
7. Install on a Linux host (Ubuntu) and run the verification stage; nothing has run on one yet.
Stop and report when a task finishes or is blocked on a decision of mine.
