Read /Users/<user>/FinnancialDaemon/Blueprints/CONTINUE_HERE.md (section 00 first), then `design.md` v2.1 (never edit it), `RULES.md`, `DECISIONS.md` (last three sections), and memory files `feedback-no-interface-change-without-approval`, `feedback-follow-v2-design`, `infrasetup-install-modes`, `priority-three-objectives`.

**Mode: autonomous. The owner closed the Blueprints on 2026-12-07 (v2.1) and asked you to continue without them.** English, short, component names (not W/S codes), say what was not verified.

**What you may do alone**
- Build to the blueprint as written, on feature branches, tests first, commit locally, **push branches only, never merge component repos**. The interfaces written in `design.md` v2.1 (including `setup.sh --mode`, S14 Predictor routes, IF-S31..34, IF-B8, `pd_` token, `/predictor`, the `finndaemon` rename, the prefix layout and the three users) are already approved.
- Update docs under `Blueprints/docs/` to match decisions already taken; commit and push Blueprints `main` for docs-only changes. Never edit `design.md`: a further revision needs the owner.
- Run tests, and use throwaway Postgres (recipe in `CONTINUE_HERE.md` 0b). Back up before touching anything live on this machine and say what you touched.

**Stop and ask the owner (AskUserQuestion, format as before) when**
1. any interface would change beyond what `design.md` v2.1 says (R13: show exact before and after);
2. a number is needed that the owner has not typed: Validator profile, Desk budgets, quotas and retention, gate statistics and criteria, Proxy limits, Screener lockout and `requests.*`, portfolio rules, ETF plan keys, `min_sample_size`;
3. you need a real credential, token, host, or to act on a real Linux server or the owner's live installs (Operator render stays held);
4. a blueprint conflict appears (stop and report; do not work around it).

**State after the 2026-12-07 autonomous session:** items 1 to 6 below were built on branches (see `CONTINUE_HERE.md` section 000 for heads and test counts); item 7 docs done. Start by asking the owner the numbered questions from that session's report (AskUserQuestion), record the answers in `DECISIONS.md`, then: review and merge branches only on the owner's word; build `finn user` (Analysts), the Desk host settings, the Predictor settings command, Registrar cleanup of `src/predictor`, Screener `CLAUDE.md` v2.1. The work order below is kept for reference.

**Work order (stop at the first blocker, then do the next unblocked item)**
1. **InfraSetup (`build-services`)**: `setup.sh --mode A|B|C` (alias `--profile`), the single-prefix layout, three users, `systemctl link` units, `etc/secrets` modes, `--backup-dir` refused inside the prefix, the printed old-home migration plan, rename to `finndaemon` with a `findaemon` wrapper, Predictor `--include predictor`, Desk DB role script. Offline tests (stub host), then macOS launchd paths. Nothing runs on a host.
2. **Predictor (new repo `Predictor`, port 8708)**: scaffold like the Screener, move the baselines out of `Registrar/src/predictor`, tests first per `docs/server/predictor.md`; refuse below the owner's minimum sample size. Create the repo locally; ask for the GitHub remote.
3. **Registrar-Hub (`build-hub`)**: the new labeller rule version behind unchanged interfaces, with its own golden tests; `origin` system|user mapping; evidence note plus references.
4. **Desk (`build-desk`)**: host adapters `api`, `claude`, `agy`, `opencode`, `hermes` with usage reporting, the generated allow-list, the working-directory hash in the run record. Real credentials stay blocked.
5. **Proxy (`build-proxy`)**: seven services (`/predictor`), spec v0.4. **Registrar/`finn user`**: eight tokens.
6. **Analysts (`build-w13`)**: Operator Tools read scores (IF-B8); the Desk code split stays as designed.
7. Refresh `rules/components/*` and the component `CLAUDE.md` files for v2.1 (branches in each repo, push branches), update `RULES.md` pending table, `CONTINUE_HERE.md`, this file; commit and push Blueprints.

Report at the end of each item: what was built, tests (counts), what was not verified, and the next blocker.
