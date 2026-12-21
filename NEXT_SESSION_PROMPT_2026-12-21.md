# Prompt for the next session — 2026-12-21 (apply A6 limits, list-first fetch)

Written 2026-12-21 after the owner gave the A6 numbers and one new
requirement, and explicitly said: do NOT apply or check right now
("we wont do the updates and check right now, as we dont have enough
context"). Recorded as DECISIONS.md 74-75. Read first:
`CONTINUE_HERE.md` (section 00000000006), `DECISIONS.md` (D70-D75),
`docs/server/screener.md` 7.5 (amended for D71).

## State at handoff (all done 2026-12-20/21, uncommitted in each repo)

- D70: Screener runs on the latest benchmark-bar day at any hour/day;
  `not_before_ny` is advisory (warning only). `jobs.py`, `grade.py`,
  tests updated; 366 tests pass with PostgreSQL.
- D71/D73: `InfraSetup/deploy/ticker_fetch.sh` (hourly fetch job for
  pending ticker requests) + cron lines installed on this box:
  `crontab -l` shows 4 tagged `findaemon:screener-*` lines (run 18:00,
  grade 18:30, drop */30 9-17, fetch hourly, America/Mexico_City).
  Installer defaults for systemd in `setup.sh`/`ubuntu.sh`
  (`--screener-*-calendar`, "none" skips). InfraSetup suites green:
  test_deploy 202/0, test_screener 49/0, test_install_profiles 62/0,
  test_setup 160/0, test_services 92/0.
- NewsFeeder fixed live: contact <owner-email> (both feeders), 19
  sources enabled (finnhub skipped: no key; treasury_press disabled:
  dead 404 URL), 17 domains allowed, watch = AAPL/MSFT/NVDA/SPY, 752
  items stored, EODHD lookups work. Screener's newsfeeder token was
  recreated with scopes `read,read:untrusted` (was `read` only —
  GAP-22; old token revoked).
- Proof artifact: TSLA was fetched via the fetch job (4,145 bars,
  watched, 51 news items); its pending test row was deleted. Purge with
  `datafeeder lookup purge TSLA --yes` / `watch rm TSLA` (writer lock:
  daemon stopped).
- Today is Mon 2026-12-21; bars end 2026-12-18 (today's bar lands after
  the 16:15 ET close). `screener run` now warns and says "already done"
  for 2026-12-18; the 18:00 CST cron will screen 2026-12-21 once the bar
  is ingested (exit 3 "waiting" is safe if not yet).

## TODO 1 — apply the owner-approved A6 limits (D74) — DONE 2026-12-21
Applied 2026-12-21 (team run): D74 config set x4 done (10/50/7/60).

```bash
SC=~/FinnancialDaemon/Screener/.venv/bin/screener
H="--home ~/.findaemon/screener --instance paper"
$SC $H config set requests.per_token_per_day 10 --reason "D74 2026-12-21"
$SC $H config set requests.max_pending 50        --reason "D74 2026-12-21"
$SC $H config set requests.expiry_days 7         --reason "D74 2026-12-21"
$SC $H config set requests.min_bars 60            --reason "D74 2026-12-21"
$SC $H config show   # verify
```

One KEY VALUE pair per call (`cli.py:76-79`). Until these are set,
`POST /v1/ticker-requests` is 503 and `screener coverage` refuses.

## TODO 2 — implement list-first fetch (D75) — DONE 2026-12-21
Applied 2026-12-21 (team run): D75 list-first in ticker_fetch.sh.

In `InfraSetup/deploy/ticker_fetch.sh`: for each pending symbol, BEFORE
queueing the stop/lookup batch, do read-only REST checks against
DataFeeder (`GET /v1/lists`, `/v1/lists/{universe,priority,benchmarks}`,
`/v1/symbols` bars count) and NewsFeeder (`GET /v1/lists`): if the symbol
is already in a list or already has >= `requests.min_bars` bars, skip the
fetch entirely (data is already stored; just run `screener coverage`).
Only symbols in no list and short of bars get the writer-lock batch
(`lookup` + `watch add`). Keep the `ticker_fetched.txt` state file as a
second short-circuit. Tests: extend InfraSetup offline tests if they
cover ticker_fetch.sh; keep `bash -n` clean.

## TODO 3 — end-to-end verification (after TODO 1+2)

1. Create a request-scope token:
   `$SC $H tokens create tester --scopes request --ttl 30d --file /tmp/opencode/tester.token`
2. `curl -X POST -H "Authorization: Bearer $(cat /tmp/opencode/tester.token)" \
    -d '{"symbol":"TSLA"}' http://127.0.0.1:8705/v1/ticker-requests`
   (expect 200 pending; TSLA is already watched/fetched -> with D75 the
   fetch job must NOT re-fetch, coverage may mark it covered only if in
   `universe` — it is not, so it stays pending until expiry; use a fresh
   symbol like `AMD` to see the full fetch path).
3. Run `bash InfraSetup/deploy/ticker_fetch.sh` by hand; check
   `~/.findaemon/screener/instances/paper/logs/ticker_fetch.log`,
   `datafeeder .../bars/AMD`, `screener requests list`.
4. Rate-limit check: 11th POST from the same token -> 429.
5. Re-run Screener pytest (`.venv/bin/pytest tests/ -q`, and with
   `SCREENER_TEST_PG_DSN=$(cat ~/.findaemon/screener/secrets/pg.dsn)`)
   if any Screener code changes.

## Do not

- Do not commit or push anything (owner's git policy; all changes are
  uncommitted: Screener jobs.py/grade.py/tests, InfraSetup setup.sh/
  ubuntu.sh/stack.sh/ticker_fetch.sh/2 new systemd templates/tests,
  Blueprints DECISIONS.md/design.md/screener.md).
- Do not pick any other numbers (e.g. requests.allowed_types stays unset).
- Do not add REST write routes to the feeders (they stay GET-only;
  lookups stay CLI actions taking the writer lock).
