# Registrar-Hub (S13): detailed design

> **v2.1 amendment (2026-12-07, `design.md` v2.1).** Tracking and labelling rules are a **new labeller rule version** behind unchanged interfaces (D46, R13); late filing is counted in sessions from the Hub's `received_at`; evidence is an own-words note plus references, never quoted vendor text; `origin` is `system|user` (legacy values map to `system`). **Closed:** O3 (exit at the stop price when the fill session also stops out), O4 (system discards and Counsel rejections stay public), O5 (the Desk learns a re-validation failure from the receipt, `rejected:<reason>`, and never re-files). O2 (numbers) stays the owner's.


**Authority:** `/Users/<user>/FinnancialDaemon/design.md` v2.0, section 4.6 S13, decisions D8, D22–D41, interfaces IF-B6, IF-S24 to IF-S28. This document adds detail and changes nothing in the blueprint. If anything here seems to contradict `design.md`, `design.md` wins and the conflict is reported to the owner. The Registrar's own `Registrar/CLAUDE.md` governs its internals (roles, append-only record, labelling); this document does not restate them.
**Status:** v0.3, 2026-12-06 (see the update at the end of section 12: gate, stats, read API, outbox and relay are now built; the "not built" list in this paragraph is the 2026-12-05 state). Built on branch `build-hub` of the Registrar repo, in this order: the labelling mode (section 6), the plane flag, schema, ingest and the late-filing guard (sections 2, 4, 5), tracking and idea grades (section 6); **not built:** the gate, the read API, stats, the outbox and relay (sections 7 to 8 and step e to g). Nothing ran on real data. Section 12 records what the build decided. **(proposed)** marks this document's own choice where the blueprint is silent; **(owner)** marks a number only the owner sets. The existing Registrar code was not re-read for this version: where this text names a Registrar mechanism (roles `filer`, `reader`, `release`, `filing ingest`) it follows the blueprint's wording and must be confirmed against the code at build step 6. **Tests come first** (section 10).

## 1. What it is

The Registrar software run a second time: `registrar --instance hub` (in the code: `registrar --plane hub`, section 12), database `registrar_hub`, `plane=hub`, port **8707**. It is the shared, permanent, append-only record of the analysis: ideas, drafts and their validator reports, Counsel verdicts, thesis versions, evidence references, thesis events and outcomes. The personal instance (W7, `plane=workstation`) is separate software state on a Workstation and **never shares a database with it**.

It does **not** hold portfolios, capital, orders, decisions or any user data. `plane=hub` makes the Registrar **refuse every money and portfolio command**, at the CLI and at the library, with a test (section 10).

## 2. The plane flag **(proposed mechanism)**

- `plane` is read once at start from the instance's configuration and recorded in the database (`meta.plane`). A database created with one plane refuses to open under the other.
- Under `plane=hub` the command groups for orders, fills, portfolios, decisions, cash and `report-*` are not registered; calling one exits non-zero with `refused: plane=hub`. The tables for them are **not created** in `registrar_hub` (a migration that would create them is itself refused under `plane=hub`).
- Under `plane=workstation` the read API, ingest of the Desk's outbox, tracking and the gate do not start.

## 3. Roles and custody

| Role | Holder | May |
| :--- | :--- | :--- |
| `reader` | the read API process | `SELECT` on public rows only (via a view that excludes `visibility='submitter'`) |
| `filer` | the ingest job | `INSERT` into the record; never `UPDATE` or `DELETE` |
| `release` | **the Desk's run job only, never a model session** (blueprint S13) | the existing Registrar's release step, as the blueprint assigns it. On the Server the run job has no database role of its own in `registrar_hub`: it hands over files (IF-S24) and the ingest job (service user) is the only writer. **Resolved by the owner, 2026-12-05 (O1): the PG role `registrar_release` keeps its code meaning, the human `registrar gate release` of a held Counsel verdict (v1.4 plane only). The Hub is fed only by file-handoff ingest, and `registrar-hub ingest` is its single writer; the Desk's run job holds no role in `registrar_hub`.** |
| `tracker` **(proposed)** | the tracking and gate jobs | append `thesis_events`, outcomes and gate snapshots; read bars through DataFeeder |

Registrar-Hub **never opens the Desk's database** (IF-S24). The Desk never writes to `registrar_hub`.

## 4. Data **(proposed DDL; the blueprint fixes the content, not the columns)**

All tables are append-only: no `UPDATE`, no `DELETE` for any role. Corrections are new rows.

```sql
CREATE TABLE idea (
  idea_id text PRIMARY KEY, origin text CHECK (origin IN ('system','user')),
  symbol text NOT NULL, plan_date date NOT NULL, bars_as_of timestamptz NOT NULL,
  received_at timestamptz NOT NULL,                     -- stamped at ingest
  visibility text NOT NULL CHECK (visibility IN ('public','submitter')),
  bundle_sha256 text NOT NULL UNIQUE                    -- dedupe: ingested at most once
);
CREATE TABLE draft          (draft_id text PRIMARY KEY, idea_id text REFERENCES idea, n int, body jsonb, validator jsonb);
CREATE TABLE verdict        (verdict_id text PRIMARY KEY, draft_id text REFERENCES draft, round int, verdict text, concerns jsonb);
CREATE TABLE thesis_version (thesis_id text, version int, draft_id text REFERENCES draft, plan jsonb, derived jsonb,
                             snapshot jsonb, evidence jsonb, PRIMARY KEY (thesis_id, version));
CREATE TABLE thesis_event   (event_id bigserial PRIMARY KEY, thesis_id text, kind text CHECK (kind IN
                             ('filed','published','entry_triggered','tp_hit','sl_hit','time_stop','expired_unfilled')),
                             at timestamptz, detail jsonb);
CREATE TABLE outcome        (thesis_id text, as_of date, realized_return_pct numeric, r_multiple numeric,
                             mfe_pct numeric, mae_pct numeric, excess_pct numeric, window jsonb, PRIMARY KEY (thesis_id, as_of));
CREATE TABLE idea_grade     (idea_id text, horizon text, excess_pct numeric, as_of date, PRIMARY KEY (idea_id, horizon));
CREATE TABLE rejection      (bundle_sha256 text, at timestamptz, reason text);    -- late-filing and schema rejections, append-only
CREATE TABLE gate_snapshot  (horizon text, at timestamptz, state text, report jsonb);
CREATE TABLE outbox         (id bigserial PRIMARY KEY, kind text, payload jsonb, created_at timestamptz, published_at timestamptz);
```

**Outcome `as_of`.** A closed outcome's `as_of` is the session day it closed (the exit session; for an unfilled expiry, the last valid entry day) and is never rewritten: later ingests, tracking runs and bar revisions do not touch it. A later change is a new row (D7), never an update. Held by the golden test `tests/registrar/test_hub_outcome_as_of_golden_pg.py` in the Registrar repo (2026-12-08, owner decision 4c).

A thesis's **status is derived from its events**; no status column exists. `visibility='submitter'` rows (everything from a user submission that was not approved) feed only aggregate statistics, **without ticker**, and are returned by **no route**. A system discard and a Counsel rejection are `public` (D, transparency of the track record; owner may change, Annex C item 3). An approved user thesis carries `origin='user'` and **no submitter, no token name, no submission id** anywhere in this database.

## 5. Ingest (IF-S24, Hub side)

Job `registrar-hub ingest` (service user, started by S7 and by the Desk's finish):

1. Read each file in `desk/outbox/` not yet receipted. Verify the envelope: `count` matches, `bundle_sha256` matches the bytes. A mismatch is a `rejection` (`reason=envelope`) and a receipt of kind `rejected`.
2. **Re-validate the bundle against the closed schema** (section 7 of `desk.md` is not re-run; this is the structural check plus the plan's price order and derived-field recomputation from the stored snapshot). The Desk is not trusted. A model-supplied derived field is replaced by the recomputed value or the bundle is rejected **(proposed: reject)**.
3. **Late-filing guard (D40).** Reject if `bars_as_of` is older than `max_filing_lag_sessions` **(owner; no default)**; if unset, ingest **refuses everything and says why**. A rejection is an append-only `rejection` row with its reason, never silent.
4. Insert idea, drafts, verdicts, thesis version and the `filed` event in **one transaction**, stamp `received_at = now()`, and if the bundle is an approval that passed, also insert `published` and the outbox row `thesis_published` **in the same transaction** (the outbox is the only route to the event). Unapproved or `submitter` bundles insert no `published` event and no outbox row.
5. Write a receipt `desk/receipts/<bundle_sha256>.receipt` (owned by the service user, readable by `findaemon-desk`) with the result (`ingested`, `duplicate`, `rejected:<reason>`). A duplicate `bundle_sha256` is a no-op with a `duplicate` receipt.

Crash safety: step 4 is one transaction and step 5 follows it; a crash between them re-runs ingest, finds the `bundle_sha256` and writes the receipt only.

## 6. Shadow tracking and labelling

Job `registrar-hub track`, started by S7 after `eod_closed`. Reads only bars with `ingest_time <= t` (D8) through IF-S26 (`/v1/bars`, `/v1/adjustments`, `/v1/quotes`), and the benchmark list and calendar anchor from the Screener (IF-S28). Every filed thesis with a plan is tracked as a simulated order; **every idea, whatever its verdict, is graded at fixed horizons** (D9).

```
for each tracked thesis T with plan P, filed at received_at R, not yet closed:
  for each session s in order, s begins after R               # late-filing: no fills before R
    bar = bars(symbol, s)  (raw OHLC; plan prices rescaled by DataFeeder adjustments between plan_date and s)
    fill_session = false
    if T not filled:
      if s > P.entry_valid_until:  append expired_unfilled; close; break
      if bar.low > P.entry_price:  continue                    # no fill today
      fill_price = min(bar.open, P.entry_price); append entry_triggered(s, fill_price); fill_session = true
    if fill_session:
      if bar.low <= P.stop_price:  exit at P.stop_price -> sl_hit       # O3: order inside the bar unknown, stop assumed
      # (gap rules do not apply on the fill session: the open was the fill)
    elif bar.open <= P.stop_price:           exit at bar.open        -> sl_hit   (gap through the stop: worse price)
    elif bar.open >= P.target_price:         exit at P.target_price  -> tp_hit   (gap above target: no windfall)
    elif bar.low <= P.stop_price:            exit at P.stop_price    -> sl_hit   (includes a bar touching both: stop first)
    elif bar.high >= P.target_price:         exit at P.target_price  -> tp_hit
    if not exited and s == P.time_stop_date: exit at bar.close       -> time_stop
  on exit or expiry: write outcome (realized_return_pct, r_multiple, mfe_pct, mae_pct, excess_pct versus benchmark over the same window)
```

- **Dividends are ignored in barriers and stated as such** in the outcome row's `window`.
- Fixed-horizon grades for every idea: excess versus the benchmark at 5, 10, 15 sessions (30, 90, 180, 365 calendar days for ETFs), written to `idea_grade` once the horizon is reached.
- **A thesis whose bar data is incomplete is not closed:** it stays open, the job reports `complete=false`, and nothing is appended for sessions it could not read (same atomic-run rule as the Screener).
- After each day's tracking the job appends `thesis_updated` events through the outbox for theses whose derived state changed.
- Open item **O3**: the blueprint's fill-session sentence ("a low at or below the stop after the fill counts as a stop") needs an exact exit price when the same bar fills and stops out; this document proposes **exit at `P.stop_price`**, because the bar's order of events is unknown and the stop is the conservative assumption.

## 7. Statistics and the go-live gate

- `GET /v1/stats`: counts, mean and median excess, R-multiples and barrier distribution by source and horizon, **always with the sample size and an interval**; any rate below `min_sample_size` **(owner)** is suppressed (`null` with `suppressed: true`). There is no win rate without the benchmark and no calibration figure below the minimum. Submitter-only rows contribute counts without ticker.
- **Gate (D35).** Per horizon class, from the closed, filled shadow outcomes of **published** theses: `open` only if every criterion the owner set passes: minimum closed filled theses; minimum calendar span; minimum mean excess; **lower bound of the interval above zero**. **The interval is clustered by entry week** (same-week entries count as one cluster); the report shows the number of clusters, the sample size and the interval. Any criterion unset ⇒ `closed: unset` and the response names the missing one. **(proposed)** the interval is a bootstrap over week-clusters with the owner's confidence level and seed recorded in the report so it is reproducible.
- A `gate_snapshot` row is appended after each tracking run. `GET /v1/gate` returns the latest.
- The gate blocks nothing; Workstation components label theses `paper only` while it is closed (WR11).

## 8. Read API (IF-B6) and events

Routes, scope `read`, port 8707, behind S6 at `/registrar` (`docs/proxy.md` RG1 to RG7): `GET /v1/health` (public), `/v1/theses`, `/v1/theses/{thesis_id}`, `/v1/theses/{thesis_id}/events`, `/v1/theses/{thesis_id}/outcome`, `/v1/stats`, `/v1/gate`. Every thesis carries `status: "analysis_not_advice"`. Public rows only, read through the `reader` view: **no route returns a `submitter` row, or any submitter field**. Pages use `after` and `limit`, cap `limit` at 200 **(proposed)**. Every response carries `as_of`, `quality`, `status`. Errors have the services' shape.

Events (source `registrar`, from the outbox, publish token): `thesis_published`, `thesis_updated`. A relay job drains `outbox` to EventHub (IF-S27) in id order, marks `published_at`, and retries; EventHub down loses nothing. Payload fields are ids, tickers, times and numbers only, no model text (4.9).

## 9. Interfaces and dependencies

| ID | Hub side |
| :--- | :--- |
| IF-B6 | read API, section 8, through S6 |
| IF-S21 | the Desk's tool process reads the Hub (`GET`) |
| IF-S24 | ingest, section 5; the Hub never opens the Desk's database |
| IF-S25 | database `registrar_hub`, separate roles |
| IF-S26 | DataFeeder reads for tracking |
| IF-S27 | EventHub outbox |
| IF-S28 | Screener reads (`/v1/grades`, `/v1/runs`) |
| IF-S9 | S7 starts `ingest` and `track` |

Down-state (R7): the Hub down does not stop the data path; the Desk's bundles wait in the outbox; theses are not published meanwhile.

## 10. Tests first

1. **Plane:** every money, order, portfolio and decision command exits `refused: plane=hub`; the tables do not exist; a `workstation` database refuses to open as `hub` and the reverse.
2. **Append-only:** no role can `UPDATE` or `DELETE` any table; a correction is a new row.
3. **Ingest:** a bundle is ingested once (`bundle_sha256`); a tampered file is a `rejected:envelope` receipt; crash between commit and receipt yields exactly one record; a model-supplied derived field is rejected.
4. **Late-filing:** `max_filing_lag_sessions` unset refuses all ingest and says why; an old `bars_as_of` is a recorded rejection; **a shadow order cannot fill on a session that began before `received_at`** (property test with a back-dated thesis whose plan would have filled and hit target).
5. **Tracking rules:** limit fill at `min(open, entry)`; unfilled expiry; stop first on a double touch; gap through the stop exits at the open; gap above the target exits at the target; time stop at the close; split rescaling; the fill-session stop (O3); incomplete data keeps the thesis open.
6. **Point-in-time:** a bar revision ingested after `t` is invisible to a tracking run at `t`.
7. **Visibility:** no route, event, log line or `stats` field exposes a `submitter` row, a ticker of one, a token name or a submission id; an approved user thesis has `origin='user'` only.
8. **Gate:** every unset criterion yields `closed: unset` naming it; clustered interval on a fixture with overlapping same-week theses is wider than the unclustered one; the lower bound rule; reproducible with the recorded seed.
9. **Statistics:** a rate below `min_sample_size` is suppressed; no win rate without a benchmark.
10. **Outbox:** `thesis_published` is written in the same transaction as the `published` event; EventHub down loses nothing; order is preserved.
11. **Read API:** `limit` cap, `after` paging, `analysis_not_advice` on every thesis, the `reader` role cannot see `submitter` rows even by a direct query.

## 11. Open items for the owner

- **O1: closed 2026-12-05** (section 3 and 12).
- **O2:** `max_filing_lag_sessions`, `min_sample_size`, the gate criteria, the confidence level: owner's numbers, no defaults.
- **O3:** exit price when the fill session also stops out (proposed: the stop price).
- **O4:** system discards and Counsel rejections stay public (Annex C item 3).
- **O5:** a `bundle` that fails re-validation after the Desk already marked the candidate processed: proposed that the Desk learns it from the receipt (`rejected:<reason>`) and records it in `processed`, never re-filing the same bundle.

## 12. Build record, 2026-12-05 (what the code decided)

**Owner decisions.** (1) The instance selector is **`--plane {registrar,hub}`** (or `REGISTRAR_PLANE`; flag first; default `registrar`). The blueprint's wording `registrar --instance hub` stays a concept: in the code `--instance` keeps its v1.4 meaning, a filter on the source Analysts `instance_id`. The plane value for the personal instance is `registrar` (the blueprint's `plane=workstation` is the same thing). Home defaults to `~/.registrar-hub` under `hub` (`REGISTRAR_HOME` wins). (2) The PG role `release` keeps its current meaning; the Hub is fed only by file-handoff ingest; ingest is the single writer (section 3).

**Plane.** `registrar.meta` (migration 0027, both planes) holds `plane`; `registrar migrate --plane hub` writes it. A database made for one plane refuses the other, a pre-0027 database counts as `registrar` and cannot become a hub. Under `hub` only `migrate, doctor, ingest, track, settings` exist; every v1.4 command exits 1 with `refused: plane=hub`; `ingest` and `settings` under `registrar` are refused the same way; the money library functions (`orders.report|void|listing`) refuse at the library. Migration 0024 (real fills) is skipped under `hub`; 0028 (the Hub tables) is skipped under `registrar`. The other v1.4 tables (filings, lineages, thesis_versions, ...) still exist, empty and unused, in a hub database.

**Tables.** As section 4 plus: `thesis_version.idea_id` (unique: one thesis version per candidate bundle, `version = 1`; a Counsel revision is a draft), `thesis_event` unique on `(thesis_id, kind)`, `outcome.status` and `rule_version`, `idea_grade.horizon` as `5_sessions|10_sessions|15_sessions` with the two returns, `rejection.detail`, `hub_settings` (owner numbers, latest row per key wins, no default). `window` is a reserved word and is quoted. The singular names (`verdict`, `thesis_version`, `outcome`) are not the v1.4 plural tables. The `outbox` table is created by migration 0031 (see 2026-12-06 update below). `origin` is `system|user` on the Hub tables only; `lineages.origin` (`analyst|user|earnings_filter`) and its data are untouched.

**Visibility.** The `reader` (`registrar_ro`) has no right on the Hub base tables; it reads views `public_idea|draft|verdict|thesis_version|thesis_event|outcome|idea_grade` (public rows, no `visibility`, no hash) and `stats_idea_grade` (origin, visibility, horizon, excess, as_of: no ticker, no id). A system idea is always `public`; a user idea is `public` only with an approved thesis and `submitter` otherwise (ingest rejects any other combination). No column named submitter, token or submission id exists.

**Desk bundle `desk-bundle/1` (proposed; desk.md section 8 fixes only the envelope).** File `<run_id>-<n>.bundle.json` = `{"envelope": {instance_id, count, bundle_sha256}, "bundle": {schema, idea, drafts, verdicts, thesis}}`; `bundle_sha256` = sha256 of the canonical JSON of the `bundle` member; `count` = 1 + drafts + verdicts + (thesis ? 1 : 0). The idea carries `benchmark` (the Screener's, IF-S28) because grading needs it. Receipts: `receipts/<bundle_sha256>.receipt` (the sha256 of the file bytes when the envelope is unusable) with `ingested|duplicate|rejected:<code>`; codes `envelope, schema, derived, approval, visibility, late_filing, conflict`. Rejected on sight: any unknown key, any JSON float, keys `quote, token, token_name, submission_id, submitter, user, user_id, email` anywhere, a model-supplied derived field in a draft, derived numbers that differ from the recomputation (reject, never replace), `approved` or `visibility` that disagree with the verdicts, a thesis plan that differs from its draft's. `horizon_sessions` is only checked as a positive integer (recomputing it needs a calendar through the time stop, a future date). Text length caps are the Validator's (owner) and are not re-run.

**Evidence text.** The rule "evidence `quote` is never stored" stands and is stricter on the Hub: a `quote` key anywhere rejects the bundle. The Desk's evidence `note` is model-authored text: the stored thesis-version `evidence` holds references only (`[{"ref": URL}]`, a CHECK forbids `quote` and `note`); the note stays inside the draft `body`, which is stored and labelled model-authored text, and in the write-once Desk file.

**Late-filing guard.** `max_filing_lag_sessions` and `calendar_symbol` are `registrar --plane hub settings set` values; unset makes ingest (and tracking, for the calendar) refuse everything and name the setting. Sessions are the dates on which the calendar symbol has a bar (read through the PriceSource), regular session 09:30 to 16:00 America/New_York; no holiday table is shipped. Lag = sessions that opened after `bars_as_of` and at or before `received_at`; rejected when greater than the setting, and when `bars_as_of` is later than `received_at`. `received_at` is `clock.now()` at ingest.

**Tracking rules built (`labelling.hub_shadow`, rule `hub-shadow-1`).** Section 6 as written, with these choices (O3 answered as proposed): on the fill session only the stop is checked and exits at the stop price, **except** that a fill at or below the stop (an open gap) exits at the fill price; a target touched on the fill session is ignored; the expiry is dated `entry_valid_until` and detected at the close of that session or at the first session after it; a time stop on a non-session date rolls to the next session (note `time_stop_rolled`); `entry_valid_until <= time_stop_date` is required. Splits rescale the plan's prices per session, returns are in plan-date terms. MFE/MAE points: fill session `{fill, exit or close}`, later sessions `{low, high}`, stop/gap/target exit sessions `{open, exit price}`. Excess = realized return minus the benchmark's from the benchmark open of the fill session to its close on the exit session. Idea grade at n sessions: open of the first session after `received_at` to the close of the n-th, minus the benchmark. A session of the calendar with no bar stops that thesis there (`complete=false`, job `partial`). Calendar-day horizons for ETFs and LONG_TERM plans are **not** implemented (the ETF plan keys are Desk open item O3).

**Not verified (2026-12-05).** No run against real DataFeeder: the Hub reads the existing `PriceSource`, whose `DataFeederSource` returns split-adjusted bars and refuses on a re-adjustment; a reader of raw bars plus `/v1/adjustments` (IF-S26) is not written. The Postgres tests ran on a throwaway local cluster; the Hub tests need their own database (`REGISTRAR_TEST_HUB_{OWNER,APP,RO}_DSN`). Role-level custody (`filer`, `reader`, `tracker` as separate PG roles) is not built: ingest and tracking use `registrar_app`, the reader is `registrar_ro`.

### Update 2026-12-06 (branch `build-hub`, head `da5d5f3`, not merged; 969 tests with PostgreSQL, 656 without)

**Migrations.** 0027 plane meta, 0028 Hub schema (as above); **0029** hardening: the reader's views are `security_barrier`, and `registrar_app` loses INSERT on `hub_settings`; **0030** gate and statistics: `hub_settings` accepts the gate keys, plus reader views for the latest settings and the gate snapshots; **0031** transactional outbox and `outbox_done`.

**Owner settings.** `registrar --plane hub settings set KEY VALUE` now needs `REGISTRAR_OWNER_DSN` (the `registrar_owner` role): only the owner role writes the owner's numbers; `settings show` uses the app role. Keys, none with a default (unset = the code refuses and names the key): `max_filing_lag_sessions`, `calendar_symbol`, `min_sample_size`, `confidence_level` (0.5 up to below 1), `bootstrap_seed`, `bootstrap_resamples` (100 to 200000), `gate_min_closed_filled`, `gate_min_span_days`, `gate_min_mean_excess_pct`. Never set a value in a test or doc as a recommendation.

**Built since section 12 was first written.** Gate: week-clustered seeded bootstrap over closed filled outcomes of published theses, `closed: unset` naming the first missing number; `gate_snapshot` rows. Statistics with suppression below `min_sample_size`. Read API on stdlib `ThreadingHTTPServer` (`registrar --plane hub serve`; `token create|list|revoke`, `gate-snapshot`; read tokens `rg_`, scope `read`): `/v1/health`, `theses`, `theses/{id}`, `.../events`, `.../outcome`, `stats`, `gate`, reader views only. Outbox in the same transaction as the thesis event, and a relay (`relay`) to EventHub with the DataFeeder sink drain pattern.

**Deviation, PENDING OWNER CONFIRMATION: `outbox_done`.** Section 8 says the relay "marks `published_at`", and section 2 makes every table append-only. The built outbox has no UPDATE and no DELETE for any role, so a delivered (or permanently refused) row is recorded by appending a row to `outbox_done`; pending means no `outbox_done` row. Same effect, different mechanism; the owner confirms or asks for a `published_at` column.

**Decisions still open (owner):** the `strategy` field of a thesis in the read API; the shape of the `/v1/theses` listing (filters, ordering); the EventHub registry keys for `thesis_published` and `thesis_updated` (the kinds must be registered by the owner before the relay can deliver).

**Not verified (2026-12-06).** The relay and the read API against a real EventHub and DataFeeder; role-level custody still not split into separate PostgreSQL roles; Hub never installed on a host.

### Update 2026-12-06 (late; branch `build-hub`, head `f96c597`; 987 tests with PostgreSQL, 661 without)

**Role custody built (migration 0032).** `registrar_filer` is the role of `ingest`; `registrar_tracker` is the role of `track`, `gate-snapshot` and `relay`; the read API reader stays `registrar_ro`; `registrar_app` no longer has rights on the Hub base tables. Hub tests need `REGISTRAR_TEST_HUB_{OWNER,APP,RO,FILER,TRACKER}_DSN` on a separate database (e.g. `registrar_hub_test`).

**Not built:** the raw-bars reader (raw bars plus `/v1/adjustments`, IF-S26): the rescaling rule is undefined, so the Hub keeps refusing on a re-adjustment.

**Open for the owner (new):** the relay runs as `registrar_tracker`; the read API reader is `registrar_ro`; the raw-bars rescaling rule.

**Not verified:** none of this ran against a real EventHub or DataFeeder, nor on a host.
