# Prompt for the next session — live-run continuation (written 2026-12-16 night)

State at handoff: PART A of `NEXT_SESSION_PROMPT_2026-12-16-LIVE.md` is DONE
on this WSL machine (memory note `next-session-2026-12-16-live-partA-done`).
Live pipeline healthy and idle: `finndaemon check` 9 PASS / 0 FAIL / 1 SKIP,
PG apt cluster on 5432, Screener 2026-12-16 screen complete (57/57, 10
ideas), Desk filed 10 bundles all receipted by Hub ingest, gate closed
(n=0, by design day 1), Predictor refuses (0 < min_sample_size 100).
Code: two LOCAL branches off `wsl-mode-c` @ bbe2438, nothing pushed or
merged — `wsl-mode-c-approve-sudo-roles` @ 4471f4e (linux_c.sh forwards
--approve-sudo to linux_pg.sh roles; fail-closed without it; tests
test_linux_c 63/0, test_setup 160/0, test_modes 248/0; review: ship) and
`wsl-mode-c-uninstall-dispatch-tests` @ c1778c8 (5 new hermetic dispatch
checks for bin/finndaemon-uninstall; test_uninstall_linux.sh 44 pass / 21
fail where the 21 are PRE-EXISTING environmental failures on this WSL host,
baseline 39/21 — Gate 2 only, do not re-run locally per D68; review: ship).
A4 review sweep of 8882c26/0c03d11/1993c7a done: 2 findings, both
adjudicated (one already fixed at wsl-mode-c head, one = 4471f4e).
A5 (D51 housekeeping) verified already on local main from Gate 1
(7f7cb82 .pyc/.gitignore/backup.sh spaces; Integration dfb0350
clock-independent test_price_drop_event) — no new branch was needed.

Read first, in this order:
1. `Blueprints/CONTINUE_HERE.md` (newest section first)
2. `Blueprints/docs/owner_prompts_2026-12-16.md` (PROMPT 1 = real Linux
   server only; PROMPT 2 = this machine, done)
3. `Blueprints/DECISIONS.md` decisions 44-66 (D59-66 = Appendix A numbers)
4. `Blueprints/RULES.md`
5. `Blueprints/docs/first_live_run.md` (stages 0-9 + Appendix A)
6. Memory notes: `finnancial-daemon/next-session-2026-12-16-live-partA-done`,
   `prompt2-live-run-state-2026-12-16`, `prompt2-install-wsl-2026-12-16`,
   `reinstall-smoke-2026-12-16`, `owner-pref-no-subagent-stalls-2026-12-16`,
   `next-session-prompt-live-2026-12-16`

Standing rules (unchanged): subagents for code work — execution
`laguna-s-2.1`, review `nemotron-3-super-120b`; operational
shell steps run directly in background shells with logs under
`/tmp/opencode/` (owner preference: no waiting on subagent round-trips;
daemons via `setsid` so a timed-out script cannot SIGTERM them). D67 no
macOS suites on Linux. D68: if a subagent task fails/dies 3x, do NOT
re-run locally — flag for the real Linux server; also no broad local
Gate-2 suite re-runs on this sandbox. Money out of scope. R13: no
interface change without owner approval recorded in DECISIONS.md. Local
commits on feature branches only; never push/merge without the owner.
Never run the real installer, sudo, apt, or the real uninstaller without
the owner's word.

Environment gotchas (do not rediscover):
- `~/.pgdata` stale cluster parked at `~/.pgdata.stale-20261216`; pgdemand
  picks the apt cluster on 5432 (backend `cluster`).
- pidfile-supervisor starts need per-service env: `FINNDAEMON_HOME=
  /opt/FinnDaemon-2.1/var` plus `DATAFEEDER_HOME`, `NEWSFEEDER_HOME`,
  `EVENTHUB_HOME`, `SCREENER_HOME`, `REGISTRAR_HOME`, `PREDICTOR_HOME`,
  `DESK_HOME` under it, and the desk-intake DSN file sourced
  (`/opt/FinnDaemon-2.1/etc/secrets/desk-intake/pg_intake.dsn`).
  Service CLIs live in `/opt/FinnDaemon-2.1/lib/<Repo>/.venv/bin/`.
- `desk run --dry-run` needs a tty on stdin (`script -qec ...`) —
  `started_by` is "owner" only when stdin is a tty.
- `finn` needs every service `*_HOME` set.
- hub ingest needs the desk dir explicitly:
  `registrar --plane hub ingest --desk /opt/FinnDaemon-2.1/var/desk`.
- `finndaemon` installed wrapper has no `restart` and no `pg` subcommand;
  use `stop`+`start`; pg state via `share/libexec/pgdemand.sh status`.
- pg_hba.conf localhost is `trust` (backup `pg_hba.conf.bak`) — owner to
  review/restore (PART B3).
- NEW 2026-12-16: `registrar --plane hub relay` without `--once` loops
  forever — always use `relay --once` for a one-shot drain.
- NEW 2026-12-16: `datafeeder collect once` refuses while the data daemon
  holds the single-writer lock — `finndaemon stop data`, collect, then
  `setsid finndaemon start data`.

## PART A — next session, no owner intervention needed

A1. Only on a trading day after 16:45 America/New_York: run the EOD cycle
    in a background shell, log to /tmp/opencode/ (env per gotchas):
    `finndaemon check`; stop data daemon, `datafeeder collect once`,
    `setsid finndaemon start data`; `screener run`; `desk run
    --max-candidates 10`; `registrar --plane hub ingest --desk
    /opt/FinnDaemon-2.1/var/desk`; `EVENTHUB_URL=http://127.0.0.1:8704
    EVENTHUB_TOKEN_FILE=/opt/FinnDaemon-2.1/etc/secrets/registrar-hub/
    eventhub-publish.token registrar --plane hub relay --once`; `track`;
    `gate-snapshot`; `screener grade` (horizons [5,10,15] sessions; first
    5-session horizon due ~5 trading days after 2026-12-16);
    `predictor train`/`score` only once >= 100 usable closed records
    exist (until then the refusal, exit 4, is correct). Before 16:45 NY
    just run `finndaemon check` and leave the pipeline idle.
A2. No new code work is queued. The two fix branches await Gate 2 — do not
    merge or push. Any new code work: feature branches off `wsl-mode-c`,
    tests first, laguna-s-2.1 executes, nemotron-3-super-120b reviews,
    local commits only.

## PART B — blocked on the owner (do not start without the owner's word)

B1. PROMPT 1 (Gate 2 suites + real `setup.sh --mode C --dry-run`) on a
    REAL Linux server — owner-run per D68; also re-checks the real
    `--approve-sudo` path fixed in 4471f4e and test_uninstall_linux.sh's
    21 environmental failures. wsl-mode-c must not merge to main until
    this is green.
B2. `finn submit <SYMBOL>` — needs the owner's explicit WR8 consent after
    the disclosure; then re-run `finn user add <user> --ttl 30d --out
    ~/FinnDaemon/var/finn/secrets`, then a submission-pool
    `desk run --dry-run`, then `settings set submissions_enabled true`.
B3. Decide whether to restore scram-sha-256 on localhost in pg_hba.conf
    (backup at `pg_hba.conf.bak`).
B4. Owner politics still unset (never invent): predictor
    `rate_limit_per_min`, `lockout_failures`, `lockout_seconds`;
    universe/priority list membership beyond SPY; Screener swing
    strategy filter sets (profile owner_swing v1 has none yet —
    strategies: []); news source intervals.
B5. Merge/push of wsl-mode-c and the two fix branches; blueprint v2.2 cut
    (D47) — after Gate 2 + first live run review.

## Report at session end

Decisions made, what was built (branch + commit), exact test counts,
independent review summary, what was NOT verified, and the next
Gate/blocker — per the standing report rule.
