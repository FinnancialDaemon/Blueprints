# Draft amendment: install modes A / B / C and layout (v3, all open points accepted by the owner 2026-12-07)

**Status:** DRAFT 2026-12-07, rewritten after the owner's corrections and interview. For the blueprint-revision session. **`design.md` is frozen and untouched.** Nothing here is built or applied; it becomes binding only when the owner accepts it and a new `design.md` revision is cut. It replaces Part B of `docs/plan_desk_agent_hosts_and_install_modes.md`.
**Scope:** packaging, where files live, and which OS users run what. No component behaviour, port, contract or rule R1 to R12 changes. Answers below are the owner's (verbatim in `DECISIONS.md`, "2026-12-07 interview: install modes"); the four points left open in v2 were accepted by the owner (section 6).

## 1. Decisions (owner)
1. **Modes.** A server (server components only), B workstation (workstation components only, no server), C full (both, one machine).
2. **Mode A prefix.** `/opt/FinnDaemon-[version]`, traditional Unix shape (`bin`, `lib`, `share`, `etc`, `var`, ...). **Everything of ours lives inside the prefix: code, settings, secrets, state, logs.** Nothing outside it except the system-owned items of 3.4.
3. **Mode B.** `$HOME/FinnDaemon`, one unversioned directory, same internal shape. Upgrade replaces code in place after a backup and keeps `var/` and `secrets/`.
4. **Mode C is a mix.** Workstation part in `$HOME/FinnDaemon`; server part in `/opt/FinnDaemon-[version]`. The installer asks for `sudo` **once** to create the prefix and `chown` it to the installing user; after that everything runs as that user with no sudo and no dedicated users.
5. **Users in mode A: three** (as `design.md`): `finndaemon` (services), `finndaemon-desk` (Desk run job and its LLM credential), `finndaemon-sysop` (Server Operator S11). Separation stays (R12). The permission layout is designed so each user can later map to one container UID. In mode C the separation is **not enforced** (one user), as on this Mac today.
6. **PostgreSQL: the system default.** apt PGDG PostgreSQL 16 on Linux, Homebrew `postgresql@N` on macOS, with its normal cluster and data directory. We create our databases and roles in it and do not relocate or reconfigure it. PostgreSQL is therefore outside the prefix by design.
7. **Names.** Directories `FinnDaemon` (capitalized, no leading dot). CLI, units, OS users and environment variables become lowercase `finndaemon` / `FINNDAEMON_*`. `findaemon` stays as a deprecated wrapper for one release.
8. **Upgrade of a prefix:** install the new version beside the old, stop, copy state into it, run the additive schema steps, flip the symlink, start, verify; rollback is flipping the symlink back.
9. **Old homes** (`~/.analysts`, `~/.registrar`, `~/.finn`, `~/.eventhub-local`, `~/.findaemon`): a printed plan, never automatic.
10. **macOS mode A is offered:** launchd daemons under the same three users (created with `sysadminctl`), Homebrew PostgreSQL, jobs by launchd calendar intervals. Not verifiable on this machine's live install; built and tested offline first.
11. **Backups:** `--backup-dir` required, no default, **outside the prefix** (a path inside it is refused). **Version** = the release number in one `VERSION` file, for example `/opt/FinnDaemon-2.0`.

## 2. Text that conflicts
| Where | Current text | Change |
| :--- | :--- | :--- |
| 4.1 Ubuntu row (line 92) | systemd system units `findaemon-*`, dedicated non-login user | `finndaemon-*` units kept in the prefix and linked; add macOS mode A and a mode B/C row |
| 4.1 macOS row (line 91) | Homebrew PG started on demand by `findaemon pg start`; no sudo | still true for mode C; mode A adds launchd |
| 4.10 (line 476) | `FINDAEMON_HOME` default `~/.findaemon`; one home for everything | replaced by 3.2 |
| 4.11 "Mode L" (line 478) | Server and Workstation on one Mac | **name clash**: Mode L/R is network topology, A/B/C is install scope; both kept and defined in 4.14 |
| 4.12 (line 484) | `./setup.sh --profile server`, narrow default (D21) | `--mode A|B|C`; old `--profile` is an alias for one release |
| 4.3 | requirement profiles Minimal, Standard, Analysis, Remote | unchanged, but named apart from modes |
| S8 (306 to 309), IF-S13 (168), IF-S15 (170) | `findaemon`, `sudo systemctl`, `findaemon-*` | rename and paths only |
| S11, S12, 4.7 (334, 339, 347, 435) | users `findaemon-desk`, `findaemon-sysop`, credentials in the user's home | users renamed `finndaemon-*`; credentials move to `<prefix>/etc/secrets/desk/` owned by `finndaemon-desk` (700) |
| `docs/install-profiles.md`, `InfraSetup/bin/findaemon`, `deploy/ubuntu.sh` | `/opt/findaemon`, `/var/lib/findaemon`, `~/.findaemon` | follow this amendment |

## 3. Proposed replacement text

### 3.1 New section 4.14 "Install modes"
> An **install mode** says which components one `setup.sh` run installs. It is independent of the **requirement profile** (4.3) and of the **network topology** (Mode L: Server and Workstation reach each other over loopback; Mode R: through the Proxy).
>
> | Mode | Installs | Where | Runs as |
> | :--- | :--- | :--- | :--- |
> | **A server** | the Server components the requirement profile needs, no Workstation component | `/opt/FinnDaemon-<version>` | `finndaemon`, `finndaemon-desk`, `finndaemon-sysop` |
> | **B workstation** | Workstation components only, no Server component, no server database | `$HOME/FinnDaemon` | the user |
> | **C full** | A's components and B's on one machine | Server part `/opt/FinnDaemon-<version>`, Workstation part `$HOME/FinnDaemon` | the installing user |
>
> `setup.sh --mode A|B|C`; `--dry-run` first; `--yes` never approves `sudo`. `--profile server|workstation|full` stays as an alias for one release. The narrow server selection stays the default (D21).

### 3.2 Replace 4.10 "Layout, secrets, backups"
> **Shape of a prefix** (the same in `/opt/FinnDaemon-<version>` and `$HOME/FinnDaemon`):
> ```
> bin/        finndaemon CLI, component launchers, server-operator
> lib/        one virtualenv per component, vendored wheels
> share/      units and plists, SQL, docs, example profiles, VERSION
> etc/        settings (defaults and the owner's)  and  etc/secrets/<component>/
> var/        state: <component>/instances/<name>/ (SQLite files, notes, ledger), run/ (pid), log/
> ```
> **Mode A ownership.** `bin/`, `lib/`, `share/` are `root:root`, read-only to every service user. `etc/` is `root:finndaemon` 750; `etc/secrets/` is 710 with a subdirectory per component. `etc/secrets/desk/` is owned by `finndaemon-desk` (700): the LLM credential is invisible to `finndaemon` and `finndaemon-sysop`. `var/` is `finndaemon:finndaemon`, except `var/desk/` (owned by `finndaemon-desk`, readable by the group, write-once outbox as IF-S24 says) and `var/log/operator/` (append-only for `finndaemon-sysop`, readable by the owner). The sudo whitelist of S11 is a file in the prefix linked into `/etc/sudoers.d` and checked with `visudo`.
> **Items outside the prefix, complete list:** the PostgreSQL cluster and its binaries (system default), the symlinks that register our units (`systemctl link` on Linux, `/Library/LaunchDaemons` on macOS), the sudoers link, the `/opt/FinnDaemon` symlink, the journal, and the `--backup-dir`. Nothing else.
> **Symlink:** `/opt/FinnDaemon` points at the active version; units and the sudoers file reference the symlink, never a version.
>
> **Mode B** uses the same shape in `$HOME/FinnDaemon`, owned by the user; `secrets/` is 700 and token files 600. **Mode C** uses the Workstation shape in `$HOME/FinnDaemon` and the Server shape in `/opt/FinnDaemon-<version>` owned by the installing user, so no ownership split and no dedicated users; a Server database and a Workstation database never share a PostgreSQL role (C1, R2).
>
> **Upgrade, mode A and the Server part of C.** Install `/opt/FinnDaemon-<new>` beside the old; stop services; copy `etc/` and `var/` into the new prefix; run each component's additive schema step against the same PostgreSQL; flip `/opt/FinnDaemon`; start; verify. Rollback flips the symlink back; the old prefix still holds its own copy of the state taken at upgrade time, but databases are shared, so schema changes must be additive (the existing rule) and a rollback does not undo them. The owner deletes old prefixes. **Mode B and the Workstation part of C:** back up, replace `bin/ lib/ share/` in place, keep `etc/`, `var/`, `secrets/`.

### 3.3 Service management
- **Mode A, Linux and WSL2:** system units `finndaemon-*` and `finndaemon.target`, kept in `<prefix>/share/systemd` and enabled by `systemctl link`; timers likewise.
- **Mode A, macOS:** LaunchDaemons plists kept in `<prefix>/share/launchd` and linked into `/Library/LaunchDaemons`, one per user as above; jobs by `StartCalendarInterval`.
- **Mode C (accepted):** Linux and WSL2 use `systemctl --user` units linked from the prefix (needs `loginctl enable-linger` to survive logout); macOS uses the `finndaemon` supervisor with cron or launchd user agents.
- **Mode B:** the same user-level mechanism for the Workstation's scheduler jobs.

### 3.4 Old homes (decision 9)
`setup.sh --mode B|C` detects the old homes and prints the exact backup, copy and verify commands, plus the variables (`ANALYSTS_HOME`, `REGISTRAR_HOME`, `FINN_HOME`, `FINDAEMON_HOME`) that keep them working in place. Nothing is moved by the installer; the owner runs the commands; the old directory is left for the owner to delete. Live installs are untouched until then.

## 4. Container mapping (design aid, not a build item; D1 still forbids containers on the Server)
One user is one trust boundary, so a later container image would run as that UID with these mounts only:
| User | Mounts | Network |
| :--- | :--- | :--- |
| `finndaemon` | `lib/`, `share/` ro; `etc/` ro; `etc/secrets/<its components>` ro; `var/` rw except `var/desk/` | loopback to PostgreSQL and peers |
| `finndaemon-desk` | `lib/`, `share/` ro; `etc/secrets/desk/` ro; `var/desk/` rw | allow-list only (DataFeeder, NewsFeeder, Screener, Hub, LLM vendor endpoints) |
| `finndaemon-sysop` | `bin/`, `share/` ro; `var/log` ro; `var/log/operator/` append | none beyond the sudo whitelist's targets |
The Proxy runs as `finndaemon` today; giving it its own user (a fourth) was offered and declined by the owner.

## 5. Consequences if accepted
- **Docs:** `design.md` 4.1, 4.10, 4.11 note, 4.12, new 4.14, S8, S11, S12 paths and user names, IF-S13/S15; `docs/install-profiles.md` rewritten around modes; `docs/server/{runbook-outline,server-operator,desk}.md` (paths, users, secrets); `docs/workstation/containers.md` (volumes follow the B shape); `DECISIONS.md` gets D42 (modes and layout), D43 (naming).
- **InfraSetup code:** `setup.sh` (`--mode`), `deploy/installprofile.sh`, `ubuntu.sh` (prefix, symlink, three users, `etc/secrets` modes, `systemctl link`), new macOS launchd path, `backup.sh` (refuses an in-prefix `--backup-dir`), `verify.sh` (permission checks), `bin/findaemon` renamed, `bin/server-operator` and its sudoers, ten test scripts.
- **Components:** none change if they honour `--home` and the `*_HOME` variables. The Desk credential path moves to `etc/secrets/desk/`.
- **Tests first:** dry-run prints prefix, users, links and the outside-items list per mode; modes B and C never call `sudo` except the single prefix step in C; a path outside the prefix and the allowed list is a test failure; upgrade copies state and rollback restores the symlink (stub host); migration prints and moves nothing; `--backup-dir` inside the prefix is refused; permission modes of `etc/secrets`.

## 6. Points accepted by the owner (2026-12-07)
1. **Mode C service management:** `systemctl --user` units linked from the prefix on Linux and WSL2; the `finndaemon` supervisor with cron or launchd user agents on macOS.
2. **Secrets location:** `<prefix>/etc/secrets/<component>/` (inside `etc`), modes as in 3.2.
3. **Owner access:** the owner's shell account joins group `finndaemon`; `setup.sh` prints the `usermod` command and never runs it.
4. **Symlink:** `/opt/FinnDaemon`, without a version.
Still outside this amendment: the data licence gate (D2) and every non-layout item of `design.md`.

## 7. Not verified
- Nothing ran on a real host; this is a design, not a tested installer.
- That every component honours a relocated home and a read-only prefix: read from the specs, not run.
- `systemctl link` of units kept in the prefix and `/etc/sudoers.d` links to a prefix file (sudo may refuse links to files not owned by root; to be tested).
- launchd behaviour, `sysadminctl` user creation, Homebrew PostgreSQL as a shared system cluster on this Mac.
- Reading a `0710` secrets directory by group members, and `loginctl enable-linger` on WSL2.
