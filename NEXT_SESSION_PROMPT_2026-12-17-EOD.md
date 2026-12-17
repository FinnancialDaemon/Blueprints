# Prompt for the next session — live-run continuation (written 2026-12-17)

State at handoff: 2026-12-16 night session finished; owner then authorized
commit+push+prune, all done and verified (memory note
`next-session-2026-12-16-live-partA-done`, updated). InfraSetup origin:
main, postgres-timescaledb-setup, wsl-mode-c (bbe2438),
wsl-backup-find-status (3368504), wsl-mode-c-approve-sudo-roles (4471f4e),
wsl-mode-c-uninstall-dispatch-tests (c1778c8). Blueprints origin: main +
docs-2026-12-16-night (b1da469). 31 merged remote branches deleted. NO
merges to main. Live pipeline state unchanged since 2026-12-16 20:37 NY:
finndaemon check 9 PASS / 0 FAIL / 1 SKIP, PG on 5432, Screener
2026-12-16 screen done (57/57, 10 ideas), Hub ingested all 10 desk bundles
(10 ideas / 11 drafts / 0 rejections), gate closed n=0 (day-1 design),
Predictor refuses (0 < min_sample_size 100) — all correct.

Read first, in this order:
1. `Blueprints/CONTINUE_HERE.md` (newest section first)
2. `Blueprints/docs/owner_prompts_2026-12-16.md`
3. `Blueprints/DECISIONS.md` decisions 44-66
4. `Blueprints/RULES.md`
5. `Blueprints/docs/first_live_run.md` (stages 0-9 + Appendix A)
6. Memory: `finnancial-daemon/next-session-2026-12-16-live-partA-done`,
   `prompt2-live-run-state-2026-12-16`, `prompt2-install-wsl-2026-12-16`,
   `reinstall-smoke-2026-12-16`, `owner-pref-no-subagent-stalls-2026-12-16`

Standing rules (unchanged): subagents for code work — execution
`laguna-s-2.1`, review `nemotron-3-super-120b`; operational
shell steps directly in background shells, logs under `/tmp/opencode/`,
daemons via `setsid`. D67 no macOS suites on Linux. D68: subagent task
fails/dies 3x → do NOT re-run locally, flag for the real Linux server.
Money out of scope. R13: no interface change without owner approval in
DECISIONS.md. Local commits on feature branches only; push/merge only on
the owner's word. Never run the real installer, sudo, apt, or the real
uninstaller without the owner's word.

Environment gotchas (do not rediscover):
- stale `~/.pgdata` parked at `~/.pgdata.stale-20261216`; apt cluster 5432.
- pidfile-supervisor starts need `FINNDAEMON_HOME=/opt/FinnDaemon-2.1/var`
  plus every service `*_HOME` and the desk-intake DSN file sourced;
  service CLIs in `/opt/FinnDaemon-2.1/lib/<Repo>/.venv/bin/`.
- `desk run --dry-run` needs a tty on stdin (`script -qec ...`).
- `finn` needs every service `*_HOME`.
- hub ingest needs `--desk /opt/FinnDaemon-2.1/var/desk`.
- installed `finndaemon` wrapper: no `restart`, no `pg` — use stop+start;
  pg state via `share/libexec/pgdemand.sh status`.
- pg_hba localhost is `trust` (backup `pg_hba.conf.bak`) — owner reviews.
- `registrar --plane hub relay` without `--once` loops forever → `--once`.
- `datafeeder collect once` needs the data daemon stopped first
  (single-writer lock); restart via `setsid` after.

## PART A — run FIRST, no owner intervention needed (all time-gated, NY clock)

A1. Always: `finndaemon check` (log to /tmp/opencode/); restart any FAIL
    via setsid with the per-service env above.
A2. If inside 09:30-16:15 NY on a weekday (e.g. a 2026-12-17 morning
    session): `screener --home /opt/FinnDaemon-2.1/var/screener drop` runs
    the intraday drop checks (levels [300,500,800] bp).
A3. If after 16:45 NY on a trading day: full EOD cycle in ONE background
    shell, log /tmp/opencode/ — stop data daemon, `datafeeder collect once`,
    `setsid finndaemon start data`; `screener run`; `desk run
    --max-candidates 10`; `registrar --plane hub ingest --desk
    /opt/FinnDaemon-2.1/var/desk`; `EVENTHUB_URL=http://127.0.0.1:8704
    EVENTHUB_TOKEN_FILE=/opt/FinnDaemon-2.1/etc/secrets/registrar-hub/eventhub-publish.token
    registrar --plane hub relay --once`; `track`; `gate-snapshot`;
    `screener grade` (first 5-session horizon of the 2026-12-16 ideas is
    due ~2026-12-23); `predictor train`/`score` only once >= 100 usable
    closed records exist — until then refusal exit 4 is correct.
A4. No new code work is queued. The pushed branches await Gate 2 — do NOT
    merge. Any new code work: feature branch off `wsl-mode-c`, tests first,
    laguna-s-2.1 executes, nemotron-3-super-120b reviews, local commit only;
    push only on the owner's word.

## PART B — owner-blocked (do not start without the owner's word)

B1. PROMPT 1 (Gate 2) on a REAL Linux server — also re-checks the real
    --approve-sudo path fixed in 4471f4e and the 21 environmental
    test_uninstall_linux.sh failures. wsl-mode-c must not merge to main
    until green.
B2. WR8 consent → `finn submit <SYMBOL>`, then `finn user add <user>
    --ttl 30d --out ~/FinnDaemon/var/finn/secrets`, submission-pool
    `desk run --dry-run`, then `settings set submissions_enabled true`.
B3. pg_hba: restore scram-sha-256 on localhost or keep trust
    (`pg_hba.conf.bak`).
B4. Unset owner politics (never invent): predictor rate_limit_per_min /
    lockout_failures / lockout_seconds; universe/priority beyond SPY;
    Screener swing filter sets (owner_swing v1 strategies: []); news source
    intervals.
B5. Merge to main of wsl-mode-c + fix branches; blueprint v2.2 cut (D47) —
    after Gate 2 + first live run review.

## Report at session end

Decisions made, branches+commits, exact test counts, review summary, what
was NOT verified, next gate/blocker — per the standing report rule.
