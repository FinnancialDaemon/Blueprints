# IF-W10 The Agent Interface: MCP over stdio and allow-listed CLI through `exec`

**Authority:** design.md v2.0 5.1 rules 2 and 5, 5.4 IF-W1, IF-W3, IF-W10, IF-W11, IF-W17, 5.5 WR2, WR8 to WR12, D9; RULES F1, F3, F6, F8. Adds detail, changes nothing. Status: design v0.2, 2026-12-04 (amended for v2.0; v0.1 was 2026-12-02). **Read the v2.0 block first: sections 2 and 3 below describe the v1.4 Toolkit and are superseded by it.** The CLI and the MCP server exist; the `exec` packaging, the shims, the Registrar groups for roles, and the other agent hosts' adapters do not. Cites are `file:line` under `/Users/<user>/FinnancialDaemon/`, read-only, checked 2026-12-02.

## v2.0 amendment (Annex A, 2026-12-04)

Blueprint v2.0 retires the Analyst, Counsel and Toolkit from the Workstation (W2 to W4). **The only agent role on the Workstation is the Operator.** Consequences for this document:

1. **Programs.** The Toolkit's `analysts` CLI and `analysts mcp` are gone from the Workstation. The agent-facing programs are **`finn`** (W13: `finn mcp`, `finn submit`, `finn ticker request`, `finn submissions poll`, `finn fit`, `finn size`, `finn status`, `finn agent-check`) and **`registrar`** (W7/W9: decision, order, portfolio groups). Wherever sections 4 to 9 say `analysts` for a shim, an MCP command or an environment variable, read **`finn`**; the profile variable `ANALYSTS_WAKE_PROFILE` becomes `FINN_AGENT_ROLE` **(proposed)**. Detail of W13: `operator-tools.md`.
2. **Roles.** Matrix columns Analyst and Counsel are deleted (they run on the Server inside the Desk, in a process with no shell, no write route and no network; `docs/server/desk.md`). The columns are **Operator, Person, Internal (W5/W10/W11)**. Section 3's table is replaced by the v2.0 matrix below.
3. **Every write is exact-command approved and logged first (WR12).** `ASK` in the matrix means the agent host shows the exact command and the human approves; the approval row is appended to W7's `approvals` table before the command runs, and a failed log write makes the command refuse (fail closed). The host's allow-list is advisory with respect to the system (section 6); the log is evidence, not proof.
4. **Writes to the Server** are exactly two commands, `finn submit` and `finn ticker request`, each only after the disclosure and recorded consent (WR8), each sending a closed body (`{"symbol": …}`) and nothing else.
5. **Not carried:** `analysts ticker lookup`, `earnings refresh`, `radar`, `levels`/`study` (the Desk uses them on the Server), `thesis draft|revise|request-counsel`, `counsel record`, `operator brief|plan|…`, `idea submit|request|…` (replaced by `finn submit` and polling), `candidate`, `waker`, `settings`, `filing`, `calls`. Section 8 (commands that cannot work in a container) is therefore **closed by removal** (D17).
6. **Untrusted text (WR10).** The MCP server returns Server prose only in fields named `untrusted_text`; generated permissions deny building a write command from such a value.

### v2.0 permission matrix (replaces section 3)

`Y` allowed; `ASK` allowed only after a human approval of the exact command at the agent host, logged first (WR12); `-` denied; `P` person only (terminal, never allow-listed for an agent); `INT` internal components only.

| Command or tool | Operator | Person | Internal (W5/W10/W11) |
| :--- | :--- | :--- | :--- |
| MCP read tools (`finn mcp`: one tool per read route of DF, NF, SC, RG, DS status, or a written reason) | Y | Y | - |
| `finn submit SYMBOL` (IF-B4) | ASK, after disclosure and consent | Y | - |
| `finn ticker request SYMBOL` (IF-B7) | ASK, after disclosure and consent | Y | - |
| `finn submissions poll` (IF-B5, publishes `submission_result` to W6) | Y | Y | W11 |
| `finn fit`, `finn size` | Y (output shown unchanged) | Y | - |
| `finn status` (IF-W17) | Y | Y | - |
| `registrar decision record` (per thesis and portfolio) | ASK | Y | - |
| `registrar order report` | ASK (read back every number, explicit yes) | Y | - |
| `registrar order void`, `gate release`, `portfolio define|supersede`, `cash declare` | - | P (TTY) | - |
| `registrar portfolio list|show|positions|pending` (JSON) | Y | Y | W10 (positions, pending) |
| `registrar thesis list|show`, `track-record`, `report weekly`, `order list` | Y | Y | - |
| `registrar migrate`, `rules add`, personal `label`, `track-record` jobs | - | P | W11 |
| `predictor ...` | - | Y | W11 |
| `registrar tokens`, any token or secret path, DSNs, `docker`, `findaemon` | - | P | - |

Rule: change a role's commands in three places together: the generated host permission file (from one table in code), the CLI gate (`FINN_AGENT_ROLE` for `finn`, `REGISTRAR_PROFILE` for `registrar`, both new), and the tests (A5, A6 below).

## 1. What the interface is

The only way any agent reaches any component (WR2). Two channels, the same commands and tools in both placements:

| Channel | Command (Placement A, from the user's machine) | Same command inside the container (Placement B) | Read or write |
| :--- | :--- | :--- | :--- |
| (a) MCP, stdio | `docker exec -i finn-workstation finn mcp` | `finn mcp` | read-only: every tool is one GET route or a local read (`Analysts/CLAUDE.md` Rules, "No MCP tool writes") |
| (b) CLI, allow-listed | `docker exec [-i] [-t] finn-workstation finn <command> ... (or registrar <group> ...)` and `... registrar <group> ...` | `finn ...`, `registrar ...` | the only write path, grouped per role |

Everything is a **command with JSON or text on stdout and errors on stderr, exit 0 or 1** (`Analysts/src/analysts/cli.py:20-24` docstring). Inputs are stdin or `--file` inside the current working directory (`cli.py:84-93` `_read_cwd_file` refuses paths outside cwd, resolving symlinks).

## 2. The commands, per component (v1.4 reading of the Toolkit; superseded by the v2.0 block above)

| Group | Commands | Source |
| :--- | :--- | :--- |
| `analysts thesis` | `draft revise request-counsel withdraw shelve show list card` | `cli.py:5-9, 42-48` |
| `analysts report` | `save list show` | same |
| `analysts counsel` | `record` | same |
| `analysts operator` | `brief plan ideas present decide recheck stale expire` | `cli.py:47` |
| `analysts idea` | `submit request show wait list card` | `cli.py:47` |
| `analysts candidate` | `list show review expire-due` | `cli.py:44, 47, 14` |
| `analysts levels`, `study`, `calc` | pure reads and arithmetic | `cli.py:15-16, 44` |
| `analysts ticker lookup`, `earnings refresh|wait`, `radar ...` | person and operator; **see section 8, they cannot work in a container** | `cli.py:48, 11-13` |
| `analysts waker`, `settings`, `filing`, `calls` | the person's group, never allow-listed for an agent | `cli.py:9-10` |
| `analysts mcp` | the MCP server | `cli.py:708-713` |
| `registrar` | `doctor migrate filing ingest|status rules show|add thesis list gate ... track-record order report|void|list report weekly track label` | `Registrar/src/registrar/cli.py:36-79` |
| `predictor` | `report trials holdout` and others | `Registrar/src/predictor/cli.py` |

The MCP tools are `datafeeder_*` (10), `newsfeeder_*` (8), `eventhub_*` (4; the private hub), the local reads `thesis_list`, `thesis_get`, `candidate_list`, `note_list`, `note_get`, the computed `get_levels`, and `registrar_list_orders`, which today returns `{"available": false, "status": "planned"}` and makes no request (`Analysts/src/analysts/mcp_server.py:56-88, 413-427`). There are **no** tools for the Screener, the Server hub, or portfolios yet.

## 3. Per-role permission matrix (v1.4; superseded by the v2.0 matrix above)

Roles are the three the Toolkit already defines (`PROFILE_GROUPS`, `cli.py:42-49`) plus the person and the internal components. `Y` allowed; `ASK` allowed only after a human prompt at the agent host (the Operator's `ask` list in `Operator/.claude/settings.json`); `-` denied; `P` person only (needs a terminal, or is never allow-listed).

| Command or tool | Analyst | Counsel | Operator | Person | Internal (W5/W10/W11) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| MCP read tools (datafeeder, newsfeeder, eventhub, notes, thesis_get, get_levels) | Y | Y | Y | Y | - |
| `thesis draft revise request-counsel withdraw shelve` | Y | - | - | Y | - |
| `thesis show list` | Y | Y | Y | Y | - |
| `thesis card` (money-blind forced) | - | - | Y | Y | - |
| `report save` | Y | - | - | Y | - |
| `report show list` | Y | - | Y | Y | - |
| `counsel record` | - | Y | - | Y | - |
| `operator brief ideas stale` | - | - | Y | Y | - |
| `operator present plan decide recheck expire` | - | - | ASK | Y | - |
| `idea request wait show list card` | - | - | Y | Y | - |
| `idea submit` (not `--file`, not `--token-file`) | - | - | ASK | Y | - |
| `candidate list show` / `review` | Y / Y | - / - | Y / - | Y / Y | - |
| `levels`, `study event-return`, `calc` | Y | calc only | Y | Y | - |
| `ticker lookup` | - | - | Y | Y | - |
| `earnings refresh` / `wait` | - | - | ASK / Y | Y | - |
| `analysts settings`, `waker`, `filing`, `radar`, `calls` | - | - | - | P | W5, W11 |
| `registrar track-record`, `report weekly`, `thesis list`, `order list` | - | - | Y | Y | W10 (positions) |
| `registrar order report` | - | - | ASK (read back every number, explicit yes) | Y | - |
| `registrar order void`, `gate release` | - | - | - | P (TTY) | - |
| `registrar migrate`, `rules add`, `filing ingest` | - | - | - | P | W11 (`filing ingest`, `track`, `label`) |
| `registrar portfolio list show positions pending fit` (new, money-blind output for Analyst and Counsel) | Y (fit, show, list) | Y (fit) | Y | Y | W10 (positions, pending) |
| `registrar portfolio define supersede cash declare` (new) | - | - | - | P (TTY) | - |
| `predictor ...` | - | - | - | Y | W11 |
| `registrar tokens`, any token or secret path, DSNs | - | - | - | P | - |

Sources of each cell: Analyst `cli.py:43-44` and `Analysts/agents/analyst.md` permissions block; Counsel `cli.py:45` and `Analysts/agents/counsel.md`; Operator `cli.py:47-48` and `Operator/.claude/settings.json` allow/ask/deny lists; the Operator may not run `registrar order void` (`Operator/CLAUDE.md` "Not your job"). The Registrar groups for Analyst and Counsel are **new**: today `Operator/.claude/settings.json` allows `registrar` reads for the Operator only, and `PROFILE_GROUPS` has no `registrar` key (the Toolkit's CLI gate does not govern the separate `registrar` program at all). The Registrar needs its own profile gate (new, below) or the matrix for `registrar` is host-only advisory.

Rule: change a role's commands in three places together (RULES and `Analysts/CLAUDE.md`): the agent file or settings, `cli.PROFILE_GROUPS`, the tests (`Analysts/tests/test_agents.py`, `test_wake_profile_gate.py`). For the new Registrar groups: the agent files, a `REGISTRAR_PROFILE` gate in the Registrar CLI, and tests.

## 4. How the commands are reached from outside: shims (Placement A)

Observation: every existing permission is **command text**: `Bash(analysts thesis list *)` (`Operator/.claude/settings.json`), the `--allowedTools` strings of `Analysts/deploy/launchers/analyst_launcher.sh:46-47`, OpenCode `shell` resources in `Analysts/agents/analyst.md`. A literal `docker exec finn-workstation analysts thesis list` matches none, and would need hundreds of rewritten rules in three agent hosts.

Design: the install creates **host shims** `analysts` and `registrar` (and `predictor`) in a directory the user adds to PATH (for example `~/.local/bin`, as `Operator/README.md` already tells the user to symlink them):

```
#!/bin/sh
# finn shim: exec into the Workstation. The role comes from the caller's environment (a label, see section 6).
FLAGS=-i
[ -t 0 ] && [ -t 1 ] && FLAGS=-it
exec docker exec $FLAGS \
  -e ANALYSTS_WAKE_PROFILE="${ANALYSTS_WAKE_PROFILE-__unset__}" ...
  finn-workstation finn "$@"
```
Details that matter:
- The shim passes only an allow-listed set of environment variables into the container: `ANALYSTS_WAKE_PROFILE` (only when set, so an absent variable still means "the person", `cli.py:62-65`), `ANALYSTS_WAKE_ID` for waker sessions, and nothing else; no tokens. `docker exec -e` of a secret-named variable is refused by the shim.
- The shim keeps **argv as is** (no `sh -c`, no shell expansion inside the container), so quoting is the caller's and the existing `idea submit 'text'` single-quote convention (`Operator/CLAUDE.md` step 3) is unchanged.
- File arguments: `--file` is resolved **inside** the container's cwd (`cli.py:84-93`). The agent's working directory is on the host, not in the container, so `analysts thesis draft --file NAME.json` (the launcher writes `NAME.json` into `$WORK`, `analyst_launcher.sh:35-42`) would fail. Fix: the shim copies a `--file` argument into the container's scratch (via `docker exec -i ... sh -c 'cat > /workspace/agent-work/$$'`) or, simpler, rewrites it to stdin when the file exists on the host. This is a **required** shim feature; today's launchers depend on `--file`. Alternatively the agents use stdin (all commands accept JSON on stdin, `cli.py:20-21`); the Counsel agent already uses heredoc stdin (`agents/counsel.md` "The verdict"). The shim should support both and the launcher text should say which.
- Exit codes pass through (`docker exec` returns the command's code).

For the MCP: `docker exec -i finn-workstation finn mcp` (stdio). Points to verify (test A1-A3 below): stdout must carry only protocol (the CLI says "stdout belongs to the protocol", EventHub's MCP does the same: `EventHub/src/eventhub/cli.py:119-124`); the server must exit on stdin EOF; killing the host-side `docker exec` client must not leave a stray `analysts mcp` in the container (Docker has historically not killed the exec'd process when the client dies: VERIFY on the target Docker version; mitigation: `finn-init` reaps `analysts mcp` processes older than their parent session, or the shim wraps the command with `timeout`).

## 5. Placement B

Same commands, run locally in the container. The agent host is installed through the derived image; the launcher is a command in `/etc/finn/launchers.d/` and the Waker's `run_launcher` starts it exactly as today (`Analysts/src/analysts/waker.py:316-351`: prompt on stdin, secret-named variables removed, new process group, timeout). Two things change: the allow-list text is the same (no shim, the binary is on PATH inside), and the agent host runs under a second OS user `agent` (uid 10002) without access to the secrets tmpfs and without write access to `analysts.db`'s directory except through the CLI, which runs setuid-less as `finn`. Mechanism for the CLI to run with the container user's powers while the agent runs as `agent`: the **shims again**, inside the container, using a tiny `finn-run` helper that connects to a Unix socket owned by `finn` in a private directory (created by finn-init) and executes the allow-listed command as `finn`. This is new code with its own security surface; it is only worth it if the owner wants Placement B to enforce WR2 instead of advising it (README G-7). Without it, in Placement B an agent with a shell inside the container runs as the same user as the data and can read every secret and database.

## 6. Enforced versus advisory

| Control | Enforced by | Strength | Weak point |
| :--- | :--- | :--- | :--- |
| MCP tools are read-only (no write tool) | the MCP server's tool list plus tests that require a tool or a written reason per route (`Analysts/tests/test_contract.py`, `test_mcp_server.py`) | **enforced in code** | none for the tools themselves; an agent can still call any REST route if it has a token and a shell |
| The CLI gate by `ANALYSTS_WAKE_PROFILE` | `Analysts/src/analysts/cli.py:62-65`, `profile_allows` | enforced in code **only if the variable is set**. It is a label set by the launcher, not authentication: "an agent with a free shell could unset it" (`Analysts/CLAUDE.md`, waker paragraph) | unset means "the person". With the shim the launcher sets it from outside the container; an agent that can run `docker exec` itself omits it |
| Agent-host allow-list (Claude Code `permissions`, OpenCode `permissions`) | the agent host | **advisory with respect to the system**: it matches command text and file paths it can see; "they do not stop a program that opens a file itself" (`Operator/CLAUDE.md`, last section); not tested against a real OpenCode (`Analysts/docs/analyst.md` line 154) | a shell can run anything the host user can |
| Per-command human prompt (`ask`) | the agent host | advisory (a UI control of the host) | the same host |
| `order void`, `gate release` need a terminal | `Registrar/src/registrar/cli.py:183-185`, `gate.py:425, 443` | **enforced in code**: refuses on non-TTY (`docker exec` without `-t`) and reads confirmation from `/dev/tty` | an agent host with a pseudo-terminal can supply a TTY, but the typed confirmation of the filing number must come from the same terminal; a determined agent host can type it. Treat as friction, not a boundary |
| Politics only at the CLI of the person (`settings`, `waker`, rules) | not allow-listed; with the profile gate they are refused | gate as above | same |
| No Docker socket for the agent (WR2) | **nothing**, in Placement A: the shim needs `docker exec` | **contradiction** (G-5): the host user already holds the socket, so the agent can `docker exec finn-workstation sh` | mitigation only by running the agent host as a different OS user that may execute the shim but not `docker` (a sudoers or group rule on Linux; not possible on a single-user mac) |
| Secrets unreadable by agents | file modes inside the container | enforced in Placement A **only if** the agent cannot get a shell in the container, which is the line above; in Placement B only with the split-user design (section 5) | |
| Outbound network allow-list | runtime cannot do it alone (`containers.md` section 4) | advisory on mac; optional host firewall on Linux | |

Summary: **enforced** = MCP read-only shape, the code-level profile gates when the label is present, TTY-only corrections, append-only storage and role-separated database grants. **Advisory** = everything the agent host's allow-list says, the label itself, the human `ask` prompts, WR2's "no Docker socket" in Placement A, secrets protection against an agent with a shell, the egress list. The blueprint says "an agent holds no database connection, no token file and no Docker socket" (WR2) as a rule; the honest implementation statement is "the system never hands any of those to an agent and the supported hosts are configured not to look for them; a malicious agent host with a shell is out of the threat model". That sentence should be agreed with the owner (G-5).

## 7. How a user brings their own LLM or agent host

Requirement for any host (design 5.1 rule 2): it must be able to (1) run a stdio MCP server command, (2) run allow-listed shell commands, (3) take a system prompt, (4) optionally take a per-command permission list. Nothing else is assumed.

Procedure the Operator Kit (W1) automates, per host, **through adapters** (IF-W11):
1. **Neutral core** (exists as plain files): `Analysts/skills/{analyst,thesis,operator}/SKILL.md`, `Analysts/agents/*.md` bodies, `Operator/CLAUDE.md`. The neutral instructions say "run `analysts ...`" and never name a host.
2. **Adapter output** into volume `workspace` (`/workspace/<host>/`): the host's permission file generated from one source of truth: `cli.PROFILE_GROUPS` plus the Registrar groups. Today three renderers exist, none generated from `PROFILE_GROUPS`: Claude Code settings (`Analysts/agents/operator-settings.json`, copied to the workspace by `Analysts/deploy/render_operator.sh`), the Claude launcher's inline strings (`analyst_launcher.sh:46-47`), and OpenCode agent files (`Analysts/agents/analyst.md`, `counsel.md`; `InfraSetup/deploy/opencode/gen_opencode_config.sh`). The drift risk is real (the repo asks to change three places together). Build a generator `analysts agents render --host claude|opencode|generic` and make the tests compare generated against checked-in output.
3. **MCP registration:** the host's MCP config pointing at the shim: `{"command": "analysts", "args": ["mcp"]}` (the shim does the `docker exec -i`), instead of today's absolute venv path (`Operator/.mcp.json`).
4. **Launcher** (for the Waker): a command that reads the prompt on stdin and starts the host non-interactively. Existing launchers: Claude Code print mode (`analyst_launcher.sh`), OpenCode `opencode run` (`Analysts/docs/analyst.md` section 16). Politics (model, budget, timeout) are the user's, empty by default; a launcher with unset politics exits 2 naming the key (`Analysts/deploy/README.md` "What is politics").
5. **Conformance test the user can run:** `finn agent-check --host H` (new) starts the host in a scratch session and verifies, from the audit trail, that the host (a) lists exactly the expected MCP tools, (b) is refused on a canary denied command (`analysts settings show`), (c) can run a canary allowed command (`analysts thesis list`). It cannot prove the host is safe; it proves the documented configuration took effect.
6. **A host that cannot honour allow-lists** (a plain chat client with an MCP bridge): supported for the **Operator role only** with MCP read tools and no shell; it can read, not write. Writes go through the person. This degrades gracefully and needs no code.

Models and vendors: Counsel must be a different vendor from the Analyst, declared by the person and recorded (`Analysts/CLAUDE.md` Counsel runner; `waker identity`). The interface does not check what ran; it records the declaration (`Analysts/docs/analyst.md` line 145 "Known limits").

## 8. Commands that cannot work inside a container (closed in v2.0 by removal, D17)

Three Toolkit commands run **host processes** of the Server: `analysts ticker lookup` (`datafeeder lookup` and `newsfeeder lookup`), `analysts earnings refresh` (stops DataFeeder, collects calendars, restarts it) and the lock helpers in `feeders.py` (`Analysts/src/analysts/feeders.py:1-14`, `ticker.py:88-125` discovering `findaemon`, `earnings_refresh.py:54, 99-100, 301`). `Analysts/CLAUDE.md` calls them "the one exception to reaches the services over REST". Inside `finn-workstation`:
- there is no `findaemon`, no DataFeeder home, no way to stop the Server's DataFeeder (Mode L from a container: no; Mode R: never, and the Server owner would not allow it);
- they write to the Server's data, which the blueprint forbids a Workstation to do (section 6 rule 1; design 5.6 does not list them).
Consequence: in the containerized Workstation `ticker lookup` and `earnings refresh` must be **removed or replaced**: ticker lookup by the ticker-request plan (`plan_ticker_requests_and_coverage.md` Part A) and the earnings filter by the Screener (design 4.13 item 2, 5.6 item 8). The Operator's instructions that tell the Operator to run `analysts ticker lookup SYMBOL` immediately (`Operator/CLAUDE.md` Flow B) and to offer an earnings refresh must change with them. Until then these commands stay only in the native development setup (not a supported deployment, design 5.1 rule 1). Gap G-4.

## 9. Tests to write first

| ID | Test |
| :--- | :--- |
| A1 | the shim passes argv unchanged (including quotes, spaces, `$`), exit code through, TTY flag only when both stdin and stdout are terminals, `ANALYSTS_WAKE_PROFILE` only when set; runs against a fake `docker` script, offline |
| A2 | the shim refuses to forward an environment variable whose name contains a secret word (reuse the list at `Analysts/src/analysts/waker.py:28`) |
| A3 | `docker exec -i ... analysts mcp` under a scripted stdio client lists the exact tool set; stdout has only protocol; closing stdin ends the server; a killed client leaves no stray process (container test, per Docker version) |
| A4 | `--file` handling through the shim: file on the host is delivered; a path outside cwd is refused (same message as `cli.py:84-93`) |
| A5 | the matrix of section 3 is data: one table in code (`PROFILE_GROUPS` plus a new `registrar` table); a test generates the Claude Code settings, the launcher strings and the OpenCode agent permissions from it and compares them with the checked-in files (replaces three hand-kept copies) |
| A6 | each role is denied every command outside its group by the CLI gate with the variable set (existing pattern: `Analysts/tests/test_wake_profile_gate.py`), for `analysts` and the new `registrar` gate |
| A7 | `order void` and `gate release` refuse without a TTY through the shim (`-i` only) and accept with `-it` (container test) |
| A8 | `ticker lookup` and `earnings refresh` exit with a clear "not available in the Workstation container" message and exit 1 (or are removed with their skill lines), not a stack trace about `findaemon` |
| A9 | `finn agent-check` canary tests (section 7 step 5) against a stub host |

## 10. Not verified

Any behaviour of `docker exec` with MCP stdio under Claude Code or OpenCode; OpenCode permission matching (`Analysts/docs/analyst.md` line 154 says untested against a real OpenCode); Placement B's permission model inside a container; the `agent` uid design; the `--file` shim copy; the Registrar profile gate (not designed in the repo).
