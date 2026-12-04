# W6 Local EventHub (port 8714) and the Waker's second stream (IF-W2, IF-W18, IF-W19)

**Authority:** design.md v2.0 5.3 W5 and W6, 5.4 IF-W2, IF-W8, IF-W18, IF-W19, 5.5 WR3, section 6 (IF-B2, IF-B3), D10, 4.9 (event catalogue), 4.4 R3 and R10; RULES C2. Adds detail, changes nothing. Status: design v0.1, 2026-12-02. Cites `file:line` are to the repos under `/Users/<user>/FinnancialDaemon/`, read-only, checked 2026-12-02.

## v2.0 amendment (Annex A, 2026-12-04)

Where this document and `design.md` v2.0 differ, the blueprint wins. Status: v0.2.

1. **Publishers to W6 change.** W4 is retired. `idea submit` and `idea request` no longer exist; **`finn submit` and `finn ticker request` (W13) publish the user's private records to W6** (a `submission` is recorded in W7 and announced locally), and `finn submissions poll` (W11) publishes **`submission_result`**. The kinds the blueprint requires at least: **`submission_result` and `job_failed`**; the owner of the Workstation also registers `decision_recorded`, `fill_reported` and `lifecycle_recorded` if W10 refresh uses them (section 5). The `message` topics `idea`, `ideas_request` and `analysis_request` and the `manual` publisher go with the Toolkit.
2. **The Waker wakes the Operator only.** The Server rules change from "`idea_published` wakes an Analyst" to: **`thesis_published`, `thesis_updated`, `ticker_status`, `eod_closed`** from the Server (source `registrar`, `screener`); **`submission_result`, `job_failed`** from W6. The `shared_idea` template is dropped; the Operator templates carry only typed fields (ids, symbols, numbers), never `untrusted_text` (WR10). `eod_closed` is useful for W11 (run the personal labelling after the Server's shadow tracking).
3. **There is no event for a submission result on the Server hub** (design 4.9): it would reveal the submission. The Workstation polls (IF-B5) and announces the result **only on W6**.
4. **Tokens:** two EventHub tokens per user for the Server (`<user>.eventhub-waker`, `<user>.eventhub-alerts`), each its own cursor (D18). The Waker's cursor for the Server hub and for W6 stay independent.
5. **The guard redesign** (WR3) stands and is stricter: a Workstation's only writes to the Server are IF-B3, IF-B4 and IF-B7; the client refuses any other write to a Server address and refuses to send private events to the Server hub's address, structurally (a function of role and route, not address alone).
6. **The agents' view (section 8)** shrinks: the only agent is the Operator, reading W6 and the Server hub through W13's read tools (a second service name `serverhub` for the Server's hub), with no write tool.
7. **Person-request spoof across hubs** (`person_template`, `kind == message`, `source == manual`) disappears with the `idea-`/`ask-` ref convention; the multi-hub dedupe (`seen[hub]`, hub-qualified events, section 6) is still required.

## 1. What W6 is, and what exists

W6 is a second instance of the same EventHub software (`EventHub/`, standard library only), instance name `local`, listening on `127.0.0.1:8714` **inside** `finn-workstation`. Nothing new is written for the hub itself; what is new is its configuration, its tokens, its kinds, its publishers and the Waker's two-hub consumer.

Verified today:
- EventHub's CLI takes `--instance NAME` and `--port N`; default port 8704, 8804 for an instance named `live` (`EventHub/src/eventhub/cli.py:232-234`; `EventHub/src/eventhub/config.py:9`). An instance `local` therefore needs an explicit `--port 8714` or `EVENTHUB_PORT=8714`; **it has no automatic port**. Decision: finn-init always passes `--port 8714`.
- The daemon binds only `127.0.0.1` (`EventHub/src/eventhub/daemon.py:3, 20`). Inside the container that is exactly "never published outside the container". Nothing to change.
- Analysts already treats `eventhub` as the private hub: `SERVICE_PORTS["eventhub"] = 8714` (`Analysts/src/analysts/config.py:26`), the Server hub ports 8704/8804 cannot be configured (`config.py:27, 73-76`), and every write path calls `assert_private_hub` first (`Analysts/src/analysts/idea.py:157-158`, `Analysts/src/analysts/wakerd.py:70-71`). The branch `private-hub-only` is merged into Analysts `main` (`git log`: `d259880 Merge private-hub-only`), so CONTINUE_HERE's "not merged" is out of date (README gap G-16).
- InfraSetup and `findaemon` do not know the `local` instance (`InfraSetup/bin/findaemon:44, 50` hard-codes `EVENTS_PORT 8704`, add 100 for `live`). Inside the container there is no `findaemon` anyway: `finn-init` runs `eventhub --instance local --port 8714 run` in the foreground.

## 2. Data layout and process

- Home: `EVENTHUB_HOME=/home/finn/.eventhub` (volume `events-local`), data in `instances/local/events.db` and `eventhub-auth.db` (`EventHub/src/eventhub/config.py:6`).
- Retention is manual: `eventhub --instance local prune --older-than D` refuses to delete above the slowest cursor (EventHub docs line 265). The blueprint says "`eventhub prune` is built as documented" is **not verified** (4.13 last item); the CLI parser lists no `prune` subcommand (`EventHub/src/eventhub/cli.py:236-293` has run, start, stop, status, kinds, watch, send, mcp, tokens only). Treat prune as **not built** until a test proves it; W11 must not schedule it yet (gap G-15).
- Backup: SQLite online backup (see `containers.md` section 12). The hub's ids restart if `events-local` is wiped; the Waker already handles that (section 6.4).

## 3. Tokens and scopes (created only at the local CLI, inside the container)

Tokens are created with `eventhub --instance local tokens create NAME --scopes ... [--source S] --file PATH` (`cli.py:278-285`): `publish` stands alone and is bound to **one source name**; `read` and `ack` combine. Cursor identity is the token name (design 4.7; EventHub docs line 65 `cursors(consumer ...)`).

| Token name | Scopes | Source | Held by | File in the container |
| :--- | :--- | :--- | :--- | :--- |
| `eventhub-manual` | publish | `manual` | W4 (`analysts idea submit` / `idea request`, person's ideas) | `/run/finn-secrets/eventhub-manual.token` (default path today: `<home>/secrets/eventhub-manual.token`, `idea.py:374`; the creation command is `PUBLISH_TOKEN_COMMAND`, `idea.py:59`) |
| `registrar` | publish | `registrar` | W7 (filing, tracking, jobs) | `.../eventhub-registrar.token` (Registrar side not built, section 5) |
| `scheduler` | publish | `scheduler` | W11 (`job_failed`, run messages) | new |
| `waker` | read, ack | none | W5 (the private stream) | `waker.token`, passed with `waker run --token-file` (`Analysts/CLAUDE.md` Environment paragraph) |
| `analyst-read` (optional) | read | none | MCP `eventhub_*` read tools of the agents | `Analysts/src/analysts/mcp_server.py:76-79` read the hub through the `eventhub` service token `<home>/secrets/eventhub.token` |

Rules: publish tokens are never given to an agent or to the Waker; the MCP server holds only `read` (it has no publish tool: `mcp_server.py:100-101` comment). An agent cannot create a token (R6, no network route; the CLI group `settings`/`waker` is never allow-listed). Lifetime at most 90 days, default 30 (`cli.py:284`); rotation with grace `tokens rotate --grace` (`cli.py:288-290`); W11 raises a `job_failed` message when a private token has less than N days left (the Server's `findaemon-tokencheck.timer` does not run here: new job, `components-status.md` W11).

## 4. Kinds (registered once, at the local CLI; the Registrar never creates one)

Seeds already registered by the software (`EventHub/src/eventhub/store.py` `SEED_KINDS`): `message` (keys `topic,text,origin`; sources `cron,manual`), plus the feeders' kinds which are useless on the private hub and should be **disabled** on `local` (`eventhub kinds disable news_item filing bar split source_stale`) so a stray publish cannot store them. The seed kinds are labelled "example, not a recommendation" in the code and the user may disable them.

To register on `local` (all unfiltered, subject-less where marked; these are the user's politics, so the commands are printed by `setup`, never run for the user, per RULES G3):

| Kind | Source | Subject | Keys | Ref | Status of the publisher |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `message` (topics `idea`, `ideas_request`, `analysis_request`) | `manual` | optional ticker | `topic,text,origin` | `idea-<UTC>-<6hex>` or `ask-<UTC>-<6hex>` (`waker.py:40-43`) | built (W4) |
| `thesis_filed`, `verdict_recorded`, `lifecycle_recorded`, `filing_ingested`, `filing_refused`, `decision_recorded`, `sim_order_opened`, `barrier_hit`, `order_reported`, `fill_reported`, `order_status_reported`, `order_exit_reported`, `row_voided`, `outcome_labelled`, `job_failed` | `registrar` | per `Registrar/docs/registrar.md` section 9 table (lines 322-340) | per that table | per that table | **documented, not built**: no Registrar source file opens a hub connection (`grep -rn eventhub Registrar/src` finds only the evidence-source name list at `Registrar/src/registrar/bundle.py:45`) |
| `scheduler_run`, `job_failed` (shared kind, second source) | `scheduler` | none | `job,status,reason` | `<job>:<UTC date>` | new (W11) |

The blueprint names only `thesis_filed`, `filing_ingested`, `job_failed` and "the Scheduler's messages" (5.3 W6); the Registrar's own doc lists fifteen kinds. Which subset W6 registers is the owner's choice (politics): minimal recommended set is `message`, `thesis_filed`, `filing_ingested`, `filing_refused`, `job_failed`, `scheduler_run`; the rest only when a consumer exists (gap G-9). Payload rules are the hub's own: at most 16 keys, string values at most 512 characters, no floats (design 4.5 EventHub paragraph), free text only in `message.text` with `origin: user` (`store.py` `MESSAGE_KIND`, `TEXT_KEY`).

Spoofing note, verified: `waker.person_template` treats an event as sent in person when `kind == message`, `source == manual`, `origin == user` and the ref matches `idea-...`/`ask-...` (`Analysts/src/analysts/waker.py:64-77`). Such events skip wake counts and batching. The hub sets `source` from the publish token, so on the private hub only the `eventhub-manual` token can produce it. If the Server hub stream is added to the same Waker **without** a hub tag, a Server `message` event with source `manual` (the Server owner's own `manual` token, a legal publisher of that kind) would be treated as the user's own request. Section 6.5 closes this.

## 5. Who publishes what (IF-W19) and the redirection still owed

IF-W19: W4, W7, W11 publish to W6 with their own publish tokens (5.4). Today:
- W4: `analysts idea submit|request` publish `message` events through `idea._call` to the URL from `instance.service_url("eventhub")`, which is 8714 (`idea.py:150-158`; `config.py:63-76`). Done in `main`; the redirection required by 5.6 item 2 is **built in Analysts**. Remaining: inside the container the URL is the container's own loopback, which is correct.
- W7: not built. Needs a 60-line stdlib publisher that mirrors `idea._call`: private hub only, same `assert` function, no redirects, no proxy, outbox-first (a failed publish must not fail the filing; EventHub's own sink uses a local outbox with a cap, design IF-S4). Because Registrar is a separate repo and must not import Analysts (RULES D1), the guard must be copied, with its test (tests-first list in `components-status.md`, W7).
- W11: not built (publishes `job_failed`).

## 6. The Waker's second stream from the Server hub (IF-W2)

### 6.1 What the Waker is today (verified)

One hub, one stream, one cursor:
- `wakerd.Hub` accepts only `http://<loopback>:port` (`wakerd.py:57-61`), opens `/v1/events/stream` with `Last-Event-ID` (`wakerd.py:97-114`), acks with `POST /v1/cursor` (`wakerd.py:91-95`) and refuses a non-GET to ports 8704/8804 through `assert_private_hub` (`wakerd.py:69-71`).
- `Waker` keeps one `acked`, one `_conn`, one queue, one backoff (`wakerd.py:117-132`); `_start_position` reads the hub cursor (`wakerd.py:211-229`); `_maybe_ack` acks the engine watermark (`wakerd.py:231-246`); a 422 on connect resets position and replays from 0 (`wakerd.py:188-194`); 401/403/429 back off at least 60 s up to 900 s (`wakerd.py:135-141`).
- `Engine` keeps **one** integer `seen`, dedupes by `eid <= self.seen` (`waker.py:394-398`), computes one `watermark()` as min pending id minus one (`waker.py:559-561`), stores integer `event_ids` in `wake_audit` (`waker_store.py:16-18`), and decides "already done" by integer event id plus a time check (`waker.py:92-100, 432-436`). Trigger references use the event id or the idea ref (`waker.py:81-97`).
- Rules match on `kind`, `source`, `subject`, `topic` (`waker_store.py:27`, `waker.py:48-58`). Templates are `event_digest`, `user_idea`, `analysis_request`, `idea_search` (`waker_store.py:25-26`); there is no template for a Server idea.

### 6.2 Why two streams cannot just reuse this

Event ids are per hub integers, so the same id 12 exists on both hubs. Three things break if a second hub feeds the same `Engine`: `seen` (id 12 from the Server would be dropped if local already reached 12, or the reverse), the watermark (min pending id mixes two sequences, so a private ack could be sent with a Server number and the hub's cursor logic only moves forward, `EventHub/docs/eventhub.md` line 302), and the audit's `event_ids`/`_done` (a Server event 12 would look "already woken" because local event 12 was).

### 6.3 Design: one link per hub, hub-qualified events

1. **`HubLink`** (new class in `wakerd.py`, a generalization of today's `Waker` I/O half): fields `name` (`local` or `server`), `hub` (a `Hub` client), `position` (`seen`), `acked`, `conn`, `gen`, `backoff`, `blocked_until`, `started`. The loop services both links; the reader threads push `(link, gen, kind, event)` into one queue; backoff and lockout handling are **per link** (a Server outage must never delay private wakes, and 429 from the Server must not block the local hub).
2. **Hub-qualified event:** the reader tags each event dict with `hub: "local"|"server"` before `Engine.offer`. The Engine keeps `seen[hub]`, `watermark(hub)` = min pending id of that hub minus one (or `seen[hub]`), and `ignored[hub]`. `Group.events` keeps tagged events.
3. **Audit schema (append-only table, so additive):** add column `hubs TEXT` to `wake_audit` via the existing additive mechanism (`WAKER_COLUMNS`, `waker_store.py:31`) holding a JSON list parallel to `event_ids` (`["local","server"]` or null meaning all local, which keeps old rows valid). `_done` and `about_event` compare `(hub, id)`.
4. **Triggers:** a thesis written from a Server idea carries `{kind: idea, ref: <idea_id>}` (the Screener's `idea_id`, also the event `ref`, design 4.9); `trigger_forms` already supports refs (`waker.py:81-89`). The bare numeric id form (`event:7`) is accepted **only for local events**; Server events are named by ref, which is stable across hub wipes.
5. **Rules and templates:** the user adds rules at the CLI (`analysts waker rules add`); a Server rule is `{"kind":"idea_published","source":"screener"}`. New template `shared_idea` (prompt carries only whitelisted ids: idea_id, ticker, horizon, strategy, asset_class, profile and the Screener API path; never snapshot values) that tells the Analyst to fetch the idea and judge it against the user's portfolios through MCP tools. New MCP tools `screener_get_idea`, `screener_get_idea_grades`, ... are needed (gap in `components-status.md`, W4).
6. **Hub tag in rule matching:** `match_rule` gains an optional field `hub` (default: matches both is unsafe; default: `local` for old rules so nothing changes). Setting up a Server rule requires `"hub":"server"` explicitly, and `person_template` additionally requires `hub == "local"` (closes the spoof in section 4).
7. **Which Server kinds wake an Analyst:** only `idea_published` (and optionally `ticker_status` if the ticker-request plan is adopted). `eod_closed` is useful for W11 (run `track`/`label` after the day is complete) and for scan timing, not for a model session. `price_drop` and `idea_graded` belong to W10 and W8; the Waker acks over them as "ignored" (the existing `no_rule` audit, `waker.py:563-568`).

### 6.4 Cursor handling

- **Identity:** each link uses its **own token**, so its own cursor: `waker` on the private hub (token name `waker`), and a Server token whose name is distinct from Local Alerts'. The blueprint gives a user one `eh_` token on the Server (design 4.7 "one token per user per service") but two Workstation consumers (Waker, Local Alerts) read the Server stream; with one shared token they share one cursor, and the forward-only ack from the faster one would make the slower consumer's later `GET /v1/cursor` start past events it never handled. The onboarding script must create two Server hub tokens per user, `<user>-waker` and `<user>-alerts` (README gap G-3, a revision request to 4.7 and 4.13 item 9).
- **Start position:** at start, read `GET /v1/cursor` on each hub and open the stream with `Last-Event-ID = last_id` (today's behaviour, `wakerd.py:211-229`). First start on the Server hub with `last_id = 0` replays the entire Server history; the `--skip-backlog` option exists to jump to `max_id` and ack it (`wakerd.py:218-225`). For the Server link make skip-backlog **the default for a link with no stored cursor** (a new Workstation should not pay for waking on a year of old ideas; the user can override). That is politics, so it is a setting (`waker.server_backlog = skip|replay`, no code default; unset = the link does not start, WR4).
- **Ack:** only up to that link's own watermark, only to its own hub: private ack goes to `http://127.0.0.1:8714/v1/cursor`; Server ack goes to the Server hub's cursor route (`POST /eventhub/v1/cursor` through the Proxy, proxy.md EH5) with a body of at most 1 KiB (`{"last_id": n}`). This is the Workstation's **only** write to the Server (IF-B3).
- **Guard redesign (blocking issue):** `assert_private_hub` is "a function of the address only" and refuses any non-GET to ports 8704/8804 (`config.py:86-94`, `wakerd.py:71`), so (a) today the Waker **cannot** ack the Server hub even in Mode L (the POST to 8704 is refused), and (b) in Mode R the Server hub is `https://<server>/eventhub` on the Proxy's port, which is not in `SERVER_HUB_PORTS`, so a port guard would **allow** a private-event POST to it. The guard must change from "port list" to "link role + route allow-list": a `Hub` built with `role="private"` may do any route the private hub has; a `Hub` built with `role="server"` may only do `GET` anything and `POST /v1/cursor`, and never `POST /v1/events` (checked by path and method, before a socket opens, independent of address). The configured private URL must additionally never equal the Server URL (compare normalized host, port and path prefix at config load). The test suite's rule "fail on any mention of 8704/8804 outside config.py" (`Analysts/CLAUDE.md` Rules, private events paragraph) is kept and extended with a test per role (`clients-for-mode-r.md` section 4).
- **Hub wiped (422 on connect):** private hub: current behaviour (reset to 0, audit, replay, `wakerd.py:188-194`). Server hub: **do not replay from 0 silently**; audit `cursor_reset:server_behind`, and apply the `server_backlog` setting. Server events are named by ref, so a repeated `idea_published` for an idea already acted on is caught by the ref lookup in `wake_audit`/the thesis store, not by id.
- **Dedupe:** (1) by `(hub, id)` against `seen[hub]` for redelivery after reconnect (at-least-once, design R3); (2) across restarts by the audit's `_done` on `(hub, id)` plus `about_event` time check (`waker.py:92-100`); (3) for Server events additionally by `(source, kind, ref, subject)`, the hub's own uniqueness key (`store.py` events UNIQUE), because a Server wipe can reassign ids: store the ref in the audit for Server events (`refs` JSON column, parallel to `event_ids`).
- **Stream filters:** EventHub filters take one value each (`EventHub/docs/eventhub.md` line 299), so one stream cannot select `idea_published` and `eod_closed` together. Use **one unfiltered stream per hub** and filter locally (design 4.9 says kinds are unfiltered and Workstations filter locally). The Server stream also carries feeder kinds (`bar`, `news_item`) for the whole universe; the volume is unmeasured. Measure before relying on it; fallback: two filtered streams on the Server (uses two of at most 32 stream slots, `eventhub.md` line 300) with the ack watermark computed over the union (both filtered streams advance the same global cursor only up to the minimum of their last ids; implement as `min(last_seen_a, last_seen_b)`, never the max).
- **Backoff and lockout:** per link as today; a Server 401/403/429 uses the 60-900 s ladder (`wakerd.py:135-141`) and the failed attempts count toward the Server's lockout, so the Waker must not retry fast. A Server outage is audited (`stream` decisions) but never stops the local link.
- **Heartbeat and Proxy:** read timeout 45 s (3 x 15 s heartbeat, `wakerd.py:28, 118`) over HTTPS through the Proxy needs no idle timeout below 60 s there (P6).

### 6.5 Transport changes the second link needs

The `Hub` class must grow: scheme `https` for `role="server"` only, host and port taken from the configured Server URL (not restricted to loopback), a **path prefix** (`/eventhub`) prepended to every route, `http.client.HTTPSConnection` with a verifying `ssl` context (system store plus the optional private CA file), no proxy variables, no redirects (http.client already does not follow redirects, `wakerd.py:63-64`), and a token sent only to the configured Server host. The private role keeps `http` and loopback exactly as it is (`wakerd.py:59-60`). Details: `clients-for-mode-r.md`.

## 7. What W10 (Local Alerts) does about the same stream

W10 is a separate consumer of the same Server hub (IF-W8) with its **own token and cursor** (6.4) and the same transport class. It does not use W6 at all except to publish its own `alert_sent` messages if the owner wants an audit (optional, not in the blueprint). Because W10's only job is `price_drop`, it starts its stream with a filter `kind=price_drop` (one value) and acks its own watermark. See `components-status.md`, W10.

## 8. How Analysts uses W6 (the agents' view)

- Agents never write to the hub. The MCP server has only GET tools for the hub (`eventhub_list_events`, `eventhub_get_kinds`, `eventhub_get_watch`, `eventhub_get_health`: `mcp_server.py:76-79`); `/v1/events/stream` and `/v1/cursor` have a written reason and no tool (`mcp_server.py:97-98`). Messages written by the person arrive as `{"user_authored": true, "text": ...}` (`mcp_server.py:104-115` `mark_untrusted`).
- The person's ideas reach the Analyst only through W4 CLI commands run by the person or the Operator (`idea submit` is `ask`-gated for the Operator, `Operator/.claude/settings.json`, and is refused for `--file`/`--token-file` under the operator profile, `Analysts/src/analysts/cli.py:68-77`).
- The Analyst reads the Server hub's events through new MCP tools on a **second** service name (`serverhub`), because the existing `eventhub` service means the private hub; today there is none (gap: `components-status.md` W4).

## 9. What remains to build (in dependency order)

1. Container start of W6: `finn-init` entry with `--instance local --port 8714`; token creation commands printed by `analysts` setup for the container; kinds registration commands printed (user runs them). Test: `curl 127.0.0.1:8714/v1/health` inside, not reachable outside (containers T-N5).
2. Registrar publisher (W7 to W6) with its own private-only guard, outbox-first.
3. W11 publisher (`job_failed`, `scheduler_run`).
4. Guard redesign (role + route) in Analysts and the same in any new client, with tests first (6.4).
5. `HubLink` and the multi-hub Engine, `hubs`/`refs` audit columns, `hub` rule field, `person_template` hub check, `shared_idea` template, `waker.server_backlog` setting.
6. MCP: a `serverhub` service for read-only Server hub tools, and `screener` tools.
7. Onboarding: two Server hub tokens per user (README G-3).
8. `eventhub prune` (if absent) before W11 schedules retention.

## 10. Tests to write first

| ID | Test |
| :--- | :--- |
| L1 | `Hub(role="server")` refuses `POST /v1/events` for any address, including `https://x/eventhub` on port 443 and `http://127.0.0.1:8704` (both orders: guard first, no socket) |
| L2 | `Hub(role="server")` allows `POST /v1/cursor` only with a body at most 1 KiB and only `last_id` |
| L3 | config refuses a private hub URL equal (host, port, prefix) to the Server hub URL |
| L4 | two links, interleaved events with the same ids on both hubs: both are offered, neither dropped; watermark per hub is independent; an ack to hub A never carries hub B's number |
| L5 | a Server `message` event with source `manual` and origin `user` is not a person request (`person_template`) |
| L6 | restart with ack lagging: local events are not paid twice (existing `_done`), Server events deduped by ref after a simulated Server wipe that reassigns ids |
| L7 | Server outage with a healthy local link: local wakes proceed, backoff only on the Server link, audit shows it |
| L8 | Server 429 uses the 60 s ladder and does not touch the local backoff |
| L9 | `server_backlog` unset: the Server link does not start and says why; `skip`: acks `max_id`; `replay`: replays |
| L10 | 422 on the Server link does not replay from 0 unless `replay` is set |
| L11 | stream over TLS through a loopback test server with a private CA: heartbeat, event, reconnect with `Last-Event-ID` (reuses the pattern of `Analysts/tests/test_wakerd.py`) |

## 11. Not verified

Anything about the Server hub (not built here: the Proxy, the Screener's events, the Server-side kinds); real SSE through the Proxy; the volume of the unfiltered Server stream; EventHub `prune`; that EventHub accepts a second instance beside the Server's on the same host (it does: instance-based, `config.py:71-75`, but nothing here has run it).
