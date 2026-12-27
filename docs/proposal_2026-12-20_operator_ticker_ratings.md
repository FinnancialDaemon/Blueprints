<!--
  File: docs/proposal_2026-12-20_operator_ticker_ratings.md
  Purpose: PROPOSAL (not applied) — let the Operator display provider
  analyst ratings (strong buy ... strong sell) per ticker and period,
  collected as raw data. Requested by the owner 2026-12-20 after the
  WSL check showed no component computes or stores ratings today.
  Status: MERGED into DECISIONS.md decision 79 on 2026-12-21 (owner:
  "DECISIONS.md and PROPOSALS.md can be merged, and we can deal with
  the design later"). design.md application deferred to a later
  blueprint-revision session (rule A1, R13).
-->

# Proposal 2026-12-20: provider ticker ratings, raw data, Operator display

Status: **PROPOSED by the owner on 2026-12-20 — not approved, not
applied.** `design.md` is not edited (rule A1). This is an interface
change (new route, new MCP tool), so it additionally needs the owner's
approval recorded in `DECISIONS.md` before any code (A5 / R13).

## 1. Motivation and current state

The owner wants to see ratings of tickers — the familiar five levels
(strong buy / buy / neutral / hold / sell / strong sell) per time
period — inside the Operator (W13).

Verified on 2026-12-20 (WSL mode C install): no component computes,
stores or serves ratings today.

- DataFeeder (S2) stores raw provider data only: "No change, gap or
  indicator fields (the analyst computes them)". No ratings endpoint
  is collected.
- NewsFeeder (S3) explicitly does no sentiment.
- The deterministic path never rates (blueprint principle 2: LLMs are
  not in the data path; code disposes).
- The Predictor (S14) is the only scoring component and it scores
  published theses, not tickers; it is not installed on this machine.
- The only existing ratings surface is the owner's manual log
  `analysts calls` (rating changes recorded by hand, untrusted text).
  The Operator role may not run `analysts` and no `finn_*` tool reads
  that log, so the Operator cannot show it.

## 2. Proposal

Collect the price provider's analyst-ratings feed as **raw, verbatim,
append-only rows** in DataFeeder, and expose it read-only to the
Operator. Nothing downstream consumes it automatically.

1. **DataFeeder (S2)** — new optional ratings domain:
   - Provider adapter for the provider's ratings endpoint (owner
     enables it explicitly; no code default, inert example labelled
     "EXAMPLE, NOT A RECOMMENDATION" — rule D2). Which endpoint and
     its licence are the owner's choice (open question, section 5;
     the data-licence decision D2 applies to serving it to
     Workstations).
   - New table `ratings(symbol, as_of, fetched_at, source, rating,
     target_price, firm, analyst, raw_json)`, append-only: a provider
     revision is a new row, never an UPDATE. `firm`/`analyst`/
     `raw_json` are provider text: stored verbatim, marked untrusted.
   - New read routes: `GET /v1/ratings/{symbol}` (history, newest
     first) and `GET /v1/ratings?symbols=A,B`, scope `read`, behind
     the usual token rules (loopback; Proxy allow-list in Remote
     mode, curated list members only — rule B6).
   - Optional code-computed aggregate per window (counts per level
     over N sessions), computed from the raw rows by code, always
     returned with the row count. Display-only.
2. **Proxy (S6)** — add the two routes to the allow-list (46 -> 48
   GET routes), curated-list coverage rule as for other list-scoped
   reads.
3. **finn / Operator (W13)** — one new MCP tool per route in
   `contract.TOOL_ROUTES` (`datafeeder_ratings`,
   `datafeeder_ratings_symbol`), plus the D3 test (a tool or a
   written reason per route). Ratings levels are enums; `firm`,
   `analyst` and any provider text are returned only inside
   `untrusted_text` (C6 / WR10). The `operator` skill gets a Flow E:
   "show ratings for SYMBOL over PERIOD".
4. **No consumption elsewhere.** The Screener, Desk, Validator,
   Registrar-Hub and Predictor do not read the ratings table. Ratings
   never enter a screen, a thesis, a grade, a score, a portfolio or a
   gate. The deterministic path is unchanged.

## 3. What this deliberately is not

- Not a computed composite rating or a "system opinion" — raw rows
  plus optional counts, labelled with sample size.
- Not sentiment, not LLM output, not in any decision path.
- Not a recommendation: displayed beside every thesis/idea with the
  usual `analysis_not_advice` / `paper only` labels.

## 4. Impact if approved

| Area | Change |
|---|---|
| DataFeeder | migration, provider adapter, 2 GET routes, retention, tests |
| Proxy | allow-list 46 -> 48 GET routes, coverage rule, tests |
| Analysts (`finn`) | 2 tool-route mappings, MCP tools, permissions, tests |
| Operator workspace | skill Flow E, re-render via `render_operator.sh` |
| Blueprints | new IF-S*/IF-B* ids (next free, per A3), DECISIONS.md
entry, design.md revision |

## 5. Open questions for the owner

1. Which provider endpoint (e.g. the EODHD/tiingo ratings API) and do
   its terms allow serving the rows to Workstations (D2)?
2. Retention for raw rating rows (days)?
3. Aggregate windows (e.g. current + 30/90/365 sessions)?
4. Expose through the Proxy in Remote mode, or Mode L only for now?
5. Ratings for ETFs too, or stocks only?

## Owner answers 2026-12-26

Resolves section 5 open questions (owner decisions 2026-12-26,
W-01, W-02, W-21).

1. Provider: pluggable - schema and enum are fixed now, the binding to a
   live endpoint happens later (no code default, adapter enabled
   explicitly).
2. Retention: raw rating rows are append-only; keep all raw rows, no
   deletion, no UPDATE. A provider revision is a new row.
3. Windows: current snapshot plus 30, 90 and 365 session aggregates,
   counts per level computed by code from the raw rows, always with the
   row count.
4. Exposure: exposed through the Proxy in Remote mode AND served in
   Mode L (local loopback).
5. ETFs: ratings are collected for ETFs too, not stocks only.

Scale: strong buy, buy, neutral, hold, sell, strong sell. The provider's
"regular" rating maps to hold/neutral. Ratings are vendor input, never
facts (same tagging as news).
