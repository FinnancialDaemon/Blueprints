# CONTINUE HERE

Read this first in the next session. Last updated 2026-12-04 (docs of Annex A merged to `main` at `5b24467`).

## 0. STANDING ORDERS FROM THE OWNER (2026-12-04)
- **Follow blueprint v2.0 as written** (`design.md`, frozen). Do not propose reordering or trimming the build (memory `feedback-follow-v2-design`).
- **Work without the owner.** The owner said "continue without me": do the autonomous items below, on **feature branches, tests first, commit locally. Push or merge only when the owner asks.** Never touch real data, real keys, a real Linux host, or the owner's live installs.
- The owner's numbers (Validator thresholds, Desk budgets and quotas, gate criteria, `max_filing_lag_sessions`, minimum sample size, Proxy limits) are **never invented**: leave them unset and make the code refuse and say what is missing.
- Reply in English, short, decision-oriented, say what was not verified.

## 1. STATE
- Blueprint v2.0 adopted; Annex A **docs** done and merged (RULES.md, `docs/proxy.md` v0.3, `docs/server/*` including new `desk.md` and `registrar-hub.md`, `docs/workstation/*` including new `operator-tools.md`, `multiuser.md`, `install-profiles.md`, ticker plan). `design.md` canonical and mirror hashes identical (`7a9960f2bbb7767865be3934bcb2a965462b5149d62d714694adcbf3c185bfb6`).
- **Nothing has been built for v2.0.** Code repos still hold v1.4 behaviour.
- Open owner decisions (do not decide): D33, D34, system rejections public?, plus the O-items at the end of `desk.md`, `registrar-hub.md`, `operator-tools.md`, `containers.md`, `docs/proxy.md`.
- Redundant merged branches (delete only if the owner says): `annex-a-docs`, `annex-a-proxy`, `annex-a-rules`, `blueprint-v2.0-draft`.

## 2. AUTONOMOUS WORK, IN ORDER
### Task 1: the four component rule files (docs only, no behaviour change)
Amend to v2.0, then run `rules/refresh.sh` (it copies `{Analysts,DataFeeder,EventHub,InfraSetup,NewsFeeder,Registrar,Operator}/CLAUDE.md` into `rules/components/`; it does NOT copy `InfraSetup/agents/operator.md`). Then update the "Pending amendments" table in `RULES.md` and drop the "(to be amended)" tags in its component table. Per-file plan (from a read-only survey of 2026-12-04):

**`Analysts/CLAUDE.md`** (12 KB, branch `main`, clean). Replace lines 3-6: Analyst, Counsel and Toolkit become roles of the Server Desk (S12); Waker (W5) and read tools (W13) go to the Workstation; the repo is being split; code still holds both until a later build step. Line 11: under v2.0 the Desk run job holds the read tokens. Lines 19-20: `ticker lookup`, `earnings_picks`, `operator brief|plan` are owner-side only (D17) or move to W13/W9 (plan by code, WR9). Lines 33-37: filing is the Desk's outbox (IF-S24) into Registrar-Hub; only an approve that passed the Validator publishes, only the Hub announces (R11); the Desk refuses the same vendor for both roles (F2); Counsel never edits a plan; a submission is a symbol only (D37). Lines 41-46: waker only wakes the Operator; budget pools replace waker caps; settings become Desk-profile politics with no defaults. Line 45 ("Registrar stub makes no request") is stale. No test reads this file.

**`Operator/CLAUDE.md`** (16 KB, **not a git repo**; byte-identical to `Analysts/deploy/operator_workspace/CLAUDE.md`). Edit the **Analysts copy first**, then copy to `Operator/` (`Analysts/deploy/render_operator.sh` does this; `test_deploy.py:470-471` compares bytes). Changes: no local Analyst or Counsel; flow A uses W13 read tools and shows the Analyst's view beside Counsel's and the Validator's report and the gate state (`paper only`, WR11); `analysts operator brief|plan|decide` become `finn fit`, `finn size` (shown unchanged, `PAPER`, WR9) and `registrar decision`; the user's idea is `finn submit SYMBOL` after the disclosure and consent, polled with `finn submissions poll` (WR8, D37, no free text); remove `analysts ticker lookup` and `earnings refresh` (D17), replace by `finn ticker request`; add the WR10 `untrusted_text` rule and the F8 rule; rewrite the enforcement paragraph to WR12 (approval logged before the write, fail closed, evidence not proof). **Lockstep tests that will fail unless updated in the same change:** `Analysts/tests/test_deploy.py:575-580` (`test_operator_claude_md_keeps_the_rules`, required strings: "operator ideas", "outside the operator profile's commands", "report list|show", "Todavía no", "You never", "analysts ticker lookup SYMBOL"), `Analysts/tests/test_operator_brief.py:642-646` (same pair in all three copies including the `agentic_trading` copy). `Operator/.claude/settings.json` equals `Analysts/agents/operator-settings.json` and is tied to `cli.PROFILE_GROUPS["operator"]` (`test_operator_brief.py:552-555`, `test_deploy.py:423`): **change permissions only if the three move together**; a CLAUDE.md-only edit does not touch them. Note the required strings above were written for v1.4: update the tests to the v2.0 wording rather than keeping dead v1.4 phrases, and say so in the commit.

**`Registrar/CLAUDE.md`** (6 KB, `main`, clean, no test reads it). Add: two instances of one software (`registrar --instance hub`, db `registrar_hub`, `plane=hub`, 8707; personal `plane=workstation`); `plane=hub` refuses every money and portfolio command; `visibility` public|submitter and no route returns a submitter row; shadow tracking lives only in the Hub; the personal instance compares its real orders with the Hub's outcome (IF-B6); money in exact decimals; decisions per (thesis, portfolio) with thesis copy, fit result and gate state frozen; Hub read API (read-only REST, writes only via filing ingest); the Desk's filing outbox (IF-S24) and the Hub's transactional outbox; `release` belongs to the Desk run job only; late-filing guard (D40); shadow-order rules (S13); go-live gate (D35); `approvals` table (WR12); submissions symbol-only; D39 inert examples. "Profile gate" is not defined in S13: confirm in `docs/server/registrar-hub.md` (it is not there; keep it as a Workstation item per design 5.6 item 7).

**`InfraSetup/agents/operator.md`** (8 KB, branch `install-profiles`, clean; InfraSetup is on a branch, **do not merge it**). Becomes the Server Operator (S11) prompt: unqualified "Operator" means W1; Operate and Setup modes; never create/rotate/revoke tokens, never change the Desk's budget, quotas or profile, never read the Desk's credential (prints the command); remove the Workstation Operator parts (lines 36-39); replace waker commands with the Desk, Registrar-Hub and Screener read-only status commands. **Keep the strings the test requires** (`InfraSetup/tests/test_opencode.sh:40-62`): the starry header in the first 5 lines, "NO POLITICS", "settings", "watch list", "tokens", "manually", "REGISTERED", "no free write path", "Tool permission matrix", "never read, print", and (line 57) "dry-run", "back up", "rollback", "one change at a time", "logs". Do not rename the file now (`test_opencode.sh`, `deploy/opencode/gen_opencode_config.sh`, `opencode.json.example` reference it). `InfraSetup/CLAUDE.md` is also v1.4 (not on the list but in the RULES pending table); `InfraSetup/AGENTS.md` must stay byte-identical to `CLAUDE.md` (`test_opencode.sh:26`) and CLAUDE.md must mention `test_install_profiles.sh`.

Run each repo's test suite (offline) before and after. Commit per repo on a branch `v2-rules`; do not push.

### Task 2: build the Screener (step 1, new repo `Screener`, port 8705)
Spec: `docs/server/screener.md` (580 lines, complete, with the v2.0 amendment at lines 8-14). Handoff findings (read-only survey 2026-12-04):
- **Layout and tooling: copy DataFeeder** (EventHub is the minimal variant): root `.git`, `.gitattributes` (`*.sh text eol=lf`, `*.py text eol=lf`), `.gitignore`, `AGENTS.md` (3 lines pointing to CLAUDE.md), `CLAUDE.md` (shortest model: `EventHub/CLAUDE.md`, 36 lines), `README.md`, `LICENSE`, `docs/`, `install.sh`, `setup.sh`, `src/screener/{__init__,__main__,api,auth,cli,clock,config,daemon,errors}.py`, `tests/`, `pyproject.toml`, `requirements.lock`. `pyproject`: setuptools>=68, `requires-python >=3.12`, `[project.scripts] screener = "screener.cli:main"`, pytest `testpaths=["tests"]`. **All dependencies exact-pinned**; ask the owner before adding any not already in a sibling (httpx 0.28.1, psycopg[binary] 3.3.8, psycopg-pool 3.3.3, pytest 9.1.1, respx 0.23.1 are the sibling set; Screener is Postgres-only so psycopg is a core dependency). Locks are flat `pip freeze`.
- **Config/CLI/daemon: copy EventHub** (`config.py:23-60` home and `Instance`, port offset 5 so 8705 and 8805, `cli.py:232-305` global `--home/--instance/--port` and `main(argv, out, *, clock, sleep)` for testability, `daemon.py` pidfile and start). Jobs (`run`, `grade`, `drop`, `coverage`) are NOT in the daemon and use per-kind PG advisory locks (GAP-9) and exit codes 0/1/2/3/4.
- **HTTP is stdlib `ThreadingHTTPServer`** with a ROUTES tuple and `.handle(method,path,headers,body,client)` (`DataFeeder/src/datafeeder/api.py:147-166, 653`). **Tokens:** copy `EventHub/src/eventhub/auth.py` (prefix `sc`, scopes `read` and `request`, drop `source`); the existing stores are SQLite-first so the **PG port of tokens/token_audit is new work** (`screener.md` 244-249). **PG layer:** reuse `DataFeeder/src/datafeeder/pgdb.py` and `dbconfig.py` patterns (DSN from `<home>/secrets/pg.dsn`, never print it); there is **no migration framework**: use `CREATE TABLE IF NOT EXISTS` in an `ensure_schema` plus a `schema_version` row; append-only triggers as `EventHub/src/eventhub/store.py:54`.
- **Outbox publishing:** pattern in `DataFeeder/src/datafeeder/store.py:565-625` (queue inside the fact's transaction) and `sink.py:142-270` (drain: 200 deletes, 400/413/422 bisect to the bad fact, 401/403/5xx keep and back off). Screener has no loop: it drains at the end of each job.
- **Tests offline:** `DataFeeder/tests/conftest.py` autouse `temp_home` and `no_network`; PG tests use `SCREENER_TEST_PG_DSN` and skip when unset, with a throwaway schema per test; fake servers are loopback `http.server` threads; `FakeClock`. A standalone guard test (AST scan; forbidden imports `datafeeder newsfeeder eventhub analysts registrar trading`). Run: `./install.sh --with-tests && .venv/bin/pytest`.
- **Calls:** DataFeeder GET `/v1/health`, `/v1/lists/{name}`, `/v1/bars/{symbol}`, `/v1/bars?symbols=` (chunks of 100), `/v1/quotes/{symbol}`, `/v1/earnings/calendar` (max 93 days), `/v1/adjustments`, `/v1/symbols`; NewsFeeder `/v1/news` (needs `read:untrusted`); EventHub `POST /v1/events` (kinds must be registered first).
- **Build order:** 0 scaffold (pyproject, locks, conftest, config/errors/clock, standalone test); 1 PG layer + schema + append-only triggers + profile validator/hash + `profile` and `config` commands; 2 pure snapshot functions; 3 DataFeeder client + fake server; 4 `run` (EOD + screen, atomic runs, exit codes); 5 outbox and payload validation; 6 tokens + REST + daemon; 7 `grade`; 8 `drop`; 9 doctor/status/runs CLI; 10 install/setup + `findaemon` entries; 11 ticker requests (IF-B7: `POST/GET /v1/ticker-requests`, scope `request`, token id never audited). **First five failing tests:** (1) the four event payload contracts (`eod_closed`, `idea_published`, `idea_graded`, `price_drop`) against EventHub's payload rules (no float, at most 16 keys, strings at most 512 chars); (2) standalone/allowed-call AST test; (3) profile validator and hash, and "no profile: run/grade/drop exit 4 and write nothing"; (4) snapshot functions (ATR, EMA seeding, `rel_volume` with zero mean, `sessions_between` with a holiday, closed key set); (5) EOD rule (below threshold waits, 95 of 100 boundary, `not_before_ny`, `eod_closed` once).
- Honour GAP-1..27 of `docs/server/README.md`; GAP-46 (earnings calendar missing from the IF-S6 route list) is closed in v2.0 text.
- A new repo needs `git init` and the owner's GitHub remote: **create the repo locally only; do not create a remote or push.**

### Task 3 (after 1 and 2): Registrar-Hub (step 6), then Desk (step 5), then W13
Build with tests first per `docs/server/registrar-hub.md` section 10, `desk.md` section 11 and `docs/workstation/operator-tools.md` section 8. A read-only survey of `Registrar/` and `Analysts/` for this task was requested on 2026-12-04; if its report is not appended below, redo it before starting (layout, roles and migrations, where bundle ingest/envelope/receipts live, how `track.py` and labelling differ from the rules in `registrar-hub.md` section 6, which Analysts modules keep/move/drop for the Desk and W13, test commands and counts).

<!-- SURVEY-REGISTRAR-HUB-PLACEHOLDER -->

## 3. WORKING RULES (all repos)
Blueprint wins on any conflict: stop and report. Never edit `design.md`. Component repos: do not commit or push unless asked; branch first when on the default branch; keep `.gitattributes` LF rules; pin dependencies exactly and ask before adding one. Never run anything against live data or install into the owner's live setup. Verify with the repo's own tests and say what was not verified.

---
(Older content of this file follows unchanged.)

Read this first in the next session. Last updated 2026-12-03 (v2.0 adopted).

## 2026-12-03: blueprint v2.0 ADOPTED
The owner opened a **blueprint revision** session, moved thesis authoring to the Server, reviewed the draft and **adopted it the same day**. **`design.md` is now v2.0 and is the binding text.** v1.4 is archived read-only at `archive/design_v1.4.md` (sha256 `a425d731f9bc047723b5cdf56dc3b243b132ffd93872dad800d5b7c7b3bba2d7`). v2.0 sha256: `7a9960f2bbb7767865be3934bcb2a965462b5149d62d714694adcbf3c185bfb6` (check: `shasum -a 256 design.md ../design.md` must print the same hash; both are chmod 444).
- **What it changes:** new S12 Desk (Analyst, Counsel, deterministic Validator, user-submission intake, budget gate) and S13 Registrar-Hub (second Registrar instance: shared thesis record, shadow tracking, public thesis API); W2 to W4 retired from the Workstation; new W13 Operator Tools; W9 gains the fit check and sizer; boundary IF-B4 to IF-B7; rules R11, R12, WR8, WR9; the Proxy fronts six services with three POSTs.
- **What it absorbs:** every decision of `DECISIONS.md` (D2, D12, A6, B6, D13 to D21), and it closes or re-lists all 73 gaps (Annex B). New decisions D22 to D41 are recorded in `DECISIONS.md` (D35 to D39 were added after the owner's review: go-live gate, split budget with dry run, no free text in submissions, untrusted Server text, example profiles). D40 (late-filing guard) and D41 (exact-command approval, WR12) were added last, with the owner's accepted trade-offs in Annex C. Annex D of the draft is the full interface matrix.
- **Done:** v1.4 archived, canonical replaced, mirror re-copied, hashes checked.
- **Annex A progress:** `RULES.md` is amended (2026-12-03, aligned with v2.0; its last section lists what is still pending). `docs/proxy.md` is amended (v0.3, 2026-12-04: 42 routes, 39 GET and 3 POST; open O1 to O4). `docs/server/` (new `desk.md`, `registrar-hub.md`), `docs/workstation/` (new `operator-tools.md`), `multiuser.md`, `install-profiles.md` and the ticker plan are amended (2026-12-04, on branch `annex-a-docs`). **Next:** `Analysts`, `Operator`, `Registrar`, `InfraSetup` (code repos, separate sessions), then `rules/refresh.sh` for the snapshots. Until then **the snapshots in `rules/components/`, the component `CLAUDE.md` files, `docs/proxy.md`, `docs/server/` and `docs/workstation/` still describe v1.4 and conflict with v2.0 in places** (for example RULES D4, the Workstation Analyst, five tokens, the Proxy's four services). Per `design.md` section 0 rule 4, stop and report to the owner when work meets such a conflict; the blueprint wins.
- **Open:** D33 (Predictor placement, decide at build step 7) and D34 (confirm user submissions as build step 2, because objective #2 depends on them). The Validator's thresholds and the Desk's budget and quotas are the owner's and are not set by the draft.
- **Nothing was built or run.** The draft's own "not verified" list stands.

## What this repo is
The design record of **Finn** (FinnancialDaemon): a stock analysis and prediction system. Manual order execution only, swing horizon of three weeks or less, ETFs secondary, multi-user as a design constraint. The code lives in sibling repos under `~/FinnancialDaemon/`.

## Files
| File | Status |
| :--- | :--- |
| `design.md` | **Blueprint v2.0. Frozen.** Mirror of `/Users/<user>/FinnancialDaemon/design.md`. v1.4 is in `archive/design_v1.4.md`. |
| `RULES.md` | Index of the rules of the whole system (authority order, scope, privacy, components, secrets, agents, engineering). Snapshots of each repo's `CLAUDE.md` in `rules/components/`; refresh with `rules/refresh.sh`. |
| `docs/proxy.md` | Proxy (S6) interface v0.3 (v2.0): 42 routes (39 GET, 3 POST), route IDs DF/NF/SC/EH/DS/RG, refused list, P10 and P11 rules. |
| `docs/plan_ticker_requests_and_coverage.md` | Plan v0.1. **Not applied to the blueprint.** Ticker requests (Part A), coverage exposure (Part B), the blueprint revision it needs (Part C). |

## Rules for the blueprint
- `design.md` is edited only in a session the owner explicitly opens as a **blueprint revision**. Otherwise never edit, rename, move or regenerate it.
- Its own section 0 fixes the canonical location at `/Users/<user>/FinnancialDaemon/design.md` (kept chmod 444). The copy here is a snapshot placed by the owner's request on 2026-12-02. On a revision, update the canonical file first, then re-copy it here in the same commit.
- Check the two are identical:
  `shasum -a 256 design.md ../design.md` must print the same hash. Hash at v2.0: `7a9960f2bbb7767865be3934bcb2a965462b5149d62d714694adcbf3c185bfb6` (v1.4 was `a425d731...ba2d7`, now in `archive/design_v1.4.md`).
- If work conflicts with the blueprint, stop and report to the owner.

## Decisions closed (design.md section 15)
D1 containers on the Workstation yes, on the Server no. D3, D4 (an LLM on the Server is allowed: the Server Operator S11, owner's credential, outside every data path), D6 to D11 (D10: private events never reach the Server; D11: futures are read-only data).

## Design work added 2026-12-02 (agent-written, read-only analysis, nothing built)
| Path | Content |
| :--- | :--- |
| `docs/multiuser.md` | `finn user add\|list\|revoke\|rotate\|audit`: a user is a label on tokens named `<user>.<service>` (max user name 29 chars). No service change required. Options C1 to C5, open choices O1 to O9. |
| `docs/server/` | Detailed designs: `screener.md`, `proxy.md`, `server-operator.md`, `runbook-outline.md`, **`desk.md`, `registrar-hub.md` (new, v2.0)**, README with 47 gaps (`GAP-n`) and their v2.0 status. |
| `docs/workstation/` | `containers.md`, `local-eventhub.md`, `portfolios.md`, `agent-interface.md`, `components-status.md`, `clients-for-mode-r.md`, **`operator-tools.md` (new, v2.0)**, README with 26 gaps (`G-n`) and their v2.0 status. |
| `docs/install-profiles.md` | Install profiles `server`, `workstation`, `full`. Code is in InfraSetup branch `install-profiles` (head 6aa29ee, pushed 2026-12-03 as branch `install-profiles`, **not merged to `main`**). Decision taken: the narrow `--profile server` stays the default. |

All gap lists fed the blueprint revision, now adopted as v2.0 (see its Annex B for the status of every gap). Gaps that block a correct build: see the READMEs and the session summary.

## Decisions taken (2026-12-02)
See `DECISIONS.md`: D2, D12, A6, B6 and D13 to D21 were decided and are now absorbed in `design.md` v2.0 (the v1.5 label was never used). The list below is partly superseded; what remains open is at the end of `DECISIONS.md`.

## Open decisions (owner), older list
1. **D2** data licence for serving other users, including the futures source. The `yahoo` adapter's terms forbid automated access.
2. **D12** are futures allowed in theses and portfolios, or only data?
3. **Plan A6** ticker requests: approval policy (manual recommended), anonymous demand count acceptable, the four limits (requests per token per day, max pending, expiry days, min bars), backfill batching.
4. **Plan B6** coverage exposure: option 2 now (Proxy allows only the lists `universe`, `priority`, `benchmarks`) and option 3 later (`GET /screener/v1/coverage`); are those three names right; accept that everything in DataFeeder is public.
5. `docs/proxy.md` open items O1 (symbols outside the universe) and O2 (levels and lists exposure) are answered by the plan above.

## Proposed next steps
1. Owner answers the open decisions above.
2. ~~Open a blueprint revision (v1.5)~~ Done as v2.0 on 2026-12-03. The next step is Annex A of `design.md` (amend RULES.md and the component docs), then the build order of section 12.
3. Build order is design.md section 12 (9 steps). Not started: Screener (S5, port 8705), Proxy (S6), runbook (S10), Server Operator (S11), Workstation containers (`finn-workstation`, `finn-pg`), Local EventHub W6 (8714), second Waker stream from the Server hub (IF-W2), portfolio definitions (W9). Required work and unverified items: design.md 4.13 and 5.6.

## State of the code repos (checked 2026-12-01)
- DataFeeder, EventHub, NewsFeeder, Registrar, `agentic_trading`: clean, equal to `origin/main` (checked 2026-12-03).
- **InfraSetup**: branch `install-profiles` (install profiles server, workstation, full) is pushed; merge to `main` is the owner's call.
- **Analysts**: commit `d051b41` "Private events never reach the Server's hub", **merged to `main` and pushed on 2026-12-02 (`d259880`)**. It fixes the private-event leak (design WR3, D10): the toolkit's `eventhub` is now the private hub, instance `local`, port 8714; the Server hub ports 8704/8804 are refused by config and by every write path; `tests/test_private_events.py` guards it. Full suite: 2057 passed, 1 skipped.
- `Operator/` is a plain folder, not a git repo.

## Owner actions waiting
- Existing deployments: Analysts no longer reaches EventHub on 8704. Start a private instance (`eventhub --instance local --port 8714 start`) and create the token files with the commands `setup.sh` prints. InfraSetup and `findaemon` do not know this instance yet.

## Known gaps (not verified)
- A container reaching the host's loopback in Mode L.
- Existing clients (Analysts, Registrar, Predictor) accept only loopback URLs and must accept https with a path prefix for Server GETs before Mode R works.
- The `findaemon-*` units on a real Linux host.

## Working conventions
Reply in English. Short, decision-oriented answers with a recommendation; say what was not verified. Commit and push only when asked; branch first when on the default branch.
