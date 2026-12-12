# Prompt for the next session (updated 2026-12-12)

Read, in this order: `Blueprints/CONTINUE_HERE.md` (section 0000000000 first, then 00000000, 0000000), `DECISIONS.md` (from "2026-12-08 decide session" to "2026-12-11 macOS install test", then 37 to 43), `RULES.md`, `docs/amendment_v2.2_draft.md`, `agentic_trading/CONTINUE_HERE.md`, and the memory files `priority-three-objectives`, `feedback-no-interface-change-without-approval`, `feedback-use-subagents-and-agy`, `infrasetup-install-modes`, `design-md-binding`, `daily-schedule-installed`.

**Priority: the three objectives** (suggest where to put money; evaluate the owner's ticker ideas; record and grade every thesis), before anything else.

**State (check with `git`, do not trust this text).** Every repository is on `main` and pushed. Newest code: InfraSetup (installer prompts: EODHD key, login report, Analyst/Counsel hosts on macOS mode C). The other heads and suite counts are in CONTINUE_HERE 0000000. InfraSetup suites re-run 2026-12-10, 0 failed. The other repositories' suites were not re-run that day.

**On the Mac:** all daemons are down; do not start them without the owner's word. The weekday 17:30 job is paused (execute bit removed from `~/.analysts/bin/refresh_then_daily.sh`), so nothing is tracked or graded while it stays paused. Backup of the old live data: `~/FinnBackups/live-20261209-212916` (restart commands in `restart-live.txt`). Nothing of the new install layout is installed.

**Pending, each only on the owner's word**
1. **Daily idea requests fail:** `401 the read token was refused` (`hub_unreadable`) on every run in the log from 2026-12-02 to 12-09. Not diagnosed. It blocks objective 1. Start read-only.
2. **WSL first look:** pull every repository from `main`, run the suites on Linux, then `InfraSetup/WSL_SETUP.md`.
3. **macOS install test** (owner runs it): CONTINUE_HERE 000000000; throwaway PostgreSQL on 55433 (confirmed by the owner); re-run with `--generate-passwords` after the symlink fix.
4. **Analyst/Counsel host questions on WSL and server installs** (need local launchers or a Desk install).
5. **ETF plan**; **`docs/first_live_run.md`** (owner numbers and credentials; never supply a value).
6. **Blueprint v2.2 revision session** (owner opens it), including `codex` and `muse` as Desk hosts.
7. **Small follow-ups:** untrack `InfraSetup/deploy/operator/__pycache__/*.pyc`; `deploy/backup.sh` word-splits paths with spaces; Integration `test_price_drop_event` depends on the New York market window.

**Rules:** no interface change without approval (R13); never edit `design.md` outside a revision session; never invent an owner number; never run the installer or uninstaller for real or touch live data without the owner's word and a backup; run test scripts from a path without the word "claude"; a builder never reviews its own diff; verify every `agy` finding (check quota with `agy -p="/usage"`); merges only on the owner's word. English only, short, component names, say what was not verified.

**Report at the end:** decisions (with the `DECISIONS.md` commit), what was built, tests re-run, what was not verified, the next blocker.
