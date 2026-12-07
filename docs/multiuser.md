# Multi-user feeders: a user is a label on tokens

> **v2.1 amendment (2026-12-07, `design.md` v2.1).** A user now has **eight** tokens: the seven of v2.0 plus `<user>.predictor` (`pd_`, scope `read`). `finn user add|list|revoke|rotate|audit` must create and list it. This is an interface change approved by the owner on 2026-12-07 (D44).


Status: spec v0.1, 2026-12-02. Not applied to the blueprint. Does not edit `design.md`. Code facts were read on 2026-12-02 in DataFeeder, NewsFeeder, EventHub and Registrar; nothing was run.

**v2.0 amendment (Annex A, 2026-12-04).** `design.md` v2.0 section 4.7 adopts this spec (D20) with these changes; where they differ, the blueprint wins.
1. **Seven tokens per user, not four:** `<user>.datafeeder` (`read`), `<user>.newsfeeder` (`read:untrusted`), `<user>.screener` (`read`, `request`), `<user>.registrar` (`read`, Registrar-Hub, `rg_`), `<user>.desk` (`submit`, `ds_`), `<user>.eventhub-waker` and `<user>.eventhub-alerts` (`read,ack`; one cursor per consumer, D18). The example `ana.eventhub` becomes two tokens.
2. **Registrar-Hub and the Desk have token stores** (they are Server services now); the Registrar **personal instance** still has none. `finn user add|list|revoke|rotate|audit` therefore drives **six** services' CLIs.
3. **`--ttl` is required with no default** (D19); rotation grace is at most one day.
4. **The Desk's admission check:** creating a `submit` token is refused unless the submission pool can carry one more (`docs/server/desk.md` section 5).
5. **Reserved names** add `desk`, `registrar`, `screener`, `datafeeder`, `newsfeeder`, `eventhub-waker`, `eventhub-alerts`.
6. The per-user quota deferred in section "Per-user quota" is now the Desk's **per-user daily submission quota** (owner's number, no default); the feeders keep per-token rate limits.


## 1. Decision (owner)

- A **user** is a label shared by all of that user's tokens. There is **no user table**.
- Token name = `<user>.<service>`: `ana.datafeeder`, `ana.newsfeeder`, `ana.screener`, `ana.eventhub`.
- An owner-only command `finn user add|list|revoke|rotate NAME` (InfraSetup, built later) runs each service's own `tokens create|revoke|rotate` CLI and writes the Workstation token files. It prints no secret.
- Audit per user = group the existing audit rows by token-name prefix (the part before the first `.`).
- Per-user quota: deferred.
- Consistent with design 4.7 ("one token per user per service, named after the user"; EventHub cursor identity is the token name). The only refinement is the name format `<user>.<service>`, which keeps 4.7 true and needs no blueprint edit. If the owner wants 4.7's wording updated, that is a blueprint revision, not done here.

## 2. Verified facts per service

Registrar has **no token store**. It is only a client: it reads a DataFeeder token from a file (`Registrar/src/registrar/prices.py:3-5`, `:90`). Nothing to change there. Screener does not exist yet; it must copy the same auth module (the feeders and EventHub already copy each other: `EventHub/src/eventhub/auth.py:3`).

Line references: DF = `DataFeeder/src/datafeeder`, NF = `NewsFeeder/src/newsfeeder`, EH = `EventHub/src/eventhub`.

| Fact | DataFeeder | NewsFeeder | EventHub |
| :--- | :--- | :--- | :--- |
| Token string | `df_<id>_<secret>` (`auth.py:118`) | `nf_...` (`auth.py:119`) | `eh_...` (`auth.py:126`) |
| Name rule | `^[a-z0-9][a-z0-9_.-]{0,39}\Z` (`auth.py:27`): lowercase, digits, `_ . -`, first char alnum, **max 40 total** | same (`auth.py:27`) | same (`auth.py:34`) |
| `.` accepted | yes (in the class) | yes | yes |
| Uniqueness | only among **active** tokens: partial unique index `tokens_active_name` (`auth.py:39`, Postgres `pgdb.py:124`) plus a pre-check (`auth.py:203`); a revoked name can be reused | same (`pgdb.py:114`) | same (`auth.py:46`) |
| Scopes (what `ana.*` needs) | `read` (only scope, `auth.py:23`) | `read:untrusted` (default; the only scope the routes accept; `cli.py:943`) | `read,ack` for the Server hub; `publish` needs `--source` and is never for a Workstation (`cli.py:282-283`, design 4.7) |
| `tokens list` shows name | yes, first column `{t.name:20}`, then id, status, scopes, expiry, calls (`cli.py:1235-1237`). Padding, no truncation. Lists revoked and expired too | yes (`cli.py` `_tokens`, same line) | yes, plus `source=` (`cli.py:212-215`) |
| `tokens audit` shows name | yes, column `{r.name or '-':16}` (`cli.py:1244`). Padding, no truncation | yes | yes |
| `tokens audit` filters | CLI exposes only `--failed` and `--limit` (default 50) (`cli.py:1495-1497`). The store has `since` and `token` (exact id or exact name, `auth.py:305-312`) but the CLI does not use them | same | same; **`--limit` keeps the OLDEST rows**, unlike DF/NF which keep the newest (EH `auth.py:339-342` vs DF `auth.py:315`) |
| List by prefix | **No.** No filter on list or audit. Prefix grouping must be done by the caller | No | No |
| Revoke/rotate address | by **id or name**: `_get` tries id first, then name, preferring an unrevoked one (`auth.py:173-181`). A name of 16 hex chars could equal an id; `<user>.<service>` always contains `.` so it cannot | same | same (`auth.py:178-186`) |
| Revoke twice | error "token is already revoked" (`auth.py:299`) | same | same (`auth.py:323`) |
| Rotate | same id, scopes, source; new secret; expiry restarts with the same lifetime; `--grace` keeps the old secret valid up to 1 day (`auth.py:273-294`). **Prints the new token to stdout; no `--file` on rotate** (`cli.py:1229-1231`) | same, but **does not refuse an expired token** (DF does at `auth.py:280-281`; NF lacks it) | same, does not refuse an expired token (`auth.py:304-309`) |
| Create `--file` | refuses if the path exists (`Path.exists`, follows symlinks), `mkdir(parents=True)` with the default umask, then creates the token, then opens `O_EXCL`, mode **0600**, no `O_NOFOLLOW`; prints only name and path (`cli.py:1224-1233`). **If the file write fails after create, the token stays active and was never shown** | same code (`cli.py` `_tokens`) | `os.path.lexists`, parent `mkdir mode 0700`, `O_EXCL|O_NOFOLLOW` 0600, and **on write failure revokes the token** (`cli.py:174-206`) |
| TTL | default 30d, max 90d, `--ttl 30d|12h|90m` (`auth.py:25`, `:76-90`) | same | same |
| Bad-name denial audit | audits the raw name (`auth.py:190`, `_deny(... name=name)`): a secret pasted as a name would be stored | same | audits only a well-formed name (`_audit_name`, `auth.py:131`) |
| Audit row content | `call` rows: token id, name, `METHOD template -> status` (`api.py:334`); no symbol, query or body | `api.py:281` | `api.py:274-286` |
| Cursor identity | n/a | n/a | consumer = **token name** (`api.py:433`, `:444`; `store.py:55`). `ana.eventhub` owns the cursor `ana.eventhub`; it survives revoke and re-create under the same name |

Conclusions:
1. `<user>.<service>` is valid as-is in every service (`.` allowed, <= 40, lowercase).
2. Prefix grouping is a caller job. No service change is **required**.
3. The CLI addresses tokens by name, so `finn user` can use names only and never needs an id.

## 3. Gaps and the minimal changes

None blocks `finn user`. They are ordered by value. Each is a separate, small, test-first change in the owning repo, to be approved by the owner (not made now).

| # | Change | Repos | Why | If not done |
| :--- | :--- | :--- | :--- | :--- |
| C1 | `tokens rotate NAME --file PATH`: write the new token to PATH atomically (temp file in the same directory, mode 600, `rename`), print only name and path | DF, NF, EH (and Screener) | rotate prints the secret to stdout; `finn user rotate` would have to capture a pipe | `finn` captures the child's stdout through a pipe into memory, writes the file itself, never prints or logs it. Works, but E1 prefers the token never to cross a process boundary |
| C2 | `create --file` parity with EventHub: `lexists`, parent mode 0700, `O_NOFOLLOW`, revoke on write failure | DF, NF | closes "token created, file not written, token active and lost" | `finn user add` pre-checks the path itself and revokes by name on any later failure (section 5.3), so it is safe anyway |
| C3 | `tokens list` and `tokens audit`: add `--user NAME` (prefix `NAME.`), `--since 7d`, `--json`; `audit --limit` newest-first in EventHub | DF, NF, EH | no fragile text parsing; EH limit inconsistency | `finn` parses the fixed text columns (names contain no spaces, so splitting on whitespace is exact) and passes a large `--limit`. Works today |
| C4 | NF and EH rotate refuse an expired token like DF | NF, EH | one behaviour | `finn user rotate` treats an expired token as "re-add" (section 5.5) |
| C5 | DF and NF audit only well-formed names on a bad-name denial | DF, NF | no pasted secret in audit | `finn` validates the name before any call, so it never sends a bad name |

Recommendation: C3 first (cheap, removes parsing), then C1, then C2. C4 and C5 are hygiene.

## 4. Name rules

- `<user>`: `^[a-z0-9][a-z0-9-]{0,28}$`. Lowercase letters, digits, hyphen. **No `.`, no `_`**, so the first `.` splits user from service unambiguously and `ana` can never collide with `ana-b` or `a.b`.
- **Maximum length is 29, not 32.** The service limit is 40 for the whole name (`auth.py:27`), and the longest suffix `.datafeeder` or `.newsfeeder` is 11 characters: 29 + 11 = 40. With 32 the DataFeeder and NewsFeeder names would be 43 and rejected by the service.
- `finn user add` checks the **combined length of every name it will create** before step one, and refuses with the shortest failing name. It does not rely on the service to refuse.
- `<service>` is one of a fixed list owned by InfraSetup: `datafeeder`, `newsfeeder`, `eventhub`, `screener` (only when installed). A new service needs a new entry; the suffix length is re-checked then (limit 40 stays).
- Reserved user names (refused): `analysts`, `waker`, `eventhub-manual`, `mcp`, `owner`, `admin`, `finn`, `test`. The first four are existing service tokens (`setup.sh` prints them); the others avoid confusion in reports. They contain no `.`, so no technical collision exists; this is only for clarity.
- Existing tokens without a `.` (service tokens such as `analysts`, `waker`) are **not users**. `finn user list` ignores them.

## 5. `finn user` command spec

Owner-only: runs on the Server host as the account that owns the service databases (the same gate as the services' own CLIs: mode-600 database file; there is no network route to create tokens, `auth.py:5-6`). An agent never runs it (RULES F6). Ask-first for any agent session.

### 5.1 Common
- Each service is addressed with its own `--home/--instance/--port` from the InfraSetup profile (the Server instances: DataFeeder 8703, NewsFeeder 8701, EventHub 8704). The services to act on = the profile's installed ones, default order `datafeeder, newsfeeder, eventhub`, then `screener` when it exists.
- Subprocess calls use an argv list, never a shell; the token name and file path are the only variable arguments. No secret is ever in argv, environment, log or the command's output.
- Exit codes: 0 done or nothing to do; 2 usage or validation error (nothing changed); 3 refused because of existing state (nothing changed); 4 a service failed and rollback ran; 5 a service failed and rollback was incomplete (the owner must act; the output says exactly what).
- Output lists, per service, one line: `<service> <action> <ok|skipped|FAILED reason>`. Reasons are the services' own error text (they carry no secret). Paths are printed; tokens never.
- `--dry-run` on every subcommand: validate the name, check combined lengths, read `tokens list` of each service, check the target files, and print the exact plan (names, scopes, ttl, file paths). It changes nothing and exits 0 if the real run would start.

### 5.2 Token file locations and modes
- Directory: `<FINN_HOME>/users/<user>/secrets/`, created mode **0700** (parents too if missing). `--out DIR` overrides the base directory. Open choice O1: this is a delivery staging area on the Server host; the token reaches the user's Workstation by an owner action outside `finn` (copy over ssh). `finn` never sends anything anywhere (RULES H4).
- Files, each mode **0600**, one line `token\n`, created `O_EXCL|O_NOFOLLOW`, never overwritten except by `rotate`:
  - `datafeeder.token`, `newsfeeder.token`: names the Workstation already expects (`Analysts/src/analysts/config.py:58-61`).
  - `eventhub-server.token` for `ana.eventhub` (scopes `read,ack`, Server hub, 8704). **Not `eventhub.token`**: that file name is the Workstation's private hub token (instance `local`, 8714; `Analysts/src/analysts/config.py:26,58`). Reusing it would point a private hub client at a Server token. Open choice O2: the Analysts toolkit must learn this file name when the second Waker stream (IF-W2) is built.
  - `screener.token` when Screener exists.
- Mode check: after writing, `finn` stats each file and fails the step if the mode is not exactly 0600.

### 5.3 `finn user add NAME [--ttl DURATION] [--out DIR] [--dry-run]`
Scopes are fixed by `finn`, not chosen by the caller: DataFeeder `read`; NewsFeeder `read:untrusted`; EventHub `read,ack`; Screener `read`. No `publish` token is ever created.

Steps:
1. Validate NAME (section 4). Check combined lengths.
2. **Pre-flight, per service, nothing written yet:** run `tokens list`; refuse (exit 3) if an **active** token named `NAME.<service>` exists in any service, or any target token file exists (`lexists`). The user's directory is created only after this passes.
3. For each service in order: `<service> tokens create NAME.<service> --scopes S [--ttl D] --file <dir>/<file>`. The service writes the file itself (mode 0600) and prints only name and path.
4. After the last service, run `tokens list` again and print, per service, status and expiry of the new token (this is the only place the expiry appears).

Failure and rollback:
- If service k fails (non-zero exit, timeout, or the file is missing or not 0600 afterwards): stop at once. For every service already completed in this run, in reverse order: `<service> tokens revoke NAME.<service>` (by name; safe because step 2 proved no active token of that name existed before), then delete the file `finn` created in this run (only files `finn` created, only after a successful revoke of that service). For the failing service itself: run `tokens revoke` (it is a no-op "no active token" error if create never happened; DF/NF can leave an active token when only the file write failed, see C2) and delete a partial file if it is ours.
- Exit 4 when every revoke succeeded; exit 5 when any revoke failed, printing exactly which `NAME.<service>` is still active. Retry of the same `add` then refuses with exit 3 (active token), and the owner runs `finn user revoke NAME`.
- Revoked tokens stay in each database (append-only, audited). The name is free again (partial unique index). An EventHub cursor named `NAME.eventhub` persists; re-adding the same name resumes it. Stated in the output when a cursor exists.
- Rollback is the only compensation; there is no transaction across services.

Idempotency:
- Full success already present (all services have an active `NAME.<service>` **and** all files exist): prints "already present", changes nothing, exit 0. This is the only no-op case.
- Partial state of any kind (some services have an active token, or some files exist): exit 3, no change. `finn` never repairs silently. Recovery: `finn user revoke NAME`, then `add`.
- A second run after a rolled-back failure starts clean.

### 5.4 `finn user revoke NAME [--keep-files] [--dry-run]`
- For each service (all installed, regardless of pre-state): `tokens list` to find the active `NAME.<service>`; if none, mark "none active" and go on; else `tokens revoke NAME.<service>`.
- A failure in one service does not stop the others (revoking is the safe direction). The command revokes everything it can and exits 4 (some failed) with the failing services listed. Re-running finishes the rest.
- After a successful revoke of a service, delete that service's token file in the user's default directory unless `--keep-files`. A dead token in a file is useless and should not linger. Files in other places are not touched (`finn` does not know them). The empty directory is removed.
- Idempotent: revoking an already revoked user prints "none active" for every service and exits 0.
- Revoking does not delete audit rows or the EventHub cursor.

### 5.5 `finn user rotate NAME [--grace DURATION] [--dry-run]`
- Pre-flight: every service must have an active, unexpired `NAME.<service>` and the target files must exist (the files being replaced). If any is missing or expired: exit 3, no change, message "re-add: revoke then add" (an expired token cannot be rotated in DF, `auth.py:280`; NF and EH would rotate it, but `finn` treats expired as invalid in all, see C4).
- For each service: `tokens rotate NAME.<service> [--grace G]`; with C1 `--file` replaces the file atomically; without C1 `finn` captures stdout through a pipe and writes the file itself (temp file in the same directory, mode 0600, `rename`). The secret is never printed or logged.
- `--grace` is the owner's choice, optional, no default, maximum 1d (`MAX_GRACE`, `auth.py:26`). Without it the old secret dies at once.
- Failure midway: **no rollback is possible** (the old secret is already replaced). The command continues to the remaining services, then reports per service `rotated|FAILED`, exits 4. Re-running is safe: it rotates again and rewrites the files. A service whose rotate succeeded but whose file write failed has a token nobody holds; the output names it and the fix is the same re-run.
- Rotation keeps the token id, the scopes and the same lifetime; expiry restarts from now (`auth.py:288-292`). It never changes the lifetime, so `--ttl` does not exist on rotate.
- Not idempotent by design: every run changes secrets.

### 5.6 `finn user list [NAME] [--json]`
- For each service run `tokens list` (or C3 `--user`), keep names that contain a `.`, group by the part before the first `.`.
- One line per user and service: status (`active|expired|revoked|none`), expiry date, call count. Revoked rows are shown only with `--all`. A user missing a service shows `none`, which is how a partial state is visible.
- Reads only. No secret exists in the data.

### 5.7 Expiry option
- `--ttl DURATION` (`30d`, `12h`, `90m`) on `add` only. **`finn` sets no default**: when omitted it passes no `--ttl`, and the service applies its own default of 30 days (maximum 90 days, `auth.py:25`). Owner decides; the services refuse above 90d (RULES E1).
- The same `--ttl` goes to every service of that add. Different lifetimes per service are not supported.
- Open choice O3: make `--ttl` required, so `finn` carries no implicit 30d at all (stricter reading of D2). Recommendation: keep it optional, because the service default already exists and the owner never sees a surprise (step 4 prints the expiry).

## 6. Audit per user (report spec)

Command: `finn user audit [NAME] [--since DURATION] [--failed] [--json]`.

- Source: each service's `tokens audit` (rows: time, event, ok, name, detail). Without C3 it runs `tokens audit --limit N` with N large (the CLI default of 50 is far too small for a report) and parses the fixed columns; with C3 it uses `--user` and `--since`.
- Grouping key: `name.split('.', 1)[0]` for names containing `.`. Rows with no name (`-`, such as `lockout`) go in a group `(unattributed)`. Names with no `.` go in `(service tokens)`.
- Per user, per service, over the period: `call` rows count, share not ok (status >= 400), failed `verify` rows, distinct endpoint templates with counts (top 10), first and last row time, `last_used_at` and `call_count` from `tokens list`.
- Never includes: ticker, query, body, secret (none are stored; audit rows hold only `METHOD template -> status`, `api.py:334`).
- EventHub caveat: until C3, the EventHub `--limit` returns the oldest rows. The report passes no limit for EventHub, or reads the whole log; it states the row range it covered.
- The report is read-only and is the owner's; it is never exposed through the Proxy or MCP (RULES D3).
- Per-user quota is deferred. The existing per-token rate limits keep working per token (DataFeeder: 120 requests a minute per token, `Registrar/src/registrar/prices.py:50`).

## 7. Interaction with design principle 2

Principle 2: the Server never learns what a user holds or thinks, and does not record which tickers a user reads (design.md section 2 item 2, 4.7).

- **Allowed and unchanged.** A named token already records token id, endpoint template and status (design 4.7). `<user>.<service>` turns that id into a readable label and makes grouping by user possible. It adds no new field and no new table, so nothing new is learned: the Server already could attribute calls to a token, and design 4.7 already names the token after the user.
- **Reads stay private.** Audit rows hold `GET /v1/bars/{symbol}`, never the symbol, query or body (`api.py:334`). The report in section 6 uses the template only. A per-user report therefore shows how much a user reads and which kind of endpoint, **not which tickers**. This must stay true: no change in this spec adds a ticker to any row, and a future C3 `--json` output must not either.
- **Timing correlation (new finding, matters for ticker requests).** The plan for ticker requests (`Blueprints/docs/plan_ticker_requests_and_coverage.md`) wants the demand count anonymous. The request is a call by a named token, so the audit table will hold `<user>.<service> POST <request route> -> 201` with a time, and the demand table will hold the ticker with a counter. If the demand row has a timestamp, time-matching the two links a user to a ticker. Required rule for that future work: the demand store keeps **a counter per ticker with no per-request time** (or a date only), and the audit row stays template-only. Only that keeps "count only, no identity" true when tokens carry user names.
- **Per-token limits vs anonymity.** The plan's limits "requests per token per day" is a count and is derivable from the audit `call` rows (no ticker). "Max pending per token" needs the token linked to the ticker, which breaks anonymity. Open choice O5: drop "max pending per token" (recommended), or accept the link.
- **Proxy.** The Proxy has no access log (P8) and must forward the user's own token unchanged, so the per-user label reaches the services intact. It must never log the name. Not changed here.
- **EventHub cursor.** The cursor key is the token name (`api.py:433`), so `ana.eventhub` is a user-attributable fact: where in the Server event stream a user is. The stream is public data, so nothing private is revealed. Private events never go there (RULES C2).
- **What a user-labelled token exposes to the owner.** The owner can already see all of it today. The label only makes it readable.
- A multi-user Server serving other people also needs the data licence decision D2 (open decision 1). This spec does not touch it.

## 8. Tests the later implementation must have (test first, offline)

1. Name validation: accepts `ana`, `a`, 29 chars; refuses 30 chars, `Ana`, `a.b`, `a_b`, leading hyphen, empty, reserved names; combined length refused with the service named.
2. `add` happy path with fake service CLIs: three files, all 0600, directory 0700, no secret in stdout or stderr, exit 0.
3. `add` failure at service 2 and at service 3: earlier tokens revoked, only our files deleted, exit 4; a revoke that fails gives exit 5 and names the active token.
4. `add` refuses (exit 3, nothing changed) on an existing file, an active token, a partial state; no-op exit 0 when complete.
5. `rotate`: files replaced, new content differs, mode 0600, no secret printed; midway failure continues and exits 4; expired refuses.
6. `revoke`: continues past a failing service; idempotent; files removed unless `--keep-files`.
7. `list` and `audit`: group by prefix; ignore service tokens; `(unattributed)` bucket; no ticker anywhere; output never contains a string shaped like `df_|nf_|eh_<16hex>_<64hex>` (a test greps for it).
8. A guard test: `finn user` never writes outside the user's directory and never calls a non-loopback URL.

## 9. Explicit list of open choices (owner)

| # | Choice | Recommendation |
| :--- | :--- | :--- |
| O1 | Base directory for token files: `<FINN_HOME>/users/<user>/secrets/` (staging on the Server host), or `--out` required with no default | Default staging dir, `--out` to override; delivery stays a manual owner action |
| O2 | File name for the Server-hub token: `eventhub-server.token` (the private hub keeps `eventhub.token`) | `eventhub-server.token`; Analysts learns it with IF-W2 |
| O3 | `--ttl` optional (service default 30d) or required | Optional |
| O4 | User name length 29 (derived) and the reserved list in section 4 | Accept as written |
| O5 | Ticker requests: drop "max pending per token", keep "requests per token per day"; demand stored as a counter with no per-request time | Yes |
| O6 | `finn user revoke` deletes the staged token files (default) | Yes, `--keep-files` to opt out |
| O7 | Which of C1 to C5 to build, and when (C3 is the cheapest and removes the text parsing) | C3, then C1, then C2; C4 and C5 are hygiene |
| O8 | One user with two Workstations shares one token and therefore one EventHub cursor | Accept; a second device is a second user label (`ana-laptop`) |
| O9 | Whether to update the wording of design 4.7 to `<user>.<service>` at the next blueprint revision | Yes, one line, in the v1.5 revision |

## 10. Not verified

- No command was run; every fact is from reading source. The Postgres token path (`dbconfig.open_auth`) was read only for the unique index, not exercised.
- `finn`, `findaemon token-check` and the InfraSetup profile format were not read for this spec; the `finn` command does not exist yet and its home under InfraSetup is the owner's decision.
- Screener has no code, so its token rules are assumed to copy the feeders'.
