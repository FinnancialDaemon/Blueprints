# Prompt & Specification for the Fixer / Builder AI (WSL Round 1 & Round 2)

Paste the prompt block below into your standalone coding agent (`opencode`, `claude`, `agy`, etc.) started in `/home/<user>/FinnancialDaemon`:

```text
Read /home/<user>/FinnancialDaemon/Blueprints/RULES.md, /home/<user>/FinnancialDaemon/Blueprints/DECISIONS.md (decisions 44 to 58), and /home/<user>/FinnancialDaemon/Blueprints/FIXER_SESSION_PROMPT.md.
Execute ROUND 1 ONLY on feature branches (failing tests first, no interface changes under R13, independent OpenCode cross-vendor diff review on every repo, local commits only — NEVER merge to main and NEVER push). Stop at Gate 1 and report pass/fail/skip counts and what was not verified.
```

---

## Global Rules (Binding — Do Not Violate)

1. **Feature branches only (Rule H3):** Before changing any file in a code repository, create a feature branch off `main` (e.g. `wsl-linux-fixes` for Round 1, `wsl-mode-c` for Round 2). Leave `Blueprints` untouched during code rounds unless asked. **Do NOT merge to `main` and do NOT push** without the owner's explicit word.
2. **Failing tests first (Rule G2):** Every bug fix or feature starts with a test that fails before the change and passes after.
3. **No interface changes (Rule R13):** Do not add, rename, or alter any CLI command, flag, REST route, event payload, MCP tool, or settings key. Everything approved in Decisions 51–58 fits behind existing approved interfaces.
4. **No invented owner numbers (Rule D2):** Never invent or default a budget, threshold, TTL, schedule, disk limit, model, or symbol.
5. **Run `InfraSetup` suites safely:** Always run with `umask 022`, `env -u FINNDAEMON_HOME -u FINDAEMON_HOME`, and from a working directory path that **does not contain the word `claude`** (`test_deploy.sh` greps output for `claude`).
6. **Independent cross-vendor review:** A builder never reviews its own diff. Use `/home/<user>/.opencode/bin/opencode run --agent plan -m <model>` (with `NODE_EXTRA_CA_CERTS=/home/<user>/.config/opencode/certs/<LLM_HOST_CA>.crt`) using a **different vendor family** from the builder (e.g., `ergo` [Amazon], `mistral-large-4` [Mistral], `nemotron-3-super-120b` [NVIDIA], `gpt-oss-120b` [OpenAI], `gemma-4-31b-it` [Google], `laguna-s-2.1` [Poolside]). Verify every reviewer finding against the code before fixing.

---

## ROUND 1 — Green Linux Suites, Zombie `pid_alive()`, & Housekeeping (STOP AT GATE 1)

### 1. `DataFeeder`, `EventHub`, `Analysts`: Outside-Sandbox Check + Linux Zombie `pid_alive()` + Hermetic Tests
1. **Verify outside any non-reaping sandbox first (Decision 57):**
   Run these 4 daemon-stop tests in a normal Linux process environment (where PID 1 or a subreaper reaps orphans) and record whether they pass before touching runtime code:
   - `DataFeeder`: `tests/test_daemon.py::test_start_and_stop_a_real_background_process`
   - `EventHub`: `tests/test_daemon.py::test_start_status_stop`
   - `Analysts`: `tests/test_waker_e2e.py::test_real_hub_message_wakes_the_launcher_acks_and_survives_a_restart` and `tests/test_wakerd.py::test_start_status_stop_use_a_pidfile_sigterm_and_log_no_secret`
2. **Update Linux `pid_alive(pid)` to treat zombie (`Z`) processes as dead (Decision 57):**
   - **Files:** `DataFeeder/src/datafeeder/daemon.py:155-162`, `EventHub/src/eventhub/daemon.py:81-88`, `Analysts/src/analysts/wakerd.py:276-283` (and `InfraSetup/deploy/supervisor.sh:65` + `deploy/uninstall_macos.sh` if shared).
   - **Behaviour:** After `os.kill(pid, 0)` succeeds, on Linux check `/proc/<pid>/status` (`State:\tZ`) or `/proc/<pid>/stat` (field after the last `)` == `'Z'`); if the process is a zombie, return `False` (stopped). Write a unit test first (e.g. spawning a child that exits without `wait()`, confirming `pid_alive(child.pid)` is `False`, then reaping `child.wait()` in `finally`).
3. **Fix `test_install_missing_python_gives_hint` on Ubuntu 24.04 (3 repos):**
   - **Files:** `DataFeeder/tests/test_install_setup.py:73-77`, `EventHub/tests/test_install_setup.py:78-82`, `Analysts/tests/test_install_setup.py:100-104`.
   - **Cause:** Ubuntu 24.04 has `/usr/bin/python3.12`, so leaving `/usr/bin` in `PATH` still finds Python 3.12 and attempts offline `pip`.
   - **Fix:** Build a `tmp_path / "bin"` directory containing symlinks only to the basic utilities `install.sh` calls (`bash`, `sh`, `env`, `dirname`, `basename`, `uname`, `mkdir`, `rm`, `cat`, `sed`, `grep`, `tr`, `head`, excluding `python*`), and pass `PATH=str(tmp_bin)` to `install.sh`.
4. **Fix hardcoded `/Users/<user>/agentic_trading` in `Analysts`:**
   - **File:** `Analysts/tests/test_candidates_operator.py:20-21, 188-220`.
   - **Fix:** Resolve `REAL = Path(os.environ.get("AGENTIC_TRADING_DIR", Path.home() / "agentic_trading"))` (env var is test-internal convenience, or simply `Path.home() / "agentic_trading"` — check R13: prefer `Path.home() / "agentic_trading"` with no new public env var!). Add existence guards (`pytest.skip(...)`) on the 5 tests that read files under `REAL`, while keeping assertions on the repo-local `ROOT / "deploy/launchers/analyst_launcher.sh"` active.

### 2. `InfraSetup`: Housekeeping + Hermetic Linux Suites
1. **Untrack `.pyc` files and add `.gitignore` (Decision 51):**
   - Add a failing check in `tests/test_operator.sh` asserting `git -C "$ROOT" ls-files -- '*__pycache__*' '*.pyc'` is empty and `$ROOT/.gitignore` exists with `__pycache__/` and `*.pyc`.
   - Run `git rm -r --cached deploy/operator/__pycache__` (removes both `policy.cpython-312.pyc` and `policy.cpython-315.pyc` from the index) and create `.gitignore` (`__pycache__/`, `*.pyc`, `*.pyo`).
2. **Fix `deploy/backup.sh` word-splitting on spaces (Decision 51):**
   - **File:** `InfraSetup/deploy/backup.sh:53-58, 69, 78-79, 121, 132`.
   - **Test first:** In `tests/test_deploy.sh` (`# backup.sh` section, around line 130), add a test with spaces in both `--home "$T/home with space"` and `--backup-dir "$T/backup with space"` (covering `--dry-run` and a real SQLite + stubbed `pg_dump` run + `MANIFEST.sha256` verification).
   - **Fix (Bash 3.2 + `set -u` compatible):** Replace `DBS` and `DSNS` strings with Bash 3.2 indexed arrays `DBS=()` and `DSNS=()`. Populate `DBS` with `while IFS= read -r _f; do [ -n "$_f" ] && DBS+=("$_f"); done <<EOF` from `find`, append DSN paths with `DSNS+=("...")`, test emptiness via `[ "${#DBS[@]}${#DSNS[@]}$RGENV$HBENV" != "00" ]`, and guard every array expansion under `set -u` with `if [ "${#DBS[@]}" -gt 0 ]; then for f in "${DBS[@]}"; do ...; done; fi`.
3. **Fix `test_install_profiles.sh` regression from `postinstall_help.sh` (`e38a00d`):**
   - **File:** `InfraSetup/tests/test_install_profiles.sh:137, 166`.
   - **Cause:** `! grep -q "FAIL" "$T/out"` matches the literal word `FAIL` in `deploy/postinstall_help.sh` (`"PASS / WARN / FAIL / SKIP rows"`).
   - **Fix:** Extract the `== Verification` block (before the post-install guide) or match actual failure rows (`! grep -qE "^[[:space:]]*FAIL[[:space:]:]" "$T/out"` — verify it still catches real verification `FAIL` rows at line 145!).
4. **Make Linux tests hermetic against caller `umask`, `~/.profile` `FINNDAEMON_HOME`, and host `dpkg`/`psql`:**
   - Add `umask 022` and `unset FINNDAEMON_HOME FINDAEMON_HOME` at the top of `tests/test_operator.sh` (fixes 4 `policy.toml` hash failures) and other Linux test scripts (`test_modes.sh`, `test_services.sh`, `test_deploy.sh`, `test_install_profiles.sh`, `test_stack.sh`).
   - In `tests/test_deploy.sh` (~lines 490–575), `tests/test_install_profiles.sh` (~line 87), and `tests/test_stack.sh` (~lines 573, 610): provide stub `dpkg` / `dpkg-query` (and hide host `/usr/bin/psql` / stub `brew` where a clean host is assumed) in the test's stub `BIN` directory so installed host packages (`postgresql-client-17`, `git`, `python3.12`) do not alter clean-machine plan assertions.
   - Update `WSL_SETUP.md:89` so the Linux test loop skips `test_*macos*.sh`.
   - Clone `https://github.com/FinnancialDaemon/Screener.git` into `/home/<user>/FinnancialDaemon/Screener` (read-only on `main`) so `tests/test_screener.sh` passes too.

### 3. `Integration`: Clock-Independent `test_price_drop_event` (Decision 51)
1. Clone `https://github.com/FinnancialDaemon/Integration.git` into `/home/<user>/FinnancialDaemon/Integration` and create branch `wsl-linux-fixes`.
2. Locate `test_price_drop_event` (currently skipped outside `09:30–16:15 America/New_York`).
3. Write a failing test or assertion proving `test_price_drop_event` runs and passes even when evaluated outside `09:30–16:15 NY` by injecting/freezing a deterministic market-hours clock (never depending on wall-clock time). Run the full `Integration` suite (`FINND_REPOS=/home/<user>/FinnancialDaemon`) — also cloning `Predictor` and `Proxy` on `main` if `Integration` requires all sibling repos present.

### Gate 1 Stop
- Run every Python suite (`DataFeeder`, `NewsFeeder`, `EventHub`, `Analysts`, `Registrar`, `Desk`, `Screener`, `Predictor`, `Proxy`, `Integration`) and all 14 Linux `InfraSetup` shell suites, **excluding macOS-emulation suites** (`test_macos.sh`, `test_uninstall_macos.sh`, and any `macos_pg`/brew-stub suites), which run on macOS hosts only. Every suite must show **0 failed**.
- Run cross-vendor OpenCode review on each branch's `git diff main`.
- **STOP and report to the owner.** Do not start Round 2 until the owner approves Gate 1.

---

## ROUND 2 — Linux/WSL Mode C 9-Component Parity & Uninstaller (START ONLY AFTER GATE 1 APPROVAL)

### Goal (Decisions 53, 54, 55)
Bring `./setup.sh --mode C` on Linux/Ubuntu/WSL to full parity with `deploy/macos_c.sh` under the **exact existing approved CLI flags** (`--mode C`, `--backup-dir DIR`, `--token-ttl Nd`, `--generate-passwords`, `--pg-version N`, `--pg-port N`, `--min-disk-gb N`, `--manifest PATH`, `--calendar NAME=EXPR`, `--approve-sudo`, `--dry-run`, `--yes` — **no new flags, Rule R13**):

1. **Dispatch & Preflight:**
   - On Linux (`uname_s == Linux`), `--mode C` (and `bin/finndaemon doctor --mode C`) runs a Linux Mode C driver (`deploy/linux_c.sh` sharing helpers with `macos_c.sh`/`macos_pg.sh`, or generalized `mode_c.sh`).
   - Checks `python3.12`, `git`, `curl`, `postgresql-17` (or installed `postgresql-<N>`), `pg-reachable`, ports `8701, 8703..8708, 8714, 8801, 8803..8805`, `--min-disk-gb`, `/opt`, prefixes, and prints the old-home migration plan without touching old homes.
2. **PostgreSQL 17 on WSL (Decision 54):**
   - Uses standard system PostgreSQL on default port `5432` (overridable with `--pg-port N` / `--pg-version N`, written to `<prefix>/etc/postgres.env` mode 600).
   - If the `postgresql-<N>` server package is missing on Ubuntu, prints the exact `apt` commands (and runs them only when `--approve-sudo` / interactive owner confirmation approves the sudo plan), keeps PostgreSQL **on demand** (disabled at boot, started via `finndaemon pg start` / `pgdemand.sh`).
   - Provisions all component roles & databases (`datafeeder`, `newsfeeder`, `screener`, `predictor`, `registrar_hub` 5 roles, `desk` 3 roles, plus `_test` DBs) **and** `registrar_personal` (`registrar_personal_*` 5 roles), supporting `--generate-passwords` (SCRAM-SHA-256 verifiers via `deploy/pwgen.py`, `desk_owner` gets no password) and writing `<prefix>/etc/install.receipt` (`# receipt-format 2:`).
3. **All 9 Components & LLM host Host Prompt:**
   - Installs all components in `share/stack.manifest` (excluding `Proxy`, which is Mode A only) into `/opt/FinnDaemon-2.1` (`/opt/FinnDaemon` symlink, one-time approved `sudo`, user-owned) and `~/FinnDaemon`, with `install.steps` skip-on-rerun fingerprinting.
   - Runs `registrar --plane hub migrate` + `doctor` and `registrar --role-prefix registrar_personal_ migrate` + `doctor`.
   - At an interactive terminal (not `--yes` or `--dry-run`), runs `deploy/eodhdkey.sh`, `deploy/logincheck.sh`, and **`deploy/deskhosts.sh`** so the owner can select `a) API` for LLM host on both Analyst and Counsel.
   - Ends with `deploy/postinstall_help.sh`.
4. **Daemon Supervision (`systemctl --user` + Pidfile Fallback, Decision 55):**
   - When `systemd` user manager is active (`systemctl --user show-environment` succeeds), renders user units in `share/systemd-user/` (manual start only — **never** enabled at login; only `--calendar` timers are enabled).
   - When `systemd` is absent (common in WSL2), `bin/finndaemon`, `bin/finndaemon-server`, and `bin/finndaemon-workstation` automatically manage the 8 daemons + on-demand PostgreSQL via the portable pidfile supervisor (`supervisor.sh`), accepting each daemon's health word (`no_active_profile` WARN for Screener, `analysis_not_advice` for Registrar-Hub, `ok` for Desk).
5. **Linux Mode C Uninstaller behind existing `bin/finndaemon-uninstall` (Decision 53):**
   - `bin/finndaemon-uninstall` dispatches on Linux with the same approved flags (`--backup-dir`, `--execute`, `--yes`, `--approve-sudo`, `--drop-databases`, `--receipt`, `--workstation-home`), dry-run by default: backs up first (excluding Desk `analyst.token` and `counsel.token`), stops only verified own processes/user units, removes prefixes/links, and drops only receipt-proven `created` databases/roles when `--drop-databases` is given.

### Gate 2 Stop
- Full offline stubbed test suite `tests/test_linux_c.sh` (mirroring `test_macos.sh` + `test_uninstall_macos.sh` coverage on Linux, both with stubbed `systemctl --user` and with systemd absent) passing **0 failed**, plus all existing suites re-verified **0 failed**.
- Dry run `./setup.sh --mode C --dry-run --backup-dir ~/FinnBackups --token-ttl 30d --generate-passwords` verified on WSL (changes nothing).
- Cross-vendor OpenCode review completed and verified.
- **STOP for owner review.** Never run the real installer, `sudo`, or `apt` without the owner's word.
