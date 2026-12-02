# Proxy interface (S6): the API calls between Server and Workstation

**Authority:** this document specifies the interface of the Proxy (S6) required by `/Users/<user>/FinnancialDaemon/design.md` section 4.6 (invariants P1–P10) and section 6 (IF-B1, IF-B2, IF-B3). It adds detail; it changes nothing in the blueprint. If anything here seems to contradict `design.md`, `design.md` wins and the conflict is reported to the owner.
**Status:** v0.2, 2026-12-01 (futures added, route IDs prefixed). Covers the **interface only** (which calls cross, with what parameters, who makes them). The product, certificates, network exposure and configuration files are the next step and are listed in section 9.

## 1. How the calls were identified

1. **Observed callers.** The routes the Workstation components actually call today, read from their code: the Analysts toolkit (`contract.py`, `mcp_server.py`, `study.py`, `levels.py`, `radar.py`, `news_intensity.py`), the Registrar (`prices.py`, `predictor/pit.py`) and the Waker (`wakerd.py`).
2. **Blueprint callers.** The routes the blueprint requires that no code calls yet: the Screener's API (S5) and the Local Alerts consumer (W10).
3. **Everything else is denied.** The Proxy is an allow-list. A route absent from section 3 does not cross.

## 2. Paths and mapping

The Proxy exposes one TLS endpoint, `https://<server>`, and one path prefix per service. It strips the prefix and forwards to the loopback daemon. Method, path, query string, body and the `Authorization` header pass through unchanged.

| Prefix | Upstream | Service |
| :--- | :--- | :--- |
| `/datafeeder` | `127.0.0.1:8703` | DataFeeder (S2) |
| `/newsfeeder` | `127.0.0.1:8701` | NewsFeeder (S3) |
| `/screener` | `127.0.0.1:8705` | Screener (S5) |
| `/eventhub` | `127.0.0.1:8704` | EventHub (S4, the Server's public hub) |

Example: `GET https://hub.example/datafeeder/v1/bars/NVDA?timeframe=1d&limit=20` reaches DataFeeder as `GET /v1/bars/NVDA?timeframe=1d&limit=20`.
A Workstation's base URL for a service is therefore `https://<server>/<service>/v1` (Mode R); in Mode L it is `http://127.0.0.1:<port>/v1` and no Proxy is involved.

## 3. The interface: calls that cross

34 routes: 33 `GET` and 1 `POST`. Every route requires the caller's own bearer token for that service (`df_`, `nf_`, `eh_`, and the Screener's), except the four `health` routes, which are public. `Parameters` are the query parameters the upstream accepts; the Proxy does not inspect them, the service validates them.

### 3.1 DataFeeder (`/datafeeder`), scope `read`, 12 routes

| # | Route | Parameters | Called by | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| DF1 | `GET /v1/health` (public) | — | all, `findaemon`-style checks | liveness and quality |
| DF2 | `GET /v1/symbols` | — | Analysts MCP | which symbols have data and the date range |
| DF3 | `GET /v1/bars/{symbol}` | `timeframe`, `start`, `end`, `limit` (1–5000), `asof` | Analysts (`study`, `levels`, `radar`, MCP), **Registrar** (`prices.py`: `timeframe=1d&start&asof`), **Predictor** (`pit.py`: `timeframe=1d&asof`) | daily bars, point-in-time with `asof` |
| DF4 | `GET /v1/bars` | `symbols` (1–100), `timeframe`, `start`, `end`, `limit`, `asof` | Analysts MCP | batch bars |
| DF5 | `GET /v1/quotes/{symbol}` | — | Analysts MCP | latest quote with `prev_close` |
| DF6 | `GET /v1/adjustments` | `symbol`, `limit` (1–5000) | Analysts (`study`, `levels`), **Registrar** (`prices.py`) | split re-adjustments: price scale safety |
| DF7 | `GET /v1/lists` | — | Analysts MCP | named ticker lists (the `universe`, `priority`, `benchmarks` lists included) |
| DF8 | `GET /v1/lists/{name}` | — | Analysts MCP | members of one list |
| DF9 | `GET /v1/levels` | — | Analysts MCP | what the Server collects and at which granularity (coverage) |
| DF10 | `GET /v1/earnings` | `symbol`, `from`, `to` | Analysts (`levels`, earnings checks) | one stock's report dates (gap risk) |
| DF11 | `GET /v1/earnings/calendar` | `from`, `to`, `limit` | Analysts (`radar earnings`) | market-wide calendar. **Transitional:** the Screener takes this over (design 4.13 item 2); the route stays allowed because the blueprint lists it for Workstations |
| DF12 | `GET /v1/futures` | — | Analysts MCP | the configured futures instruments and their contracts (design D11) |

### 3.2 NewsFeeder (`/newsfeeder`), scope `read`, 9 routes (Standard profile)

| # | Route | Parameters | Called by | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| NF1 | `GET /v1/health` (public) | — | all | liveness |
| NF2 | `GET /v1/news` | `window`, `since`, `until`, `ticker`, `source`, `list`, `market_wide`, `limit` (1–200), `fetched_since`, `fetched_until`, `after_id`, `before` | Analysts MCP | latest news, paged |
| NF3 | `GET /v1/tickers/{symbol}/news` | as NF2 except `ticker`, `market_wide` | Analysts MCP, Local Alerts (latest item id for an alert) | news of one ticker |
| NF4 | `GET /v1/news/search` | `q`, `limit` | Analysts MCP | full-text search |
| NF5 | `GET /v1/news/{id}` | — | Analysts MCP | one item |
| NF6 | `GET /v1/sources` | — | Analysts MCP | source health |
| NF7 | `GET /v1/lists` | — | Analysts MCP | named lists |
| NF8 | `GET /v1/lists/{name}` | `history` | Analysts MCP | members of one list |
| NF9 | `GET /v1/counts` | `symbols` (1–100), `from`, `to`, `as_of` | Analysts (`radar`, `news_intensity`) | vendor mention counts. **Transitional**, same as DF11 |

### 3.3 Screener (`/screener`), scope `read`, 7 routes (planned, design 4.6 S5)

| # | Route | Parameters | Called by | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| SC1 | `GET /v1/health` (public) | — | all | liveness, last complete day, active profile |
| SC2 | `GET /v1/ideas` | `since`, `as_of`, `horizon`, `ticker`, `limit`, `after` | Analyst (WF2), Operator Kit | shared ideas |
| SC3 | `GET /v1/ideas/{idea_id}` | — | Analyst | one idea with its frozen snapshot |
| SC4 | `GET /v1/ideas/{idea_id}/grades` | — | Analyst, Predictor | grades of one idea |
| SC5 | `GET /v1/grades` | `since`, `horizon_days`, `limit`, `after` | Predictor (baseline training) | grades, paged |
| SC6 | `GET /v1/profiles` | — | Operator Kit (to explain how ideas are chosen) | screening profile versions |
| SC7 | `GET /v1/runs` | `kind`, `limit` | Operator Kit | recent runs and their completeness |

### 3.4 EventHub (`/eventhub`), the Server's public hub, 6 routes

| # | Route | Parameters | Scope | Called by | Purpose |
| :--- | :--- | :--- | :--- | :--- | :--- |
| EH1 | `GET /v1/health` (public) | — | none | all | liveness, newest event id |
| EH2 | `GET /v1/events/stream` | `subject`, `kind`, `source`; header `Last-Event-ID` | `read` | **Waker**, **Local Alerts** | live push with catch-up (SSE) |
| EH3 | `GET /v1/events` | `after`, `limit` (1–1000), `subject`, `kind`, `source`, `since`, `until` | `read` | Waker, Local Alerts (catch-up and recovery) | list events |
| EH4 | `GET /v1/cursor` | — | `read` | Waker, Local Alerts | this consumer's stored position |
| EH5 | `POST /v1/cursor` | JSON body `{"last_id": n}` | `ack` | Waker, Local Alerts | advance this consumer's position (**the only write**, design IF-B3) |
| EH6 | `GET /v1/kinds` | — | `read` | Waker, Operator Kit | the registered event kinds |

**Private events never use these routes.** The Workstation's own events (user ideas, requests, filings) go only to the Workstation's Local EventHub, which the Proxy does not front and which the toolkit's code refuses to confuse with the Server's hub (`Analysts/src/analysts/config.py`, `tests/test_private_events.py`).

## 4. Canonical allow-list

One line per route. A request is forwarded only if its method and its path (after the prefix, with `{...}` matching exactly one path segment) match a line. Anything else is refused.

```
GET  /datafeeder/v1/health
GET  /datafeeder/v1/symbols
GET  /datafeeder/v1/bars/{symbol}
GET  /datafeeder/v1/bars
GET  /datafeeder/v1/quotes/{symbol}
GET  /datafeeder/v1/adjustments
GET  /datafeeder/v1/lists
GET  /datafeeder/v1/lists/{name}
GET  /datafeeder/v1/levels
GET  /datafeeder/v1/earnings
GET  /datafeeder/v1/earnings/calendar
GET  /datafeeder/v1/futures

GET  /newsfeeder/v1/health
GET  /newsfeeder/v1/news
GET  /newsfeeder/v1/tickers/{symbol}/news
GET  /newsfeeder/v1/news/search
GET  /newsfeeder/v1/news/{id}
GET  /newsfeeder/v1/sources
GET  /newsfeeder/v1/lists
GET  /newsfeeder/v1/lists/{name}
GET  /newsfeeder/v1/counts

GET  /screener/v1/health
GET  /screener/v1/ideas
GET  /screener/v1/ideas/{idea_id}
GET  /screener/v1/ideas/{idea_id}/grades
GET  /screener/v1/grades
GET  /screener/v1/profiles
GET  /screener/v1/runs

GET  /eventhub/v1/health
GET  /eventhub/v1/events
GET  /eventhub/v1/events/stream
GET  /eventhub/v1/cursor
POST /eventhub/v1/cursor
GET  /eventhub/v1/kinds
```

Note: `GET /datafeeder/v1/bars/{symbol}` and `GET /datafeeder/v1/bars` do not collide: `/bars` has no further segment. A symbol may contain `:` (futures: `ES:FUT:2026-12`, `ES:FUT:front`) or `^`, `.`, `=`; the Proxy must pass percent-encoded (`%3A`) and literal forms through unchanged. Futures need no extra route: they use DF3, DF4 and DF5 with a futures symbol, and DF12 lists the instruments. The upstream's futures errors (409 `front_unresolved`, 404 `not_found`) pass through unchanged.

## 5. Explicitly refused

| Refused | Why |
| :--- | :--- |
| `POST /eventhub/v1/events` and every other `POST`, `PUT`, `PATCH`, `DELETE` except EH5 | Workstations never write to the Server (design section 6, rule 1). Publishing is only for the Server's own components. |
| `GET /eventhub/v1/watch` | The Server owner's watch list: not part of the contract. |
| `GET /datafeeder/v1/lookup`, `GET /newsfeeder/v1/lookup` | Logs of the owner's one-off manual lookups. Not data. |
| Any path under another prefix, any `/v1/admin/*`, any token route, any documentation or metrics route | There is no network admin or token interface (P5, P9). |
| `HEAD` and `OPTIONS` | Permitted by P5 in principle, but no client uses them; refused until one needs them. |

## 6. Rules the Proxy applies to every allowed call

1. **Authorization passes through untouched.** The Proxy neither validates nor stores a token; each service does (P7). A missing or wrong token is answered by the service with its own 401/403.
2. **Headers forwarded:** `Authorization`, `Accept`, `Content-Type` (EH5 only), `Last-Event-ID` (EH2 only). No cookies, no `Origin`-based behaviour. Hop-by-hop headers are dropped.
3. **No caching, no response rewriting, no compression changes of SSE.** The services already send `Cache-Control: no-store`.
4. **SSE (EH2):** each event is flushed as it arrives, with no buffering; the connection is held open with no idle timeout below 60 seconds (P6); the service sends a heartbeat comment every 15 seconds. EventHub allows at most 32 open streams, so a Workstation holds one stream per consumer.
5. **Request size:** only EH5 has a body, at most 1 KiB. Any other request with a body is refused.
6. **No access log** of paths or query strings (P8). Only errors the Proxy itself produces are logged, without the path.
7. **Proxy-originated errors** use the services' error shape `{"code": ..., "reason": ...}`:

| Situation | Status | `code` |
| :--- | :--- | :--- |
| method or path not on the allow-list | 403 | `route_not_allowed` |
| unknown prefix | 404 | `not_found` |
| upstream daemon down or not answering | 502 or 504 | `upstream_unavailable` |
| request body where none is allowed, or over 1 KiB | 413 | `body_not_allowed` |

All other responses, including every 4xx and 5xx a service produces, are passed through unchanged.

## 7. What the Workstation side must do to use this interface

Today every Workstation client refuses anything that is not `http://` on loopback. This is correct for the private hub and must stay so. For the **Server** services only, the clients must be able to reach `https://<server>/<service>/v1`. The work, by component (`design.md` 5.6, plus this):

| Client | Where the loopback-only rule lives | Change |
| :--- | :--- | :--- |
| Analysts toolkit core | `idea.py` `_conn`, `wakerd.py` `Hub.__init__`, `news_intensity.py`, `study.py`, `levels.py` | Allow `https` and a path prefix for **GET** to Server services. Keep the private hub loopback-only. Keep every write refused to any Server address (`config.assert_private_hub`). |
| Analysts MCP | `mcp_server.py` `check_loopback` | Same, for the Server services. |
| Registrar and Predictor | `prices.py`, `predictor/pit.py` (`DATAFEEDER_URL`) | Accept an `https` base URL with a path prefix. |
| All | — | Verify the server certificate against the system store or the owner's private CA. No redirect following. No proxy variables. A token is sent only to the configured Server host. |

A new Server client in the Waker (the second stream, W5 reading the Server hub) and the Local Alerts consumer must be built with these rules from the start.

## 8. Mapping to the blueprint

| Blueprint | This document |
| :--- | :--- |
| IF-B1 pull (REST) | sections 3.1, 3.2, 3.3 and EH1, EH3, EH4, EH6 |
| IF-B2 push (SSE) | EH2 |
| IF-B3 cursor | EH4, EH5 |
| P2 four services, one prefix each | section 2 |
| P5 reads plus one POST | section 4 has 33 GET and 1 POST |
| P6 SSE | section 6 rule 4 |
| P7 service tokens | section 6 rule 1 |
| P8 no path logs | section 6 rule 6 |
| P9 nothing else fronted | section 5 |

## 9. Still to specify (the next step)

Product and configuration; certificate source; which private network and who is allowed on it; per-user limits at the Proxy (the services already limit per token); health and restart behaviour of the Proxy itself; how `findaemon` starts and checks it; the test that proves the allow-list (every refused route in section 5 returns 403, every allowed route reaches the right daemon, SSE survives 60 seconds idle).

## 10. Open items for the owner

- **O1: symbols outside the `universe`.** The Server covers a fixed list and a Workstation cannot request a new ticker (no write route). An idea on an uncovered ticker gets no data. Do you want the Analyst to discard it with the reason "not covered", or a new, explicit "request a ticker" interface (a blueprint revision)?
- **O2: `levels` and `lists` exposure.** DF7–DF9 and NF7–NF8 show the Server's collection setup to every user. They are allowed because the Analysts toolkit uses them. Remove any you do not want users to see.
