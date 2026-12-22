<!--
  File: fix_plan_pending_2026-12-22.md
  Purpose: executable fix plan for the items of pending_to_fix.md that an
  AI session can fix. Written 2026-12-22 after a read-only investigation
  of the live install (/opt/FinnDaemon-2.1) and the source checkouts, and
  an owner interview the same day (all six answers recorded in WP0).
  No secrets in this file: paths, modes and command shapes only.
-->

# Fix plan for pending_to_fix.md (2026-12-22)

Audience: the AI sessions that apply the fixes. Read sections 1-3
before you touch anything. Each work package (WP) gives you its goal,
its exact steps, a check that proves it worked, and when to stop.

## 1. What the investigation found

### 1.1 Why no thesis publishes: three causes, not one

In real run `1a2f955a`, all 5 bundles were discarded
(`/opt/FinnDaemon-2.1/var/desk/outbox/1a2f955a-*.bundle.json`). That
includes AAPL, MSFT, NVDA and SPY, which were already watched and did
get news. The model wrote the same three reasons each time:

| # | Reason the model gave | Root cause (verified) | Fix |
| :--- | :--- | :--- | :--- |
| R1 | "No trend, support/resistance... only close + ATR" | `Desk/src/desk/prompts.py` `evidence_summary()` sends only last_close, atr_pct_15, avg_dollar_volume_20, earnings and URLs. The 60 bars sit in the `Snapshot` but never reach the prompt. Neither host adapter wires the Toolkit: `ApiHost.run_session` and `AgentHost.run_session` in `hosts.py` both ignore their `tools` argument. Yet `agents/analyst.md:5` says "You have read-only tools (bars, ...)", and `:9-10` says "no clean level -> discard" | **WP4** |
| R2 | "Earnings field is 'unknown'" | DataFeeder has **no stored earnings for any symbol** (`datafeeder earnings calendar` is empty). Nothing schedules `datafeeder earnings collect`. `eodhd` is the only provider with `supports_earnings` | **WP2** (once) + **WP6** (weekly) |
| R3 | "News empty" (COST) / "news items are undated" (others) | (a) The NewsFeeder watch list (= legacy `default`) holds only AAPL, MSFT, NVDA, QQQ and SPY, not the 57-symbol DataFeeder `universe` list. (b) `evidence.py` `news()` keeps only title and body and drops `published_at` (NewsFeeder serves it, see `ITEM_FIELDS` in `NewsFeeder/src/newsfeeder/api.py`) | **WP3** (coverage) + **WP4** (dates) |

Also seen: 3 of 5 first drafts failed V1 (schema) and only the re-ask
filed. Watch for this in WP7. It is not a fix target yet.

### 1.2 Corrections to pending_to_fix.md

- **B1/T2 wording:** `watch` is not empty. It is the legacy `default`
  list, with 5 symbols. A fuller watch list alone does **not** produce a
  thesis (see 1.1).
- **B2 diagnosis was wrong, but the token really is broken.**
  `~/.analysts/secrets/localhub.token` belongs to base `localhub` =
  `http://127.0.0.1:8714` (the private EventHub, instance `local`; see
  `~/.analysts/config.json`), not 8707, so a 401 on 8707 means nothing.
  But it **also gets 401 on 8714**. The local hub's `tokens list` is
  empty and its audit log says `verify DENY - unknown token id`. The
  token was never created on that hub. `registrar.token` works on 8707
  (`GET /v1/theses` -> 200). -> **WP1**
- **B4:** `deskhosts.sh` exists at `InfraSetup/deploy/deskhosts.sh`.
  `linux_c.sh:165` never copies it to `share/libexec`, and
  `desk_admission_plan_2026-12-22.md:86` names the wrong path.
  Fix: docs only (owner choice). -> **WP8**
- **B5 is false.** The installed `/opt/FinnDaemon-2.1/bin/finndaemon`
  has `restart` (line 615: stop in reverse order, sleep 2, start).
  Only `finndaemon-server` lacks it. Fix: docs only (owner choice).
  -> **WP8**
- The cron tag is `finndaemon:screener-*`, not `findaemon:`.

### 1.3 Out of scope (owner decisions or process gates, no AI fix)

A1-A10, C1, C2 and D stay open. Do not touch them. Do not start
day-trading, ratings, ETF, Proxy or multi-user work. `design.md` is
frozen (RULES A1).

## 2. Ground rules for every WP

1. **R13 (RULES A5):** change no interface beyond what D83 (WP0)
   approves. If anything else turns out to be needed, stop and report.
2. **No secrets** in output, logs, docs or commits. Read token files
   only inside a command substitution, and never echo them. Write
   tokens with the tool's own `--file` (mode 600).
3. **Physical paths** for any token `--file`: use `/opt/FinnDaemon-2.1`,
   never the `/opt/FinnDaemon` symlink. `~/.analysts/secrets` is
   physical (verified).
4. **Feeder writes go through the writer lock.** `datafeeder` and
   `newsfeeder` write commands (`lookup`, `watch add`, `earnings
   collect`) run with their daemon **stopped**, the way
   `InfraSetup/deploy/ticker_fetch.sh:135-150` does it. Hold the same
   flock the hourly cron job uses, so the two never collide:
   `/opt/FinnDaemon-2.1/var/screener/instances/default/run/ticker_fetch.lock`
   (cron `0 * * * *`, `# finndaemon:screener-fetch`). Wait for it with
   `flock -w 900 <lock> <cmd>`. Restart the daemons even if a step fails.
5. **Git:** work on a branch, merge locally with fast-forward, and
   **do not push** (owner's standing rule). Leave the untracked
   Blueprints docs untracked unless a WP says to add them.
6. **Tests:** run only the targeted offline test files named in the WP.
   If the workstation policy in `CONTINUE_HERE.md` forbids local
   suites, record "not run" and say so in the report.
7. Everything stays `analysis_not_advice` / paper only. Leave the gate
   closed.
8. Short names used below:
   `P=/opt/FinnDaemon-2.1`, `L=$P/lib`, `V=$P/var`,
   `DF="$L/DataFeeder/.venv/bin/datafeeder --home $V/datafeeder"`,
   `NF="$L/NewsFeeder/.venv/bin/newsfeeder --home $V/newsfeeder"`,
   `DESK="$L/Desk/.venv/bin/desk --home $V/desk"`.

## 3. Order and parallelism

```mermaid
flowchart LR
  WP0["WP0 record D83"] --> WP4["WP4 Desk evidence code"]
  WP0 --> OPS["WP2 + WP3 feeder batch (one stop/start)"]
  WP0 --> WP1["WP1 localhub token"]
  WP0 --> WP5["WP5 time limit 600"]
  WP0 --> WP6["WP6 weekly earnings job"]
  WP4 --> WP7["WP7 end-to-end desk run"]
  OPS --> WP7
  WP5 --> WP7
  WP7 --> WP8["WP8 docs cleanup"]
```

WP1, the feeder batch, WP4 (code), WP5 and WP6 are independent of each
other. Run the feeder batch at minute 10-50 of an hour. Starting at
minute :05 is too late: the next hourly cron run is close.

---

## WP0 — Record decision 83 (Blueprints)

**Goal:** the owner approved everything below in the interview of
2026-12-22. Record it before any build work (R13).

Append to `Blueprints/DECISIONS.md`, after the closing paragraph of
D82, under a heading `### 2026-12-22 owner decisions: thesis evidence
and coverage (pending_to_fix review)`:

> 83. **Thesis evidence and coverage fixes** (2026-12-22, owner, by
> interview over `docs/fix_plan_pending_2026-12-22.md`).
> (a) The Desk prompt evidence gets a compact table of the snapshot's
> daily bars (oldest first, all bars frozen this run, default 60) and
> each news item's `published_at`. The role files stop claiming tools.
> This changes behaviour behind an unchanged interface: no route, CLI,
> bundle or schema changes. Wiring the Toolkit into hosts (IF-S21)
> stays a known build gap.
> (b) `host.analyst.time_limit_seconds` and
> `host.counsel.time_limit_seconds` = 600 (was 300; settles
> pending_to_fix B6).
> (c) The NewsFeeder watch list = the DataFeeder `universe` list (57
> symbols) plus the existing 5. One EODHD `newsfeeder lookup` per
> universe symbol as a one-time backfill.
> (d) EODHD earnings calendar: a one-time
> `datafeeder earnings collect --list universe --days-back 7
> --days-ahead 120`, plus a new weekly job
> `InfraSetup/deploy/earnings_collect.sh` (new script, interface
> approved here) with the cron line `# finndaemon:earnings-collect`.
> Adding it to the installer's default schedules is NOT approved yet.
> (e) B4/B5: docs only. No `restart` verb for `finndaemon-server`, and
> no install of `deskhosts.sh` into `share/libexec`.

Commit on a branch `docs-2026-12-22-fixplan` in `Blueprints`, together
with this plan file. Merge locally (ff) and do not push.

**Check:** `grep -n "^83\." Blueprints/DECISIONS.md` prints one line.

---

## WP1 — Create a working `localhub.token` (Operator -> private hub 8714)

**Goal:** the Operator's `localhub_events` MCP tool and `finn poll` can
read the private hub.

1. Inspect the hub (names only):
   `E=$L/EventHub/.venv/bin/eventhub; H=$HOME/FinnDaemon/var/eventhub-local`
   `$E --home $H --instance local tokens list`
   `$E --home $H --instance local tokens audit | tail -20`
   - If a token for the Operator already exists there, use
     `tokens rotate <name> --file <new path>` instead of `create`.
   - **Stop and report** if the local hub has tokens that the Waker or
     Local Alerts depend on and you are not sure which one is the
     Operator's. Do not touch GAP-30 (A6).
2. Retire the bad file (keep it, never print it):
   `mv ~/.analysts/secrets/localhub.token ~/.analysts/secrets/localhub.token.dead-20261222b`
3. Create a read token (`--file` must be a new path):
   `$E --home $H --instance local tokens create operator-localhub --scopes read --ttl 90d --file /home/<user>/.analysts/secrets/localhub.token`
   Check that the mode is 600.
4. EventHub caches tokens, so restart the local hub. It runs as
   pid-of `eventhub --home $H --instance local --port 8714 run`, with
   init as its parent. `finndaemon-workstation` does not manage
   `events-local` in this build: it reports it and skips it. Check
   `$E --help` for `start|stop`. If they exist, use
   `$E --home $H --instance local stop` and then `... start`.
   Otherwise stop the process and relaunch the exact same command
   line, detached (`setsid nohup ... &`). The Waker keeps using its own
   `waker.token`.
5. **Check:**
   `curl -s -o /dev/null -w '%{http_code}' -H "Authorization: Bearer $(cat ~/.analysts/secrets/localhub.token)" 'http://127.0.0.1:8714/v1/events?limit=1'`
   -> `200`. Also check that the Waker still answers its health check.

---

## WP2 + WP3 — Feeder batch: earnings calendar and news coverage (one stop/start)

**Goal:** earnings known for the universe, and news tagged for all
universe symbols.

1. **Read first (daemons up):**
   - `$DF lists export universe > /tmp/opencode/universe_2026-12-22.txt`
     (57 symbols. If `export` is missing, parse
     `$DF lists show universe`.)
   - `$NF watch list` (today: AAPL MSFT NVDA QQQ SPY).
   - `$NF lookup list` (today: one QQQ lookup).
   - `$NF lookup --help`: check that a lookup needs no `--yes` (only
     `purge` does).
2. **Batch script** `/tmp/opencode/feeder_batch_2026-12-22.sh` (log to
   `/tmp/opencode/feeder_batch_2026-12-22.log`). Run the whole script
   under `flock -w 900 <ticker_fetch.lock>`, and use a `trap` so both
   daemons start again even if a step fails:
   ```
   $DF stop ; $NF stop
   # WP2: earnings (EODHD), one call batch
   $DF earnings collect --list universe --days-back 7 --days-ahead 120 --json
   # WP3: watch + one EODHD lookup per symbol not yet looked up
   for s in $(cat universe file); do
     $NF watch list | awk '{print $1}' | grep -qxF "$s" || $NF watch add "$s"
     $NF lookup list | awk '{print $2}' | grep -qxF "$s" || $NF lookup "$s"
   done
   $DF start ; $NF start
   ```
   - Do not add company names to `watch add`. Names are the owner's
     politics, and the tagger is safe with symbols only: 1-2 letter
     symbols such as `P` and `ON` match only cashtags or `(NYSE: P)`
     (`tagging.py`).
   - Log each symbol's result line. One symbol's failure must not stop
     the batch (same rule as `ticker_fetch.sh`).
   - Cost: about 57 EODHD news requests plus 1 calendar request. The
     owner approved this.
3. **Checks (daemons up again):**
   - `$DF earnings show COST` and `$DF earnings show AAPL` show a next
     report date. `$DF earnings calendar --from 2026-12-15 --to 2027-04-21`
     is not empty.
   - `curl` with the Desk's DataFeeder read token:
     `GET http://127.0.0.1:8703/v1/earnings?symbol=COST&from=<today>&to=<today+120>`
     returns `next_report_date`, and `next_report_confirmed` is
     `true`. **If it is `false` for every symbol, report it.** The Desk
     treats unconfirmed as unknown (`evidence.py` `earnings()`), so R2
     would remain. That is a finding for the owner, not something to
     change.
   - `$NF watch list` has 57 + QQQ = 58 symbols.
     `GET http://127.0.0.1:8701/v1/tickers/COST/news?limit=5` (newsfeeder
     read token) returns items with `published_at`.
   - `$NF status` reports the daemon as running. `finndaemon status`
     shows no FAIL.

**Stop if:** `earnings collect` refuses (entitlement or provider
error), or any daemon fails to restart. Report it, and do not retry
in a loop.

---

## WP4 — Desk: bars and news dates in the prompt evidence (code)

Repo: `/home/<user>/FinnancialDaemon/Desk` (origin GitHub; the
live clone `$L/Desk` has this checkout as its `origin` and is an
editable install). Branch: `fix/desk-evidence-bars-2026-12-22` off
`main` (`0dd8409`).

1. `src/desk/evidence.py` `news()`: add
   `"published_at": _text(r.get("published_at"), 40)` to each item.
   Keep `untrusted: True`, and keep the byte and length caps.
2. `src/desk/snapshot.py` `build()`: carry `published_at` into the news
   tuple, so each item becomes `{"title","text","published_at"}`.
   Update the `EvidenceSource.news` comment. `record()` stays
   unchanged: no news text goes into the run record.
3. `src/desk/prompts.py`:
   - Add `bars_table(snap)`. It returns a header line
     `date,open,high,low,close,volume` and then one CSV line per
     snapshot bar, oldest first, with Decimals as plain strings
     (`format(x, "f")`; no float anywhere, following the canon rules).
     Use all bars in the snapshot (default `bars_n=60`).
   - Put it in `analyst_prompt` and `counsel_prompt` as a section
     `## Daily bars (frozen this run, oldest first)` right after the
     evidence summary. Bars come from the trusted DataFeeder: put them
     **outside** the untrusted news block.
   - `news_block()`: include `published_at` in each JSON item, and
     still defang both markers in the title and text.
4. `src/desk/agents/analyst.md:5` and the matching line in
   `counsel.md`: replace the "You have read-only tools ..." sentence.
   The new text says the evidence in the prompt (summary, daily bars,
   earnings, dated news) is everything available in this run, that
   there are no tools, and that the model must cite only Server URLs
   listed in the summary. Keep every other rule exactly as it is (the
   derived-field ban, decimal strings, "discard is a good answer").
   Do not loosen the discard criteria.
5. **Tests** (offline, in `tests/test_toolkit_creds_prompts.py`, or in
   a new `tests/test_prompt_evidence.py` that uses the existing
   `fakes.py`/`fixtures.py`):
   - the analyst and counsel prompts contain the bars header and N
     lines whose closes match the snapshot, with no float formatting
     (no `e+`);
   - news items in the prompt carry `published_at`, and markers inside
     `published_at`/title/text are defanged;
   - the bars table is outside the `<<<UNTRUSTED_NEWS_*>>>` markers;
   - the role files no longer contain "You have read-only tools", and
     the existing `test_role_files_forbid_derived_fields_and_counsel_never_edits`
     still passes;
   - `test_evidence_http.py` covers `published_at` passing through,
     capped at 40 characters.
   Run them (adjust to the policy in rule 6):
   `cd Desk && .venv/bin/python -m pytest -q tests/test_toolkit_creds_prompts.py tests/test_evidence_http.py tests/test_pipeline.py <new file>`
   If the workspace `.venv` has no pytest, report it. Do not run
   `pip install` without the owner's permission.
6. Update the status line in `Desk/CLAUDE.md`: note that prompt evidence
   includes bars and news dates (D83), and that the Toolkit is still
   not wired into either host.
   Then run `Blueprints/rules/refresh.sh` if it is meant to snapshot
   Desk.
7. Commit, then fast-forward merge into local `main`. **Do not push.**
   Deploy:
   `git -C $L/Desk pull --ff-only` (origin = workspace checkout), then
   `finndaemon restart desk` (or `stop desk` + `start desk`), and
   check health 200 on 8706.

**Stop if:** a change would alter the bundle, a schema or a validator
rule. None should.

---

## WP5 — Host time limits to 600 s

1. `$DESK settings set host.analyst.time_limit_seconds 600` and
   `$DESK settings set host.counsel.time_limit_seconds 600`, one
   command at a time. Check the exact argument form with
   `$DESK settings set --help`. Use the same environment and DSN
   handling as P3 of `desk_admission_run_2026-12-22.md`.
2. `$DESK settings check`: rc 0 and `missing_for_run` empty.
3. `finndaemon restart desk` ("restart intake to apply"), then health
   200.

**Note:** `settings check` refuses unless the **latest** dry run has
submission-pool figures (D3 of the run report). If changing a host
setting invalidates the admission, stop and report. Do not re-seed a
queued row without the owner.

---

## WP6 — Weekly earnings job (InfraSetup)

Repo: `InfraSetup`, branch `earnings-collect-2026-12-22` off `main`.

1. New `deploy/earnings_collect.sh`, modelled on `deploy/ticker_fetch.sh`:
   - the same header style and the same flags
     (`--home`, `--code-dir`, `--instance`, `--dry-run`), Bash 3.2,
     `set -u`;
   - the same paths (`$CODE_DIR/DataFeeder/.venv/bin/datafeeder`,
     `$FINNDAEMON_HOME/datafeeder`), log at
     `$FINNDAEMON_HOME/screener/instances/$INSTANCE/logs/earnings_collect.log`;
   - the **same lock** `.../run/ticker_fetch.lock`, but `flock -w 900`
     (wait, do not skip the week);
   - `datafeeder stop` -> `earnings collect --list universe --days-back 7 --days-ahead 120 --json`
     -> `datafeeder start`, with a trap so start always runs. Exit
     non-zero if collect failed. Never print a token.
   - `--dry-run` prints the plan and stops nothing.
2. Test: extend `tests/test_screener.sh`, where the ticker_fetch tests
   live, or add `tests/test_earnings_collect.sh` with the existing
   `tests/stubs`. Cover the dry run, the stop/collect/start order, the
   restart after a failed collect, and lock contention. Run only that
   suite.
3. Commit, then fast-forward merge to local `main`. **Do not push**
   (Gate 2 / C1 still holds for pushing InfraSetup).
4. Install the live cron line (owner approved in D83). Add it to the
   crontab and keep the existing 4 lines intact:
   `15 6 * * 1 '/home/<user>/FinnancialDaemon/InfraSetup/deploy/earnings_collect.sh' --home '/opt/FinnDaemon-2.1/var' --code-dir '/opt/FinnDaemon-2.1/lib' --instance default  # finndaemon:earnings-collect`
   Check: `crontab -l | grep -c finndaemon:` = 5, and a manual
   `--dry-run` exits 0.

---

## WP7 — End-to-end verification run

Run after WP2+WP3, WP4 and WP5.

1. Run `desk run` the same way as P10 of
   `desk_admission_run_2026-12-22.md` (same env/DSN handling), with
   `--max-candidates 5`. Submit nothing new. COST's submission is
   already terminal; system candidates are enough.
2. Inspect the new `$V/desk/outbox/<run>-*.bundle.json` files, printing
   only symbol, decision, reasons and catalysts (the jq/python filter
   in the investigation is fine). Expected: the reasons no longer say
   "no bars / no levels", "earnings unknown" or "news empty/undated".
   **A PROPOSE is not guaranteed and must not be forced.** A
   well-argued discard is a valid outcome (B5 of RULES).
3. Ingest and check the gate as in the EOD cycle:
   `registrar --plane hub ingest --desk $V/desk`, then `relay --once`,
   then `gate-snapshot`. The gate stays `closed: criteria`. If a
   thesis was approved, check
   `GET http://127.0.0.1:8707/v1/theses?limit=5` with `registrar.token`.
4. Count `host_timeout` and first-draft V1 failures. Put them in the
   report (section 1.1 follow-up).

**Stop if:** `host_timeout` happens again at 600 s, or the run ends
`complete=false`. Report it and do not change any setting.

---

## WP8 — Documentation cleanup (Blueprints)

On the same branch as WP0 (or a follow-up commit):

1. `docs/pending_to_fix.md`: rewrite B1/T2 using section 1.1. Correct
   B2, B4 and B5 using section 1.2. Mark B6 settled by D83(b). Add a
   status line per item that points to this plan and the WP7 result.
2. `docs/desk_admission_plan_2026-12-22.md:86`: replace
   `share/libexec/deskhosts.sh` with
   `~/FinnancialDaemon/InfraSetup/deploy/deskhosts.sh`. Replace any
   `finndaemon-server restart` with `finndaemon restart desk`. Add a
   one-line note that `finndaemon-server` has no `restart` verb.
3. `docs/server/desk.md`, section 12 "Open items for the owner": add
   **B3, the first-admission bootstrap**. `settings check` needs
   submission-pool figures from the latest dry run, but the API only
   accepts submissions after admission. The documented workaround
   (2026-12-22) was one queued row inserted as `desk_owner` (symbol,
   token_name) before the dry run, which the operator token later
   re-accepts by idempotency. Record it as an open design item.
   Propose nothing new (that would be an R13 change).
4. `docs/server/desk.md`, section 5 step 4: add a one-line note that
   the Toolkit (IF-S21) is not yet wired into either host adapter, so
   models see only the prompt evidence (D83a).
5. Commit and merge locally. **Do not push.**

---

## 4. Definition of done

- [ ] D83 recorded (WP0).
- [ ] `localhub.token` -> 200 on 8714 (WP1).
- [ ] Earnings stored for the universe, and the API reports
      `next_report_date` for COST (WP2).
- [ ] 58 watched symbols, and COST news carries `published_at` (WP3).
- [ ] Desk prompts carry the bars table and news dates, tests green,
      deployed, health 200 (WP4).
- [ ] Time limits = 600, `settings check` rc 0 (WP5).
- [ ] `earnings_collect.sh` committed, tested, 5th cron line installed
      (WP6).
- [ ] WP7 run done; the report lists per-symbol decisions and reasons,
      timeouts and V1 counts.
- [ ] Docs corrected (WP8). Nothing pushed anywhere. No secret written
      to any file, log or commit.

## 5. Report back to the owner

Write a run report `docs/fix_run_2026-12-22.md` in the style of
`desk_admission_run_2026-12-22.md`. Include a step table, deviations,
anything that stopped a WP, and the WP7 bundle reasons. Include
whether earnings came back `confirmed`, the remaining A-items (still
owner-only), and whether the first-draft V1 failures persist.
