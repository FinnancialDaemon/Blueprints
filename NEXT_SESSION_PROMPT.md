# Prompt for the next session (updated 2026-12-14)

Read, in this order:
1. `Blueprints/CONTINUE_HERE.md` (section `00000000000` first, then `0000000000`),
2. `Blueprints/DECISIONS.md` (decisions `44` to `66`),
3. `Blueprints/RULES.md`,
4. `Blueprints/FIXER_SESSION_PROMPT.md`,
5. `Blueprints/docs/first_live_run.md`.

**Priority: the three objectives** (suggest where to put money; evaluate the owner's ticker ideas; record and grade every thesis), before anything else.

**State (verify with `git` first).** All code repositories on this WSL Ubuntu 24.04 machine (`InfraSetup`, `DataFeeder`, `NewsFeeder`, `EventHub`, `Analysts`, `Registrar`, `Desk`) are on `main` and unmodified (except the pre-existing tracked `InfraSetup/deploy/operator/__pycache__/policy.cpython-312.pyc`, to be untracked in Round 1). `Screener`, `Predictor`, `Proxy`, and `Integration` are not cloned on WSL yet. Every Linux test failure, LLM host compatibility detail, and Linux Mode C gap has been diagnosed read-only, and all owner policy numbers are recorded in `DECISIONS.md` (59–66) and `docs/first_live_run.md` Appendix A.

**Next steps, in strict order (stop at every Gate for the owner's word):**
1. **Round 1 (feature branches -> STOP at Gate 1):** Execute Round 1 of `Blueprints/FIXER_SESSION_PROMPT.md` — verify the 4 daemon-stop tests outside any non-reaping sandbox, teach Linux `pid_alive()` to treat `/proc/<pid>/stat` state `Z` as stopped, fix the non-hermetic Linux tests & `postinstall_help.sh` grep regression, apply the 3 housekeeping fixes (`.pyc` + `.gitignore`, `backup.sh` spaces, `Integration` clock-independent `test_price_drop_event`), clone `Screener`/`Predictor`/`Proxy`/`Integration` on `main`, run every Linux suite to **0 failed**, run cross-vendor OpenCode review (`~/.opencode/bin/opencode` on LLM host models), commit locally on feature branches, and **STOP for owner review**.
2. **Round 2 (`InfraSetup` feature branch -> STOP at Gate 2, only after Gate 1 approval):** Port full 9-component Mode C parity (`share/stack.manifest`, standard `postgresql-17` on 5432 on-demand + `registrar_personal`, `deploy/deskhosts.sh`, `systemctl --user` with pidfile-supervisor fallback, and Linux `bin/finndaemon-uninstall`) under existing approved flags (no new flags, Rule R13). Run `tests/test_linux_c.sh` + dry run + cross-vendor OpenCode review, commit locally, and **STOP for owner review**.
3. **Merge & real WSL Mode C install (owner runs `sudo` / interactive steps):** Merge approved branches on the owner's word; install `<LLM_HOST_CA>.crt` (`sudo update-ca-certificates`) and `postgresql-17`; run `./setup.sh --mode C --generate-passwords --backup-dir ~/FinnBackups --token-ttl 30d --min-disk-gb 15 --approve-sudo`.
4. **First live run (`docs/first_live_run.md`):** Populate DataFeeder `universe`/`priority` lists and Screener swing strategy filter set(s) (adapting `InfraSetup/profiles/owner` with the owner), apply Appendix A numbers (`mistral-large-4` Analyst + `nemotron-3.5-super-vl` Counsel on LLM host), run `desk run --dry-run --sample 3`, then execute the first real suggest -> evaluate -> grade cycle.
5. **Deferred until after the first live run:** Side-by-side Operator workspace render (`Decision 50`); Blueprint v2.2 revision session (`Decision 47`); `LONG_TERM` ETF plan (`Decision 49`, step 8).

**Standing rules:** Standard questionnaire format for any questions (`Decision 44`: explain each question carefully, brief explanation per option, recommend best option); component names only (never W/S codes); no interface change without approval (`R13`); never edit `design.md` outside a revision session; never invent an owner number; tests first (`Rule G2`); run `InfraSetup` suites with `umask 022`, `env -u FINNDAEMON_HOME -u FINDAEMON_HOME`, from a path without the word `claude`; builder never reviews its own diff (use OpenCode LLM host models from a different vendor and verify every finding); local commits on feature branches only — merge/push only on the owner's word.

**Report at each Gate / session end:** decisions (with `DECISIONS.md` commit if any), what was built, exact test counts re-run, independent review summary, what was not verified, and the next Gate/blocker.
