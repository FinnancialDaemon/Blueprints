# Radar (v1.4) to Screener (v2.0): what to reuse

Investigated 2026-12-06 (read-only; live DB read from a copy). Every number below is a **v1.4 value, the owner decides**: none is a v2.0 default and none may be applied without the owner's word.

## "Radar" was three things
- **A. Sector radar** (`Analysts/src/analysts/radar.py`, 1135 lines): ranks the 11 SPDR sector ETFs against SPY (relative strength 20/60 sessions, trend vs SMA50/200, breadth of the owner's names, rank rotation, context ratios, optional news intensity) plus a scoreboard (forward excess return vs random control, moving-block bootstrap, span gate). Produces sectors, not ideas.
- **B. Candidates** (`candidates.py`, `ideas.py`): rules over radar rows queue candidates for the LLM Analyst. LLM-workflow plumbing: Desk territory, not screening.
- **C. Earnings run-up filter** (`earnings_picks.py` 983 lines, `earnings_refresh.py`, `picks.py`): a 3-stage funnel, 8 stock picks a day. **The real ancestor of Screener `swing`.** Stage 1 earnings 5..15 sessions out, market cap >= 1e9, confirmed dates only; Stage 2 liquidity floors (>=50 bars, price >= 5, 20-session dollar volume >= 20M) on bars cut at a common date; Stage 3 score 0-100 for A_uptrend and B_beaten_down, 4 picks each, distinct symbols.
- Schedule was weekday 17:30 Mac cron (`daily_after_close.sh`: radar run, digest, enqueue, expire, Registrar nightly). The earnings filter ran on demand.

## Already covered by the Screener
Profile hash (same function), append-only versions with separate activation, per-day idempotent runs, closed filter vocabulary, earnings window filters, `avg_dollar_volume`, `close`, `rel_volume`, ATR, EMA20/50 trend, one `rank_by`, grading per horizon vs benchmark, nulls count as false, no float, common-date discipline, unscored-with-reason.

## Missing in the Screener (snapshot keys are additive, screener.md GAP-11)
1. `excess_20_pp`, `excess_60_pp`: return minus benchmark over the same joined sessions (`levels.py:241`, `radar.py:292`). Unlocks the RS signal and uptrend style.
2. SMA200: `close_over_sma200_bp`, `sma50_over_sma200` (needs >= 200 bars; check `eod.min_bars` vs 252 for 52 weeks).
3. 52-week and 60-day drawdown, `range_52w_pos`, `return_5d_pct`, `move_3d_atr` (the anti-chase measure, `earnings_picks.py:496`; keep as a plain filter).
4. Market cap: needs a data source and a spec decision (no snapshot key today).
5. Confirmed-earnings rule: ignore `confirmed:false`, take the earliest confirmed date (`earnings_picks.py:231`). Keep the `earnings_truncated` failure (already in the spec).
6. Composite 0-100 score: **do not port as code** (arbitrary draft weights). Express styles as filter sets (uptrend: close > SMA50 > SMA200 and excess_60 > 0; beaten-down: drawdown >= X and pos52 <= Y) or add an owner-approved profile `score` block. The half/half distinct-symbol merge (`select_dual_picks`) is generic: port only if two strategies must merge into N picks.
7. Sector radar (RS ranking, breadth, rotation): cross-sectional, needs a separate `sector` job and profile block. Lower priority; the v1.4 pilot found no edge.
8. Scoreboard statistics (`radar.py:515-710`): fixed-seed random control, moving-block bootstrap over benchmark sessions (not rows), span gate K x horizon, "no demonstrated edge yet" under min_sample_n. Port into `grade` reporting.
9. News intensity (median/MAD z, `news_intensity.py`): optional `news_z`, context only. The Screener has `news_count_3d`.

## Golden cases to carry as fixtures
`test_earnings_picks.py` 171-225 (stage 1, holidays), 225-309 (floors), 366-437 (dual scoring, 8 picks); `test_earnings_decisions.py` 100-160 (one common date); `test_earnings_todays_bar.py` 125-153 (16:30 NY rule); `test_radar.py` 133-185 (RS, trend, breadth, rotation by hand), 185-216 (look-ahead, weekend as_of, missing bar), 269-326, 341-361, 451-502 (bootstrap blocks, collapse, <2 observations); `test_news_intensity.py` 53-150.

## Historical data (not usable for calibration)
`~/.analysts/instances/default/analysts.db`: `radar_log` 66 rows (6 as_of dates, 11 sectors, 2 profile versions); candidates 18; theses 7; none vetted or graded. `earnings_runs` 2 (both as_of 2026-11-27), `earnings_candidates` 106 rows; report dates 2026-12-07..12-18, not gradable yet. One day of 8 picks: no backtest, no calibration. Keep as golden fixture for the scoring formulas only (inputs need the bars). The v1.4 settings (candidate rules, earnings picks 8, min_mcap 1e9, price 5, dollar volume 20M, jump 2 ATR) record owner choices of 2026-11-25..12-01. Sources of old design: `agentic_trading/design_docs/screener_explorer.md`, `radar_sources_preregistration.md` (P1: n >= 30, block bootstrap).

## Lessons the Screener must not repeat
- Dependency down: say so loudly; never start it. Cron does not catch up after sleep.
- A bootstrap with too few independent windows collapses to [m,m] (false-edge ~45% at span 30): span gate necessary, not sufficient.
- Entry at the as_of close is untradeable (~1 session optimistic); count distinct as_of dates, not overlapping runs.
- Re-run of (version, as_of) is ignored whole; partial run flagged incomplete and excluded; ranks compare only for the same set.
- Gaps in a series must not stretch the forward window; blocks span h sessions on the benchmark calendar.
- Bars only up to the common date; today's bar counts only from 16:30 NY; 429 is `rate_limited`, never "no bars"; a truncated calendar makes "no earnings" false.
- Tuning guard ties to GAP-27 (already built: `--allow-reprofile`).
- **ATR mismatch:** v1.4 uses Wilder ATR14 (`levels.py:169`); Screener `snapshot.py` uses a simple mean of true range, window 15. Same word, different number: v1.4 jump thresholds do not carry over without recalibration.
- Survivorship in breadth (owner's current names), boilerplate in news counts, sector momentum is crowded.

## Drop
`candidates.py`, `ideas.py`, `idea.py`, `picks.py` (Desk/Hub work); Analysts settings table and `capital:*`; loopback clients, ticker lookup, earnings refresh restart logic (DataFeeder/Registrar territory, D17); digest text, macOS notifications, pmset/launchd advice; Spanish strings, wake templates, Counsel states.

## Proposed actions for the next session (owner confirms first)
1. Decide which of items 1, 2, 3, 5 enter the closed snapshot key set (additive, tests first, Decimal only); resolve the ATR definition question (Wilder 14 vs mean-15).
2. Decide how to express the two earnings styles (filter sets vs a `score` block); decide market cap source (item 4).
3. Carry the golden fixtures above into `Screener/tests` as pure-function cases.
4. Decide whether the sector job (7) and scoreboard statistics (8) are wanted, and when.
5. Copy `analysts.db` earnings tables to a Screener fixture only if the owner wants them (read-only copy sits in the scratchpad and will be lost on cleanup).
