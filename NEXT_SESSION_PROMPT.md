# Prompt for the next session (updated 2026-12-16)

Read, in this order:
1. `Blueprints/CONTINUE_HERE.md` (section `00000000001` first, then `00000000000`),
2. `Blueprints/docs/owner_prompts_2026-12-16.md` (PROMPT 1 then PROMPT 2),
3. `Blueprints/DECISIONS.md` (decisions `44` to `66`),
4. `Blueprints/RULES.md`,
5. `Blueprints/docs/first_live_run.md`.

**Priority: the three objectives** (suggest where to put money; evaluate the owner's ticker ideas; record and grade every thesis), before anything else.

**State (2026-12-16).** Gate 1 completed, merged to `main` and pushed across all
repos. The `InfraSetup` branch `wsl-mode-c` (Phase A+B approved, Phase C
unverified) is pushed to `origin/wsl-mode-c` but **not** merged to `main`.
Round 2 local testing on the WSL sandbox is **STOPPED** (D68: subagent
context-exhaustion deaths, third-failure rule). All remaining verification
moves to a real Linux server.

**Next steps — owner-run only, no subagent execution:**
1. **PROMPT 1** (`docs/owner_prompts_2026-12-16.md`): Continue Gate 2 testing
   on a **real Linux server** — sync code, env setup, all suites to 0 failed,
   real `setup.sh --mode C --dry-run`. Report per-suite counts + dry-run verdict.
   STOP at Gate 2. Never run the real installer, sudo, apt, or the real
   uninstaller without the owner's word.
2. **PROMPT 2** (`docs/owner_prompts_2026-12-16.md`): Full install + operate
   on **this WSL machine** — Mode C install with the owner's credentials, then
   Stages 0-9 of `docs/first_live_run.md` with Appendix A numbers (D59-66):
   first live suggest -> evaluate -> grade cycle, Operator test, report.

**Standing rules:** subagents only (execution `laguna-s-2.1`, review
`nemotron-3-super-120b`); D67 (macOS = portability only, no macOS
emulation on Linux); money out of scope (trade-signal data only); AI budget
unlimited on this machine but configurable via `S7_ANALYST_BUDGET_USD`
(empty = unlimited); if any subagent task fails/dies 3x, do NOT re-run
locally — flag for real-Linux-server recheck.

**Report at each Gate / session end:** decisions, what was built, exact test
counts, independent review summary, what was not verified, and the next
Gate/blocker.

**Pending — added 2026-12-28:**
3. VIX ticker needs to be added by default to both feeders, and considered in the Desk thesses. The user will provide further details.

---

## 2026-12-29 — EX_FIX_MANUAL.md execution closed (informational)

`Blueprints/EX_FIX_MANUAL.md` executed end to end 2026-12-29 (Phases
0-7; reviewer fixes in §1, 3.1, 3.2, 3.4, 4; verdict PASS). No commit,
no push. Branch `fix/ex-manual-2026-12-28` in all 13 repos.

- **Phase 5 tests passing:** all per-repo suites green except the
  pre-existing Desk `test_no_float_calls`.
- **Phase 6 services healthy:** all 7 ports 200, preflight OK,
  `finndaemon check` 20 PASS / 9 WARN / 1 FAIL (WSL proxy) / 3 SKIP.
- **Phase 7 (~/Operator):** EX-01/05/05b/06/07/08 PASS, Flow D PASS
  (known-limit `status=planned`); EX-02/EX-09 BLOCKED OWNER-STEP
  (`--consent yes` seeding + `_VIX` bars); EX-03/EX-04 TIMEOUT
  (`finn` not on `PATH`; UUID not in prompt).

Remaining OWNER-STEP items for the next session: VIX 4 threshold numbers,
`_VIX` bars collection, op-lh2 renewal (expires 2027-01-21), ratings
provider binding + AV key path, `--consent yes` thesis seeding
(>=1 SHORT + >=1 MID thesis), portfolio numbers, systemd calendars
(real server), `~/.local/bin/finn` on `PATH`. Details:
`docs/pending_to_fix.md` section "2026-12-29".
