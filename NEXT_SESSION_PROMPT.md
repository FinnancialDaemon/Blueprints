Read /Users/<user>/FinnancialDaemon/Blueprints/CONTINUE_HERE.md (section 0b first), then memory files feedback-follow-v2-design and priority-three-objectives.

Standing orders: follow blueprint v2.0 as written (design.md frozen, never edit either copy); feature branches, tests first; push branches only, never merge; you may touch this machine's live install but back up first and say what you touched; never invent my numbers (Validator profile, Desk settings/caps/retention, gate numbers, confidence, seed, resamples, min_sample_size, max_filing_lag_sessions, Proxy limits, Screener lockout and requests.* limits, portfolio rules); English, short, say what was not verified; use subagents.

State: everything is built on local branches, none merged (CONTINUE_HERE 0b has heads, tests, not built, not verified). Screener, Desk and Proxy have no git remote: ask me for them.

Do in order:
1. Ask me first for the owner numbers and the open decisions listed in CONTINUE_HERE 0b; do not guess. Apply what I give with the real CLIs (`screener config set`, `registrar --plane hub settings set` with the owner DSN, `desk settings set`, `proxy.toml`).
2. Apply the Operator render (`Analysts/deploy/render_operator.sh`) to the live Operator folder after a backup.
3. Desk real LLM host adapter, once I pick the host and credential.
4. LONG_TERM ETF plan (Desk O3), once I answer the key set.
5. Integration against the real DataFeeder (port 8703; 8701 is NewsFeeder) with a read token I provide: Screener run/grade/drop, Hub tracking, Desk evidence reader. Register EventHub kinds first.
6. Linux (Ubuntu) install with `setup.sh --include ...` and the verify stage; nothing has run on a host yet.
7. Server Operator S11 remainder (`sysop-exec|approve|deny|pending`, budget metering, other hosts) and the runbook S10.
Stop and report when a task finishes or is blocked on a decision of mine.

Added 2026-12-06 (radar investigation): read docs/server/radar-to-screener.md. Before step 1 ends, ask the owner the radar questions in its last section (which snapshot keys to add: excess_20/60, SMA200, 52w/drawdown, move_3d_atr, confirmed-earnings rule; ATR definition; market cap source; earnings styles as filter sets or a score block; sector job and scoreboard statistics wanted or not). Then implement the approved items in Screener tests-first, carrying the golden fixtures listed there.
