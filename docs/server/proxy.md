# Proxy (S6), component design

**Authority:** `design.md` v2.0 section 4.6 S6 (invariants P1-P11), 4.4 (R5), 4.5 (IF-S12), section 6 (IF-B1 to IF-B7). The route interface is `docs/proxy.md` v0.3 (42 routes: 39 GET and 3 POST); this document is the product, configuration and behaviour step that `docs/proxy.md` section 9 ("Still to specify") leaves open. It adds detail and changes nothing there or in the blueprint. If anything here seems to contradict them, they win and the conflict goes to the owner.
**Status:** design v0.2, 2026-12-04 (amended for blueprint v2.0, Annex A: six upstreams, three `POST`s, `coverage.mode` fixed to `curated`, P11 as a blueprint rule, the Analysts MCP no longer a client). v0.1 was 2026-12-02. Nothing is built; no repo exists.
**Marks:** **B6 and A6 are decided and adopted in v2.0** (curated coverage; the ticker request `POST`, now IF-B7), **PENDING D2** (data licence: gates serving a second user), **PENDING-DEP** (a new third-party dependency needs the owner's yes, RULES G1), **PENDING-CERT** (certificate source). Each states a recommended default. **[GAP-n]** items are in `README.md`.
**Evidence convention:** `repo/path:line` are read-only checks of 2026-12-02 under `/Users/<user>/FinnancialDaemon/`.

---

## 1. What it is and is not

One TLS listener that forwards an allow-list of read routes to the six loopback APIs (DataFeeder 8703, NewsFeeder 8701, Screener 8705, EventHub 8704, Desk intake 8706, Registrar-Hub 8707) and forwards nothing else. It exists only in Remote mode (P1). It authenticates nobody (P7), keeps no data (P10), keeps no access log (P8), fronts no admin function (P9), and is never reachable from the open internet (P4). It is the only network listener of the Server (R5); S11 has none.

Why a purpose-built allow-list matters, verified in the real daemons: every service already refuses writes (feeders: only GET, `DataFeeder/docs/datafeeder_api.md:50`), but EventHub has two write routes reachable with the right scope (`POST /v1/events`, `POST /v1/cursor`, `EventHub/src/eventhub/api.py:140-144`) and a `GET /v1/watch` that discloses the owner's watch list (`api.py:146`). The Proxy is what makes IF-B3 the only write.

## 2. Product decision

`docs/proxy.md` section 9 leaves the product open and blueprint v1.2 removed the Caddy decision (`design.md` section 16, v1.2). Options weighed against the requirements (P3 TLS only, P6 SSE without buffering, P8 no path or query logging, allow-list with a query-string check, same behaviour on macOS, Ubuntu and WSL without containers, tests offline per RULES G2):

| Option | For | Against |
| :--- | :--- | :--- |
| **A. Small Python service `finnproxy`** (asyncio, stdlib `ssl`, sans-IO parser `h11`) | allow-list is data identical to `docs/proxy.md` section 4 and unit-testable in process; P8 is a property of our code, not of a log filter; one `pip` lock like every other component (RULES G1); identical on all three targets; no root, no system package | adds one pinned dependency (`h11`); we own HTTP edge-case handling (mitigated by `h11`'s strict parser and the tests of section 12) |
| B. nginx | hardened, in apt and Homebrew, good SSE support (`proxy_buffering off`) | its `error_log` writes the request line (path and query) at `error` level on upstream failures, so P8 holds only if the log level is cut to `crit`, which also hides upstream outages; the query-string rule becomes `map $arg_list` with pitfalls (`$arg_` is raw, not decoded); another config language to test |
| C. Caddy | single binary, simple matchers | not in Ubuntu's default repos (third-party apt repo); error logs include URIs unless filtered; query matching by value list, not decode-aware |

**Recommended default (PENDING-DEP): option A, dependency `h11` pinned in `requirements.lock`.** Fallback if the owner declines the dependency: option B with a configuration *generated* from the same allow-list file (the generator is part of the repo and tested), accepting that error logs are set to `crit`.

Names (proposed; the blueprint fixes only "Proxy" and "S6"): repo `Proxy/`, package `finnproxy`, CLI `finnproxy`, findaemon service `proxy`, unit `findaemon-proxy.service`. Port: **no default** (politics, RULES D2); the owner sets it, any value at or above 1024.

## 3. Configuration

One TOML file, `$FINDAEMON_HOME/proxy/proxy.toml` (mode 600, owner = service user), read at start and on `SIGHUP`. Every value that is a decision is **required**: a missing key stops the start with a message naming it (no code default, RULES D2). Secrets are not in this file: the certificate key is a separate mode-600 file referenced by path.

```toml
# proxy.toml: all values are the owner's; nothing here is a recommendation.
[listen]
address      = "10.8.0.1"          # one private IP; wildcard (0.0.0.0, ::) and public addresses are refused (P4)
port         = 8443                # >= 1024
server_names = ["hub.example"]     # Host header must match one; else 421 not_found

[tls]
cert_file = "/var/lib/findaemon/proxy/secrets/hub.crt"    # chain, PEM
key_file  = "/var/lib/findaemon/proxy/secrets/hub.key"    # mode 600, checked at start
min_version = "1.2"                # "1.2" or "1.3"
# client_ca_file = "..."           # optional additional credential (P7): require client certificates

[upstreams]                        # exactly these six; changing the set needs a blueprint revision (P2)
datafeeder = "127.0.0.1:8703"
newsfeeder = "127.0.0.1:8701"      # omit in the Minimal profile: the prefix then answers 404 not_found
screener   = "127.0.0.1:8705"
eventhub   = "127.0.0.1:8704"
desk       = "127.0.0.1:8706"      # intake daemon only; the run job has no listener
registrar  = "127.0.0.1:8707"      # Registrar-Hub (plane=hub)

[coverage]                         # B6 adopted, see section 5.4. REQUIRED, no default (P10: refuses to start unset).
mode          = "curated"          # the only value defined in v2.0
public_lists  = ["universe", "priority", "benchmarks"]   # used by "curated"

[limits]
per_ip_requests_per_minute = 240
per_ip_burst               = 40
per_ip_auth_failures_per_minute = 5      # see section 8, must stay below the services' 10
max_connections_total      = 200
max_connections_per_ip     = 20
max_streams_total          = 28          # below EventHub's 32 (EventHub/src/eventhub/api.py:45)
max_streams_per_ip         = 2
header_bytes               = 8192
request_line_bytes         = 4096
query_bytes                = 2048

[timeouts]
read_headers_s    = 10
read_body_s       = 5
upstream_connect_s = 3
upstream_response_s = 30          # non-SSE
client_idle_keepalive_s = 30      # non-SSE connections only
sse_write_timeout_s = 30          # client not draining
sse_upstream_silence_s = 45       # three missed 15 s heartbeats (EventHub heartbeat 15 s)

[runtime]
stats_file = "stats.json"         # counters only, rewritten every 10 s (section 10)
```

**Fixed in code, not configurable** (blueprint, not politics): the six prefixes, the allow-list (section 4), the header allow-list, HTTP/1.1 only (no HTTP/2), TLS only, no access log, no redirect, no caching, the 1 KiB body limit of `POST /eventhub/v1/cursor`.

`finnproxy config check` validates the file, the certificate/key pair (match, not expired, expiry within 30 days is a warning), the key file mode, and that each upstream answers `GET /v1/health` on loopback (the health route is public and is the one place the proxy process itself may call upstream outside a request); it prints no secret.

**Private-network rule (P4).** `listen.address` must be loopback (tests only), RFC 1918 (`10/8`, `172.16/12`, `192.168/16`), CGNAT `100.64.0.0/10` (Tailscale), or IPv6 ULA `fc00::/7` / link-local. Anything else is refused at start. The proxy cannot know that a private address is not forwarded to the internet by the router; that remains the owner's network decision (runbook, section 4 of `runbook-outline.md`).

## 4. The allow-list: how it is implemented

### 4.1 Source of truth

The canonical lines are the code block in `docs/proxy.md` section 4 (42 lines in v0.3; `GET` and `POST` lines, with the annotations `body <= N bytes` and `{name ∈ …}`, which the test parses). The repo ships them as `finnproxy/allowlist.txt`, a literal copy. A test (section 12) parses the fenced block of `docs/proxy.md` from the Blueprints repo and fails if the copy differs; an owner script `scripts/check_allowlist.sh BLUEPRINTS_DIR` runs the same comparison before a release. The allow-list is **not** owner-editable at runtime; changing it is a blueprint revision (P2, P5).

Line format: `METHOD  /prefix/v1/path/{kind:name}/...`. A placeholder matches exactly one path segment and carries a validator:

| Placeholder in `docs/proxy.md` | Validator | Routes |
| :--- | :--- | :--- |
| `{symbol}` | `^[A-Za-z0-9_.^=:-]{1,40}$` after decoding only `%3A`, `%5E`, `%3D` | DF3, DF5, NF3 |
| `{name}` | `^[a-z][a-z0-9_-]{0,31}$`; also must be in `public_lists` (`{name ∈ universe, priority, benchmarks}`) | DF8, NF8 |
| `{thesis_id}` | `^[A-Za-z0-9_-]{1,64}$` **(proposed; must match `registrar-hub.md`)** | RG3, RG4, RG5 |
| `{id}` (Desk) | `^[0-9a-f-]{36}$` (a UUID, `desk.md` section 3) | DS3 |
| `{id}` | `^[0-9]{1,11}$` | NF5 |
| `{idea_id}` | `^i_[0-9a-f]{16}$` (the Screener's id format, `screener.md` section 5) | SC3, SC4 |

Validators are tighter than the upstream's (the upstream also normalises case and strips), so anything refused here would be a 422 or 404 upstream anyway. They exist to close path-confusion, not to validate data. The Screener `idea_id` format is this document's proposal and must match `screener.md`.

### 4.2 Matching algorithm (normative)

```
handle(request):
  # 0. framing
  if request has Transfer-Encoding, or two Content-Length, or an Expect header:  400 bad_request
  if method not in {GET, POST}:                                                  403 route_not_allowed     (HEAD and OPTIONS refused, docs/proxy.md section 5)
  # 1. target
  target = request-target as received (origin form only; "http://..." absolute form, "*", authority form: 400 bad_request)
  if len(target) > request_line_bytes:                                           400 bad_request
  raw_path, _, raw_query = target.partition('?')
  if raw_path has any char outside  A-Za-z0-9 - . _ ~ ! $ & ' ( ) * + , ; = : @ ^ / %   or contains '//' , '#' , ';' , '\\' :  403 route_not_allowed
  for each %XX in raw_path: allowed only %3A %3a %5E %5e %3D %3d (and only inside a segment): else 403 route_not_allowed   # no %2F, %00, %2E, %25
  segments = raw_path.split('/')[1:]
  if any segment is '' or '.' or '..':                                           403 route_not_allowed
  # 2. prefix
  prefix = '/' + segments[0] ; if prefix not in the six prefixes:               404 not_found
  if that upstream is not configured:                                            404 not_found
  # 3. route
  rest = segments[1:]
  route = first allow-list line for (method, prefix) whose segment pattern matches `rest` (literal segments equal, placeholders validated)
  if none:                                                                       403 route_not_allowed
  # 4. query: pass-through except the list rule (section 5.4)
  if len(raw_query) > query_bytes:                                               400 bad_request
  if route.inspect_list:  apply the `list` rule     403 route_not_allowed on violation
  # 5. body
  if route has no body cap (a GET) and (Content-Length > 0):                     413 body_not_allowed
  if route is a POST (EH5 cap 1024, SC9 and DS2 cap 256) and (Content-Length missing, 0 or over the cap):  413 body_not_allowed
  # 6. limits (section 8), then forward (section 7 for SSE)
```

Notes: the upstreams match on the raw, undecoded path and `unquote` the placeholders afterwards (`DataFeeder/src/datafeeder/api.py:296-300`), so the proxy decides on the same raw string it forwards, unchanged; permitted escapes are exactly those a futures symbol needs (`%3A`; `docs/proxy.md` section 4 note). The upstream's route patterns use `[^/]+`; the proxy is stricter, never looser. `GET /datafeeder/v1/bars/{symbol}` and `GET /datafeeder/v1/bars` do not collide (segment count differs). Method is case-sensitive.

The proxy-side status for a **known path with the wrong method** is 403 `route_not_allowed`, not 405, so the proxy never reveals which method an internal route accepts.

### 4.3 What is forwarded

| Direction | Rule |
| :--- | :--- |
| Request line | `METHOD /rest?query HTTP/1.1`, prefix stripped, path and query bytes unchanged |
| Request headers | only `Authorization`, `Accept`, `Content-Type` (EH5, SC9, DS2), `Last-Event-ID` (EH2), plus a recomputed `Host: <upstream>` and `Content-Length` (the three `POST`s). Everything else is dropped: cookies, `Origin`, `Referer`, `User-Agent`, `X-Forwarded-*` (the proxy adds none: it must not hand the client address to a service) |
| Upstream connection | one new loopback connection per request, `Connection: close` (the daemons answer HTTP/1.0-style and close; SSE has no length) |
| Response | status, and every header except hop-by-hop ones and `Server`; body byte-for-byte; `Content-Length` kept when present; a close-delimited upstream body (SSE) is re-framed as `Transfer-Encoding: chunked` to the client |
| Never | cache, rewrite, compress, decompress, follow a redirect, or add a header that carries content |

## 5. Token pass-through and the coverage option

### 5.1 Tokens (P7)

`Authorization` is forwarded untouched and never read, stored, hashed or logged by the proxy. A missing or wrong token is answered by the service (401/403) and passed back unchanged. Consequences to design for: (a) the services' 401 body and `Retry-After`-like behaviour reach the user as is; (b) the proxy cannot rate-limit per user, only per source address (section 8); (c) a token leaks only if the TLS channel does, hence TLS-only and certificate verification on the Workstation (`docs/proxy.md` section 7: system store or the owner's private CA, no redirects, no proxy variables, a token is sent only to the configured host).

### 5.2 Optional additional credential

P7 allows a credential at the proxy that is *additional*. Recommended for later, not v1: mutual TLS (`tls.client_ca_file`), one client certificate per user, which gives the owner a way to cut a user off at the door without touching four token stores. It does not replace service tokens.

### 5.3 What `eventhub` actually sees

All requests reach every service from `127.0.0.1`. EventHub counts failed token attempts **per client address** and, after 10 in a minute, answers `429 too_many_failures` to every request from that address, including valid ones and including the stream open (`EventHub/src/eventhub/api.py:266-270, 310`; and a request with no token counts as a failure, `api.py:269-271`). The feeders key on (address, first 24 chars of the presented token) precisely so that loopback callers do not lock each other out (`DataFeeder/src/datafeeder/api.py:313-318`, `DataFeeder/docs/datafeeder_api.md:340`). Behind the proxy this means **one user (or one scanner) can lock out every Workstation from EventHub and the Server's own** consumers **[GAP-28]**. Two mitigations, both recommended:
1. in EventHub (a change to an existing component, owner approval needed): key the failure window on (address, token prefix) like the feeders;
2. in the proxy (section 8): stop forwarding a source address after `per_ip_auth_failures_per_minute` upstream 401s, so a single source never reaches EventHub's threshold of 10.

### 5.4 Coverage exposure (B6, adopted as P10)

v2.0 adopts B6 option 2 as invariant **P10**: the Proxy allows list members only for the public lists and refuses the list index, `levels` and `sources`. `coverage.mode` is still a **required** key so the Proxy cannot start with an unconsidered default, but the only value defined is `curated`; `all` (the old 34 lines) and `derived` are **not part of v2.0**. A later `derived` mode (`GET /screener/v1/coverage`) needs the Screener route and a spec revision of `docs/proxy.md` (its O4).

| `coverage.mode` | Routes and rules |
| :--- | :--- |
| `curated` | Refuse DF7 `GET /datafeeder/v1/lists`, DF9 `GET /datafeeder/v1/levels`, NF6 `GET /newsfeeder/v1/sources`, NF7 `GET /newsfeeder/v1/lists`. DF8 and NF8 `lists/{name}` only for `public_lists` (the three names `universe`, `priority`, `benchmarks`). On NF2 (`/news`) and NF3 (`/tickers/{symbol}/news`) the `list` query parameter, when present, must name a public list. 39 `GET` and 3 `POST` lines remain. |

*The `list` rule (the only place the proxy reads a query string).* Applies only to NF2 and NF3:
```
params = split raw_query on '&' (only '&'; ';' is not a separator)
for each param: name, _, value = param.partition('=') ; name = percent_decode(name) ; value = percent_decode(value)
   (decoding failure, a decoded NUL or control character, or '+' left undecoded as itself: 403 route_not_allowed)
if any param has name == 'list' and value not in public_lists:    403 route_not_allowed
```
Every occurrence is checked (a repeated `list` is refused if any one value is not public), names are compared after decoding (so `l%69st=x` is caught), comparison is exact and case-sensitive (upstream is case-sensitive; `LIST=` is a 422 `unknown_parameter` upstream, not a bypass). The proxy does not log the parameter (P8). `GET /datafeeder/v1/symbols` stays allowed and is documented as "everything stored is public" (B6 question 3).

*Client impact:* the list index, `levels` and `sources` are not readable by a Workstation. W13's read-only MCP must not offer tools for them against the Server (they remain available on the Desk's own loopback side, where the Desk tools need them for coverage checks).

## 6. TLS

- TLS only (P3). The listening socket speaks TLS from the first byte; a plaintext HTTP request is dropped at the handshake (no HTTP response, no redirect, no port 80). ALPN offers `http/1.1` only.
- `ssl.SSLContext(PROTOCOL_TLS_SERVER)`, minimum version from config (1.2 or 1.3), the library's default cipher policy (no custom list: fewer decisions to get wrong), session tickets off, compression off.
- Certificate and key are loaded from the configured files; the key file must be mode 600 and owned by the service user or start is refused (RULES E1 pattern). `SIGHUP` reloads the pair and the config without closing existing connections; a failed reload keeps the old pair and logs one error line.
- **PENDING-CERT, certificate source** (`docs/proxy.md` section 9 open). Options: (1) **private CA** run by the owner: `openssl` commands in the runbook, a root and a leaf with SAN = `server_names` and the private IP, leaf lifetime at most 13 months, the root distributed to each Workstation (`docs/proxy.md` section 7 already requires the client to trust "the system store or the owner's private CA"); (2) Tailscale-issued certificate (`tailscale cert`) when the private network is a tailnet; (3) ACME with a DNS-01 challenge for a private name. **Recommended default: (1)**, because it needs no external service, works on a LAN, WireGuard or tailnet, and is the same on all three targets. The proxy does not generate certificates and does not renew them; `findaemon check` and `finnproxy config check` warn at 30 days to expiry, and the runbook has the renewal steps.
- Client certificates: optional, section 5.2.

## 7. SSE streaming (P6)

Applies to EH2 `GET /eventhub/v1/events/stream`. The service sends `Content-Type: text/event-stream`, `Cache-Control: no-store`, `Connection: close`, `X-Accel-Buffering: no`, `retry: 3000`, `: connected`, one `id: n` + `data:` frame per event and `: heartbeat` every 15 s (`EventHub/src/eventhub/api.py:511-514` for the headers, `run_stream` at line 407 for the loop, `HEARTBEAT_SECONDS = 15.0` at line 43).

```
stream(request):
  admit: if open_streams_total >= max_streams_total or open_streams[ip] >= max_streams_per_ip:  429 too_many_streams (proxy-originated)
  open upstream; forward the status line and headers; chunk-encode the body to the client
  loop: read whatever bytes the upstream sent (any size) and write them to the client immediately (write+drain); no buffering, no rewriting
        client TCP keepalive on (idle 30 s, interval 10 s, 3 probes)
        if the client socket does not drain for sse_write_timeout_s:  close both ends
        if the upstream is silent for sse_upstream_silence_s (3 missed heartbeats):  close both ends  (the client reconnects with Last-Event-ID)
        if either side closes:  close the other immediately       # releases EventHub's stream slot (one of 32)
  there is NO idle timeout of the stream below 60 s at the proxy: the only timers are the two above (30 s write, 45 s upstream silence),
  and neither triggers while heartbeats flow every 15 s.     # P6: "no idle timeout below 60 s"
```

Facts the design depends on: EventHub allows 32 open streams in total (`api.py:45`, 429 `too_many_streams` at line 399); a stream whose client vanished is released only when a write to it fails, i.e. at the next heartbeat or event, so the proxy must detect a dead client itself (keepalive and write timeout) or slots leak. Each user normally holds streams for the Waker (IF-W2) and Local Alerts (IF-W8), so 32 slots serve at most about 14 users with `max_streams_per_ip = 2` and `max_streams_total = 28` **[GAP-29]**. Both consumers sharing one `eh_` token also share one cursor, because cursor identity is the token name (design 4.7, `EventHub/src/eventhub/api.py:_h_cursor` uses `call.info.name`) **[GAP-30]**.

Reconnect protocol is the service's: `Last-Event-ID` is forwarded (EH2 only); a position beyond the newest event is a 422 from EventHub, passed through unchanged. The proxy never replays and never tracks stream positions.

## 8. Rate limiting

The services limit per token (EventHub 120/min, publish 600/min; feeders 120/min: `EventHub/src/eventhub/api.py:40-41`, `DataFeeder/src/datafeeder/api.py:43`). The proxy adds limits by **source address** only, because it cannot see tokens (P7) and must not decide about content (P10). All counters are in memory, keyed by peer IP, never written, and cleared on restart. All thresholds are required config (section 3).

| Limit | Mechanism | Response |
| :--- | :--- | :--- |
| requests per minute per IP, with burst | token bucket | 429 `rate_limited`, header `Retry-After: n` |
| concurrent connections per IP and in total | counters at accept | connection closed before TLS completes beyond the total; 429 `rate_limited` beyond the per-IP cap |
| open streams per IP and in total | counters at stream admission | 429 `too_many_streams` |
| **upstream 401 responses per IP per minute** | the proxy counts the *status code* of upstream answers (no body read) | after `per_ip_auth_failures_per_minute`, requests from that IP are answered 429 `rate_limited` by the proxy for the rest of the window, without being forwarded. This keeps one source below EventHub's address-wide threshold of 10 (section 5.3) |

Proxy-originated 429s are not forwarded to a service and therefore never count against a token. Health routes are limited like the rest (they are public and a scan target).

## 9. Error shapes

Proxy-originated errors use the services' body, a superset of `docs/proxy.md` section 6 rule 7: `{"code": "...", "reason": "...", "rule": "proxy", "as_of": "<UTC ISO with Z>"}`. `reason` is a fixed sentence per code, never echoing the path, query, header or IP.

| Situation | Status | `code` | Source |
| :--- | :--- | :--- | :--- |
| method or path not on the allow-list; the `list` rule; unsafe path characters | 403 | `route_not_allowed` | `docs/proxy.md` section 6 |
| unknown prefix, prefix whose upstream is not configured, unknown `Host` | 404 | `not_found` | `docs/proxy.md` section 6 |
| upstream refused the connection or closed without a response | 502 | `upstream_unavailable` | `docs/proxy.md` section 6 |
| upstream accepted but did not answer within `upstream_response_s` | 504 | `upstream_unavailable` | `docs/proxy.md` section 6 |
| body where none is allowed, or a `POST` body missing or over its cap (EH5 1 KiB; SC9 and DS2 256 bytes) | 413 | `body_not_allowed` | `docs/proxy.md` section 6 |
| malformed request, `Transfer-Encoding`, duplicate `Content-Length`, `Expect`, oversize line, header or query | 400 | `bad_request` | **added** (docs/proxy.md has no case) |
| per-IP request, connection or auth-failure limit (the auth-failure rule is blueprint P11) | 429 | `rate_limited` | **added; recorded in `docs/proxy.md` v0.3** |
| stream cap | 429 | `too_many_streams` | **added** (same code EventHub uses) |
| internal proxy fault | 500 | `internal_error` | **added** |

All other upstream responses, every 4xx and 5xx a service produces, pass unchanged. The additions are recorded in `docs/proxy.md` v0.3 section 6 rule 7 (**GAP-31 closed**).

## 10. Process model, logging, supervision

| Aspect | Design |
| :--- | :--- |
| Process | one asyncio process, one event loop, no threads, no fork; one OS user (the service user, or the owner's account on macOS); no root and no capabilities (port at or above 1024) |
| Commands | `finnproxy [--home DIR] serve` (foreground), `start`, `stop`, `status`, `config check`, `reload` (sends `SIGHUP` to the pidfile process). Home default chain as the other components: `FINNPROXY_HOME`, else `$FINDAEMON_HOME/proxy`, else `~/.finnproxy`. Layout `proxy.toml`, `secrets/`, `run/finnproxy.pid`, `run/stats.json`, `logs/finnproxy.log` |
| Start order | after the six upstreams (`design.md` 4.6 S8: PostgreSQL, EventHub, DataFeeder, NewsFeeder, Screener, Registrar-Hub, Desk, then the Proxy). It starts even if an upstream is down; that prefix answers 502 until it is up |
| Signals | `SIGHUP` reload config and certificate; `SIGTERM`/`SIGINT` stop accepting, close streams, exit 0 within 5 s |
| Logging (P8) | **no access log. Nothing derived from a path, query string, header, token or body is ever logged, in any level.** Errors the proxy itself produces are logged as a fixed code plus the prefix name, for example `upstream_connect_failed prefix=datafeeder`. Peer IPs are not logged. Python's logging is configured at WARNING with a handler that accepts only the fixed vocabulary; a test captures all handlers while sending requests that contain a marker string |
| Counters | in memory, flushed to `run/stats.json` every 10 s: requests by prefix and status class, count of 403 `route_not_allowed`, 429s, upstream errors, open streams, certificate expiry days. No IP, no path. `finnproxy status` prints them. This is the proxy's only observability and is local-file only; there is **no network admin interface** (P9, design 4.12) |
| Health | none served by the proxy itself: P3 forbids a plaintext health port and P9 forbids other routes. `findaemon check` does a verified TLS request to `GET /datafeeder/v1/health` and `/eventhub/v1/health` through the listener (public routes), which tests the whole path |
| Failure | if the proxy dies, every upstream and every job is unaffected (R7); Workstations get connection errors and use their local outbox and cursors |

**findaemon** (4.13 item 4): add service `proxy`, started only when `proxy.toml` exists (Remote mode); unit `findaemon-proxy.service` modelled on `findaemon-datafeeder.service` (`InfraSetup/deploy/systemd/findaemon-datafeeder.service`), with `After=` the six daemons, `PartOf=findaemon.target`, the same hardening block, `ExecStart=@CODE_DIR@/Proxy/.venv/bin/finnproxy --home @FINDAEMON_HOME@/proxy serve`, `ReadWritePaths=@FINDAEMON_HOME@/proxy`, `RestrictAddressFamilies=AF_UNIX AF_INET AF_INET6`. The units' commented network lines (`IPAddressDeny=any` / `IPAddressAllow=localhost`, datafeeder unit lines near "network: left open on purpose") are used the other way round here: `IPAddressDeny=any`, `IPAddressAllow=localhost` plus the owner's private network ranges, set at install, no default. The unit is part of `findaemon.target` only in Remote mode; today the target names four fixed units (`InfraSetup/deploy/systemd/findaemon.target:4`).

## 11. Running without containers (D1)

| Target | Install and run | Notes |
| :--- | :--- | :--- |
| **macOS** | `Proxy/install.sh` creates `.venv` and installs the pinned lock; `findaemon start proxy` runs `finnproxy start` (no sudo); config and certs under `~/.findaemon/proxy` | the first listen on a non-loopback address may raise the macOS firewall prompt; the owner allows it once. The Mac sleeps: while asleep the proxy is unreachable and Workstations catch up from EventHub cursors on wake (design 4.11). In Mode L the proxy is not installed |
| **Ubuntu 22.04 / 24.04** | `findaemon-proxy.service` under the dedicated non-login user, part of `findaemon.target`; port at or above 1024 so the hardened unit keeps `CapabilityBoundingSet=` empty | the owner who insists on port 443 can set `AmbientCapabilities=CAP_NET_BIND_SERVICE` and the matching bounding set in the unit, an explicit deviation to record |
| **WSL2 Ubuntu 24.04** | as Ubuntu with systemd enabled | **not verified** (design 4.13): in default NAT mode the listener's private IP is the WSL vNIC, so other machines cannot reach it without Windows port forwarding (`netsh interface portproxy`) or mirrored networking (`networkingMode=mirrored` in `.wslconfig`); `listen.address` must be an address that exists inside WSL |

Python 3.12, one virtualenv, pinned lock files, `install.sh` that uses no sudo and no system pip (RULES G1, G3).

## 12. Tests to write first (failing first, offline; loopback fake upstreams)

1. **Allow-list equality:** parse the fenced block of `docs/proxy.md` section 4 and compare line by line with `allowlist.txt` (42 lines, 39 GET and 3 POST).
2. **Every allowed route reaches the right daemon:** six fake upstreams on loopback ports; for each of the 42 lines (with sample placeholder values) assert method, path **without the prefix**, query and `Authorization` arrive unchanged at exactly the expected upstream and no other.
3. **Every refused route is 403:** the `docs/proxy.md` section 5 table, each as a request: `POST /eventhub/v1/events`, other `POST`/`PUT`/`PATCH`/`DELETE`, `GET /eventhub/v1/watch`, both `lookup` routes, `/v1/admin/*`, token routes, documentation and metrics paths, `HEAD`, `OPTIONS`. No fake upstream receives anything.
4. **Path attack corpus** (all 403 unless noted): `%2f`, `%2F`, `%5c`, `%00`, `%2e%2e`, `..`, `.`, `//`, `;`, `#`, backslash, double encoding `%253A`, mixed case prefix, trailing slash, extra segment, lone `?`, absolute-form target (400), `*` (400), very long line (400). Futures symbols `ES:FUT:2026-12`, `ES:FUT:front`, `ES%3AFUT%3A2026-12` pass unchanged to upstream.
5. **Framing:** `Transfer-Encoding: chunked`, two `Content-Length`, `Expect: 100-continue` are 400; body on a GET is 413; EH5 body of 1025 bytes is 413; EH5 with exactly `{"last_id": n}` passes; a 257-byte body on SC9 or DS2 is 413 and a 256-byte body passes (the Proxy checks size only, the service validates content).
6. **Headers:** only the allow-listed request headers reach the upstream; `Cookie`, `X-Forwarded-For`, `Origin` do not; no response header from the upstream is added or rewritten beyond hop-by-hop removal.
7. **Coverage (P10):** under `curated` the four refused routes are 403; `lists/universe` passes and `lists/private` is 403; `list=private`, `l%69st=private`, repeated `list=universe&list=private` on NF2 and NF3 are 403, `list=universe` passes; `coverage.mode = all` or `derived` (not defined in v2.0) is refused at start; the proxy refuses to start without `coverage.mode`.
8. **SSE:** each event written by the fake upstream reaches the client before the next is written (flush), the stream survives 75 s of heartbeat-only traffic with a fake clock, a dead client (no FIN, write stalls) is detected within `sse_write_timeout_s` and the upstream connection is closed, an upstream that goes silent for 45 s is closed, per-IP and total stream caps return 429 `too_many_streams`, `Last-Event-ID` reaches the upstream.
9. **TLS:** plaintext HTTP to the TLS port yields no HTTP response; TLS 1.1 is refused; a test private CA; the key file mode check; a SIGHUP certificate swap serves the new certificate; a bad reload keeps the old one.
10. **Network binding:** a public address, `0.0.0.0` and `::` refuse to start; a private address starts.
11. **Rate limiting:** burst and rate; the auth-failure limit stops forwarding after 5 upstream 401s from one IP and a second IP is unaffected; counters are not written anywhere but `stats.json`.
12. **No-log guarantee (P8):** send requests carrying marker strings in path, query, `Authorization` and `Host`; capture every logger, stderr and the stats file; assert no marker appears.
13. **Error shape:** every proxy-originated error carries `code`, `reason`, `rule`, `as_of`; `reason` never echoes input; upstream errors (401, 404, 409, 422, 429, 500) pass through byte for byte.
14. **Upstream failure:** refused connection is 502, hung upstream is 504, no retry, no fallback.
15. **Import and write guard:** the package imports no other component; a test fails on any HTTP client call other than loopback upstreams and the `config check` health calls.
