# SUPERSEDED 2026-12-07 by `design.md` v2.1 (Part A: D45; Part B: `docs/amendment_install_modes_draft.md`, D42). Kept for history.

# Plan v0.1: Desk agent hosts and InfraSetup install modes

Written 2026-12-07 from the owner's decisions (`DECISIONS.md`, sections "2026-12-07"). **Not applied to `design.md`** (frozen). To be reviewed in a blueprint-revision session. Nothing here is built.

## Part A. Desk agent hosts (amends S12, `docs/server/desk.md`)
**Rule kept:** R11 (LLMs propose, code disposes: strict draft schema, deterministic Validator, only code publishes), R12 (no model session holds an admin credential), Analyst and Counsel from different vendors, credential files mode 600 and absent from logs, backups and the tool process environment.

**Host kinds, chosen by the user in Desk configuration, per role (Analyst, Counsel):**
1. `api`: direct calls to an LLM API (for example OpenAI) with a token. Cost is per token.
2. `agent`: an agent CLI run in a configured working directory: `claude`, `agy`, `opencode`, `hermes` (the owner also named `codex` earlier; confirm the list). This lets a paying user of a Claude, Gemini or ChatGPT plan use that plan instead of API tokens.

**Agent host configuration (per role):** command and arguments; working directory; the skills, MCP servers and system prompt placed there; extra parameters; time limit. The working directory content is versioned, and its hash is written into the run record, so a thesis can be traced to the exact prompt and tools.

**Metering (owner: agent CLIs on a subscription can report the tokens used in a conversation).** The host adapter must read and record tokens per call into the budget pool. A host that cannot report usage is refused for real runs (the dry run measures it). Budget numbers stay the owner's and unset by default. Plan-based hosts also need a limit the plan itself imposes (rate limits); the Desk records and respects `rate_limited` and stops, never retries in a loop.

**Network (owner: yes).** The run job allow-list is DataFeeder, NewsFeeder, Screener, the Hub **plus the vendor endpoint of each configured host**. The allow-list is generated from configuration and shown by `desk settings check`.

**Open, to review:** (a) the vendors' terms for automated use of a consumer subscription (not verified; the owner's responsibility); (b) how a session login is stored for a service account (mode 600 under the Desk secrets directory); (c) the exact usage report format of each CLI (not checked); (d) prompt-injection exposure is larger with agent CLIs that have tools: the working directory must hold no write-capable MCP server and no admin credential (R12); (e) different-vendor rule for two agents of the same vendor.

## Part B. InfraSetup install modes
- **Modes:** A server, B workstation (no server), C full (all components on one machine).
- **Users:** A runs as `finndaemon` (or the current user); B as the user; C everything with user privileges.
- **Layout:** A under `/opt/finndaemon-[version]` with `bin`, `share`, `etc` and more, installed like traditional Unix software; B under `$HOME/.FinnDaemon`.
- **Components by mode:** A: DataFeeder, NewsFeeder, EventHub, Screener, Registrar-Hub, Desk, Proxy, Server Operator (opt-in), PostgreSQL. B: Analysts/W13 Operator Tools, personal Registrar, local EventHub, ledger and fit/size. C: both sets.
- **Open:** prefix symlink and data, secrets and log locations; upgrade method; where mode C puts its prefix without root and whether it uses user-level systemd units; migration of `~/.analysts`, `~/.registrar-hub`, `~/.finn`. Conflicts with `design.md` line 92 and `docs/install-profiles.md` (fixed `/opt/findaemon`, system units, profile names).

## Part C. Blueprint revision list (for the review session)
S12 Desk host kinds and metering; network allow-list per host; install modes and layout (S9/Annex on install); Desk repo license; the open items above.
