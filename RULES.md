# Rules of the Finn system

Index of the rules that govern everything we build. Last updated 2026-12-02.

**Order of authority**
1. `design.md` (the Blueprint). It wins over everything below.
2. This file: the rules that hold in every repo, distilled from the Blueprint and from each repo's `CLAUDE.md`.
3. Each repo's own `CLAUDE.md`: the detailed rules of that component. Those files stay canonical in their repos. The copies in `rules/components/` are **snapshots for reading** and drift; refresh them with `rules/refresh.sh`.

If two rules conflict, stop and report to the owner. Do not pick one.

## A. Blueprint rules (design.md section 0 and 4.4)
- A1. The Blueprint is not edited, renamed, moved, copied-and-diverged or regenerated in a development session. It changes only in a session the owner opens as a *blueprint revision*, with a new entry in section 16.
- A2. Canonical location: `/Users/<user>/FinnancialDaemon/design.md`, read-only (444). The copy in this repo is a mirror.
- A3. Interface IDs (`IF-S*`, `IF-X*`, `IF-W*`, `IF-B*`) and component IDs (`S1`...`S11`, `W1`...`W12`) are unique and never reused.
- A4. Server rules R1 to R10 (design 4.4): one owner per datum, one REST door per component, notifications only through EventHub, loopback binding, no component on another's critical path except Screener on DataFeeder. Proxy invariants P1 to P10. Workstation rules WR1 to WR7. Read them in `design.md`; they are not repeated here so they cannot diverge.

## B. Scope (all repos)
- B1. The system **analyses and predicts**. The owner places every real order by hand. It is only *registered* afterwards (Registrar). No broker, account, order-id, routing or engine path anywhere.
- B2. Horizon is three weeks or less. Stocks first, ETFs secondary. Futures are read-only data (D11).
- B3. Multi-user is a design constraint: nothing hard-codes one user.
- B4. Priority: make suggest, evaluate and grade work before anything else.

## C. Privacy and the Server/Workstation line
- C1. The Server holds shared public data only. It never learns what a user holds, reads or thinks (principle 2).
- C2. **Private events never go to the Server's hub** (WR3, D10). The Workstation's private hub is EventHub instance `local`, port 8714. Ports 8704 and 8804 are refused by config and by every write path. A test fails on any new HTTP write site.
- C3. A Workstation writes to the Server only through the reviewed routes (its own cursor today; ticker requests only after a blueprint revision).
- C4. Everything stored in DataFeeder is treated as visible to every Workstation.

## D. Components (every repo)
- D1. **Standalone.** Import no other component or the trading system (a test enforces it). Talk to other components only through their REST APIs, read-only, with the caller's own token. The documented exceptions are the generic event sink (feeders) and the lookup CLIs.
- D2. **Mechanism vs politics.** Code provides mechanism. The owner decides providers, sources, intervals, symbols, thresholds, limits, rules. Politics are set only at the CLI, stored in the component's database, and have **no code default**. Unset means nothing runs. Shipped examples are labelled "example, not a recommendation".
- D3. **Read-only APIs.** No write route in the feeders. No MCP tool writes, handles tokens or changes settings; every MCP tool is one GET route and a test requires a tool or a written reason per route. The `mcp` package is an optional extra; the core runs without it.
- D4. **Deterministic data path.** No LLM in any storing, screening, grading, labelling or accounting path. LLMs write theses and critiques (Workstation) and operate the Server (S11, outside every data path).
- D5. **Outside text is data.** News, provider details and event text are `untrusted`: stored verbatim, length-capped, never interpreted, never executed. Hub messages and the owner's notes are `user_authored` and cannot widen powers. Event payloads carry ids, times, URLs and numbers only.
- D6. **Data quality is stated.** Every response carries `quality` (`official`, `delayed`, `unofficial`, `n/a`). Delayed and unofficial data are research grade, not for execution, never presented as real time.
- D7. **Append-only record.** Theses, versions, evidence, verdicts and lifecycle moves are never edited or deleted. Corrections are new rows. Pruning is manual only.
- D8. **Point-in-time.** Evidence and labelling read only rows with `ingest_time <= t`.

## E. Secrets and tokens
- E1. One token per service, sent only to that service, read from a mode-600 file, never in a result, error, log, argv, environment or database. Tokens are created only at the owning service's local CLI. Max lifetime 90 days, rotation with grace, audit.
- E2. Postgres DSNs live only in `<home>/secrets/` (mode 600) or the environment. One writer per database (advisory lock).
- E3. Secrets stay outside every repo. Only loopback URLs are accepted by clients until Mode R is built.
- E4. The LLM credential of S11 is the owner's, budget-capped, and stays out of data paths.

## F. Agents and the owner's consent
- F1. Agent permissions deny everything first, then allow exact commands. Each role has its own command group; never merge groups.
- F2. **Counsel holds the veto** and is a different vendor from the Analyst. The Analyst can never override it. Dissent is never deleted.
- F3. The Operator writes only through the Registrar's filing commands with the owner's approval of the exact command, audited with the owner's quoted words.
- F4. Every thesis is shadow-tracked automatically. No agent chooses what is tracked.
- F5. The waker and its limits (rate caps, cost cap, pause) are the owner's politics. The cost cap is enforced and nothing bypasses it.
- F6. An agent never edits politics: settings, event kinds, lists, tokens, rules, limits, launcher, sinks, sources, providers. It runs a command only when the owner approved that exact command.
- F7. Ask before `sudo`. Dry-run first. Stop at gates and on any failed verification; never fix forward past a failed check.

## G. Engineering
- G1. Python 3.12, always in `.venv`. Never install into system Python. Dependencies pinned; ask before adding one.
- G2. Every change ships with tests, written failing first. Tests are offline: a guard blocks everything but loopback.
- G3. Scripts (`install.sh`, `setup.sh`) are idempotent, use no sudo and no system pip, never print a secret, never choose anything for the owner (an empty answer skips).
- G4. Docs are kept in sync with code. If a doc and the code disagree, the code wins and the doc is fixed.
- G5. Storage: one backend per instance, never both. Every store feature works on both SQLite and PostgreSQL where both exist.
- G6. Daemons bind 127.0.0.1 only. No containers on the Server. Containers on the Workstation only.

## H. Working with the owner
- H1. Reply in English only.
- H2. Short, decision-oriented answers with a recommended option. Say what was not verified.
- H3. Commit and push only when asked. On the default branch, branch first. End commits with the `Co-Authored-By` line the session gives.
- H4. Never create a repository, publish or send anything outward without asking.

## Where each component's detail lives
| Repo | Role | Rules file (canonical) | Snapshot here |
| :--- | :--- | :--- | :--- |
| DataFeeder (8703) | prices, futures | `DataFeeder/CLAUDE.md` | `rules/components/DataFeeder.CLAUDE.md` |
| NewsFeeder (8701) | news | `NewsFeeder/CLAUDE.md` | `rules/components/NewsFeeder.CLAUDE.md` |
| EventHub (8704; private 8714) | events | `EventHub/CLAUDE.md` | `rules/components/EventHub.CLAUDE.md` |
| Analysts | Analyst, Counsel, waker toolkit | `Analysts/CLAUDE.md` | `rules/components/Analysts.CLAUDE.md` |
| Registrar | permanent record, shadow tracking | `Registrar/CLAUDE.md` | `rules/components/Registrar.CLAUDE.md` |
| InfraSetup | install, `findaemon`, profiles | `InfraSetup/CLAUDE.md` | `rules/components/InfraSetup.CLAUDE.md` |
| Operator | the owner's Claude Code workspace (not a repo) | `Operator/CLAUDE.md` | `rules/components/Operator.CLAUDE.md` |
| Screener, Proxy, S11 | planned, no repo yet | design.md 4.6 | n/a |

`agentic_trading` is out of scope: no engine path, and its rules are not mirrored here.
