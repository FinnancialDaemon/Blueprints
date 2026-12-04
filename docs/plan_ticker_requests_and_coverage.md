# Plan: requesting a ticker, and what coverage a Workstation may see

**Status:** plan v0.1, 2026-12-01. Nothing here is built or applied to `design.md`. Section 6 lists the exact blueprint revision it would need, to be applied only when the owner approves.

**Status update (2026-12-04): adopted.** `design.md` v2.0 applies this plan: ticker requests are **IF-B7** (A6 decided: manual approval, anonymous count) and coverage exposure is **curated** (B6, invariant P10 of the Proxy). The Part C blueprint revision is part of v2.0 and this plan is kept as the rationale. Where details differ (route IDs SC8 and SC9, the Proxy's `list` query rule), `docs/proxy.md` v0.3 and `docs/server/screener.md` win. `GET /screener/v1/coverage` ("derived later") is still not built.

**Context:** `docs/proxy.md` open items O1 (symbols outside the universe) and O2 (coverage exposure).

---

## Part A. Requesting a ticker

### A1. The problem

The Server covers a fixed `universe` (design 4.6, S2). An idea on a ticker outside it has no data: no frozen evidence snapshot, no shadow tracking, no grading. Grading needs the symbol in the Server's price store whatever else is decided, so the symbol must be added **on the Server**. The Workstation therefore needs a way to ask.

### A2. Constraints from the blueprint

| Constraint | Consequence |
| :--- | :--- |
| Workstations never write to the Server except their own cursor (section 6, rule 1) | A request is a new, deliberate exception. It needs a blueprint revision and one new allowed `POST`. |
| The Server never learns what a user holds or reads (principle 2) | A request discloses a ticker of interest. It must be stored without the requester's identity. |
| R1: one owner per datum | DataFeeder and NewsFeeder own the lists. Nothing but their own CLIs changes a list. |
| R2/R4: no component calls another's CLI | The component that stores requests cannot add the symbol to the lists itself. |
| Politics are the owner's | Whether a ticker is added, and how many may be requested, is the owner's decision, with no default. |
| Provider quota and licence (D2) | Every added symbol costs backfill and collection quota. Adding must stay an owner decision. |

### A3. Options

| Option | How | Verdict |
| :--- | :--- | :--- |
| **A. Request queue on the Server** | A new `POST` route stores the request; the owner approves at the CLIs; the Workstation sees the status. | **Recommended.** |
| **B. The Workstation fetches the data itself** | The user brings a provider key and a local price store. | Rejected: grading and shadow tracking must read the Server's point-in-time prices, and data lineage would split in two. |
| **C. Ask the owner out of band** | The user messages the owner, who adds the symbol. | Zero code. Kept as the **interim path** until A exists, and as the fallback afterwards. |

### A4. Design of option A

**Owner of requests: the Screener (S5).** It already owns "what is screened" and reads the lists through REST, so it can see the outcome without touching another component.

**Interface (new, IF-B4)**

| Route | Scope | Purpose |
| :--- | :--- | :--- |
| `POST /screener/v1/ticker-requests` body `{"symbol": "XYZ"}` | `request` | ask for coverage of one ticker |
| `GET /screener/v1/ticker-requests?symbols=A,B` | `read` | status of only the symbols asked about (no "list all": a user cannot see other users' requests) |

**Answers to the POST:** `covered` (already in `universe` with history), `pending` (stored, or already pending), `refused` with a reason (bad syntax; a futures symbol; not on the provider's coverage; rate limit; pending cap).

**States:** `pending` → `covered` | `rejected` | `expired`.

**Anonymity.** The request is stored as `symbol`, `first_requested_at`, `count`. The token id is used only for rate limiting in memory and is never written. The Server cannot tell which user wanted a ticker, only how many asked.

**Approval (owner, at the CLIs, as today):**
1. `screener requests list` shows pending symbols with counts.
2. The owner decides. To approve: `datafeeder lists add universe SYM` and `newsfeeder lists add universe SYM`, then the backfill (`datafeeder collect backfill`, which needs the daemon stopped around it). The Server Operator (S11) may do these in Setup mode with the owner's approval of each command.
3. To reject: `screener requests reject SYM --reason CODE`.
4. The Screener detects coverage on its own: when `SYM` is in the `universe` list and DataFeeder reports at least N daily bars (N is the owner's setting), it marks the request `covered` and publishes the event below. No manual "close" step.

**Event (new kind, unfiltered):** `ticker_status`, ref `symbol:status`, keys `symbol`, `status` (`covered` or `rejected`), `reason` (a code). Coverage is public information, so every Workstation may receive it.

**Owner's politics (all set at the Screener CLI, no defaults):** requests per token per day, maximum pending, expiry in days, minimum bars to count as covered, the allowed instrument types (stocks and ETFs only; futures roots are never requested this way).

**Workstation side**
1. The Operator Kit, on an idea for an uncovered ticker, calls `analysts ticker request SYMBOL` and tells the user the status.
2. The idea is still recorded (objective #3: everything is recorded) with stage `awaiting_coverage` and no evidence snapshot. It is never silently dropped.
3. A Waker rule on `ticker_status` with status `covered` wakes the Analyst to evaluate the waiting idea, using the new data. Time passed is recorded, so the later evaluation is never mistaken for the original moment.
4. If the ticker is `rejected`, the idea closes with that reason, recorded.

**Proxy:** one new allowed `POST` (`/screener/v1/ticker-requests`, body at most 256 bytes) and one `GET`. The 1 KiB body limit and the other rules stay.

### A5. Build steps

1. Blueprint revision (section 6 below).
2. Screener: `ticker_requests` table, the two routes, the CLI (`requests list|reject`), coverage detection, the `ticker_status` kind; tests first.
3. Proxy allow-list and tests.
4. Workstation: `analysts ticker request`, the `awaiting_coverage` stage and the Waker rule; tests first.
5. Runbook entry for the owner's approval steps.

Until step 2 is done, the interim path (option C) applies, and the Analyst discards the idea with the recorded reason `not_covered`.

### A6. Decisions needed from the owner

1. **Approval policy:** always manual (recommended), or automatic when the provider returns data and the owner's quota allows?
2. **Anonymous demand:** is "count only, no identity" acceptable, or should the Server know who asked?
3. **The four limits** in "Owner's politics": your numbers.
4. **Backfill:** `collect backfill` needs DataFeeder's writer lock, so it stops collection briefly. Batch the approvals (for example nightly) or backfill each one?

---

## Part B. What coverage a Workstation may see

### B1. The problem

`docs/proxy.md` currently allows the routes the Analysts toolkit uses. Several of them expose the Server owner's setup rather than market data, and some expose more than they appear to:

| Route | What it reveals |
| :--- | :--- |
| `GET /datafeeder/v1/lists` and `/newsfeeder/v1/lists` | the names of **every** list, including the owner's private groupings |
| `GET /datafeeder/v1/lists/{name}` and `/newsfeeder/v1/lists/{name}` | members of any list the caller can name |
| `GET /datafeeder/v1/levels` | providers, intervals and granularities the Server runs |
| `GET /newsfeeder/v1/sources` | source names and crawl `detail` text (untrusted text) |
| `GET /newsfeeder/v1/news?list=` and `/tickers/{symbol}/news?list=` | news tagged by members of any named list, which discloses that list's membership indirectly |
| `GET /datafeeder/v1/symbols` | **every** symbol stored, including the owner's own ad-hoc lookups and personal interests |

### B2. Principle

A Workstation sees what it needs to use the Server's data and nothing about how the Server is run. The Server owner's own interests, if collected, are in the shared universe; nothing stored in DataFeeder is private.

### B3. Options

| Option | How | Verdict |
| :--- | :--- | :--- |
| **1. Allow all** (status quo) | no change | Rejected: leaks list names, memberships and the collection setup. |
| **2. Curated at the Proxy** | allow `GET /v1/lists/{name}` only for the three public names, refuse the list index and `levels` and `sources`, inspect the `list` query parameter | **Recommended now.** No new code on the Server beyond the Proxy rules. |
| **3. One derived coverage document** | a Screener route `GET /v1/coverage` returning the public lists and, per symbol, first and last bar date; then refuse all list, level and source routes | **Recommended later**, when the Screener exists. Replaces option 2's allow-list entries. |

### B4. Design of option 2 (now)

**Public lists** are exactly `universe`, `priority`, `benchmarks`. The owner keeps any private grouping out of these names and treats everything in DataFeeder as visible.

| Route | Decision |
| :--- | :--- |
| `GET /datafeeder/v1/lists/{name}`, `GET /newsfeeder/v1/lists/{name}` | allowed only when `{name}` is one of the three public names |
| `GET /datafeeder/v1/lists`, `GET /newsfeeder/v1/lists` | refused |
| `GET /datafeeder/v1/levels` | refused |
| `GET /newsfeeder/v1/sources` | refused (each news item already carries its `source` name) |
| `list` parameter on `GET /newsfeeder/v1/news` and `/tickers/{symbol}/news` | allowed only with a public name; any other value is refused with 403 `route_not_allowed` |
| `GET /datafeeder/v1/symbols` | allowed, and documented as "everything stored is public" |

This is the one place the Proxy must **read the query string** (the `list` parameter) and one path parameter. Everything else stays pass-through. The Proxy's "no path or query logging" rule is unchanged.

**Client impact:** the Analysts MCP tools `datafeeder_list_lists`, `datafeeder_list_levels`, `newsfeeder_list_lists` and `newsfeeder_list_sources` stop working against the Server. A Workstation uses `GET /v1/lists/universe` and `/v1/symbols` to learn coverage. The tools are removed from the Workstation build, with their tests.

### B5. Design of option 3 (later)

`GET /screener/v1/coverage` returns `{universe: [...], benchmarks: [...], priority: [...], symbols: [{symbol, first_bar, last_bar}], as_of}`, computed by the Screener from DataFeeder through REST. Then the Proxy refuses every list, level and source route, and the allow-list shrinks.

### B6. Decisions needed from the owner

1. **Option 2 now, option 3 later?** (recommended)
2. **Public list names:** are `universe`, `priority`, `benchmarks` the right three? Should `priority` (the drop-watch list) be visible?
3. **`symbols` exposure:** accept that everything stored is public, or add a separate private store for the owner's own interests?

---

## Part C. Blueprint revision this plan would need

To apply only after the owner approves the plan:

| Section | Change |
| :--- | :--- |
| 6 rule 1 | "except IF-B3" becomes "except IF-B3 and IF-B4 (ticker requests)". |
| 6 table | add IF-B4: `POST` and `GET` ticker-requests via the Screener. |
| 4.6 S5 | add the `ticker_requests` table, the two routes, the CLI, coverage detection, the owner's politics. |
| 4.6 P5 | "exactly one POST" becomes "exactly two POSTs": the cursor and the ticker request. |
| 4.9 | add the `ticker_status` kind. |
| 4.7 | add the scope `request`; state that the Server records the demand without identity. |
| 5.4 | add the Workstation interface that makes requests and the `awaiting_coverage` stage. |
| 4.6 S2 / proxy | record the public list names and the refused coverage routes (Part B), or `coverage` (option 3). |
| 15 | decisions for A6 and B6. |
