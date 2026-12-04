# CONTINUE HERE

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
