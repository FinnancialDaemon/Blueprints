# Owner decisions awaiting blueprint revision v1.5

Recorded 2026-12-02 from the owner's interview answers. These are **decided by the owner but not yet in `design.md`** (frozen). They are applied only in a session the owner opens as a blueprint revision. Until then, designs in `docs/` use them as the stated direction.

| ID | Question | Decision | Consequence |
| :--- | :--- | :--- | :--- |
| D2 | Data licence for serving others | **Owner-only until licensed.** | Mode L only, no second user, no Proxy exposed, until a redistribution-capable licence is held (EODHD terms to check). Build continues. |
| D12 | Futures in theses and portfolios | **Data only for now.** | Theses and portfolios keep refusing futures symbols. Nothing to build. |
| A6 | Ticker requests | **Manual approval, anonymous count.** | Screener stores symbol, first-requested date and a counter only: no user, no per-request timestamp. The "max pending per token" limit is dropped. Owner sets: requests per token per day, expiry days, minimum bars for covered. |
| B6 | Coverage exposure | **Curated now, derived later.** | Proxy allows list members only for `universe`, `priority`, `benchmarks`; refuses list index, `levels`, `sources`; inspects the `list` news filter. Later `GET /screener/v1/coverage` replaces it. Proxy refuses to start unless `coverage.mode` is set (`curated` chosen). |
| D13 | Proxy implementation | **`finnproxy` on `h11`.** | One new pinned dependency (`h11`). Allow-list, query rule, no path logs, error shapes are our code and tests. |
| D14 | Mode L from a container | **Mac direct, others via Proxy.** | Docker Desktop for Mac uses `host.docker.internal` (to verify by tests T-N1..T-N7). Linux and WSL2 run the Proxy on the same host and use Mode R URLs. Clients get one declared gateway host. |
| D15 | Placement A | **Spool directory plus host runner.** | The Waker writes wake requests to a mounted spool directory; a host-side runner launches the user's agent. No Docker socket in the container. Shims named `analysts` and `registrar` needed. |
| D16 | Owner of the user's money | **Registrar.** | Portfolio definitions and positions move to the Registrar (migration, person-only TTY CLI, JSON reads for held and pending). Analyst and Counsel stay money-blind. |
| D17 | Ticker lookup and earnings refresh | **Owner-side only, removed from the Workstation.** | Moves to the Server owner's CLI. Workstations use ticker requests. Operator instructions updated. |
| D18 | Server-hub tokens per user | **Five tokens, one per consumer.** | `<user>.datafeeder`, `.newsfeeder`, `.screener`, `.eventhub-waker`, `.eventhub-alerts`. Server-hub token files named `eventhub-server-*.token`. |
| D19 | `finn user --ttl` | **Required, no default.** | `finn user add` refuses without `--ttl`. |
| D20 | Multi-user service changes | **Build C3 and C2.** | C3: `--user`, `--since`, `--json` on list and audit, EventHub `--limit` keeps newest. C2: DataFeeder and NewsFeeder `--file` safety as EventHub. C1, C4, C5 not built. |
| D21 | Install `--profile server` | **Narrow stays the default.** | Old bundle only with `--include analysts|registrar|trading`. |
| Dep | New dependency approvals | `h11` approved (see D13). | |

## Still open
Server-design gaps needing a decision (docs/server/README.md): G1 CLI verb for the daemon, G6 end-of-day time, G18 point-in-time instant, G22 `read:untrusted` scope, G28 EventHub lockout behind the Proxy, G3/G4 profile table and run uniqueness, G5 `horizon_days` unit, G8 trading calendar source, G11 snapshot keys, G19 STOCK vs ETF, G24 Screener outbox, G35 R6 vs Setup mode, G46 earnings calendar route. Workstation gaps: docs/workstation/README.md (G-1..G-26).
