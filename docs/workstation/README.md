# Workstation design documents (item 3)

> **v2.1 amendment (2026-12-07, `design.md` v2.1).** The Predictor (W8) is **retired** from the Workstation and runs on the Server as S14 (D33 closed, D44); IF-W15 and IF-W16 are retired and Operator Tools read scores through IF-B8. Mode B puts the Workstation in `$HOME/FinnDaemon` (`design.md` 4.10).


**Status:** v0.2, 2026-12-04, amended for blueprint v2.0 (Annex A; v0.1 was 2026-12-02). Detailed design and logic of the Workstation components of `design.md` v2.0 (section 5): W2 to W4 retired (the Desk is `docs/server/desk.md`), W13 Operator Tools new (`operator-tools.md`), W9 gains the fit check and sizer. Each document carries a **v2.0 amendment block** that overrides older text below it. These documents add detail and **change nothing in the blueprint**; `design.md` was not edited (hash `a425d731...ba2d7` identical in `/Users/<user>/FinnancialDaemon/design.md` and `Blueprints/design.md`, checked 2026-12-02). Where a document finds a hole, it is listed under "Gaps found in the blueprint" below for the owner; none is fixed here. Repos were read-only: nothing was run, built, committed or pushed. Docker was not running on this machine, so no container claim was tested.

## Index

| Document | Covers | Blueprint refs |
| :--- | :--- | :--- |
| `containers.md` | `finn-workstation` and `finn-pg`: images, build, volumes, secrets, network, hardening, Mode L host-loopback options with a recommendation and verification tests, Mode R, compose outline, upgrade and backup | 5.1, IF-W7, IF-W14, WR1, WR2, WR5, section 3 |
| `local-eventhub.md` | W6 on 8714: tokens, kinds, publishers; the Waker's second stream from the Server hub (cursor, dedupe, guard redesign); what remains | W5, W6, IF-W2, IF-W8, IF-W18, IF-W19, WR3, D10 |
| `portfolios.md` | W9: data model, ownership, CLI, held and pending exposed to W10 (IF-W20) without leaving the Workstation, D12 PENDING | W9, W10, IF-W20, section 7, D12 |
| `operator-tools.md` | **W13 Operator Tools (new in v2.0)**: read-only MCP tool per route, the allow-listed `finn` commands, `untrusted_text`, disclosure and consent, approval log | 5.3 W13, IF-W1, IF-W6, IF-W10, IF-W19, WR8 to WR12 |
| `agent-interface.md` | IF-W10: MCP stdio plus allow-listed CLI via `exec`, per-role matrix, host shims, bring-your-own LLM, enforced versus advisory | 5.1, IF-W10, IF-W11, IF-W17, WR2, D9 |
| `components-status.md` | W1-W12 spec check: state, gaps, tests first | 5.2, 5.3, 5.4 |
| `clients-for-mode-r.md` | each client's loopback rule with `file:line`, what changes for https and a path prefix, the private-event guard kept and made structural | 3, 4.13, 5.6 item 3, proxy.md section 7 |

Cite convention in all documents: `file:line` relative to `/Users/<user>/FinnancialDaemon/`.

## v2.0 status of the gap list

`design.md` v2.0 Annex B is the authority; the table summarises it for the `G-n` below (written against v1.4).

| Status | Gaps |
| :--- | :--- |
| Closed in `design.md` v2.0 | G-1, G-2 (D14), G-3 (D18), G-4 (D17), G-6 (D15), G-8 (definitions in W9), G-10 (D16), G-14 (fourth volume), G-16, G-17 (visible degraded state), G-18 (the Analyst is on the Server and never sees money), G-21 (four processes), G-22, G-23 (structural guard, WR3) |
| Open, for the build | G-5 and G-7 (WR2 in Placements A and B), G-9 (W6 kind list beyond the two required), G-11 (egress is a statement), G-12 (the release credential: the Server's Desk run job now; nothing on the Workstation, `containers.md` v2.0 block), G-13 (Registrar lock file), G-15 (`eventhub prune`), G-19 (base-URL convention), G-20 (Scheduler's schedule storage), G-24 (`redact_ticker`), G-25 (permission text through `docker exec`), G-26 (the Registrar profile gate) |
| New open items | `containers.md` O1, O2 (volumes, gate cache); `operator-tools.md` section 9 |

## Dependency order (what must exist before what)

1. **Shared client mechanism and guard** (`clients-for-mode-r.md` 3.1, 3.3), with its tests first. Independent of everything else; also removes a token-leak hole in the Predictor client even in Mode L (it accepts plain http to any host, `Registrar/src/predictor/pit.py:40-72`).
2. **W12 `finn-pg` and the five-role unattended init** (`containers.md` 2.2). Needed by W7, W8.
3. **Registrar read commands in JSON** (positions, pending), then the portfolio migration (`portfolios.md` section 9). Needed by W10 and the Operator.
4. **`finn-workstation` image, `finn-init`, W6 provisioned** (tokens, kinds). Needs 2 for the compose, and the lock file for the Registrar (G-13).
5. **Registrar and W11 publishers to W6** (outbox first).
6. **W5 multi-hub link and guard redesign** (`local-eventhub.md` 6). Needs 1 and 4.
7. **Agent Interface packaging**: shims, `--file` handling, generated permission files, `finn status` (IF-W17) (`agent-interface.md`). Needs 4.
8. **W11 Scheduler** (ports `nightly.sh` and `daily_after_close.sh`). Needs 4, 5.
9. **W10 Local Alerts.** Needs 1, 3, 4, and a Server hub token distinct from the Waker's (G-3), and the Server's `price_drop` (Screener, not here).
10. **W8 score path (IF-W16)** and **Operator Kit adapters** last; they need data and a stable interface.
11. **Mode L container reachability** is decided by platform before step 4's acceptance tests (`containers.md` 6): Mac option A; Linux and WSL2 need the Proxy (Mode R) unless the owner records an exception (G-1).

This does not contradict design section 12 (build order): it refines steps 1-3 for the Workstation and shows that step 2 (containers) on Linux and WSL2 depends on step 5's Proxy.

## Gaps found in the blueprint (ambiguities and contradictions; design.md not touched)

Each: what, where in the blueprint, what the repos show, and the question for the owner.

**Containers and networking**

- **G-1. Mode L cannot work from a container on Linux or WSL2.** Section 3 (Mode L: `http://127.0.0.1:<port>/v1`, no Proxy) and R5 (loopback only, "only the Proxy listens") contradict 5.6 "a container reaches the Server in Mode L" on any platform where `host-gateway` is not host loopback. Only Docker Desktop on macOS is expected to work (not verified). Options and recommendation in `containers.md` 6. Owner decision: accept "Linux/WSL2 same-host = Mode R with the Proxy" (recommended) or record an R5 exception for a host-side relay.
- **G-2. The Mode L base-URL rule is wrong inside a container.** Section 3 and RULES E3 ("only loopback URLs are accepted by clients until Mode R is built") would reject `http://host.docker.internal:<port>`. Needs the explicit single-host allow-list in `clients-for-mode-r.md` 3.4, which is a rule change.
- **G-11. "Outbound network only to the Server, the LLM endpoints and the notification endpoint" (5.1 rule 6) is not enforceable by Docker alone.** It is a statement, not a control. Enforceable only with host firewall rules (Linux, WSL2) or an egress proxy (a third container, which violates "two containers, no more", rule 3).
- **G-12. The release credential in the same container as agent-reachable commands.** WR2 says an agent holds no token file; the Registrar's `registrar_release` role exists so no agent can release a held Counsel verdict, and its DSN file must be mode 600 and owned by the running user (`Registrar/src/registrar/config.py:45-65`). 5.3 W12 says "only W7 and W8 connect" and does not mention the release role. Recommendation in `containers.md` 2.3: mount it only into a one-shot `ops` command.
- **G-13. Rule 7 says images are built from pinned lock files; the Registrar has none** (`Registrar/pyproject.toml:12`, only a direct pin).
- **G-14. Volume list incomplete.** 5.1 lists three volumes for `finn-workstation`; the Registrar needs a home for bundle archives and receipts (`REGISTRAR_HOME`, `Registrar/scripts/nightly.sh:18-22`), a fourth volume.
- **G-21. Process count wording.** 5.1 rule 4: "exactly three long-lived processes: the Scheduler (W11), the Waker (W5) and the Local EventHub (W6), plus the Local Alerts consumer": three plus one is four. Treated as four in `containers.md`; confirm.

**Agent placement**

- **G-5. WR2 versus Placement A.** "An agent holds no Docker socket" cannot hold when the agent host runs `docker exec` on the user's machine (IF-W10 Placement A). Advisory only (`agent-interface.md` 6). Owner decision: restate WR2 as "the system never hands an agent a socket, token or connection" and name malicious hosts out of scope, or require a separate OS user for the agent host.
- **G-6. How the Waker starts an agent host in Placement A is not specified.** IF-W3 is "a launcher command started with the prompt on stdin"; in Placement A the host is outside the container, which has no Docker socket, no published port and no host path. Proposed spool directory plus a host runner (`containers.md` 9, H2). Needs an owner decision because it introduces the one host bind mount.
- **G-7. Placement B and WR2.** In Placement B the agent host and the secrets share one container; WR2 can only be enforced by a split-user design (`agent-interface.md` 5), not by the container boundary.
- **G-4. Existing commands write to the Server and run host processes.** `analysts ticker lookup` and `analysts earnings refresh` stop and restart the Server's DataFeeder and call `datafeeder lookup` and `newsfeeder lookup` (`Analysts/src/analysts/feeders.py:1-14`, `ticker.py:88-125`). They contradict section 6 rule 1 (Workstations never write to the Server except IF-B3), RULES C3, WR3's wording, and cannot run in a container. Neither the blueprint (5.6) nor the ticker-request plan says they are removed; the plan's interim path (option C) is "discard with `not_covered`". `Operator/CLAUDE.md` still instructs the Operator to run them.

**Events and tokens**

- **G-3. One `eh_` token per user per service (4.7) versus two Workstation consumers of the Server hub (W5 and W10).** The cursor is the token name (4.7); a shared token means a shared forward-only cursor, so one consumer's ack can skip the other's events (`EventHub/docs/eventhub.md` line 140: two positions need two tokens). The onboarding script (4.13 item 9: "creates the four tokens") needs five.
- **G-9. W6's kind list is under-specified.** 5.3 W6 names `thesis_filed`, `filing_ingested`, `job_failed`, "user ideas and requests" and "the Scheduler's messages"; `Registrar/docs/registrar.md` section 9 lists fifteen kinds, and the Registrar does not publish at all today. Which subset the owner registers is politics; the blueprint should say which are required for W10 and W5 to work.
- **G-15. `eventhub prune` is not built** (the CLI parser has no `prune`, `EventHub/src/eventhub/cli.py:236-293`), while 4.8, 4.13 and `Registrar` assume it; W6 retention depends on it.
- **G-22. Interface status column overstates.** IF-W2 and IF-W6 say "exists (config points at the Server)"; 4.13 and 5.6 item 3 say the opposite (not verified, to build). Verified: no Workstation client can point at the Server (`clients-for-mode-r.md` section 2), and the Waker cannot even ack it today (`Analysts/src/analysts/wakerd.py:70-71`, `config.py:86-94`). Likewise IF-W20 "exists": the held/pending reads do not exist (G-8).
- **G-23. The private-event guard is address-based; Mode R makes the Server hub's address a normal HTTPS port.** WR3 and D10 are enforced by a port list (`Analysts/src/analysts/config.py:27, 86-94`); the blueprint does not say how WR3 is enforced once the hub is reached through the Proxy. Needs the structural guard in `clients-for-mode-r.md` 3.3.

**Portfolios and money**

- **G-8. "Held" and "pending" are used (W10, IF-W20, section 10) but never defined, and the reads do not exist.** Definitions proposed in `portfolios.md` 5; the choice that a plan not yet decided by the user is not pending is the owner's.
- **G-10. Who owns the user's money.** 5.2 puts W9 in the Registrar; today capital lives in the Toolkit's store (`Analysts/src/analysts/store.py:195-211`), used by `operator plan`. The blueprint is silent.
- **G-18. Money-blind rule versus "evaluate ideas against the user's portfolios" (5.3 W2).** The Toolkit keeps the Analyst and Counsel blind to money (`Analysts/src/analysts/mcp_server.py:418-421`; `Operator/CLAUDE.md` Flow A step 4). The blueprint does not say what of a portfolio the Analyst may see. Proposed: percentages and rule names only.
- **G-17. Fail-silent risk in alerts.** 5.3 W10 does not say what happens when the Registrar cannot answer "held?"; silence on a price drop is the worst failure. Proposed: visible degraded state.
- **G-24. W10 sends tickers to third-party notification channels.** Principle 2 protects what the **Server** learns; the blueprint does not address what `ntfy` or a webhook learns (a held ticker). Proposed: user choice plus `redact_ticker`.
- **D12 (futures in theses and portfolios) remains PENDING.** Not decided anywhere; both thesis subject regexes already refuse a futures symbol (`Analysts/src/analysts/thesis.py:20`, `Registrar/src/registrar/bundle.py:18`), so "no" is the current behaviour by accident (`portfolios.md` section 8).

**Scheduling and interfaces**

- **G-20. W11 has no stated storage for its schedule and no trigger other than the clock.** WR4 says schedules are politics set at the CLI; 5.1 rule 3 allows no extra volume; W6, the Toolkit and the Registrar own their own stores (WR1). The Server's `eod_closed` is the natural trigger for tracking and labelling but is not listed as W11 input (5.3 W11 lists only IF-W12).
- **G-19. Base-URL convention differs.** proxy.md section 2 says a Workstation's base is `https://<server>/<service>/v1`; Analysts' clients append `/v1` themselves (`Analysts/src/analysts/mcp_server.py:144`, `study.py:227-229`), the Registrar's and the Predictor's expect the base to end in `/v1` (`Registrar/src/registrar/prices.py:65, 109`, `predictor/pit.py:71`), and `daily_after_close.sh:42-80` converts between them. One convention is needed in the config contract.
- **G-25. IF-W10 does not state how permission text matches when the command is `docker exec`.** The existing allow-lists are command text (`Operator/.claude/settings.json`, `analyst_launcher.sh:46-47`); the blueprint's "same commands in both placements" is only true with host shims (`agent-interface.md` 4). Also `analysts --file` paths are host paths and break through `exec`.
- **G-26. The Registrar has no profile gate.** `PROFILE_GROUPS` governs only `analysts` (`cli.py:42-49`); `registrar` commands are gated by the host allow-list alone, yet `registrar order report` is the user's most sensitive write. F1 says "each role has its own command group; never merge groups" and has no Registrar side.
- **G-16. Stale statement in `CONTINUE_HERE.md`.** It says Analysts `private-hub-only` is "not merged to main"; Analysts `main` is at `d259880 Merge private-hub-only` (git log, 2026-12-02). Not a blueprint gap; the owner action "merge" is already done.

Numbering is by discovery, not by priority. The five that block starting build work are: **G-1** (Linux/WSL2 same-host), **G-3** (two Server hub tokens), **G-23** (guard redesign), **G-6** (waking a host agent in Placement A) and **G-4** (commands that write to the Server).

## What was not verified (whole set)

No code was executed. Not checked: any container behaviour (Docker was unavailable), Docker Desktop secret handling, `docker exec` with MCP stdio, `urllib` redirect header behaviour, `httpx` TLS with `trust_env=False`, a real Proxy, the Screener (does not exist), OpenCode permission matching, the test suites of any repo (counts and names only were read).
