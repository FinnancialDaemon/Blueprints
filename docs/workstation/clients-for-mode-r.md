# Workstation clients: what must change to reach the Server in Mode R (and from a container in Mode L)

**Authority:** design.md v2.0 section 3 (modes), 4.11, 4.13 "Not verified" first item, 5.6 item 3, 6 (IF-B1 to IF-B3, rule 1), WR3, D10; `docs/proxy.md` section 7. Adds detail, changes nothing. Status: audit v0.1, 2026-12-02. Nothing here is changed in any repo. Every `file:line` was read on 2026-12-02 under `/Users/<user>/FinnancialDaemon/`.

## v2.0 amendment (Annex A, 2026-12-04)

The audit below is of the v1.4 code of 2026-12-02 and remains true of that code. What changes is **who needs the https change**: Under v2.0 the Analysts clients C1 to C7 (W4) are retired from the Workstation; the Desk uses the same Server services over **loopback** and never crosses the Proxy. The clients that need the shared mechanism are:

| Client | v2.0 owner | Needs |
| :--- | :--- | :--- |
| W13 (`finn mcp`, `finn submit`, `finn ticker request`, `finn submissions poll`, `finn fit`, `finn size`) | new | https and path prefix from the start, one base-URL convention, the declared gateway host, no redirects, no proxy variables; **writes only IF-B4 and IF-B7** to a Server address |
| W5 Waker (Server stream and cursor IF-B2, IF-B3) | existing code (C4) | https, path prefix, one cursor per hub, the guard redesign (`local-eventhub.md`) |
| W10 Local Alerts | new | the same as W5 with its own token |
| W7 and W9 Registrar (`prices.py`, thesis reads RG routes) | existing (C8) | https and prefix; RG reads through IF-B6 |
| W8 Predictor (`pit.py`, C9) | existing | https and prefix; **close the plain-http-to-any-host hole** (R5) |

Client sets C1 to C3, C6 and C7 are not carried to the Workstation. The shared mechanism (section 3, `server_url.py`) is built **once** for these clients; the Registrar and Predictor keep their own copy (they cannot import another component). New route coverage: DS2 and DS3 (Desk), RG1 to RG7 (Registrar-Hub), SC8 and SC9 (ticker requests) per `docs/proxy.md` v0.3; the list index, `levels` and `sources` are not reachable (P10). Proxy-originated errors now include `bad_request`, `rate_limited`, `too_many_streams` and `internal_error`: every client treats an unknown 4xx/5xx body as opaque and never retries a `POST` automatically.

## 1. The finding in one paragraph

Design 4.13 asks to prove "that every existing client accepts a base URL containing a path prefix". Result: **no Analysts client does**; they parse `http://<loopback>:<port>` into a host and port and throw the rest away. The Registrar and the Predictor are closer: they build URLs by string concatenation, so a path prefix already works, and the Registrar already accepts `https` for any host. Nothing follows the Server's TLS rules yet (no custom CA, redirects followed in the Registrar), and the private-event guard is a **port list**, which stops protecting the Server hub as soon as the hub is reached on a normal HTTPS port through the Proxy, and meanwhile blocks the one write the Waker must make to it (the cursor).

## 2. Inventory: where loopback-only is enforced, and what each client does with a path

| # | Client (component) | Enforcement | What it does with the URL | Path prefix | https | Redirects / proxy env |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| C1 | `config.Instance.service_url` (W4) | returns the literal `http://127.0.0.1:<port>`; `SERVICE_PORTS` has only `newsfeeder`, `datafeeder`, `eventhub` (private hub 8714); the port may be overridden by `NEWSFEEDER_PORT`, `DATAFEEDER_PORT`, `EVENTHUB_PORT`; ports 8704/8804 refused for `eventhub` | `Analysts/src/analysts/config.py:26-27, 63-76` | no URL setting exists at all, only a port | no | n/a |
| C2 | `study.Feeder` (W4: `study`, `levels`, `radar`, `earnings_picks`, `earnings_refresh`) | `u.scheme != "http" or u.hostname not in LOOPBACK or not u.port` raises "the DataFeeder URL must be http://127.0.0.1:PORT (loopback only)" | `Analysts/src/analysts/study.py:42` (`LOOPBACK`), `220-226` (check at 223-224); `HTTPConnection(host, port)` at `228`; callers `levels.py:532`, `radar.py:713`, `study.py:288`, `earnings_picks.py:723`, `earnings_refresh.py:293` | **dropped**: only `host`/`port` kept; request path is `f"{path}?..."` with `/v1/...` | no (`HTTPConnection`) | `http.client` does not follow redirects; no proxy env |
| C3 | `news_intensity.CountsClient` (W4 radar) | same check, "the NewsFeeder URL must be http://127.0.0.1:PORT" | `Analysts/src/analysts/news_intensity.py:249-254` (check 252-253), `HTTPConnection` at `257`; created at `radar.py:810` | dropped | no | same |
| C4 | `wakerd.Hub` (W5) | `u.scheme != "http" or hostname not in LOOPBACK or not u.port` | `Analysts/src/analysts/wakerd.py:26` (`LOOPBACK`), `54-61` (check 59-60), `HTTPConnection` at `64`; stream open at `97-114`; created at `cli.py:437` with `service_url("eventhub")` | dropped | no | no redirects |
| C5 | `idea._conn` / `idea._call` (W4 idea submit and request, `idea wait`) | same check; **plus** `assert_private_hub(url)` before any non-GET | `Analysts/src/analysts/idea.py:85` (`LOOPBACK`), `150-153` (`_conn`), `156-158` (guard) | dropped | no | no redirects |
| C6 | `mcp_server.RestClient` / `check_loopback` (W4 MCP) | `parsed.scheme not in ("http","https") or hostname not in LOOPBACK_HOSTS` stops the server (`SystemExit`) | `Analysts/src/analysts/mcp_server.py:37` (`LOOPBACK_HOSTS`), `123-126`, `133` (client creation), `185-190` (`load_clients`) | **kept**: `self._base = base_url.rstrip("/")` and `self._base + path` where `path` starts `/v1/...`; so a base `https://host/datafeeder` would already compose to `https://host/datafeeder/v1/...` once the loopback check is relaxed (tests assert the refusals, `Analysts/tests/test_mcp_server.py:324-329`) | **accepted by the scheme check, then refused by the host check** | `httpx.Client(..., trust_env=False)` (`mcp_server.py:143, 162`): no proxy env, **and no `SSL_CERT_FILE`**; redirects not followed by httpx's default |
| C7 | `cli._mcp` | builds the service map from `SERVICE_PORTS` and `--<name>-url` flags | `Analysts/src/analysts/cli.py:444-455`, flag help "loopback only" at `711` | n/a | n/a | n/a |
| C8 | `registrar.prices.DataFeederSource` (W7 track/label) | accepts `http` or `https`; **plain `http` only to a loopback host**: "refusing plain http to a non-loopback DataFeeder (the token would travel in clear)" | `Registrar/src/registrar/prices.py:65-67` (`DEFAULT_URL`, `_LOOPBACK`), `74-91` (check 85-88), URL join `f"{self.url}{path}?{qs}"` at `109`; env `DATAFEEDER_URL` at `178` | **works**: base ends in `/v1` and paths are `/bars/...`, `/adjustments` appended | **yes**, any host | `urllib.request.build_opener(urllib.request.ProxyHandler({}))` at `110`: proxy env off, but **urllib's default redirect handler is still in the opener and copies the `Authorization` header to the redirect target** (standard library behaviour; VERIFY with test R5) |
| C9 | `predictor.pit.http_fetcher` / `fetcher_from_env` (W8) | **no host check at all**; any URL, plain `http` included | `Registrar/src/predictor/pit.py:40-67` (URL join `f"{base}/bars/..."` at `52`; opener at `53`), `69-72` (`DATAFEEDER_URL` default `http://127.0.0.1:8703/v1`) | works | works, **and also plain `http` to any host** (a token-leak hole, the opposite problem) | same opener and same redirect caveat |
| C10 | EventHub's own MCP (`eventhub mcp`) | loopback only, built for the instance port | `EventHub/src/eventhub/cli.py:119-124` | n/a | n/a | not a Workstation client of the Server |
| C11 | DataFeeder and NewsFeeder `mcp` servers | Server tools; `Operator/README.md` says they are not added to the Operator workspace | n/a | n/a | n/a | not Workstation clients |

Not clients but relevant: `deploy/launchers/daily_after_close.sh:42, 79-80` normalizes `DATAFEEDER_URL` to with or without `/v1` and hands the Registrar the `/v1` form: **the toolkit's URLs and the Registrar's URLs have different conventions** (Analysts' base has no `/v1` and appends it; the Registrar's has `/v1` and appends the rest), while proxy.md section 2 defines the Workstation base as `https://<server>/<service>/v1`. One convention must win (recommended: base ends at the service prefix, no `/v1`, as the toolkit and the MCP do; the Registrar strips a trailing `/v1` and re-adds it; mismatch gap G-19).

Registrar's other network sites: `psycopg` to PostgreSQL (`Registrar/src/registrar/cli.py` and others), not an HTTP client; no other HTTP.

## 3. What each must change (Server GETs only, private-event guard kept)

### 3.1 One shared mechanism per repo (no cross-repo import, RULES D1)

Analysts (stdlib core) gains `analysts/server_url.py` (new, ~80 lines) used by C2, C3, C4(server role), C6, and the new Server clients:

```
@dataclass(frozen=True)
class ServerEndpoint:        # parsed once, immutable
    scheme: str              # "https" (Mode R), or "http" only for the Mode L loopback / declared container gateway
    host: str
    port: int
    prefix: str              # "" or "/datafeeder" (no trailing slash, no "..", no query)
    def path(self, route): ...   # prefix + route, route must start "/v1/"
```
with `parse_server_url(url, *, allow_http_hosts=frozenset())` enforcing: scheme `https`, or `http` **only** when the host is loopback or is exactly in `allow_http_hosts` (Mode L container gateway name, default empty, set by compose, section 3.4); a host (no userinfo, no fragment, no query), a prefix made of safe characters; port default 443 for https. Request helper `server_get(endpoint, token, route, query)`: `HTTPSConnection` with `ssl.create_default_context(cafile=<optional private CA path>)` (hostname check on), **method fixed to GET**, `Authorization` set only if `endpoint.host` equals the configured host, response size cap, no redirects (`http.client` already does not follow; assert 3xx is an error), no proxy variables read. The class has no method that takes a verb: the only way to write is a different class (the private hub's), which keeps "write refused to any Server address" structural, not a check.

Registrar and Predictor need the same logic but cannot import Analysts: copy a smaller `registrar/serverurl.py` (the Registrar keeps its own tests).

### 3.2 Per client

| Client | Change | Keep |
| :--- | :--- | :--- |
| C1 `config` | add settings `<service>_url` for `datafeeder`, `newsfeeder`, `screener`, `serverhub` stored in the person's config (politics, no code default; unset = the client says "no Server URL set" and does nothing, WR4), and keep the loopback port form as the Mode L fallback **only when no URL is set and no container flag is set**. Add `SERVER_SERVICES = ("datafeeder","newsfeeder","screener","serverhub")` kept apart from `PRIVATE_SERVICES = ("eventhub",)`. | `service_url("eventhub")` stays the private hub, loopback only, with the 8704/8804 refusal (`config.py:73-76`) |
| C2 `study.Feeder` | take a `ServerEndpoint`; compose `endpoint.path("/v1/bars/...")`; HTTPS context | GET only, size caps, error text without the token |
| C3 `CountsClient` | same | same |
| C4 `wakerd.Hub` | split into `Hub(role="private")` (unchanged: http, loopback, port required, `wakerd.py:59-60`) and `Hub(role="server")` (endpoint: https, host, prefix `/eventhub`; GET any, `POST /v1/cursor` only) | stream, cursor, backoff logic unchanged; `local-eventhub.md` section 6 |
| C5 `idea._conn` / `_call` | **no change**: stays private-only, loopback `http`. Add a test that the private hub URL cannot be an `https` URL or have a prefix. | the whole guard |
| C6 `mcp_server.check_loopback` | rename to `check_endpoint(service, url)` with two rules: private services (`eventhub`) loopback only as now; Server services via `parse_server_url`. `RestClient` creates `httpx.Client(verify=<ssl context with the optional CA>, trust_env=False, follow_redirects=False)` (explicit `verify=` because `trust_env=False` ignores `SSL_CERT_FILE`) | tools are GET only; a test per route stays (`mcp_server.py:88-98`) |
| C7 `cli._mcp` | flags `--<service>-url` accept Server URLs for Server services; help text updated; default from the configured Server URL | `--eventhub-url` stays loopback only |
| C8 Registrar `prices` | add: refuse redirects (a custom `HTTPRedirectHandler` that raises), keep `https` any host, keep plain `http` only for loopback or an explicitly allowed gateway host; optional CA file `DATAFEEDER_CA_FILE` | proxy env off (`prices.py:110`) |
| C9 Predictor `pit` | add the **same host rule as C8** (plain `http` only for loopback or the gateway allow list), refuse redirects, optional CA; reuse a shared helper copied from `prices.py` | nothing else |

### 3.3 The private-event guard: keep and strengthen

Where it is enforced today:
- `config.assert_private_hub`: refuses any URL whose port is 8704 or 8804, "a function of the address only" (`Analysts/src/analysts/config.py:86-94`; constant at `config.py:27`).
- Called before every write: `idea._call` (`idea.py:157-158`), `wakerd.Hub.request` for non-GET (`wakerd.py:70-71`).
- `service_url("eventhub")` refuses 8704/8804 as the private hub (`config.py:73-76`).
- `Analysts/tests/test_private_events.py` fails on any new HTTP write site and on a mention of the Server hub's ports outside `config.py` (`Analysts/CLAUDE.md` Rules).

Why it must change for Mode R: (1) The Server hub through the Proxy is `https://<server>/eventhub` on the Proxy's port, not 8704, so a port list would let a write to the Server hub through. (2) The Waker's cursor ack is a `POST` to the Server hub and today it is refused (`wakerd.py:70-71` + port 8704). The replacement is a **structural** guard:
1. A write capability exists only on `Hub(role="private")` and `idea._call`, which accept only a loopback `http` URL (`wakerd.py:59-60`, `idea.py:151-152` unchanged). They have no code path to an `https` or prefixed URL.
2. `Hub(role="server")` and every `ServerEndpoint` helper can only `GET`, except `POST /v1/cursor` on the `serverhub` endpoint with a body of at most 1 KiB, whitelisted by method and route before the socket opens, independent of address.
3. Config load rejects a private hub URL equal to any Server URL, and a Server URL that is loopback on the private hub's port (8714).
4. Keep the port constants as defence in depth, plus a new test class: for every Server URL form (`https://h/eventhub`, `http://127.0.0.1:8704`, `http://host.docker.internal:8704`, an IPv6 and a percent-encoded variant) `idea._call("POST", "/v1/events")` and `Hub(role="server").request("POST", "/v1/events")` both fail before a socket (`no_socket` fixture, `test_private_events.py`).
5. The Registrar's future private publisher (W7 to W6) gets the same structure, plus a test that it refuses non-loopback and https.

### 3.4 Mode L from a container

`http` to a non-loopback hostname is currently refused by C2 to C6 and C8. If the owner accepts option A of `containers.md` section 6 on macOS, the client rule becomes: `http` allowed to **exactly one configured host name** (`host.docker.internal`) given by the person in config (`server_http_hosts`, default empty), never to an IP literal range, and only for Server GET endpoints (never the private hub). Risk to state: the token crosses the Docker Desktop VM in clear on the same machine. On Linux and WSL2 the recommendation is Mode R with TLS (no `http` exception needed).

### 3.5 Certificates and trust

Verify the Proxy certificate against the system store, plus an optional private CA bundle (`ca.pem`, a secret file, `containers.md` section 5); no `verify=False` anywhere (test greps for it); no `REQUESTS_CA_BUNDLE`/`SSL_CERT_FILE` dependence; hostname must equal the configured host; a token is sent only to the configured Server host (compare the connection's peer name to the endpoint, abort on mismatch); no redirect following; no proxy variables (`trust_env=False`, `ProxyHandler({})`, `http.client` has none).

## 4. Tests to write first (all offline; a loopback TLS test server with a throwaway CA)

| ID | Test |
| :--- | :--- |
| R1 | `parse_server_url`: accepts `https://h:443/datafeeder`, rejects userinfo, query, fragment, `..`, empty host, `ftp`, `http` to a non-loopback host unless in the allow list |
| R2 | `study.Feeder` against a local HTTPS server with prefix `/datafeeder`: request line is `/datafeeder/v1/bars/NVDA?...`; the `Authorization` header present; hostname mismatch fails; wrong CA fails; a 302 is an error and the token is not sent to the redirect target |
| R3 | same for `CountsClient`, `levels` and `radar` entry points (they share `study.Feeder`, assert they all go through it) |
| R4 | MCP: tool call over HTTPS with prefix; `trust_env=False` still honours the explicit CA; private service `eventhub` still refuses non-loopback; adapt the three assertions at `test_mcp_server.py:324-329` and add the Server forms |
| R5 | Registrar `prices` and Predictor `pit`: a 302 to another host does not carry the `Authorization` header (fails today; fix with the redirect-refusing handler); plain `http` to a non-loopback host is refused in **both** (pit currently allows it) |
| R6 | private-event guard matrix of 3.3 item 4, plus: private URL equal to a Server URL refused at config load |
| R7 | no write verb exists on the Server client classes (introspection test: the class has no attribute that accepts a method string) |
| R8 | Mode L container: `http://host.docker.internal:8703` accepted only when listed in `server_http_hosts`, rejected otherwise, never accepted for the private hub |
| R9 | URL convention: a base with a trailing `/v1` and one without both resolve to the same request line in every client (Analysts and Registrar) |
| R10 | token destination: a unit test asserts the token is never sent when the connection's host differs from the endpoint's host |

## 5. Order of work

R1 and the shared helper; C2/C3 (all Feeder users move together); C6/C7; C4 with `local-eventhub.md`; C8/C9 hardening (small, independent, can ship first because it removes a real token-leak risk even in Mode L); then compose and container tests. Nothing here needs the Proxy to exist: a loopback TLS test server proves each client.

## 6. Not verified

Whether `urllib` copies `Authorization` across a redirect in the Python 3.12 used (standard-library behaviour recalled, to be proven by R5, not run here); the `httpx` behaviour with `trust_env=False` and a custom `verify` context on the pinned `httpx==0.28.1` (`Analysts/requirements.lock`); any client against a real Proxy.
