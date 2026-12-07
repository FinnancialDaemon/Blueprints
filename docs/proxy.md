# Proxy interface (S6): the API calls between Server and Workstation

> **v2.1 amendment (2026-12-07, `design.md` v2.1).** The Proxy fronts **seven** REST APIs: the sixth-service list plus the Predictor at `/predictor` (P2); `GET` only, so P5 is unchanged. Spec revision v0.4 is part of the Predictor build (`design.md` 4.13 item 8).


**Authority:** this document specifies the interface of the Proxy (S6) required by `/Users/<user>/FinnancialDaemon/design.md` v2.0, section 4.6 (invariants P1–P11) and section 6 (IF-B1 to IF-B7). It adds detail; it changes nothing in the blueprint. If anything here seems to contradict `design.md`, `design.md` wins and the conflict is reported to the owner.
**Status:** v0.4, 2026-12-07 (blueprint v2.1). Changes from v0.3: seventh service, the Predictor (`/predictor`, port 8708, token `pd_`, four read-only `GET` routes PD1 to PD4, IF-B8); 46 routes: 43 `GET` and 3 `POST`; seven public health routes. Route IDs PD1 to PD4 follow the existing convention (owner may rename). Changes in v0.3 from v0.2: six services (adds the Desk and Registrar-Hub), three `POST`s (adds IF-B4 and IF-B7), the coverage rule P10 (list index, `levels` and `sources` refused), the lockout rule P11, new error codes, the Analysts toolkit replaced as a caller by W13/W7/W5/W10. Covers the **interface only** (which calls cross, with what parameters, who makes them). The product, certificates, network exposure and configuration files are listed in section 9.

## 1. How the calls were identified

1. **Blueprint callers.** The routes `design.md` section 6 lists for a Workstation: IF-B1 (pull), IF-B2 (SSE), IF-B3 (cursor), IF-B4 and IF-B5 (submission), IF-B6 (theses), IF-B7 (ticker request). The Workstation components that make them are W13 Operator Tools, W7 Registrar with W9, W5 Waker and W10 Local Alerts (IF-W6). The Analyst, Counsel and Toolkit (W2–W4) are retired from the Workstation and call no route through the Proxy; the Desk uses the same services over loopback (IF-S21, IF-S30) and never crosses the Proxy.
2. **Observed callers in code (still v1.4 code).** The Analysts toolkit (`contract.py`, `mcp_server.py`, `study.py`, `levels.py`, `radar.py`, `news_intensity.py`), the Registrar (`prices.py`, `predictor/pit.py`) and the Waker (`wakerd.py`) call the routes marked in section 3; their code moves to the Desk and to W13 under Annex A.
3. **Everything else is denied.** The Proxy is an allow-list. A route absent from section 3 does not cross.

## 2. Paths and mapping

The Proxy exposes one TLS endpoint, `https://<server>`, and one path prefix per service. It strips the prefix and forwards to the loopback daemon. Method, path, query string, body and the `Authorization` header pass through unchanged.

| Prefix | Upstream | Service | Token (`<user>.<name>`, prefix) |
| :--- | :--- | :--- | :--- |
| `/datafeeder` | `127.0.0.1:8703` | DataFeeder (S2) | `datafeeder`, `df_` |
| `/newsfeeder` | `127.0.0.1:8701` | NewsFeeder (S3) | `newsfeeder`, `nf_` |
| `/screener` | `127.0.0.1:8705` | Screener (S5) | `screener`, `sc_` |
| `/eventhub` | `127.0.0.1:8704` | EventHub (S4, the Server's public hub) | `eventhub-waker` and `eventhub-alerts`, `eh_` |
| `/desk` | `127.0.0.1:8706` | Desk intake (S12) | `desk`, `ds_` |
| `/registrar` | `127.0.0.1:8707` | Registrar-Hub (S13) | `registrar`, `rg_` |
| `/predictor` | `127.0.0.1:8708` | Predictor (S14) | `predictor`, `pd_` |

Example: `GET https://hub.example/datafeeder/v1/bars/NVDA?timeframe=1d&limit=20` reaches DataFeeder as `GET /v1/bars/NVDA?timeframe=1d&limit=20`.
A Workstation's base URL for a service is therefore `https://<server>/<service>/v1` (Mode R); in Mode L it is `http://127.0.0.1:<port>/v1` and no Proxy is involved.
The Desk's run job has no listener and the Proxy never reaches it. EventHub's port 8714 is the Workstation's private hub and is never fronted.

## 3. The interface: calls that cross

46 routes: 43 `GET` and 3 `POST`. Every route requires the caller's own bearer token for that service, except the seven `health` routes, which are public. `Parameters` are the query parameters the upstream accepts; the Proxy does not inspect them (except where P10 applies), the service validates them. Route IDs are never reused: a route that left the allow-list keeps its ID in section 5.

### 3.1 DataFeeder (`/datafeeder`), scope `read`, 10 routes

| # | Route | Parameters | Called by | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| DF1 | `GET /v1/health` (public) | — | all, `findaemon`-style checks | liveness and quality |
| DF2 | `GET /v1/symbols` | — | W13 | which symbols have data and the date range |
| DF3 | `GET /v1/bars/{symbol}` | `timeframe`, `start`, `end`, `limit` (1–5000), `asof` | W13, **W7** (`prices.py`: `timeframe=1d&start&asof`), **Predictor** (`pit.py`: `timeframe=1d&asof`), W10 | daily bars, point-in-time with `asof` |
| DF4 | `GET /v1/bars` | `symbols` (1–100), `timeframe`, `start`, `end`, `limit`, `asof` | W13, W9 (fit check) | batch bars |
| DF5 | `GET /v1/quotes/{symbol}` | — | W13, W10 | latest quote with `prev_close` |
| DF6 | `GET /v1/adjustments` | `symbol`, `limit` (1–5000) | W7 (`prices.py`), W13 | split re-adjustments: price scale safety |
| DF8 | `GET /v1/lists/{name}` | — | W13, W10 | members of one list. **Only `universe`, `priority`, `benchmarks` cross (P10, section 6 rule 8)** |
| DF10 | `GET /v1/earnings` | `symbol`, `from`, `to` | W13, W9 (gap risk) | one stock's report dates |
| DF11 | `GET /v1/earnings/calendar` | `from`, `to`, `limit` | W13 | market-wide calendar. **Transitional:** the Screener takes this over (design 4.13 item 2); the route stays allowed because the blueprint lists it for Workstations |
| DF12 | `GET /v1/futures` | — | W13 | the configured futures instruments and their contracts (design D11) |

### 3.2 NewsFeeder (`/newsfeeder`), scope `read:untrusted`, 7 routes (Standard profile)

News text is untrusted data (WR10): the token's scope is `read:untrusted`, and `read` alone holds no route here.

| # | Route | Parameters | Called by | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| NF1 | `GET /v1/health` (public) | — | all | liveness |
| NF2 | `GET /v1/news` | `window`, `since`, `until`, `ticker`, `source`, `list`, `market_wide`, `limit` (1–200), `fetched_since`, `fetched_until`, `after_id`, `before` | W13 | latest news, paged |
| NF3 | `GET /v1/tickers/{symbol}/news` | as NF2 except `ticker`, `market_wide` | W13, W10 (latest item id for an alert) | news of one ticker |
| NF4 | `GET /v1/news/search` | `q`, `limit` | W13 | full-text search |
| NF5 | `GET /v1/news/{id}` | — | W13 | one item |
| NF8 | `GET /v1/lists/{name}` | `history` | W13 | members of one list. **Only `universe`, `priority`, `benchmarks` cross (P10)** |
| NF9 | `GET /v1/counts` | `symbols` (1–100), `from`, `to`, `as_of` | W13 | vendor mention counts. **Transitional**, same as DF11 |

### 3.3 Screener (`/screener`), scope `read`, 8 `GET` + 1 `POST` (planned, design 4.6 S5)

| # | Route | Parameters | Scope | Called by | Purpose |
| :--- | :--- | :--- | :--- | :--- | :--- |
| SC1 | `GET /v1/health` (public) | — | none | all | liveness, last complete day, active profile |
| SC2 | `GET /v1/ideas` | `since`, `as_of`, `horizon`, `ticker`, `limit`, `after` | `read` | W13 | shared ideas |
| SC3 | `GET /v1/ideas/{idea_id}` | — | `read` | W13 | one idea with its frozen snapshot |
| SC4 | `GET /v1/ideas/{idea_id}/grades` | — | `read` | W13, Predictor | grades of one idea |
| SC5 | `GET /v1/grades` | `since`, `horizon_days`, `limit`, `after` | `read` | Predictor (baseline training) | grades, paged |
| SC6 | `GET /v1/profiles` | — | `read` | W13 (to explain how ideas are chosen) | screening profile versions |
| SC7 | `GET /v1/runs` | `kind`, `limit` | `read` | W13 | recent runs and their completeness |
| SC8 | `GET /v1/ticker-requests` | `symbols` (comma list; only the symbols asked about) | `read` | W13 | status of a ticker request: `covered`, `pending`, `refused`. There is no list-all (IF-B7) |
| SC9 | `POST /v1/ticker-requests` | JSON body `{"symbol": "XYZ"}`, **at most 256 bytes** | `request` | W13, only as a deliberate user action with consent (WR8) | **IF-B7**, ask for coverage of a ticker outside `universe`. Manual approval, anonymous count |

### 3.4 EventHub (`/eventhub`), the Server's public hub, 5 `GET` + 1 `POST`

| # | Route | Parameters | Scope | Called by | Purpose |
| :--- | :--- | :--- | :--- | :--- | :--- |
| EH1 | `GET /v1/health` (public) | — | none | all | liveness, newest event id |
| EH2 | `GET /v1/events/stream` | `subject`, `kind`, `source`; header `Last-Event-ID` | `read` | **W5 Waker**, **W10 Local Alerts** | live push with catch-up (SSE) |
| EH3 | `GET /v1/events` | `after`, `limit` (1–1000), `subject`, `kind`, `source`, `since`, `until` | `read` | W5, W10 (catch-up and recovery) | list events |
| EH4 | `GET /v1/cursor` | — | `read` | W5, W10 | this consumer's stored position |
| EH5 | `POST /v1/cursor` | JSON body `{"last_id": n}`, **at most 1 KiB** | `ack` | W5, W10 | advance this consumer's position (**IF-B3**) |
| EH6 | `GET /v1/kinds` | — | `read` | W5, W13 | the registered event kinds |

**There is no event for a submission result** (design 4.9): it would reveal the submission, so the Workstation polls DS3. **Private events never use these routes.** The Workstation's own events (user ideas, requests, filings, `submission_result`) go only to the Workstation's Local EventHub (W6, port 8714), which the Proxy does not front and which the clients refuse to confuse with the Server's hub.

### 3.5 Desk (`/desk`), scope `submit`, 2 `GET` + 1 `POST` (planned, design 4.6 S12)

Only the intake daemon is behind this prefix. The run job (Analyst, Counsel, Validator) has no listener (P9 in spirit, IF-S29: the two meet only in the Desk's database).

| # | Route | Parameters | Called by | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| DS1 | `GET /v1/health` (public) | — | all | liveness of the intake daemon |
| DS2 | `POST /v1/submissions` | JSON body `{"symbol": "XYZ"}` only, **at most 256 bytes** | W13 (`finn submit`), only after the disclosure and the exact-command approval (WR8, WR12) | **IF-B4**, submit an idea. `202` with a `submission_id`. **No free-text field exists** (D37); the Server learns the symbol, the token name and the time |
| DS3 | `GET /v1/submissions/{id}` | — | W13 (`finn submissions poll`, W11) | **IF-B5**, state and result **for the submitting token only**; another token's id answers 404. Polled; never an event |

### 3.6 Registrar-Hub (`/registrar`), scope `read`, 7 routes (planned, design 4.6 S13)

Public theses only. The Hub returns no `submitter` row on any route (IF-B6).

| # | Route | Parameters | Called by | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| RG1 | `GET /v1/health` (public) | — | all | liveness, `last_tracked_as_of` |
| RG2 | `GET /v1/theses` | `status`, `horizon`, `ticker`, `origin`, `since`, `after`, `limit` | W13, W7 | page of public theses, each with `status: "analysis_not_advice"` |
| RG3 | `GET /v1/theses/{thesis_id}` | — | W13, W7, W9 (fit check) | one thesis: texts, validator report, evidence references, frozen snapshot, all versions |
| RG4 | `GET /v1/theses/{thesis_id}/events` | — | W13, W7 | its append-only events |
| RG5 | `GET /v1/theses/{thesis_id}/outcome` | — | W7 (compares the user's real result with the shadow outcome), W13 | the shadow outcome so far |
| RG6 | `GET /v1/stats` | `source`, `horizon`, `since` | W13 | aggregates, always with sample size and interval |
| RG7 | `GET /v1/gate` | `horizon` | W13, W9 (the `paper only` label, WR11) | the go-live gate report: `open` or `closed`, criteria, sample size, clusters, interval |

### 3.7 Predictor (`/predictor`), scope `read`, 4 `GET` routes (design 4.6 S14, IF-B8)

Advisory scores only; there is no write route and no train or token route on the network.

| # | Route | Parameters | Called by | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| PD1 | `GET /v1/health` (public) | — | all | liveness |
| PD2 | `GET /v1/scores` | `thesis_id`, `limit`, `after` | Operator Tools | page of advisory scores, each with model version, training window and sample size |
| PD3 | `GET /v1/scores/{thesis_id}` | — | Operator Tools | the score of one thesis |
| PD4 | `GET /v1/models` | — | Operator Tools | model summaries |

## 4. Canonical allow-list

One line per route. A request is forwarded only if its method and its path (after the prefix, with `{...}` matching exactly one path segment) match a line. Anything else is refused. Two lines carry a value rule, written `{list ∈ …}` (P10).

```
GET  /datafeeder/v1/health
GET  /datafeeder/v1/symbols
GET  /datafeeder/v1/bars/{symbol}
GET  /datafeeder/v1/bars
GET  /datafeeder/v1/quotes/{symbol}
GET  /datafeeder/v1/adjustments
GET  /datafeeder/v1/lists/{name ∈ universe, priority, benchmarks}
GET  /datafeeder/v1/earnings
GET  /datafeeder/v1/earnings/calendar
GET  /datafeeder/v1/futures

GET  /newsfeeder/v1/health
GET  /newsfeeder/v1/news
GET  /newsfeeder/v1/tickers/{symbol}/news
GET  /newsfeeder/v1/news/search
GET  /newsfeeder/v1/news/{id}
GET  /newsfeeder/v1/lists/{name ∈ universe, priority, benchmarks}
GET  /newsfeeder/v1/counts

GET  /screener/v1/health
GET  /screener/v1/ideas
GET  /screener/v1/ideas/{idea_id}
GET  /screener/v1/ideas/{idea_id}/grades
GET  /screener/v1/grades
GET  /screener/v1/profiles
GET  /screener/v1/runs
GET  /screener/v1/ticker-requests
POST /screener/v1/ticker-requests            body <= 256 bytes

GET  /eventhub/v1/health
GET  /eventhub/v1/events
GET  /eventhub/v1/events/stream
GET  /eventhub/v1/cursor
POST /eventhub/v1/cursor                     body <= 1 KiB
GET  /eventhub/v1/kinds

GET  /desk/v1/health
POST /desk/v1/submissions                    body <= 256 bytes
GET  /desk/v1/submissions/{id}

GET  /registrar/v1/health
GET  /registrar/v1/theses
GET  /registrar/v1/theses/{thesis_id}
GET  /registrar/v1/theses/{thesis_id}/events
GET  /registrar/v1/theses/{thesis_id}/outcome
GET  /registrar/v1/stats
GET  /registrar/v1/gate

GET  /predictor/v1/health
GET  /predictor/v1/scores
GET  /predictor/v1/scores/{thesis_id}
GET  /predictor/v1/models
```

Note: `GET /datafeeder/v1/bars/{symbol}` and `GET /datafeeder/v1/bars` do not collide: `/bars` has no further segment. A symbol may contain `:` (futures: `ES:FUT:2026-12`, `ES:FUT:front`) or `^`, `.`, `=`; the Proxy must pass percent-encoded (`%3A`) and literal forms through unchanged. Futures need no extra route: they use DF3, DF4 and DF5 with a futures symbol, and DF12 lists the instruments. The upstream's futures errors (409 `front_unresolved`, 404 `not_found`) pass through unchanged. The list name is compared after one round of percent-decoding and must match exactly (case-sensitive); `lists/universe/` or `lists/Universe` are refused.

## 5. Explicitly refused

| Refused | Why |
| :--- | :--- |
| Every `POST`, `PUT`, `PATCH`, `DELETE` except EH5, SC9 and DS2 | A Workstation writes to the Server only through IF-B3, IF-B4 and IF-B7 (design section 6, rule 1; P5). Publishing is only for the Server's own components. |
| `POST /eventhub/v1/events` | Workstations never publish events (WR3). |
| `GET /eventhub/v1/watch` | The Server owner's watch list: not part of the contract. |
| `GET /datafeeder/v1/lookup`, `GET /newsfeeder/v1/lookup` | Logs of the owner's one-off manual lookups. Not data. |
| `GET /datafeeder/v1/lists` (DF7), `GET /newsfeeder/v1/lists` (NF7) | The list index. Only `universe`, `priority` and `benchmarks` may be read (B6, P10). |
| `GET /datafeeder/v1/lists/{name}` and `GET /newsfeeder/v1/lists/{name}` for any other name | Same rule: the owner's other lists are not public. |
| `GET /datafeeder/v1/levels` (DF9) | Shows what the Server collects and at which granularity. Coverage is derived later (`GET /screener/v1/coverage`, B6), not exposed raw. |
| `GET /newsfeeder/v1/sources` (NF6) | Source health shows the Server's collection setup (P10). |
| Any Desk route other than DS1 to DS3, including every run, budget, quota or approval view | The run job is not behind the Proxy; budget and quotas are the owner's (P9). |
| Any Registrar-Hub route other than RG1 to RG7, including ingest, `track`, release or any submitter link | The Hub's write side is the filing outbox, not a network route (IF-S24). |
| `GET /screener/v1/coverage` | Planned (B6, "derived later"). Not yet implemented upstream; added only through a spec revision when it exists. |
| Any path under another prefix, any `/v1/admin/*`, any token route, any documentation or metrics route | There is no network admin or token interface (R12, P5, P9). |
| `HEAD` and `OPTIONS` | `HEAD` is permitted by P5 in principle, but no client uses it; refused until one needs it. |

## 6. Rules the Proxy applies to every allowed call

1. **Authorization passes through untouched.** The Proxy neither validates nor stores a token; each service does (P7). A missing or wrong token is answered by the service with its own 401/403.
2. **Headers forwarded:** `Authorization`, `Accept`, `Content-Type` (SC9, DS2, EH5 only), `Last-Event-ID` (EH2 only). No cookies, no `Origin`-based behaviour. Hop-by-hop headers are dropped.
3. **No caching, no response rewriting, no compression changes of SSE.** The services already send `Cache-Control: no-store`.
4. **SSE (EH2):** each event is flushed as it arrives, with no buffering; the connection is held open with no idle timeout below 60 seconds (P6); the service sends a heartbeat comment every 15 seconds. EventHub allows at most 32 open streams, so a Workstation holds one stream per consumer. The Proxy also caps open streams per **source address** (see O3).
5. **Request size:** only EH5 (1 KiB), SC9 and DS2 (256 bytes each) have a body. A body on any other route, or a body over its cap, is refused before it reaches the upstream.
6. **No access log** of paths or query strings (P8): the paths contain tickers. Only errors the Proxy itself produces are logged, without the path (the route ID may be logged).
7. **Proxy-originated errors** use the services' error shape `{"code": ..., "reason": ...}`:

| Situation | Status | `code` |
| :--- | :--- | :--- |
| method or path not on the allow-list, or a list name outside P10 | 403 | `route_not_allowed` |
| unknown prefix | 404 | `not_found` |
| upstream daemon down or not answering | 502 or 504 | `upstream_unavailable` |
| request body where none is allowed, or over the route's cap | 413 | `body_not_allowed` |
| malformed request, `Transfer-Encoding`, duplicate `Content-Length`, `Expect`, oversize line or query | 400 | `bad_request` |
| source address over a per-address limit, including the P11 upstream-401 rule | 429 | `rate_limited` (with `Retry-After`) |
| too many open streams | 429 | `too_many_streams` (the code EventHub itself uses) |
| internal Proxy fault | 500 | `internal_error` |

All other responses, including every 4xx and 5xx a service produces, are passed through unchanged.
8. **Coverage rule (P10).** For `lists/{name}` the Proxy compares `name` with the three public list names; any other name is `route_not_allowed`. **On NF2 and NF3 the `list` query parameter, when present, must name a public list** (every occurrence is checked, names and values after percent-decoding, exact and case-sensitive); this is the only place the Proxy reads a query string. The Proxy looks at no other part of a request or response. **The Proxy refuses to start with `coverage.mode` unset**, and the only value defined in this version is `curated`.
9. **Lockout rule (P11).** The Proxy counts, per source address, upstream responses of 401 (any service). After **5 in 60 seconds** it stops forwarding that address for a block window and answers `rate_limited` for the rest of the window. The counter and the block live in the Proxy's memory only (no token, path or body is kept) and one address never affects another. The reason: EventHub's failed-token lockout is per address, so without this rule one bad caller behind a shared address could lock every Workstation out of the hub. The window and the threshold are required configuration (O2).

## 7. What the Workstation side must do to use this interface

Today every Workstation client refuses anything that is not `http://` on loopback. This is correct for the private hub (W6) and must stay so. For the **Server** services only, the clients must be able to reach `https://<server>/<service>/v1`. The work, by component (design 5.6, plus this):

| Client | Change |
| :--- | :--- |
| W13 Operator Tools (read-only MCP and allow-listed `finn`) | Built with https and a path prefix from the start. Reads: DF, NF, SC, RG. Writes: only `finn submit` (DS2) and `finn ticker request` (SC9), each after the disclosure and the exact-command approval (WR8, WR12); no other write exists. |
| W7 Registrar with W9, and the Predictor | `prices.py`, `predictor/pit.py` (`DATAFEEDER_URL`) accept an `https` base URL with a path prefix; RG routes for theses and shadow outcomes. |
| W5 Waker and W10 Local Alerts | EH2 to EH6 with the user's own `eventhub-waker` and `eventhub-alerts` tokens; their writes are EH5 only. |
| W11 | `finn submissions poll` calls DS3 and publishes `submission_result` to W6 only. |
| The retired Analysts toolkit code | Its `https` allowance is **no longer needed on the Workstation**; its Server-side successor (the Desk's tools) uses loopback. Its guard `config.assert_private_hub` (every write refused to any Server address) moves into the shared client library as the structural guard of WR3. |
| All | Verify the server certificate against the system store or the owner's private CA. No redirect following. No proxy variables. A token is sent only to the configured Server host (in a container, one declared gateway host, D14). |

## 8. Mapping to the blueprint

| Blueprint | This document |
| :--- | :--- |
| IF-B1 pull (REST) | sections 3.1, 3.2, 3.3 (SC1 to SC8), 3.4 (EH1, EH3, EH4, EH6), DS1, RG1 |
| IF-B2 push (SSE) | EH2 |
| IF-B3 cursor | EH4, EH5 |
| IF-B4 submit | DS2 |
| IF-B5 submission status | DS3 |
| IF-B6 theses | RG2 to RG7 |
| IF-B7 ticker request | SC8, SC9 |
| P1 only listener, P3 TLS, P4 private network | sections 2 and 9 |
| P2 six services, one prefix each | section 2 |
| P5 reads plus three `POST`s | section 4: 43 `GET` and 3 `POST` |
| P6 SSE | section 6 rule 4 |
| P7 service tokens | section 6 rule 1 |
| P8 no path logs | section 6 rule 6 |
| P9 nothing else fronted | section 5 |
| P10 coverage rule | sections 3.1, 3.2, 5 and 6 rule 8 |
| P11 lockout rule | section 6 rule 9 |
| IF-S12 | this whole document |

## 9. Still to specify (the next step)

Product and configuration (`finnproxy` on `h11`, D13); certificate source; which private network and who is allowed on it; per-address limits at the Proxy (the services already limit per token); health and restart behaviour of the Proxy itself; how `findaemon` starts and checks it; the following tests, which prove the allow-list:
- every refused route in section 5 returns 403 and never reaches an upstream;
- every allowed route reaches the right daemon;
- `lists/universe`, `lists/priority`, `lists/benchmarks` cross and any other name, `lists`, `levels` and `sources` are refused;
- the three `POST`s accept their caps and refuse the next byte; no other `POST` crosses;
- a token of one user cannot read another token's submission (the Desk answers 404; verified end to end);
- the 6th 401 in a minute from one address is refused with `rate_limited` and a second address is unaffected;
- the Proxy refuses to start with `coverage.mode` unset;
- SSE survives 60 seconds idle;
- no path or query string appears in any Proxy log.

## 10. Open items for the owner

- **O1: health routes of the Desk and Registrar-Hub.** DS1 and RG1 are public by analogy with the other services. The blueprint names only IF-B4 to IF-B6. Confirm they stay public or drop them (a Workstation then checks them only by a first real call).
- **O2: P11 duration.** Blueprint P11 says "stops forwarding" without a duration. `docs/server/proxy.md` section 8 stops forwarding for the rest of the one-minute window, with the threshold (`per_ip_auth_failures_per_minute`, blueprint value 5) as required configuration. Behind a shared address (a household or an office) the block hits everyone there; accepted by P11.
- **O3: stream cap "per user" (P6).** The Proxy validates no token (P7), so it has no user identity. This version caps per source address; a true per-user cap would need the Proxy to read the token's name, which P7 says it does not do. Confirm.
- **O4: `GET /screener/v1/coverage`.** B6 plans it ("derived later"). Not allowed until the Screener has it and a spec revision lists it.
- **Resolved since v0.2:** O1 (symbols outside `universe`) is answered by IF-B7 (SC8, SC9) and the `not_covered` result (DS3); O2 (`levels` and `lists` exposure) is answered by B6 and P10 (section 5).
