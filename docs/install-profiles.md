# Install profiles: Server, Workstation, Full

> **v2.1 amendment (2026-12-07, `design.md` v2.1).** Install profiles are now **install modes A server, B workstation, C full** (`design.md` 4.10, 4.14, D42, D43; draft rationale in `docs/amendment_install_modes_draft.md`). Everything of ours lives in one prefix: `/opt/FinnDaemon-<version>` (mode A, three users `finndaemon`, `finndaemon-desk`, `finndaemon-sysop`) and `$HOME/FinnDaemon` (mode B); mode C uses both, with one `sudo` step for the Server prefix. PostgreSQL stays at its system default. `/opt/findaemon`, `/var/lib/findaemon`, `~/.findaemon` and the names `findaemon-*` below are v2.0 and are replaced when InfraSetup is rebuilt (`--profile` stays an alias for one release). Where this document and `design.md` differ, `design.md` wins. The Predictor (S14, port 8708, database `predictor`) joins the Server set as opt-in `--include predictor`.


**Authority:** this document describes what `InfraSetup/setup.sh --profile server|workstation|full` does. It adds detail and changes nothing in `design.md` (4.1 to 4.3, 4.11, 4.12, 5.1, 12). If anything here seems to contradict `design.md`, `design.md` wins and the conflict goes to the owner.
**Status:** 2026-12-06, InfraSetup branch `build-services` (head `01e22ae`; built on `v2-rules`, none merged), offline tests only (`tests/test_install_profiles.sh`). **Nothing was run on a real host.**

**Built since 2026-12-04 (2026-12-06 update).**
- **Screener (S5) is built and installable, opt-in:** `--profile server --include screener` adds the unit `findaemon-screener` (8705), its own database (`--pg-db-screener`, default `screener`), backup, `findaemon` entries, and optional timers `findaemon-screener-run|grade|drop` (only when `--screener-run-calendar|grade-calendar|drop-calendar` is given; no default calendar, calendars are validated). It stays opt-in because the Screener repository has no git remote (`SCREENER_URL` defaults to a placeholder). Its profile, settings and tokens stay the owner's.
- The v2.0 OpenCode config generator was updated (read-only slots, credential deny, no waker launcher), and the Workstation waker is no longer a Server component.
- **Hub, Desk, Proxy and Server Operator now have opt-in entries (branch `build-services`, offline tests only, 10 test scripts pass):** `setup.sh --profile server --include hub|desk|proxy|operator` with units, backup, `findaemon` entries and `verify`. `hub` needs `--hub-ingest-calendar`/`--hub-track-calendar` for timers; `desk` needs `--desk-run-calendar` for its timer (no defaults anywhere); `proxy` needs `--proxy-allow-networks` (the owner's CIDRs); `operator` installs the Server Operator S11 minimum (`policy.py`, `bin/server-operator`, OS user `findaemon-sysop`, sudoers whitelist validated by `visudo`). **Not built:** the Desk database and role script (the Desk's DB bootstrap is not scripted), `sysop-exec|approve|deny|pending`, budget metering beyond `max_minutes`, hosts other than OpenCode. Nothing ran on a real host.
- Superseded note (earlier today): Desk and Proxy had no `setup.sh` entry; Registrar-Hub likewise.

**v2.0 amendment (Annex A, 2026-12-04).** This document describes the InfraSetup branch `install-profiles` as of v1.4 and is **not yet updated in code**. Against blueprint v2.0 the profiles must change as follows (work for the InfraSetup amendment, not done here):
1. **`--profile server`** adds the services Screener (8705), **Registrar-Hub (8707, `registrar --instance hub`, database `registrar_hub`)** and **Desk (8706, intake daemon; the run job under OS user `findaemon-desk`)**, and the Proxy in Remote mode; five databases (`datafeeder`, `newsfeeder`, `screener`, `registrar_hub`, `desk`). The Server installs **no Workstation Registrar** and no Analysts toolkit (the toolkit's code moves under the Desk). `findaemon-sysop` and `findaemon-desk` are created on Linux.
2. **`--profile workstation`** installs the containers (`finn-workstation`, `finn-pg`), not native Analysts. **W2 to W4 are not installed.** The seven tokens are printed as commands for the Server's owner (`finn user add`).
3. **`--include analysts`** is retired as a Workstation include; the Desk's roles are installed by the Server profile with their own credential setup (E4) and **no model credential is ever written by a setup script**.
4. The statements below about tokens (`eventhub-manual.token`, `waker.token`) are v1.4; the private hub's publishers become W7, W11 and W13 (`docs/workstation/local-eventhub.md` v2.0 block).


## 1. Two things called "profile"

| Name | Meaning | Where |
| :--- | :--- | :--- |
| **Install profile** (`setup.sh --profile ...`) | WHICH components one run installs | `InfraSetup/setup.sh`, `deploy/installprofile.sh` |
| **Saved settings** (the `profiles/` folder) | one person's choices (lists, rules, gate), applied only by `bin/findaemon profile apply` on the person's exact command | `InfraSetup/profiles/`, `deploy/profile.py` |

They never mix: `setup.sh` never applies a saved-settings profile (a test greps for it). Both READMEs say so. The design.md 4.3 words Minimal, Standard and Remote are a third axis (what is required); the install profiles below implement Standard without Remote.

## 2. Gap analysis: what InfraSetup did before this branch

| Question | Before | Gap |
| :--- | :--- | :--- |
| Does `./setup.sh --profile server` exist (design 4.12)? | Yes (and `--profile wsl`). | Its bundle installed **all six projects**, Analysts, Registrar (five roles in the Server's PostgreSQL) and agentic_trading included, plus a waker unit and scan timer. design 4.3 and rule C1 say the Server holds shared public data only; the Registrar is W7 with its own database W12. |
| Workstation install? | Only the old "whole stack" path (`--profile wsl`, or no profile on a Mac). | No profile for the Workstation alone. It also wired the Analysts to the **public** hub (8704): the Analysts refuse that port (WR3, D10), so the old path produced tokens for a hub the code will not write to. |
| Private hub (W6, instance `local`, 8714)? | Not installed, no token files, not started. | Missing (design 5.6 item 2 lists it as required work). `findaemon` does not manage it either (not changed here). |
| Both on one machine (Mode L, 4.11)? | The non-server path approximated it, with one hub. | No named profile, no second hub. |
| Dry run of exact steps? | Yes for the Server path. | None says what is not built. |
| Verification stage? | `deploy/verify.sh` (Server only). | None for the Workstation. |
| Containers (5.1)? | None exist. | Not built. Not faked here. |

## 3. The profiles

All three: `--dry-run` first (lists every step and what is not built); `--yes` never approves `sudo` (needs `--approve-sudo`, only on the Server path); no value is chosen for the person; idempotent (clones what is missing, token files never overwritten); no secret is printed.

### 3.1 `--profile server` (Ubuntu 22.04/24.04, sudo asked step by step)
- Installs: PostgreSQL 16 (+TimescaleDB), DataFeeder 8703, NewsFeeder 8701, EventHub 8704, service account, `/opt/findaemon`, `/var/lib/findaemon`, systemd units and target (`findaemon`), nightly backup timer, token-check timer, final `deploy/verify.sh`.
- Needs `--backup-dir` (no default). `--offbox-cmd`, `--token-check-days` as before.
- **Changed:** Analysts, Registrar and agentic_trading are no longer installed. `--include analysts|registrar|trading` (repeatable) brings them back on purpose; the plan then says they are outside design.md 4.3. `--scan-calendar` needs `--include analysts` (it requests the Analysts' scan).
- Screener S5 (8705) is installed only with `--include screener` (see the 2026-12-06 update above). Stubs printed in the plan (nothing installed): Proxy S6, Desk S12, Registrar-Hub S13, Server Operator S11 and runbook S10, the onboarding script.
- Stages: 1 apt prerequisites and PostgreSQL; 2 account, checkouts, roles, feeders, EventHub; 3 units, backups, timers; 4 Verification.

### 3.2 `--profile workstation` (the person's machine, no sudo, user-level)
- Installs: Analysts (toolkit, waker), Registrar (needs PostgreSQL: `--postgres existing`, or `install` on macOS only; on Linux `install` is refused because it would be a sudo path), a **private EventHub**: instance `local`, `127.0.0.1:8714`, own home `~/.eventhub-local` (`--local-hub-home`), launchers, links, the Operator workspace.
- Private hub tokens, created only at the private hub's CLI (`--instance local`): `eventhub.token` (read), `waker.token` (read,ack), `eventhub-manual.token` (publish, source manual) in `<analysts home>/secrets`, mode 600, never shown. Never any token of the Server's hub.
- The Server's tokens (`datafeeder`, `newsfeeder` for the Analysts, `datafeeder` for the Registrar) are **printed as commands** for the Server's owner, never run here. The person places the files (mode 600).
- Started only with `--start` (the private hub by its own `setup.sh --start`). No findaemon operational check (it looks for Server daemons).
- Stages: 1 prerequisites and checkouts; 2 components; 3 tokens; 4 Verification.

### 3.3 `--profile full` (one machine, Mode L)
- Everything of 3.2 plus DataFeeder, NewsFeeder and the public EventHub (8704), over loopback, no Proxy, no systemd, no sudo. Two EventHub instances, two homes: the feeders' publish tokens come from the public hub, the Analysts' hub tokens from the private one. The feeders' read tokens for the Analysts are made by the real feeder CLIs.
- Cannot skip a Server component or the Analysts. Same `--postgres` rules as 3.2.

### 3.4 Verification stage (workstation and full)
`./setup.sh --profile workstation|full --verify` (add `--dry-run` to list only). Changes nothing; exit 1 on a FAIL. Checks: the three private token files exist and are mode 600 (FAIL otherwise); the private hub's home is not inside the Server's data home and the port is 8714 (8704/8804 refused); the private hub answers `/v1/health` (WARN when stopped); Analysts home exists and the program runs; Registrar `db.env` mode 600 when a Registrar was set up; the Server tokens for the Analysts (FAIL in `full`, WARN in `workstation` until the Server's owner supplies them); Operator workspace (WARN). The Server profile keeps `deploy/verify.sh`.

## 4. What is blocked on unbuilt components

| Not built | Blocks | Shown as |
| :--- | :--- | :--- |
| Workstation containers: `finn-workstation`, `finn-pg`, `compose.workstation.yml` (5.1, 5.6 item 1) | the supported Workstation delivery; the native install is a development convenience | "NOT BUILT" in every workstation/full plan |
| Proxy S6 never run live (entry exists: `--include proxy`), onboarding script (4.13 items 5, 9) | a Workstation on another machine; a second user. Clients accept loopback URLs only (E3), so `workstation` works against a Server on the same machine | onboarding script "NOT BUILT" |
| Desk S12 database and role script; Desk and Registrar-Hub never run on a host (entries exist: `--include desk|hub`) | shared thesis making and record on a host | Desk DB bootstrap "NOT BUILT" |
| Screener S5 default install (built, branch `build-pure-core`, no remote) | installed only on request: `--include screener`; not part of the default server plan until the repository has a remote | "NOT installed by default" in the server plan |
| Server Operator S11 remainder (`sysop-exec|approve|deny|pending`, budget metering beyond `max_minutes`, non-OpenCode hosts), runbook S10 | operating the Server by an agent; the owner operates by hand | "NOT BUILT" (the minimum exists: `--include operator`) |
| Registrar publishing to the private hub (W7, IF-W19); kind registry of the private hub | private events from the Registrar; the hub starts with no kinds | "NOT BUILT" |
| `findaemon` support for the private hub and Screener (4.13 item 4) | `findaemon start/status/check` do not cover instance `local`; start it with the printed command | printed next step |
| Local Alerts W10, Scheduler W11 (5.6 item 5) | local alerts and workstation timers | not mentioned by the installer |

## 5. Not verified
- No profile ran on a real Ubuntu host, a real PostgreSQL, systemd or macOS Homebrew; tests use stubs and temporary homes.
- That the real EventHub CLI accepts `--instance local --port 8714` together with `setup.sh --start` as the stubs assume (read from `EventHub/setup.sh` and `cli.py`, not run).
- That the real Analysts and waker use the three private tokens as named (by file name only).
- A Workstation on another machine (Mode R) and any container behaviour.
