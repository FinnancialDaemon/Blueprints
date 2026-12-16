# Owner prompts: 2026-12-16

Two prompts the owner runs themselves. Read **PROMPT 1** first on a real
Linux server; then **PROMPT 2** for the full install + operate on this WSL
machine. Neither is executed by subagents.

## PROMPT 1 — Continue Gate 2 testing on a real Linux server:

You are continuing FinnancialDaemon verification on a REAL Linux server (not the WSL sandbox). Repo root: the FinnancialDaemon superproject; component repos inside it.
1. Sync code: in the superproject `git fetch origin && git checkout main && git pull origin main`; then in EACH component repo run the same on main — EXCEPT InfraSetup: `git fetch origin && git checkout wsl-mode-c && git pull origin wsl-mode-c` (carries Round 2: Phase A/B approved + Phase C uninstaller WIP; do NOT merge it to main yet). Python 3.12; per repo `python3.12 -m venv .venv && .venv/bin/pip install -r requirements.lock`.
2. Env for every run: from a path NOT containing 'claude'; `umask 022`; prefix `env -u FINNDAEMON_HOME -u FINDAEMON_HOME`; ensure `pg_config --bindir` is on PATH (postgresql-17).
3. Suites (all must be 0 failed; use `timeout 900` each; record counts): each component `FINND_REPOS=<root> .venv/bin/pytest -q`; Integration: `FINND_REPOS=<root> .venv/bin/pytest -q .`; InfraSetup host: `for t in tests/test_*.sh; do case "$t" in *macos*) continue;; esac; timeout 900 bash "$t" || echo "FAIL $t"; done` (D67: never run *macos* suites on Linux); if docker exists, run tests/docker_ubuntu24.sh.
4. Real dry-run (must mutate nothing — hash the tree before/after): `cd InfraSetup && ./setup.sh --mode C --dry-run --backup-dir ~/FinnBackups --token-ttl 30d --generate-passwords`.
5. Report per-suite counts + dry-run verdict to the owner; STOP at Gate 2. Never run the real installer, sudo, apt, or the real uninstaller without the owner's word. Rules: work via subagents only (execution laguna-s-2.1, review nemotron-3-super-120b); D67 no macOS emulation; money out of scope; if a task fails 3x, do NOT re-run tests locally — flag it for the owner.

## PROMPT 2 — Full install on THIS machine + operate (Desk, Operator, objectives 1-3):

Owner-run live setup of FinnancialDaemon on this WSL machine; goal = investing ideas (suggest/evaluate/grade), NOT money handling (owner places all orders by hand; system outputs trade-signal data only).
0. Owner supplies first: LLM host CA cert (`sudo cp ~/.config/opencode/certs/<LLM_HOST_CA>.crt /usr/local/share/ca-certificates/ && sudo update-ca-certificates`), `sudo apt-get install postgresql-17` (PGDG), EODHD key (tiingo/finnhub optional) at mode 600, NewsFeeder contact email.
1. Install: `cd <root>/InfraSetup && ./setup.sh --mode C --generate-passwords --backup-dir ~/FinnBackups --token-ttl 30d --min-disk-gb 15 --approve-sudo`.
2. First live run per Blueprints/docs/first_live_run.md Stages 0-9 with Appendix A numbers (D59-66): `finndaemon start && finndaemon check` (Screener no_active_profile WARN is expected); publish tokens with --ttl 30d; DataFeeder universe/priority + backfill >=252 bars; inter-service read tokens; Screener profile then `run --dry-run` then `run` (EOD 95%/16:45/252 bars, horizons [5,10,15], drops [300,500,800]bp, benchmark SPY); Registrar-Hub gate (lag=1, min_n=30, 95%, seed=42, 10000 resamples, gate 50/90d/0.50%); Desk LLM host hosts analyst=mistral-large-4 counsel=nemotron-3.5-super-vl 300s, mandatory `desk run --dry-run --sample 3`, then set budgets (Validator R:R 2.0, ADV $20M, ATR 0.75..2.50); `finn user add` + portfolio JSON (paper: 1% risk, 10% max, $10k notional); Predictor (min_n=100, 12/3/3m, holdout 2027-01-01..2027-03-31); then the full cycle: `finn submit` (objective 2: your tickers) -> `desk run` -> `registrar --plane hub ingest/relay/track/gate-snapshot` (objective 3) -> `screener grade` -> `predictor score` -> `finn status/submissions poll/fit/size`; verify a waker-triggered agent session end-to-end. Objective 1 (suggest) = Screener ideas -> Desk theses.
3. Operator test (D50): back up ~/FinnancialDaemon/Operator first, then side-by-side render: `Analysts/deploy/render_operator.sh DEST /home/<user>/FinnancialDaemon/Analysts/.venv/bin/finn /home/<user>/.analysts` (Operator kit is Claude-Code-only).
4. Report what is live, gate numbers, and any failures to the owner.
