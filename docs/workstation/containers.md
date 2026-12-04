# Workstation containers: `finn-workstation` and `finn-pg`

**Authority:** design.md v2.0 section 5.1 (packaging rules), 5.4 (IF-W7, IF-W10, IF-W14), 5.5 (WR1, WR2, WR5), 5.6 (required work and unverified items), 3 (Modes L and R), 4.4 (R5). This document adds detail and changes nothing in the blueprint. Where it finds a hole in the blueprint it says so and lists it in `README.md` (gaps). Status: design v0.1, 2026-12-02. Nothing here is built or run. Docker was not running on the machine used for this review (`docker info` failed to reach the daemon), so every networking statement below is marked VERIFY and comes with a test.

Convention: `file:line` cites are to the repos under `/Users/<user>/FinnancialDaemon/`, read-only, checked 2026-12-02.

## v2.0 amendment (Annex A, 2026-12-04)

Read with the sections below; where they differ, `design.md` v2.0 section 5.1 wins. Status: v0.2 (v0.1 was 2026-12-02).

1. **Contents of `finn-workstation`:** W1, W5, W6, W7, W8, W9, W10, W11 and **W13 Operator Tools**. **W4 (the Toolkit) is not in the image.** The Analyst and Counsel are not on the Workstation.
2. **Venvs and refs:** drop `/opt/venv/analysts` and the build argument `ANALYSTS_REF` for the Toolkit; W13 and the Waker/Alerts code are built from the repository that receives them under Annex A (**the repo is the owner's decision when the Analysts split is done**; until then the build argument may still name `Analysts` at a commit that has the retired parts removed).
3. **Volumes:** `events-local`, `workspace`, `registrar-home`, `registrar-pgdata` (the last on `finn-pg`). **`analysts-home` is retired** with the Toolkit's store (`analysts.db`, notes, waker tables). The Waker's rules and audit and W13's small state need a home: **proposed: they live under `registrar-home` or a fifth declared volume `finn-state`; the blueprint lists three volumes for `finn-workstation`, so a fifth volume is a blueprint question (open item O1).**
4. **Secrets files** (section 4): now **seven tokens** per user (`datafeeder`, `newsfeeder`, `screener`, `registrar`, `desk`, `eventhub-waker`, `eventhub-alerts`); the read tokens go to W13, W7, W9 and the Predictor; the two EventHub tokens to W5 and W10 respectively (D18). **No LLM credential of the Desk or any Server credential is ever on the Workstation.** The user's own LLM credential for the Operator belongs to the agent host, not to the image.
5. **Commands in tests** that name `analysts idea submit`, `analysts thesis list`, `analysts mcp` become `finn submit`, `finn mcp` and the `registrar` equivalents; T-N7 (the loopback guard) tests that `finn submit` refuses to send to the **private** hub URL as if it were the Server and that nothing but IF-B3, IF-B4 and IF-B7 is ever written to a Server address (WR3).
6. **Hole H2 and the spool** (Placement A) are unchanged: the Waker wakes the **Operator** only, through the spool directory and the host runner (D15).
7. **Approval log (WR12):** the shims and Registrar write commands refuse without a successful write to `approvals`; `registrar_release` (a human-only release barrier in the single-box design) has **no role on the Workstation in v2.0**: the release of a held Counsel verdict is the Desk's run job on the Server, so the Workstation database has no `release` role to protect (G-12 closed on this side).
8. **Open item O1** (above, volumes). **O2:** whether the Workstation needs a `gate` cache of `GET /registrar/v1/gate`; proposed no (read on demand, frozen into each decision).

## 1. What the two containers hold

| Container | Holds | Long-lived processes | State |
| :--- | :--- | :--- | :--- |
| `finn-workstation` | W1 (kit files), W4 Analysts Toolkit, W5 Waker, W6 Local EventHub, W7 Registrar CLI, W8 Predictor, W9 (module of W7), W10 Local Alerts, W11 Scheduler | PID 1 init, then exactly: W11 Scheduler, W5 Waker, W6 Local EventHub, W10 Local Alerts (design 5.1 rule 4) | volumes `analysts-home`, `events-local`, `workspace`; read-only secrets |
| `finn-pg` | W12 PostgreSQL 16 | `postgres` | volume `registrar-pgdata` |

The agent host and the LLM provider are not in either container unless the user chooses Placement B (section 9).

## 2. Images and build

### 2.1 `finn-workstation`

- **Base:** `python:3.12-slim-bookworm`, pinned by digest (never by tag alone). Python 3.12 is the repos' floor (`requires-python = ">=3.12"` in `Analysts/pyproject.toml:11`, `EventHub/pyproject.toml:11`, `Registrar/pyproject.toml:11`).
- **One virtualenv per component**, as the repos do (RULES G1): `/opt/venv/analysts`, `/opt/venv/eventhub`, `/opt/venv/registrar`. Three venvs because the repos pin independently (`Analysts/requirements.lock`, `Analysts/requirements-mcp.lock`, `EventHub/requirements.lock`, which pins tests only: the EventHub runtime is the standard library). Console scripts are linked into `/usr/local/bin` as `analysts`, `eventhub`, `registrar`, `predictor`.
- **Pins:** design 5.1 rule 7 says images are built from the repositories' pinned lock files. The Registrar has no lock file: its only dependency is the direct pin `psycopg[binary]==3.3.8` (`Registrar/pyproject.toml:12`) and `pytest==9.1.1` for tests. A transitive pin file must be generated and committed in the Registrar repo before the image can claim reproducibility (gap G-13 in README).
- **Source copy:** the build copies the repos at a git commit (build argument `ANALYSTS_REF`, `EVENTHUB_REF`, `REGISTRAR_REF`, each a full commit SHA) and records them in `/etc/finn/build-info.json` (SHAs, lock hashes, build date). `finn-workstation status` (IF-W17) prints this file.
- **Multi-stage build:** stage 1 builds wheels from the locks with `pip wheel --require-hashes` where hashes exist; stage 2 installs the wheels with `--no-index`. Final image has no compiler, no `git`, no `pip` cache, no `docker` CLI.
- **User:** `finn` (uid/gid 10001), no login shell, no sudo, no setuid binaries (`find / -perm /6000` must print nothing in the build test).
- **Entry point:** `/usr/local/bin/finn-init` (a ~100-line supervisor, Python stdlib; do not use `tini` plus shell loops, because the blueprint requires exactly four long-lived processes and crash policy). Behaviour: start W6, wait for `GET /v1/health` on 8714, start W11, W5, W10; restart a crashed child with exponential backoff capped at 60 s, never more than 5 restarts in 10 minutes (then stay down and report `degraded` in `finn status`); forward SIGTERM and wait up to 30 s (the waker's own stop wait is 30 s, `Analysts/src/analysts/wakerd.py:29`; EventHub's is 15 s, EventHub docs line 312).
- **Extension point for Placement B:** `FROM finn-workstation:<version>` plus a user layer that installs an agent host into `/opt/agent` and drops launcher files in `/etc/finn/launchers.d/`. The base image never contains an agent host. The extension may not change `USER`, add a port, or add a secret path (a documented rule, advisory: nothing in the build prevents it).

### 2.2 `finn-pg`

- **Base:** `postgres:16-bookworm` pinned by digest (blueprint says PostgreSQL 16, section 5.3 W12).
- **Roles:** the Registrar needs **five** roles, not the "separate roles" in general: `registrar_owner`, `registrar_app`, `registrar_ro`, `predictor_app`, `registrar_release` (`Registrar/scripts/create_pg_role.sql:1-24`, DSN variables `Registrar/src/registrar/config.py:12-18`). The existing script is a DBA script that prompts for each password with `\password` (`create_pg_role.sql:48-54`). It cannot run unattended as written.
- **Init script design (new):** `/docker-entrypoint-initdb.d/10-registrar-roles.sh` runs once, only when the data directory is empty (Postgres image behaviour). It reads five password files from `/run/secrets/` (`pg_registrar_owner`, `pg_registrar_app`, `pg_registrar_ro`, `pg_predictor_app`, `pg_registrar_release`), then runs `create_pg_role.sql` with `-v dbname=registrar` **without** `set_password`, followed by `ALTER ROLE ... PASSWORD` statements fed through `psql` stdin from the files so no password appears in argv or an env variable. The SQL file stays the single source of the role list (copied at build from the Registrar repo, hash recorded). Schema, triggers and grants come from `registrar migrate` as `registrar_owner` (comment at `create_pg_role.sql:21-23`); `finn-init`-independent: `registrar migrate` is a one-shot the user runs after first start (`exec finn-workstation registrar migrate`), and the migration 0022 note says the release role's grants need the script re-run after migrate if the role pre-existed (`create_pg_role.sql:19-20`), so the init script must be re-runnable: ship it also as `/usr/local/bin/finn-pg-roles` and document "run after the first migrate".
- **`pg_hba.conf`:** replaced at build: `scram-sha-256` only, `host registrar all <finn-net CIDR>` only, no `trust`, no `local` for non-postgres users from outside. `listen_addresses='*'` is acceptable only because the container has no published port and sits on an `internal` network (section 4). `password_encryption=scram-sha-256`, `ssl` off inside the private network (a documented decision: the only client is on the same internal bridge; turn TLS on if the compose project is ever split across hosts).
- **Resource limits:** `max_connections=40` (five roles with `CONNECTION LIMIT 20` each by default, `create_pg_role.sql:36-37`).
- **No extensions** beyond contrib defaults; TimescaleDB is a Server matter.

### 2.3 Why the DSN cannot simply be a secret file today

WR5 says credentials exist only as read-only secret files. The Registrar reads DSNs from environment variables first, then `KEY=VALUE` lines in `<REGISTRAR_HOME>/secrets/db.env` (`Registrar/src/registrar/config.py:20-33, 68-78`); that file route fits a read-only mounted file (`REGISTRAR_HOME=/home/finn/registrar` with `secrets/db.env` mounted). Two traps:
1. The release DSN is **never** read from `db.env`; it needs `secrets/release.env`, mode 600 and **owned by the user that runs the command** (`config.py:45-65`). Docker/Podman secret mounts are root-owned with mode 0444 unless configured (`uid`, `gid`, `mode` in compose long syntax; Podman supports them, Docker Engine honours them for file-based secrets only in Compose v2.x on Linux, and Docker Desktop mac may ignore them: VERIFY). If it cannot be made 600 and owned by `finn`, `registrar gate release` refuses (the doctor reports FAIL, `config.py:57-62`). Test first (section 11).
2. `registrar gate release` and `registrar order void` need a real terminal (`Registrar/src/registrar/cli.py:82-83, 183-185`; `gate.py:425, 443`). `docker exec` without `-t` makes them refuse. That is a feature (an agent session cannot release), but the compose docs must say "use `docker exec -it`" for those two commands only.
3. Whether `registrar_release` belongs in the same container as the agent-reachable CLI is a trust question: the release barrier exists so no agent can release a held Counsel verdict (migration 0022). If `release.env` is mounted in `finn-workstation`, an agent with a free shell could read it. Recommendation: mount `release.env` **only** into a one-shot `docker run --rm -it` command the user types (profile `ops` in compose, not part of `up`), never into the long-running container. Listed as gap G-12.

## 3. Volumes

| Volume | Mounted in | Path | Holds | Mode | Backup |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `analysts-home` | finn-workstation | `/home/finn/.analysts` (`ANALYSTS_HOME`) | `instances/<name>/analysts.db`, `notes/`, `run/`, `logs/`, `agent-work`, waker rules and audit | rw | yes |
| `events-local` | finn-workstation | `/home/finn/.eventhub` (`EVENTHUB_HOME`) | `instances/local/events.db`, `eventhub-auth.db`, logs | rw | yes (SQLite online backup, never a file copy of a live database) |
| `workspace` | finn-workstation (rw), host bind (Placement A reads) | `/workspace` | generated Operator Kit files (IF-W11), the optional wake spool (section 9) | rw | no (regenerable), except `notes` if the user keeps notes here |
| `registrar-pgdata` | finn-pg | `/var/lib/postgresql/data` | the journal | rw | yes (`pg_dump`) |
| `registrar-home` (new, **not in the blueprint**) | finn-workstation | `/home/finn/registrar` (`REGISTRAR_HOME`) | bundle archives, `bundles/`, `nightly` receipts | rw | yes |

`registrar-home` is a blueprint gap (G-14): the blueprint lists three volumes for `finn-workstation`, but the Registrar archives bundles by SHA-256 under its home (`Registrar/docs/registrar.md` guard G7 "bundles archived by SHA-256") and `nightly.sh` keeps bundles and receipts under `BUNDLES_DIR` (`Registrar/scripts/nightly.sh:6, 18, 22`). Without a volume they vanish on container recreation. Options: add a fourth volume (recommended) or mount it under `analysts-home` (rejected: mixes owners, WR1 "no component reads another's files").

All volumes are named volumes, not host bind mounts, except where stated. `docker volume` data stays inside the Docker VM on mac, which is why Placement A needs the wake spool as the single bind mount (section 9).

## 4. Network rules

- Two networks in compose: `finn-internal` (`internal: true`, no external route) containing both containers; and `finn-egress` (normal bridge) containing only `finn-workstation`. `finn-pg` is on `finn-internal` only: it has no route out and no published port (W12 rule).
- `finn-workstation` publishes **no** ports (5.1 rule 6). W6 listens on `127.0.0.1:8714` **inside** the container (EventHub refuses any other bind: `EventHub/src/eventhub/daemon.py:3, 20`), which means nothing else, not even `finn-pg`, can reach it. That is exactly the blueprint's "never published outside the container".
- **Egress allow-list:** Docker has no per-host egress policy. The blueprint's "outbound only to the Server base URLs, the user's LLM endpoints and the user's notification endpoint" (5.1 rule 6) is therefore **not enforceable by the container runtime alone**. Options, in increasing strength:
  1. Advisory: document it; the components only dial configured URLs.
  2. Enforced on Linux/WSL2: host `nftables`/`iptables` rules in the `DOCKER-USER` chain matching the `finn-egress` bridge subnet, allowing only resolved IPs (brittle for CDN-fronted LLM endpoints).
  3. Enforced everywhere: an egress proxy container (squid or tinyproxy with a domain allow-list) on `finn-internal`, with `finn-workstation` forced through `HTTPS_PROXY`. Conflicts with the clients' "no proxy variables" rule (`proxy.md` section 7 last row; `Analysts/src/analysts/mcp_server.py` `trust_env=False`, `Registrar/src/registrar/prices.py:110` `ProxyHandler({})`). A third container also violates "two containers, no more" (5.1 rule 3).
  Recommendation: ship option 1 now and option 2 as an optional host script `deploy/egress-lock.sh` for Linux/WSL2; record that enforcement is advisory on Docker Desktop mac. Gap G-11.
- **DNS:** use the host's resolver; no `extra_hosts` except the Mode L gateway entry (section 6).

## 5. Secrets as mounted files

Secret files (compose `secrets:` with `file:` sources on the host in a directory the user owns, mode 700, files 600; mounted read-only at `/run/secrets/<name>`):

| Secret file | Consumer | Maps to |
| :--- | :--- | :--- |
| `datafeeder.token`, `newsfeeder.token`, `screener.token` | W4, W7, W8 | read tokens, `Analysts/src/analysts/config.py:58-61` (`secrets/<service>.token`) |
| `serverhub-waker.token`, `serverhub-alerts.token` | W5, W10 | the user's `eh_` tokens for the Server hub. Two files because the cursor identity is the token name (EventHub docs line 140 "a consumer that needs two independent positions uses two tokens"); the blueprint's "one token per user per service" (4.7) gives only one: gap G-3 |
| `localhub-waker.token` (read,ack), `localhub-<source>.token` (publish, one per source) | W5; W4, W7, W11 | private hub tokens, created at the **local** EventHub CLI inside the container |
| `db.env` (four non-release DSNs), `pg_*` password files | W7, W8; finn-pg init | section 2.3 |
| `ca.pem` (optional) | all Server clients in Mode R | private CA of the Server owner |
| `ntfy.url`, `webhook.url` | W10 | notification endpoints (they embed a topic or secret) |
| LLM credentials | not here unless Placement B | the agent host's own business |

Token files must be mode 600 for the readers to accept them: `wakerd.read_token` rejects group/other bits (`Analysts/src/analysts/wakerd.py:43-45`) and so does `idea.read_token` (`idea.py:139`). A read-only bind mount with mode 0444 therefore **fails closed**. Compose must set `mode: 0400` and `uid: 10001` for each secret (long syntax); Docker Engine on Linux honours that, Docker Desktop mac historically did not (VERIFY, test T-C3). If a platform cannot, the entrypoint copies the files to a tmpfs at `/run/finn-secrets` (mode 700 dir, files 400, owned by `finn`) and the components use that copy. The tmpfs copy is the portable fallback and is what I recommend as the **default** (one code path on every platform), with the original mount kept read-only and root-readable only.

Secrets never appear in the environment: the Waker already strips env names containing `TOKEN`, `DSN`, `SECRET`, `PASSWORD`, `PASSWD`, `CREDENTIAL` from launcher children (`Analysts/src/analysts/waker.py:316-321`) but the Registrar and Toolkit read `REGISTRAR_DSN` from the environment if set (`config.py:78`), so compose must not set it.

## 6. Reaching the Server in Mode L: the host-loopback problem

### 6.1 The problem

In Mode L every Server daemon binds `127.0.0.1` on the host and refuses any other bind (design R5; EventHub `daemon.py:20`). A container, by construction, has its own loopback. Inside `finn-workstation`, `127.0.0.1:8703` is the container itself. The clients also insist the URL host be loopback (section "clients" in `clients-for-mode-r.md`): `study.py:223`, `wakerd.py:59`, `mcp_server.py:125`. So `http://host.docker.internal:8703` is refused by the clients today even if the network path existed. Two problems, two fixes: the network path (this section) and the client rule (`clients-for-mode-r.md`).

### 6.2 Options by platform

| # | Option | Docker Desktop mac | Docker Engine Linux | WSL2 (Docker Desktop WSL backend) | WSL2 (Engine installed inside the distro) | Cost against the blueprint |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| A | `host.docker.internal` (Desktop provides it) or `extra_hosts: host.docker.internal:host-gateway` | **Expected to work**, including services bound to the host's `127.0.0.1`, because Desktop's proxy dials the host loopback (documented Desktop behaviour; VERIFY T-N1) | `host-gateway` resolves to the docker0 gateway (172.17.0.1 or the compose network gateway). A service bound only to host `127.0.0.1` is **not reachable** (the kernel does not route to loopback from a bridge, `route_localnet` is off) | `host.docker.internal` resolves to the **Windows** host, not to the Server running inside a WSL distro. Reaches the Server only if the Server is on Windows or WSL mirrored networking shares loopback (VERIFY) | as Linux | none on mac; unusable on Linux |
| B | `network_mode: host` | Desktop 4.34+ has host networking as an opt-in, and it applies to the VM, not the mac: unreliable (VERIFY) | works; container shares the host loopback | not meaningful | works | **Breaks 5.1 rule 6** (no published ports, network isolation), puts W6's 8714 on the host loopback visible to every host process and colliding with a host EventHub on the same port, gives `finn-pg` nothing. Reject |
| C | A relay on the host bound to the bridge gateway IP (socat or a tiny forwarder) per Server port | works but unnecessary | works | works for engine-in-distro | works | **Adds a network listener on the Server host**, contradicts R5/P1 ("only the Proxy listens"), and every container on the bridge can use it. Needs an owner decision. Reject as default |
| D | Unix domain sockets | no (daemons are TCP only) | no | no | no | would need a change to every daemon: no |
| E | `ssh -L` from the container to the host (`sshd` required) | works, heavy | works | works | works | needs an sshd and a key in the container; adds a credential; reject |
| F | Podman rootless with `pasta` `--map-host-loopback` (or `slirp4netns:allow_host_loopback=true`) giving `host.containers.internal` -> host loopback | Podman machine on mac: gvproxy maps `host.containers.internal`; loopback reachability VERIFY | works for rootless Podman only | n/a | rootless Podman in the distro: works | none on the blueprint (Podman is allowed by 5.1 rule 1); still needs the client-URL change |
| G | **Mode R on one machine:** run the Proxy (S6) on the Server host bound to a private address (Linux: the docker bridge gateway; WSL2: the distro address) with TLS, and treat the Workstation as remote | works too (Proxy on the mac) | **works with no blueprint deviation** (the Proxy is the one listener allowed) | works | works | The blueprint says Mode L has **no Proxy** (section 3 table, 4.11 "no Proxy"). Using G on Linux for a same-machine Workstation is Mode R in all but name; costs a certificate and the not-yet-built Proxy |

### 6.3 Recommendation

1. **macOS (this Mac, Docker Desktop or Podman machine): option A** (`host.docker.internal`, with `extra_hosts: ["host.docker.internal:host-gateway"]` kept in compose so the same file also carries the entry on Linux; harmless on Desktop). It needs the Workstation client change from `clients-for-mode-r.md` (a Mode L client rule: `http` allowed to the single configured gateway hostname when it is the declared container gateway; see that document, section 3, "mode L container hostnames").
2. **Linux and WSL2 (Engine in the distro): option G.** Do not try to make the loopback-bound daemons reachable. Install the Proxy and use Mode R URLs with a private CA. This is the only option that keeps R5 true without an owner exception. It means the Linux/WSL2 same-host case needs the Proxy built first (build step 5 in design 12).
3. **WSL2 + Docker Desktop WSL backend:** treat as Linux (option G) unless T-N4 proves mirrored networking makes option A work.
4. Option C is a documented fallback **only if the owner records an explicit exception** to R5 (loopback of the Server host's bridge gateway only, firewalled to the compose subnet). Not recommended; raised as G-1.

### 6.4 How to verify (write these first; they are the acceptance tests of this document)

All run on the Server machine with the real DataFeeder on `127.0.0.1:8703` and a read token in `/tmp/df.token` (mode 600); no secret printed.

- **T-N1 (mac, option A):** `docker run --rm --add-host host.docker.internal:host-gateway -v /tmp/df.token:/t:ro curlimages/curl -sS -o /dev/null -w '%{http_code}\n' -H "Authorization: Bearer $(cat /t)" http://host.docker.internal:8703/v1/health` must print `200`. Then the negative control: stop DataFeeder (`findaemon stop data`) and expect connection refused (proves it reaches the real daemon, not a stub). Also run from a container on a **user-defined** compose network, because Desktop behaviour can differ between the default bridge and user networks.
- **T-N2 (Linux, option A must fail):** same command; expected `000` (connection refused/timeout). If it prints 200 the daemon is not loopback-bound: that is a Server defect (R5), report it.
- **T-N3 (Linux/WSL, option G):** from the container `curl --cacert /run/secrets/ca.pem https://<proxy-address>/datafeeder/v1/health` returns 200, and `curl http://<proxy-address>/...` fails (P3, TLS mandatory).
- **T-N4 (WSL2 + Desktop):** run T-N1; record which of {Windows host, WSL distro} answers by stopping DataFeeder inside the distro and re-running.
- **T-N5 (private hub isolation, all platforms):** from the host, `curl http://127.0.0.1:8714/v1/health` must fail (refused) and `docker port finn-workstation` must print nothing.
- **T-N6 (no egress to the Server's write routes):** from the container, `POST` to the Server hub events route with a read token must fail (client guard) and, in Mode R, return 403 `route_not_allowed` at the Proxy (proxy.md section 6).
- **T-N7 (loopback guard still holds):** `docker exec finn-workstation analysts idea submit ...` with the Server hub URL configured as the private hub is refused before a socket opens (reuses `Analysts/tests/test_private_events.py`).

Record the result per platform in `containers.md` (this file) section 12 when run; do not rely on the "Expected to work" entries until then.

## 7. Mode R

Only the base URLs and tokens change (design 3): `https://<server>/<service>/v1` (proxy.md section 2). Container impact:
- Egress to one host and port (443 or the Proxy's port), plus LLM and notification endpoints.
- A CA bundle if the Proxy uses a private CA (`ca.pem` secret); clients must verify against it and the system store (proxy.md section 7 last row; not built, `clients-for-mode-r.md`).
- Time: the SSE stream is long-lived; the Proxy's idle timeout is at least 60 s and EventHub heartbeats every 15 s (proxy.md section 6 rule 4), and the waker's read timeout is 3x the heartbeat, 45 s (`wakerd.py:28` and `Waker.__init__`, `wakerd.py:118`), so a Proxy that buffers or idles below 45 s breaks the Waker. Include in Proxy tests (proxy.md section 9 already lists "SSE survives 60 seconds idle").
- No change to W6, W12 or any volume.

## 8. Hardening checklist (maps to design 5.1 rule 6)

| Requirement | How in compose | Enforced by | Verify |
| :--- | :--- | :--- | :--- |
| non-root | `user: "10001:10001"` | runtime | `docker exec finn-workstation id -u` = 10001 |
| read-only root filesystem except declared volumes | `read_only: true`; `tmpfs: /tmp, /run, /home/finn/.cache` (size-capped, `noexec`) | runtime | `docker exec finn-workstation touch /x` fails |
| no published ports | no `ports:` key | compose lint (test) | T-N5 |
| no Docker socket | no mount of `/var/run/docker.sock` | compose lint (test) | `docker inspect` Mounts |
| no host paths beyond declared volumes | only the `workspace` wake-spool bind (section 9) | compose lint | lint rejects other binds |
| secrets as read-only files, not env or image | `secrets:` plus tmpfs copy | runtime plus test that the image history and `docker inspect` Env contain no token pattern | `docker history`, `docker inspect` |
| capabilities | `cap_drop: [ALL]`; `security_opt: [no-new-privileges:true]` | runtime | `capsh --print` |
| resources | `pids_limit: 256`, `mem_limit`, `cpus` (user's numbers, no default in the repo: WR4/D2; the compose file ships them commented with an "example, not a recommendation" label) | runtime | `docker stats` |
| seccomp | runtime default profile | runtime | n/a |
| healthcheck | `finn status --quiet` (IF-W17), 30 s | runtime | `docker inspect` Health |
| log driver | `json-file` with `max-size`, never logs bodies | runtime | n/a |

A hardening test is a pure file test: parse `compose.workstation.yml` and fail on any `ports`, `privileged`, `network_mode: host`, docker.sock mount, `env_file`, or `environment` key whose name matches the secret-name pattern used at `waker.py:316-321`.

## 9. How the agent reaches the container (placements) and the two holes

**Placement A:** the agent host on the user's machine calls `docker exec -i finn-workstation analysts ...` (IF-W10). Observations from the code:
1. The permission text used today is command text: `Bash(analysts thesis list *)` in `Operator/.claude/settings.json` and the deny/allow strings in `Analysts/deploy/launchers/analyst_launcher.sh:46-47`, `Analysts/agents/analyst.md`. A host command `docker exec finn-workstation analysts thesis list` would match none of them. Solution (detailed in `agent-interface.md` section 4): host shims named `analysts` and `registrar` on the PATH that `exec docker exec -i [-t] -e ANALYSTS_WAKE_PROFILE=<profile> finn-workstation <name> "$@"`, so existing allow-lists keep working unchanged.
2. **Hole H1 (blueprint):** Placement A needs the agent host's user to run `docker exec`, i.e. to hold access to the Docker socket (or an equivalent). WR2 says an agent holds no Docker socket. These contradict unless a restricted launcher is used; even then a free shell on the host user can run `docker exec finn-workstation sh`. The allow-list stays **advisory** at the host (see `agent-interface.md` section 6). Gap G-5.
3. **Hole H2 (blueprint):** the Waker (inside the container) must start an agent host session (IF-W3, "a user-set command started with the prompt on stdin"). In Placement A the agent host is **outside** the container, and the container has no Docker socket, no published port and no host path. There is no way for the Waker to start it. Design 5.1 rule 5 only says Placement B runs the launcher in the container; it is silent on how A is woken. Proposed (needs an owner decision, G-6): the launcher inside the container writes the prompt to a spool file `/workspace/wake-spool/<wake_id>.prompt` (mode 600) and exits 0 only after a host-side runner `finn-wake-runner` (tiny script outside the system, user-owned, optional) has renamed it to `.taken`; the host runner executes the user's agent command with the prompt on stdin. The spool dir is the one host bind mount. Exit status, timeout and cost audit stay in the Waker (`run_launcher` waits for the launcher exit, `waker.py:316-351`), so the launcher must block until the host runner reports back via `<wake_id>.done` with an exit code. The `workspace` volume therefore becomes a bind mount for the spool subdirectory.

**Placement B:** user layer image with the agent host; the launcher is local; env scrub and tokens as above; the agent host's own LLM key must be mounted as a file (user's secret) and is **inside the same container** as the token files: with Placement B the "agent holds no token file" half of WR2 cannot be enforced by container boundaries, only by file modes (agent host run as a second user `agent` uid 10002 without read access to `/run/finn-secrets`, which `finn-init` can do by starting the launcher process under that uid). Recommend this split-user design for B. Gap G-7.

## 10. Compose file outline (`compose.workstation.yml`, to be written; this is the contract)

```yaml
name: finn
x-common: &common
  restart: unless-stopped
  security_opt: ["no-new-privileges:true"]
  cap_drop: [ALL]
  read_only: true
  logging: {driver: json-file, options: {max-size: "10m", max-file: "3"}}
services:
  finn-pg:
    <<: *common
    container_name: finn-pg
    image: finn-pg:${FINN_VERSION}          # built from postgres:16-bookworm@sha256:...
    user: "999:999"
    networks: [finn-internal]
    volumes: [registrar-pgdata:/var/lib/postgresql/data]
    tmpfs: ["/tmp", "/run/postgresql"]
    secrets: [pg_registrar_owner, pg_registrar_app, pg_registrar_ro, pg_predictor_app, pg_registrar_release]
    healthcheck: {test: ["CMD", "pg_isready", "-U", "registrar_ro", "-d", "registrar"], interval: 30s}
    # no ports, no env passwords
  finn-workstation:
    <<: *common
    container_name: finn-workstation   # fixed: IF-W10 commands name it (docker exec -i finn-workstation analysts mcp)
    image: finn-workstation:${FINN_VERSION}
    user: "10001:10001"
    depends_on: {finn-pg: {condition: service_healthy}}
    networks: [finn-internal, finn-egress]
    extra_hosts: ["host.docker.internal:host-gateway"]   # Mode L, mac only; remove in Mode R
    volumes:
      - analysts-home:/home/finn/.analysts
      - events-local:/home/finn/.eventhub
      - registrar-home:/home/finn/registrar
      - workspace:/workspace
      # Placement A only: - ${FINN_WAKE_SPOOL}:/workspace/wake-spool
    tmpfs: ["/tmp", "/run", "/home/finn/.cache"]
    secrets: [datafeeder_token, newsfeeder_token, screener_token, serverhub_waker_token, serverhub_alerts_token, registrar_db_env, ca_pem, ntfy_url]
    environment: {FINN_MODE: "L", FINN_SERVER_BASE_DATAFEEDER: "...", ...}   # URLs only, never secrets
    healthcheck: {test: ["CMD", "finn-status", "--quiet"], interval: 30s}
  # one-shot, not part of `up`:
  finn-release:
    profiles: ["ops"]
    image: finn-workstation:${FINN_VERSION}
    entrypoint: ["registrar", "gate", "release"]
    stdin_open: true
    tty: true
    secrets: [registrar_release_env]
networks:
  finn-internal: {internal: true}
  finn-egress: {}
volumes: {analysts-home: {}, events-local: {}, registrar-home: {}, workspace: {}, registrar-pgdata: {}}
secrets:  # file: sources on the host, mode 600, outside every repo (RULES E3)
  datafeeder_token: {file: ${FINN_SECRETS}/datafeeder.token}
  # ...one entry per secret in section 5
```

Compose rules enforced by test: the lint in section 8; image digests present; every `secrets:` entry referenced; no `${...}` that expands to a secret value.

## 11. Tests to write first

| ID | Test | Kind |
| :--- | :--- | :--- |
| T-C1 | compose lint (section 8): no ports, no socket, no host path except the spool, no secret-named env, `read_only`, `cap_drop ALL`, digests pinned | pure file test, runs offline |
| T-C2 | image build is reproducible enough: build twice, `pip freeze` per venv identical; `find / -perm /6000` empty; no `git`, `pip` cache or compiler | container test |
| T-C3 | secret modes: inside the container `stat -c %a %U` of each secret path is `400 finn`; `wakerd.read_token` accepts them; platform-specific skip with reason | container test (per platform) |
| T-C4 | `finn-pg` init: empty data dir -> five roles exist, none superuser/createdb/createrole, `registrar migrate` as owner succeeds, `registrar doctor` all PASS, `registrar_app` cannot UPDATE or DELETE (append-only grants) | container test |
| T-C5 | restart behaviour: kill each of the four processes; `finn-init` restarts with backoff; `finn status` shows `degraded` after 5 restarts | container test |
| T-C6 | W6 reachable only from inside: T-N5 | container test |
| T-C7 | no-TTY refusals: `docker exec -i ... registrar order void ...` exits 1 with `REFUSED`; `-it` works | container test, reuses `Registrar/src/registrar/cli.py:183-185` behaviour |
| T-N1..N7 | networking, section 6.4 | per platform |

## 12. Upgrade and backup of volumes

**Upgrade (code):** images are immutable; upgrade = pull or build the new tag, `docker compose up -d` (recreates containers, volumes survive). Order: (1) `registrar-home` and `registrar-pgdata` backup (below), (2) bring down `finn-workstation` (graceful: waker finishes or is interrupted, which the Waker audits as `interrupted`, `waker.py:344`), (3) update `finn-pg` image if the minor changes (never a major without `pg_dump`/restore; a PostgreSQL major change is a dump and restore into a fresh `registrar-pgdata`), (4) start both, (5) run `registrar migrate` (owner DSN from a one-shot) then `registrar doctor`, (6) `analysts` store migrations run on open (the working copy adds columns idempotently: `waker_store.py:31`), (7) EventHub schema `user_version` check (`store.py` `SCHEMA_VERSION = 1`). Rollback = previous tag plus the pre-upgrade backup; migrations are forward-only, so rollback after `registrar migrate` needs the pg restore.

**Backup:** one command outside the system (design 5.3 W12 "dumped by the user's backup command"). Per volume:
- `registrar-pgdata`: `docker exec finn-pg pg_dump -U registrar_ro -Fc registrar > registrar-YYYYmmdd.dump` (the `ro` role cannot damage anything, and the dump contains the journal only). The `backup` role of the Server does not exist here.
- `analysts-home`: SQLite online backup via `docker exec finn-workstation python -m sqlite3`-style `.backup` of `analysts.db` and the waker tables (they are in the same file), plus `notes/`. Never `cp` a live SQLite file.
- `events-local`: `sqlite3 .backup` of `events.db` and `eventhub-auth.db` (the Server's `sqlite_backup.py` in `InfraSetup/deploy/` is the pattern to reuse; it is a Server script, copy the approach, do not call it).
- `registrar-home`: `tar` of bundles (immutable files, safe to tar live).
- Secrets: the user's own secret manager; never inside a backup of volumes.
- Restore test (T-C8): restore into empty volumes, `registrar doctor` all PASS, `analysts thesis list` equals the pre-backup list, the Waker resumes from its stored cursors (cursor is in the hub, the waker's local `acked` is re-read at start, `wakerd.py:211-229`).

## 13. What is not verified

Everything in section 6 beyond what the code proves; Docker Desktop secret `mode`/`uid` handling; Podman parity; `finn-init` (nothing exists); the five-role init script run unattended; the `registrar-home` volume need beyond the cited docs; whether `pg_dump` with `registrar_ro` captures everything the nightly needs.
