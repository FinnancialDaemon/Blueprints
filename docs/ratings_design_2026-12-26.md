<!--
  File: docs/ratings_design_2026-12-26.md
  Purpose: design for provider ticker ratings as raw data. Owner
  decisions 2026-12-26 (work items W-01, W-02, W-21). Ratings are
  vendor input, never facts (same tagging as news). Never enters any
  decision path: no screen, thesis, grade, score, portfolio or gate.
  Pluggable provider: schema and enum fixed now, live binding later.
-->

# Ratings design 2026-12-26

## 1. Scale and mapping

Rating enum values (stored verbatim, marked untrusted):

- strong_buy
- buy
- neutral
- hold
- sell
- strong_sell

The provider's "regular" rating maps to hold/neutral. No computed
composite or "system opinion"; only counts per level with sample size.

## 2. Raw storage (append-only)

Table `ratings`, append-only, keep all raw rows, no UPDATE, no delete:

| Column   | Type     | Notes |
| symbol   | text     | ticker, ETFs included |
| rating   | enum     | one of the six levels above |
| target   | numeric  | price target, provider text |
| provider | text     | ratings provider name |
| ts       | timestamptz | fetch time, newest first on read |

A provider revision is a new row, never an UPDATE. `provider` identifies
the source so the binding can be swapped later without touching rows.

## 3. Aggregate windows

Windows: current snapshot plus 30, 90 and 365 sessions. Counts per
level computed by code from the raw rows, always returned with the row
count. Display-only, labelled with sample size.

## 4. Pluggable provider interface

Schema and enum are fixed now; the live provider binding is deferred.
Provider adapter is enabled explicitly by the owner; no code default,
inert example labelled "EXAMPLE, NOT A RECOMMENDATION".

## 5. Exposure

Exposed through the Proxy in Remote mode AND served in Mode L (local
loopback). Read-only, scope `read`, behind the usual token rules.

## 6. ETFs

Ratings are collected for ETFs too, not stocks only.

## 7. Planned Operator MCP tools

- `datafeeder_ratings` — ratings history for symbols, newest first.
- `datafeeder_ratings_symbol` — ratings for a single symbol over a
  period.
Levels are enums; provider text is returned only inside `untrusted_text`.

## 8. Task-5 display plan

Task 5 (ticker qualification) shows ratings beside grades and coverage.
The news-lookup fallback is INTERIM until the provider is bound; once
bound, the Operator displays `datafeeder_ratings_symbol` output. The
step-5 e2e example = Task 5 including ratings.
