# W9 Portfolio Ledger: portfolio definitions (to build)

**Authority:** design.md v2.0 5.2 (W9 is a module of the Registrar), 5.3 W9, IF-W1, IF-W20, WR1, WR3, WR4, WR6, WR7, section 7 (portfolios, orders, fills, capital, risk settings never leave the Workstation), 10 (intraday drop), D12 (decided: data only), D16, WR8 to WR12. Adds detail, changes nothing. Status: design v0.2, 2026-12-04 (amended for v2.0; v0.1 was 2026-12-02); nothing here is built. Cites are `file:line` under `/Users/<user>/FinnancialDaemon/`, read-only, checked 2026-12-02.

## v2.0 amendment (Annex A, 2026-12-04): read this before sections 2, 5, 6, 8

Blueprint v2.0 changes five things in this document. Where a section below says otherwise, this block and `design.md` v2.0 win.

1. **The Analyst and Counsel are not on the Workstation** (they are roles of the Desk on the Server). Every mention of "the Analyst" or "Counsel" reading `portfolio fit` or `portfolio show` is void: **the Server never sees a portfolio or any money** (principle 2, C7). The fit check is **code on the Workstation (W9, WR9)** and the Operator presents its output. The money-blind rule of section 6 is therefore satisfied by construction, and the percentages-only compromise (G-18) is not needed.
2. **Ownership is decided (D16):** the user's money, portfolios, cash declarations and fill links are the Registrar's (W7/W9), append-only, exact decimals (never floating point). The Toolkit is retired; `analysts settings capital` is **not carried to W13** and is not deprecated gradually: it goes with the Toolkit.
3. **Decisions are per (thesis, portfolio)** and are recorded **in the personal Registrar directly** (W7, append-only, with the thesis copy, the fit result and the gate state frozen), not through the Analysts lifecycle rows and outbox. **Pending (G-8, closed):** a public thesis the user *accepted* for a portfolio, whose plan is not yet filled by a reported order and is not expired or closed (design W9); a thesis not yet decided is not pending. The latency concern of section 10 (nightly outbox) disappears: the decision is written when the user makes it.
4. **Futures: D12 is decided: data only.** Theses, plans and portfolios are `STOCK` and `ETF`; `FUTURES` stays refused in `instruments`; P12 is a permanent test. Section 8 below is historical.
5. **Writes need the approval log (WR12):** `portfolio define|supersede`, `cash declare`, `order report`, `decision` are run only after the exact command was shown and approved, and the approval row is appended **first**; if that fails the command does not run. The commands that are "person only, terminal required" stay so.

## 1. What exists today (verified)

| Piece | Where | Behaviour |
| :--- | :--- | :--- |
| Real fills | `Registrar/src/registrar/orders.py` (module doc, lines 1-23), migration `0024_real_fills.sql` | `registrar order report --thesis REF --kind entry|exit --side buy|sell --qty --price --at [--fees --broker --note]`; each fill belongs to a lineage and the version relied on; append-only, voided by append (`real_fill_voids`); `order void` needs a terminal (`Registrar/src/registrar/cli.py:183-185`). |
| Broker label | `real_fills.broker text`, at most 100 characters (migration 0024; `orders.py:38` `MAX_BROKER`), free text | the only "account" notion in the Registrar. `Registrar/docs/registrar.md:420` records OPEN Q7 "one portfolio or several" and says `real_orders.account` is stored either way; the code has `broker`, not `account`, and no `real_orders` table (fills only). |
| Open quantity | `orders.open_quantity` (`orders.py:112-121`) | entries minus exits over active fills of one lineage. |
| Capital per broker | `Analysts/src/analysts/store.py:195-211`, `CAPITAL_PREFIX = "capital:"` (`store.py:86`), `analysts settings capital BROKER AMOUNT CURRENCY` | the person's money lives in **Analysts' working copy** (`analysts.db`), not in the Registrar; used only by `operator plan` for sizing (`Operator/CLAUDE.md` Flow A step 5). Legacy single-number settings `capital_for_sizing`, `risk_per_trade_pct` (`store.py:63, 70`). |
| Decisions | Analysts lifecycle `presented_to_user` to `user_accepted` / `user_declined`, recorded by the Operator (`Analysts/src/analysts/thesis.py:60-62, 83-84`); they reach the Registrar through the outbox as lifecycle rows (`registrar.lifecycle.to_state`, migration 0004 line 119) | The Registrar has **no** `decide` command and publishes no `decision_recorded` (the doc lists the kind, `registrar.md:329`; the CLI parser has none, `cli.py:36-79`). |
| Plan stop | plan `stop` is `{type, level}` or `{type, pct, from: entry|last_close}` (`Registrar/src/registrar/bundle.py:456-461`); plan keys `entry, exit, stop, target, entry_window_sessions, max_holding_days` (`bundle.py:50`); entry window 1-20 sessions, max holding 1-90 days (`bundle.py:442-446`) | A stop is a price level or a percentage from the entry or the last close; for metric `excess_return` stop and target may be absent (`bundle.py:424-425`). |
| Held / pending read commands | none | IF-W20 is marked "exists" in design 5.4, but the Registrar CLI has no `held`, `pending` or `positions` command. Reads available: `order list [--thesis]` (text, `orders.format_listing`, `orders.py:317-334`), `thesis list` (text, `cli.py:233-257`), `track-record` and `report weekly` (`cli.py:96-113`). None prints fills as JSON (gap G-8). |

Consequences: besides definitions, W9 lacks (1) a portfolio link on fills and theses, (2) JSON read commands for held and pending, (3) a single owner for money (Registrar versus Toolkit).

## 2. Ownership: Registrar versus Toolkit (decided by D16; see the v2.0 block)

Blueprint: W9 is a module of the Registrar (5.2); components do not read each other's databases (WR1). Today capital sits in the Toolkit's store. Proposal (owner to confirm, G-10):

1. **Definitions, cash declarations and fill links: Registrar** (schema `registrar`, append-only; the journal is where "everything is recorded", objective #3).
2. **The Toolkit stops being the source of capital.** `analysts settings capital` keeps working for the transition (it feeds `operator plan`); once W9 exists the Operator Kit reads a portfolio's declared cash and risk rules through a Registrar JSON command (IF-W20, an allow-listed read) and `settings capital` is deprecated (ignored when a portfolio with cash exists). Removing it is a separate change with its own tests.
3. The Toolkit's money handling stays: shown only after "go" (`Operator/CLAUDE.md` Flow A steps 4-5), never stored.
4. A portfolio holds no broker credentials, account numbers, order ids or routing (RULES B1; Analysts rule "No order power"). `label` is an optional free label of at most 100 characters, as `broker` is today.

## 3. Data model (proposed migration `0027_portfolios.sql`, run by `registrar migrate` as `registrar_owner`; existing files are 0001, 0002, 0004, 0006, 0007, 0020-0026)

All tables are append-only with privilege and trigger protection through `registrar.protect`, as migrations 0004 and 0024 do; corrections are new rows (WR6, RULES D7).

```
registrar.portfolios             id, name (unique, [a-z][a-z0-9_-]{0,19}), created_at, os_user
registrar.portfolio_versions     id, portfolio_id, version, supersedes, ingest_time, os_user, content_json, content_hash
registrar.portfolio_cash         id, portfolio_id, amount numeric(18,6) >= 0, currency char(3), as_of date, note <= 500, ingest_time, os_user
registrar.portfolio_fill_links   fill_id (unique, fk real_fills), portfolio_id, ingest_time, os_user
registrar.portfolio_thesis_links lineage_id, portfolio_id, kind ('intended'|'evaluated'), ingest_time
view registrar.current_portfolios    latest version of each portfolio
view registrar.portfolio_positions   open quantity by (portfolio, lineage) over active_real_fills
```

`content_json` is a **closed key set** (unknown keys refused, like the plan keys at `bundle.py:50`). Every value is the user's (D2, WR4): no default; an absent key means "that rule does not apply", never a built-in number.

| Key | Meaning | Type |
| :--- | :--- | :--- |
| `label` | free label, e.g. a broker name | string <= 100 |
| `horizon_class` | `SWING` or `LONG_TERM` (the blueprint's two classes, design 4.6 S5) | enum |
| `max_horizon_sessions` | longest holding the portfolio accepts (system limits: swing up to 15 sessions, three weeks overall, design 1; plan `max_holding_days` is 1-90, `bundle.py:446`) | int |
| `return_target_bp` and `target_period_sessions` | target return over a period, integer basis points (no floats, design 4.5) | ints |
| `benchmark` | ticker, same regex as thesis subjects (`bundle.py:18`) | string |
| `instruments` | subset of `STOCK`, `ETF`; `FUTURES` only if D12 is answered yes (section 8) | list |
| `risk` | closed sub-keys `max_risk_per_trade_bp`, `max_open_positions`, `max_position_pct_bp`, `max_portfolio_heat_bp`, `max_sector_pct_bp`, `max_correlated_positions` | ints |
| `earnings_rule` | `avoid_inside_window`, `allow` or `size_down` (a word, not a number) | enum |
| `currency` | ISO 4217 code of the cash | string |
| `note` | free text <= 500 | string |

**Cash** is a declared snapshot (`portfolio_cash`: amount, currency, as_of) reported by the user (WR7: the system never sees the broker). Available cash at read time = latest declaration plus signed fills linked to the portfolio dated after `as_of` (buys minus sells minus fees), only if the fill currency equals the portfolio's. With an unknown or different currency the read says "cash unreliable since <date>" instead of converting (the Operator is forbidden to invent FX, `Operator/CLAUDE.md` Flow A step 5). Money is `numeric`; events carry no amounts (R10, design 4.5).

**Linking.** `portfolio_fill_links` is a separate table so the audited `real_fills` rows stay untouched (guard G7, `registrar.md` section 10). `order report` gains an optional `--portfolio NAME` that writes fill and link in one transaction; without it the fill is `unassigned` and the positions view lists it under `unassigned` (never dropped, WR6). A thesis can be `intended` for one portfolio (the Operator asks when the user says "go") and `evaluated` against several (the Analyst's evaluation of a shared idea against the user's portfolios, objective #1 on the user's side, design 5.3 W2). Neither link changes the thesis, its hash or its tracking: shadow tracking stays portfolio-independent (principle 5).

## 4. Routes and CLI

The Registrar has no REST API (`registrar.md` section 9: "later"), so W9 is **CLI only**, run inside `finn-workstation` through the Agent Interface (IF-W10).

| Command | Who | Notes |
| :--- | :--- | :--- |
| `registrar portfolio define NAME --from FILE` | **person only**, terminal required | politics (WR4, F6): refuses without a TTY like `order void` (`cli.py:183-185`); never allow-listed for an agent |
| `registrar portfolio supersede NAME --from FILE` | person only, terminal | a new version row |
| `registrar portfolio cash declare NAME AMOUNT CURRENCY --as-of D [--note]` | person only, terminal | money is the person's declaration |
| `registrar portfolio list`, `show NAME [--json]` | Operator (read) | current version and history |
| `registrar portfolio positions [--portfolio NAME] --json` | Operator, W10 | section 5 |
| `registrar portfolio pending --json` | Operator, W10 | section 5 |
| `registrar portfolio fit THESIS_REF --json` | Operator (also `finn fit`, WR9) | read-only: does the plan fit each portfolio's rules (horizon, risk per trade, instrument, heat); numbers and `not_applicable` for unset rules; no verdict, no recommendation |
| `registrar order report ... [--portfolio NAME]` | Operator after read-back and explicit yes (`ask`) | the existing command plus the optional flag |

Every JSON read carries `as_of`; where a price is used it carries the DataFeeder date used (D6). Only `fit` and `positions` may call the Server, for a last close, through the same price source as `track` (`Registrar/src/registrar/prices.py`); if it is unreachable they omit the price and say so. Held and pending membership never depends on the Server. Roles: `registrar_app` for writes, `registrar_ro` for reads, as `track-record` and `report weekly` already do (`cli.py:96-113`); no new role.

## 5. Exposing positions and pending tickers to W10 without leaving the Workstation (IF-W20)

**Definitions (the blueprint says "held or pending plan" without defining them, G-8):**
- **Held ticker:** a lineage whose subject is the ticker and whose `open_quantity` over active fills is above zero (`orders.py:112-121`), optionally per portfolio.
- **Pending ticker:** a lineage with a lifecycle row `user_accepted` for its representative version (`thesis.py:60-62`), no active entry fill yet, and the entry window still open: `plan.entry_window_sessions` sessions counted from the decision date (`bundle.py:442-444`). A plan merely `presented_to_user` and not decided is **not** pending (the user has not committed). This is a design choice for the owner to confirm (G-8).
- **The stop for the alert:** for a held lineage, the relied version's `plan.stop`: a `level` is the price; a `pct` from `entry` is computed from the real entry fill price; a `pct` from `last_close` is shown as "N% from the last close at the plan date". If the plan has no `stop` the alert says "no stop in the plan".

**Mechanism (no network, no new store, WR1 respected):** W10 runs the Registrar's read commands as processes inside the same container (IF-W20 is a command, not a database connection): `registrar portfolio positions --json` and `registrar portfolio pending --json` as `registrar_ro`. The JSON holds only ticker, portfolio name, held flag, pending flag, stop description (`type`, `level` or `pct`, `from`), entry price if held and `as_of`. No quantity, cash or note appears unless `--with-size` is given, which W10 never uses.

**Refresh:** W10 does not call the Registrar on every `price_drop`. It keeps an in-memory set refreshed (a) at start, (b) every N minutes (the user's setting `alerts.refresh_minutes`, no default) and (c) at once on a private `fill_reported`, `decision_recorded` or `lifecycle_recorded` event from W6, when the Registrar publishes them (not built, `local-eventhub.md` section 5). On a failed refresh W10 keeps the last good set and marks each alert with `held_set_age`. If it never had a good set it must not stay silent: it writes a visible `degraded` line to the alerts feed file and to the Workstation status (G-17).

**What leaves the machine (privacy, WR3, section 7):** the alert text (ticker, price, percent move, stop, latest news item id; design 5.3 W10) goes to `ntfy` or a webhook, i.e. to a third party, which learns a ticker the user holds or plans to hold. That is the user's channel choice (default none, WR4); document it, and offer `redact_ticker` (the notification says "held ticker moved -x%", the ticker stays in the local feed file). The Server learns nothing from W10: its only Server call is reading the stream with its own cursor (IF-W8), and the held set is never in a request path. A test asserts that no request to a Server URL contains a held ticker apart from public GETs the Analyst needs anyway (a read path is itself a disclosure of interest, which design 4.7 only promises not to **record**).

The latest news item id comes from `GET /v1/tickers/{symbol}/news?limit=1` (proxy.md NF3).

## 6. Interaction with W1 (the Analyst part is void in v2.0; see the v2.0 block)

- Operator flow A step 5: the Operator runs `registrar portfolio list`, offers the portfolios, and after the person's go may show the portfolio's `max_risk_per_trade_bp` and cash as **values the person confirms**, never as silent defaults.
- The Analyst, working a shared idea (`idea_published`), runs `registrar portfolio fit` per portfolio and cites the numbers (code output, not model text) in its thesis; Counsel reads the same numbers.
- **Money-blind rule.** Analysts keeps the Analyst and Counsel blind to the person's money: `registrar_list_orders` is "money-blind by contract: it will never return a size or an amount of money" (`Analysts/src/analysts/mcp_server.py:418-421`) and the duo stage shows no shares or capital until "go" (`Operator/CLAUDE.md` Flow A step 4). Design 5.3 W2 asks the Analyst to evaluate ideas "against the user's portfolios". Reconciliation proposed: for the Analyst and Counsel profiles `portfolio fit` and `portfolio show` return **percentages, basis points, horizons, instruments and rule names only** (no cash, no quantities, no capital); money-bearing output exists only for the person and for the Operator after "go". Test P8 covers it. The blueprint does not state this reconciliation (G-18).

## 7. Tests to write first

| ID | Test |
| :--- | :--- |
| P1 | migration `0027` applies on a database at `0026`; every new table rejects UPDATE and DELETE for `registrar_app`; `registrar_ro` can only SELECT |
| P2 | `portfolio define` refuses without a TTY (exit 1, `REFUSED`), like `order void` |
| P3 | closed key set: an unknown key, a float for `return_target_bp`, a negative value, a `FUTURES` instrument while D12 is unanswered are refused |
| P4 | `order report --portfolio X` writes fill and link atomically; an unknown portfolio refuses and writes nothing; no flag leaves the fill `unassigned` and visible |
| P5 | positions: entry 100, exit 40 gives held 60; voiding the exit restores 100; parity with `orders.open_quantity` |
| P6 | pending: `user_accepted`, no fill, inside the window is pending; one session after the window is not; `presented_to_user` without a decision is not; an entry fill makes it held, not pending |
| P7 | stop resolution: level, pct from entry (from the fill), pct from last_close, no stop (`excess_return`) |
| P8 | `positions` and `pending` JSON have a closed key set and no quantity, cash or note without `--with-size` |
| P9 | cash: declared snapshot plus later fills; a different currency gives `cash unreliable`, never a conversion |
| P10 | read commands make no socket call other than the configured price source and write nothing |
| P11 | W10 contract: Registrar unreachable keeps the last good set and marks age; with none, the degraded line is written |
| P12 | a thesis subject `ES:FUT:front` is still refused by the subject regex (documents current behaviour until D12) |

## 8. Futures question D12 - DECIDED in v2.0: data only (historical analysis below)

D12 asks whether theses, plans or portfolios on futures are supported (design.md section 15, Open). This document **does not decide it**. Verified facts that bound it:

- The thesis subject regex is `^[A-Z][A-Z0-9.\-]{0,9}\Z` in Analysts (`Analysts/src/analysts/thesis.py:20, 413`) and in the Registrar (`Registrar/src/registrar/bundle.py:18, 313`). A futures symbol `ES:FUT:front` or `ES:FUT:2026-12` contains `:` and is refused by both. Today futures theses are therefore impossible by construction, which behaves like "no" without anyone having decided it.
- The toolkit's own study client accepts stock symbols and `_VIX`-style index symbols only (`Analysts/src/analysts/study.py:40`).
- DataFeeder serves futures as data only: never in a list, never in `universe`, never screened (design 4.6 S2). The alias `ROOT:FUT:front` is not a continuous or back-adjusted series.
- Shadow tracking, labelling and grading assume daily bars with a benchmark (`bundle.py` guard G4); futures have roll dates and a contract multiplier, which exist nowhere in the plan keys (`bundle.py:50`), the fill model (`orders.py`: quantity and price) or the portfolio model above.

If the owner answers **no**: record it, keep `instruments` as `STOCK`/`ETF`, keep P12 as a permanent test. If **yes**, new work, none designed here: a futures subject syntax in thesis, plan and tracking; multiplier and margin in fills and portfolios; roll handling in grading; a benchmark rule; a blueprint revision. Until then `FUTURES` is refused in `instruments` and the question stays **PENDING**.

## 9. What remains to build (order)

1. JSON read commands on existing data (`positions`, `pending`); they unblock W10 and need no schema change except the pending query. Tests P5-P8.
2. Migration `0027`, `portfolio define|supersede|show|list`, cash declarations. Tests P1-P4, P9.
3. `--portfolio` on `order report`, links, `fit`. Tests P4, P10.
4. Operator Kit and Analyst skill changes (W1, W2); `analysts settings capital` deprecation path.
5. Registrar events (`fill_reported`, `decision_recorded`) to W6 for W10 refresh.

## 10. Not verified

That the pending definition matches the user's meaning; the latency of `user_accepted` reaching the Registrar (lifecycle rows travel in the outbox through the nightly hand-off, `Registrar/scripts/nightly.sh`, so a plan accepted today may not be pending in the Registrar until the next run: measure it, mitigation is an on-demand `filing pending` and `filing ingest` before W10 refreshes); that `registrar_ro` can read `lifecycle` and the plan content (it has SELECT on both schemas, `create_pg_role.sql:14`).

## 11. Fit check and sizer (v2.0, W9, WR9)

**Both are code, no model, deterministic.** A rule the user has not set means no output and a message naming the missing rule. Inputs are the thesis as read from Registrar-Hub (IF-B6, a typed copy, never its prose), the portfolio's definition and cash, and the last price from the Server. Prose from the Server is `untrusted_text` and never reaches these functions (WR10).

**Fit check** (`finn fit THESIS_REF --portfolio NAME --json`, also `registrar portfolio fit`): one result per rule, each `pass | fail | not_applicable` with its numbers.

| Rule | Passes when |
| :--- | :--- |
| horizon class | the thesis's class (swing or long-term) equals the portfolio's |
| horizon length | the plan's `horizon_sessions` fits the portfolio's maximum |
| risk/reward | the plan's `risk_reward` is at least the portfolio's minimum |
| cash | cash covers the sized cost |
| concentration | the position would not exceed the maximum percentage of equity in one name or sector |
| maximum position | the position value does not exceed `max_position_value` |
| instrument | the instrument type is in the portfolio's `instruments` |
| entry status | last price versus the plan's zone: `in_zone`, `above_zone`, `below_zone`, `stale` (a quote older than the user's staleness number) |

**Sizer** (`finn size THESIS_REF --portfolio NAME --json`): `shares = floor(min(risk_budget / (entry_price − stop_price), max_position_value / entry_price, cash / entry_price))`, with `risk_budget = max_risk_per_trade × equity` and the user's fee setting. Arithmetic is in exact decimals; `floor` is the only rounding. Output: `shares`, `cost`, `money_at_risk`, `pct_of_equity`, `profit_at_target`, `loss_at_stop`, `gate_state`, and the label **`PAPER` while the Server's go-live gate is closed (WR11)**. A result with `shares = 0` says which term bound it.

**Frozen into the decision:** the fit result, the sizer output and the gate state at that moment (W7). The Operator cannot change, recompute or advise beyond them.

**Tests first:** P-F1 an unset rule refuses and names it; P-F2 each fit rule has a pass and a fail case, including `stale`; P-F3 the sizer's three bounds, each binding in one case, with exact-decimal expected values (no float); P-F4 `PAPER` label present exactly while the gate is closed or unset; P-F5 a thesis with a model-supplied derived field is not an input (the Hub's recomputed values are used); P-F6 no network call carries a portfolio, cash or quantity (a request-capture test: only public GETs leave); P-F7 the same inputs give byte-identical output.

