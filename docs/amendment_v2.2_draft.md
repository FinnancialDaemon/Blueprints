# Draft for blueprint v2.2: text fixes to design.md 4.10 and 4.14 (DRAFT, not applied)

Status: **APPROVED as written by the owner on 2026-12-08; not yet applied to design.md (that happens only in a blueprint revision session the owner opens).** Proposed the same day. `design.md` is not edited; it changes only in a session the owner opens as a blueprint revision, with a new entry in section 16 (rule A1). Each block is the exact text now in `design.md` v2.1 ("Before") and the exact replacement ("After"). Everything in "After" comes from the code as built on `v2.1-modes` (`deploy/layout.sh`) or from an owner answer recorded in `DECISIONS.md` (2026-12-07 and 2026-12-08); nothing is new policy.

## Change 1: the prefix shape (4.10, first paragraph)

**Before**
> `etc/` (settings, and `etc/secrets/<component>/`: mode 710 directory, 700 for the Desk's, token files and connection strings 600) and `var/` (state: `<component>/instances/<name>/` databases and SQLite files, `run/` pid files, `log/`).

**After**
> `etc/` (settings, `postgres.env` (mode 600; the PostgreSQL port and major version the install chose, read by the supervisor), and `etc/secrets/<component>/`: mode 710 directory, 700 for the Desk's, the Server Operator's and the backup job's, token files and connection strings 600) and `var/` (state: `<component>/instances/<name>/` databases and SQLite files, `run/` pid files, `log/`).

Also in that paragraph, after "the `/opt/FinnDaemon` symlink, the journal, and the owner's `--backup-dir`." nothing changes.

## Change 2: mode A permissions (4.10, "Mode A" paragraph)

**Before**
> `bin/ lib/ share/` are `root:root` and read-only to all three; `etc/` is `root:finndaemon` 750; `etc/secrets/desk/` is `finndaemon-desk` 700; `var/` is `finndaemon`, except `var/desk/` (`finndaemon-desk`, group-readable, the write-once filing outbox of IF-S24) and `var/log/operator/` (append-only for `finndaemon-sysop`, readable by the owner).

**After**
> `bin/ lib/ share/` are `root:root` and read-only to all three; `etc/` is `root:finndaemon` 751 (the Desk and Operator users can pass through it to their own folders but not list it) and `etc/secrets/` is `root:finndaemon` 710; each `etc/secrets/<component>/` is `finndaemon:finndaemon` 710, except four: `desk/` (`finndaemon-desk` 700: the run job's credential and its feeder token files), `desk-intake/` (`finndaemon:finndaemon` 710: only the Desk intake's connection string, read through `DESK_PG_DSN_INTAKE`), `sysop/` (`finndaemon-sysop` 700) and `backup/` (`finndaemon:finndaemon` 700: the off-box command file `offbox.cmd`, mode 600, never created by the installer and never inside the Operator's folder); `var/` is `finndaemon:finndaemon` 751, except `var/desk/` (`finndaemon-desk`, group-readable, the write-once filing outbox of IF-S24) and `var/log/operator/` (append-only for `finndaemon-sysop`, readable by the owner).

## Change 3: mode C and the personal database (4.10, "Mode B. ... Mode C." paragraph, last sentence)

**Before**
> A Server database and a Workstation database never share a role (R2).

**After**
> A Server database and a Workstation database never share a role (R2). On one machine in mode C they use the same PostgreSQL service but separate databases and separate roles: the personal Registrar's database is `registrar_personal` with its own five roles named `registrar_personal_*`.

## Change 4: start scripts (4.10, first paragraph, `bin/`)

**Before**
> `bin/` (the `finndaemon` CLI, launchers)

**After**
> `bin/` (the `finndaemon` CLI, the `finndaemon-server` and `finndaemon-workstation` start/stop/status scripts, launchers)

## Change 5: install modes (4.14, bullets)

**Before** (bullet "Service management", first clause)
> mode A uses system units (Linux, WSL2) or launchd daemons (macOS) kept in `share/` and linked; mode C uses `systemctl --user` units on Linux and WSL2 (they need `loginctl enable-linger` to survive logout) and the `finndaemon` supervisor on macOS;

**After**
> mode A uses system units (Linux, WSL2) or launchd daemons (macOS) kept in `share/` and linked; mode C uses `systemctl --user` units on Linux and WSL2 (they need `loginctl enable-linger` to survive logout) and the `finndaemon` supervisor on macOS, whose launchd plists are loaded by path and are not linked into `~/Library/LaunchAgents`, so nothing starts at login (only scheduled jobs are linked);

**Add one bullet after "Backups"**
> - **Flags that are not defaults:** `--prefix DIR`, `--calendar NAME=EXPR` (job names `screener-run screener-grade screener-drop predictor-train predictor-score hub-ingest hub-track desk-run backup`; no default schedule), `--include proxy`, `--pg-port`, `--pg-version`, `--min-disk-gb N` (a warning only, no default), and on Linux `--predictor-train-calendar` and `--predictor-score-calendar`. A mode-less `--yes` runs the old install in v2.1 with a DEPRECATED line and is refused from v2.2.

**Add one sentence at the end of the "Naming" bullet**
> `finndaemon start|stop|status` waits 30 s (`FINNDAEMON_WAIT_S`) for each daemon's health.

## Change 6: section 16 entry (to be added at the revision)

> v2.2 (2026-12-xx): text of 4.10 and 4.14 aligned with the built installer (etc 751, secrets 710, `desk-intake`, `sysop`, `backup`, var 751, `postgres.env`, scripts, flags). No interface of a component changes. Owner answers of 2026-12-08 in `DECISIONS.md`.

## Open item for the revision session: more Desk hosts (owner, 2026-12-10)

D45 and 4.6 S12 name the agent CLIs `claude`, `agy`, `opencode`, `hermes`. The owner also wants `codex` and `muse` offered. Not approved text yet: each needs an adapter and a check that it reports token usage (a host that does not is refused for real runs).

## Not in this draft (separate questions, topic 6b)

The Workstation scheduler (5.2 W11) and the ETF plan horizons are not changed by this text fix.
