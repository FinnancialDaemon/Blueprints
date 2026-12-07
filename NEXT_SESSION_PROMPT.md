Read /Users/<user>/FinnancialDaemon/Blueprints/CONTINUE_HERE.md (sections 0a, 0b and 0c first), then docs/server/radar-to-screener.md, then memory files feedback-follow-v2-design and priority-three-objectives.

Standing orders: follow blueprint v2.0 as written (design.md frozen, never edit either copy); feature branches, tests first; push branches only, never merge; you may touch this machine's live install but back up first and say what you touched; never invent my numbers; English, short, say what was not verified; use subagents.

State: everything is built on local branches, none merged (CONTINUE_HERE 0b has heads, tests, not built, not verified). Screener, Desk and Proxy have no git remote: ask me for them in the interview.

STEP 0 (UPDATE 2026-12-06 evening: the interview was done; answers are in DECISIONS.md. Do not repeat it. Ask only about items still unset, listed in CONTINUE_HERE 0a. Original text follows.) (do this first, I am asleep when the session may start; I will answer when I wake): INTERVIEW ME.
- Collect every open owner decision and every unset owner number from CONTINUE_HERE 0b, from docs/server/radar-to-screener.md (last section), and from the "Open" and "O-items" lists at the end of desk.md, registrar-hub.md, operator-tools.md, proxy.md, screener.md section 13.
- Ask with AskUserQuestion, 3-4 questions per round, grouped by component (Screener, Desk, Hub, Proxy, W13/Operator, InfraSetup/S11, Radar port). Each question stands alone, offers 2-4 options with your recommendation first, and says in one line what it blocks. For a number I must give, offer "I will give it" plus sensible ranges only as labelled examples, never as defaults.
- Record every answer verbatim as you go in Blueprints/DECISIONS.md under a dated heading "2026-12-0x interview" (create the section; do not edit design.md). If I answer "later" or "you decide", write that, do not guess a number.
- Do not start building until the interview is complete, except steps that need no decision. Then apply what I gave with the real CLIs (`screener config set`, `registrar --plane hub settings set` with the owner DSN, `desk settings set`, `proxy.toml`), commit decisions, push the branch.
- Also ask: git remote URLs for Screener, Desk, Proxy; whether to apply the Operator render now; which LLM host and credential for the Desk (or "later"); whether I can provide a DataFeeder read token for port 8703.
- Priority topics to cover: (a) radar port: which snapshot keys to add (excess_20/60 vs benchmark, SMA200, 52-week and drawdown, move_3d_atr, confirmed-earnings rule), ATR definition (Wilder 14 vs mean 15), market-cap source, earnings styles as filter sets or a score block, sector job and scoreboard statistics wanted or not; (b) the unset numbers: Validator profile, Desk settings/caps/retention, gate numbers/confidence/seed/resamples/min_sample_size/max_filing_lag_sessions, Proxy limits and timeouts, Screener lockout and requests.* limits, portfolio rules; (c) the proposals awaiting a yes/no (outbox_done deviation, strategy field, /v1/theses listing, relay role, S11 default install, Desk DB bootstrap, Desk network, h11, certificate source, doctor exit codes, coverage semantics, drops.run_id FK, and the rest listed in CONTINUE_HERE 0b).

Then, in order, as far as my answers allow:
1. Apply my numbers and decisions; implement the approved radar items in Screener tests-first (golden fixtures listed in radar-to-screener.md).
2. Apply the Operator render (`Analysts/deploy/render_operator.sh`) to the live Operator folder after a backup, if I said yes.
3. Desk real LLM host adapter, once I picked the host and credential.
4. LONG_TERM ETF plan (Desk O3), once I answered the key set.
5. Integration against the real DataFeeder (port 8703; 8701 is NewsFeeder) with a read token I provide: Screener run/grade/drop, Hub tracking, Desk evidence reader. Register EventHub kinds first.
6. Linux (Ubuntu) install with `setup.sh --include ...` and the verify stage; nothing has run on a host yet.
7. Server Operator S11 remainder (`sysop-exec|approve|deny|pending`, budget metering, other hosts) and the runbook S10.
8. Update CONTINUE_HERE and this prompt, commit, push branches.
Stop and report when a task finishes or is blocked on a decision of mine; if I have not answered the interview, wait for me rather than guessing.
