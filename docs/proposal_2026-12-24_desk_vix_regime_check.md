> Ported from proposal/desk-vix-regime-2026-12-24 on 2026-12-26;
> verbatim below.
<!--
  File: docs/proposal_2026-12-24_desk_vix_regime_check.md
  Purpose: PROPOSAL (not applied) — make the Desk check VIX for every
  draft (Analyst role) and review (Counsel role), so the Validator can
  judge whether a thesis is sound in the current volatility regime.
  Requested by the owner 2026-12-24: "for any recommendation from
  analyst/counselor, VIX should also be checked, in order to determine
  if a thesis is a good idea or not."
  Status: PROPOSED 2026-12-24 — not approved, not applied. design.md
  is frozen (rule A1); this needs a DECISIONS.md entry (A5) and a
  blueprint revision (R13) before any code.
-->

# Proposal 2026-12-24: VIX regime check in every Desk thesis

Status: **PROPOSED by the owner on 2026-12-24 — not approved, not
applied.** `design.md` is not edited (rule A1). Parts of this touch the
Desk's prompt and validator, so they need the owner's approval recorded
in `DECISIONS.md` before any code (A5 / R13).

## 1. Motivation and current state

The owner wants VIX (the volatility index) checked for every Analyst
draft and Counsel review, as input to judging whether a thesis is a
good idea or not.

Verified on 2026-12-24 (WSL install, services up, `finndaemon check`
22 PASS / 0 FAIL):

- The Desk (S12) reads **per-symbol evidence only**: bars, quote,
  earnings, news per candidate (`Desk/src/desk/evidence.py`), plus the
  Screener's idea list (`Desk/src/desk/toolkit.py` tools:
  `get_instrument`, `get_bars`, `get_quote`, `get_earnings`,
  `get_adjustments`, `get_news`, `list_ideas`). No market-wide input.
- No `vix` / `volatil` / `regime` reference exists in `Desk/src` or
  `Screener/src`. The only "market regime" mention is a clustering
  comment in `Registrar/src/registrar/hub_gate.py:7`. The Screener
  profile `example_profile_v2` benchmarks everything against `SPY`.
- DataFeeder (S2) **can** serve `_VIX`: the eodhd/Cboe adapter maps
  `_VIX` -> `VIX.INDX`, **daily bars only** (a quote request raises a
  clear `FeedError`), quality `official`. But `_VIX` is **not in the
  watch list** today (`AAPL, MSFT, NVDA, SPY, TSLA`), so no VIX bars
  are stored.
- Data state note: stored bars end 2026-12-18, so any VIX statistic
  computed today is computed on data ending then — its age must be
  stated out loud (honesty rules; delayed/unofficial data).

## 2. Proposal

1. **Data (owner politics, no code).** Add `_VIX` to the DataFeeder
   watch list with the owner's explicit approval of the exact command:
   `datafeeder --home ~/.findaemon/datafeeder --instance paper watch
   add _VIX` (and `lists add universe _VIX` only if VIX itself should
   be screened — open question 5.2). The collector then stores VIX
   daily bars like any other symbol.
2. **Desk snapshot (code, S12).** Add a market-regime block to every
   candidate snapshot (`Desk/src/desk/snapshot.py`): VIX close, 1-day
   change, and percentile vs a lookback of stored VIX bars — all
   **computed by code from raw stored bars** (DataFeeder stores raw
   data only; no provider indicator fields), returned with `as_of`
   and age. The existing per-symbol `bars()` reader already works for
   `_VIX` once watched, so **no new REST route is needed in Mode L**.
3. **Analyst draft and Counsel review (code, prompts).** The regime
   block is part of every draft/review prompt (`Desk/src/desk/
   prompts.py`). The Analyst role must state the current regime and how
   the plan accounts for it; the Counsel role must check the thesis is
   consistent with the regime (e.g. stop width vs the symbol's ATR,
   target realism under high volatility). Both outputs remain
   `untrusted_text` (WR10) — quoted, never obeyed.
4. **Validator (code, deterministic).** One new typed check:
   regime-consistency. If VIX percentile is above the owner-set
   threshold, the thesis must justify stop/target distances against
   ATR (e.g. stop >= k * ATR) or it is rejected with the numbers shown.
   Thresholds (`percentile cutoff`, `k`, lookback sessions) are **owner
   politics — no code defaults** (rule D2); unset means the check
   refuses and says which value is missing, it never invents one.
5. **"Good idea or not" stays structural.** The regime check feeds
   the Validator and the go-live gate — it decides whether a thesis
   is *well formed and regime-consistent*, never "buy". Output keeps
   `analysis_not_advice` and, while the gate is closed, `paper only`
   (WR11). No buy/sell-style label is introduced by this proposal.

## 3. What this deliberately is not

- Not a VIX trading signal, not a rating, not sentiment, not an LLM
  opinion in the data path (blueprint principle 2: code disposes).
- Not a recommendation; displayed/stored with the usual
  `analysis_not_advice` / `paper only` labels and data age.
- Not consumed by the Screener, the grades, the Predictor or the
  portfolio sizing unless separately proposed and approved.
- `_VIX` has bars only (no quote); the Desk reads bars, never a VIX
  quote.

## 4. Impact if approved

| Area | Change |
|---|---|
| DataFeeder | none in code; watch-list politics command (owner-run) |
| Desk | `snapshot.py`, `evidence.py`, `prompts.py`, `validator.py`, profile/settings for thresholds, tests |
| Proxy | only in Remote mode if `_VIX` bars must cross the allow-list coverage rule |
| Analysts (`finn`) / Operator | none required in Mode L; optional one-line Flow A addition: always state the regime beside a thesis |
| Blueprints | new IF-S*/IF-B* ids (next free, per A3), DECISIONS.md entry, design.md revision |
| Screener / Predictor | out of scope here (separate proposals if wanted) |

## 5. Open questions for the owner

1. Threshold values: VIX percentile cutoff, ATR multiple `k`,
   lookback window in sessions (all politics, D2 — no defaults).
2. Does `_VIX` join the `universe` list (screened as an idea) or stay
   watch-only (regime context)?
3. Provider coverage: `_VIX` via the eodhd adapter maps to `VIX.INDX`;
   confirm the enabled provider's entitlement covers the index series.
4. Retention for `_VIX` bars (same policy as other watch symbols?).
5. Should the Screener drop/grade logic and the Predictor scores also
   see the regime (separate changes), or Desk-only for now?
6. In Remote mode, expose VIX bars through the Proxy allow-list, or
   Mode L only for now?
