# Prompt for the next session — live-run continuation (2026-12-16 evening)

State at handoff: PROMPT 2 Mode C install + first live cycle DONE on this
WSL machine (see memory `prompt2-live-run-state-2026-12-16`). All 9
services PASS, 10 Screener ideas published, Desk dry-run passed and filed
10 theses, Hub ingested all bundles, gate closed (n=0, by design day 1).

Read first, in this order:
1. `Blueprints/CONTINUE_HERE.md` (newest section `00000000001` first)
2. `Blueprints/docs/owner_prompts_2026-12-16.md` (PROMPT 1 = real Linux
   server only; PROMPT 2 = this machine, partly done)
3. `Blueprints/DECISIONS.md` decisions 44-66 (D59-66 = Appendix A numbers)
4. `Blueprints/RULES.md`
5. `Blueprints/docs/first_live_run.md` (stages 0-9 + Appendix A)
6. Memory notes: `finnancial-daemon/prompt2-install-wsl-2026-12-16`,
   `finnancial-daemon/prompt2-live-run-state-2026-12-16`,
   `finnancial-daemon/reinstall-smoke-2026-12-16`,
   `finnancial-daemon/owner-pref-no-subagent-stalls-2026-12-16`

Standing rules (unchanged): subagents for code work — execution
`laguna-s-2.1`, review `nemotron-3-super-120b` (unlimited
budget on this machine); operational shell steps run directly in
background shells with logs under `/tmp/opencode/` (owner preference:
no waiting on subagent round-trips; daemons via `setsid` so a timed-out
script cannot SIGTERM them). D67 no macOS suites on Linux. D68: if a
subagent task fails/dies 3x, do NOT re-run locally — flag for the real
Linux server. Money out of scope. R13: no interface change without owner
approval recorded in DECISIONS.md. Commit locally on feature branches
only; never push/merge without the owner. Never run the real installer,
sudo, apt, or the real uninstaller without the owner's word.

Environment gotchas discovered 2026-12-16 (do not rediscover):
- `~/.pgdata` stale cluster is parked at `~/.pgdata.stale-20261216`;
  pgdemand now picks the apt cluster on 5432 (backend `cluster`).
- pidfile-supervisor starts need per-service env:
  `FINNDAEMON_HOME=/opt/FinnDaemon-2.1/var` plus `DATAFEEDER_HOME`,
  `NEWSFEEDER_HOME`, `EVENTHUB_HOME`, `SCREENER_HOME`, `REGISTRAR_HOME`,
  `PREDICTOR_HOME`, `DESK_HOME` all under it, and the desk-intake DSN
  file sourced. Systemd units carry these; the supervisor does not.
- `desk run --dry-run` needs a tty on stdin (`script -qec ...`) —
  `started_by` is "owner" only when stdin is a tty.
- `finn` needs every service `*_HOME` set (datafeeder alone defaults to
  `~/.datafeeder`).
- hub ingest needs the desk dir explicitly:
  `registrar --plane hub ingest --desk /opt/FinnDaemon-2.1/var/desk`.
- `finndaemon` installed wrapper has no `restart` and no `pg` subcommand;
  use `stop`+`start`; pg state via `share/libexec/pgdemand.sh status`.
- pg_hba.conf localhost is `trust` (backup `pg_hba.conf.bak`) — owner to
  review; installer bug (linux_c.sh not forwarding --approve-sudo to
  linux_pg.sh) is queued for wsl-mode-c.

## PART A — run FIRST, no owner intervention needed

A1. Keep the live pipeline moving (each is a plain CLI call, log to
    /tmp/opencode/):
    - `finndaemon check` each session; restart anything FAIL via setsid.
    - DataFeeder `collect once` / backfill new universe members.
    - Screener `run` (EOD), `grade` when horizons come due,
      `drop` checks.
    - Registrar-Hub `ingest --desk ...`, `relay` (with EVENTHUB_URL and
      token file env), `track`, `gate-snapshot` after each desk run.
    - Predictor `train`/`score` once >= min_sample_size (100) usable
      closed records exist; until then it refuses — that is correct.
A2. Fix the installer bug on a NEW feature branch off `wsl-mode-c`
    (InfraSetup): `linux_c.sh` must forward `--approve-sudo` to
    `linux_pg.sh` for the `roles` subcommand. Tests first
    (`tests/test_linux_c*`, hermetic, no real sudo); execution subagent
    laguna-s-2.1, review subagent nemotron-3-super-120b, verify by
    re-running the affected suite. Local commit only — merge waits for
    Gate 2 on a real Linux server (D68/PROMPT 1).
A3. Phase C (Linux uninstaller) prep on a branch: extend
    `tests/test_uninstall_linux.sh` for the dispatch path; hermetic
    only. Real execution stays owner-run on a real Linux server.
A4. Code review sweep of `wsl-mode-c` Phase A/B commits (8882c26,
    0c03d11, 1993c7a) by the nemotron review subagent; findings verified
    before any fix; no fix without a failing test.
A5. Housekeeping from D51: .pyc/.gitignore sweep, backup.sh quoting,
    test_price_drop_event market-window independence — on feature
    branches, tests first, local only.

## PART B — blocked on the owner (do not start without the owner's word)

B1. PROMPT 1 (Gate 2 suites + real `setup.sh --mode C --dry-run`) on a
    REAL Linux server — owner-run per D68; wsl-mode-c must not merge to
    main until this is green.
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
B5. Merge/push of wsl-mode-c and the D51 branches; blueprint v2.2 cut
    (D47) — after Gate 2 + first live run review.

## Report at session end

Decisions made, what was built (branch + commit), exact test counts,
independent review summary, what was NOT verified, and the next
Gate/blocker — per the standing report rule.
