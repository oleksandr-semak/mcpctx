# mcpctx

[![checks](https://github.com/oleksandr-semak/mcpctx/actions/workflows/checks.yml/badge.svg)](https://github.com/oleksandr-semak/mcpctx/actions/workflows/checks.yml)
[![release](https://img.shields.io/github/v/release/oleksandr-semak/mcpctx)](https://github.com/oleksandr-semak/mcpctx/releases)
[![license: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

**`kubectx` for MCP.** Start an AI coding agent with exactly the MCP servers you pick, by **tool** (service1, service2 …) and **env** (dev, prod …). Servers from prod ask before each call.

```console
$ mcpctx list
ENV   service1  service2  service3
dev   +         +         +
prod  +         +         -

$ mcpctx prod
mcpctx → service1/prod (ask) service2/prod (ask)
```

## Why

Load dev and prod servers together, and an agent can mix them up: it calls prod while you work on dev. mcpctx removes the mix-up and adds a safety net:

- **Only the picked servers load** ([Layout](#layout)). With `--keep`, the agent's own MCP servers load too, but never an mcpctx server you did not pick.
- **A call from a server in an env that is not safe never runs without your approval** ([Safety](#safety)).
- **A `.env` reaches only its own stdio servers**, never your shell ([Layout](#layout)).
- **Sessions reopen with the same configs** ([Sessions](#sessions)).
- **Plain bash and `jq`.** No daemon, no proxy, and it never edits the agent's own config.

The agent is set by a **provider** ([Providers](#providers)): `claude` (Claude Code) is the default.

## Quick start

```bash
git clone https://github.com/oleksandr-semak/mcpctx.git && cd mcpctx
brew install jq                 # required (1.6+); fzf is optional; uuidgen (in macOS) saves sessions
                                # also required: Claude Code (claude)
./install.sh                    # symlinks into ~/.local/bin, creates ~/.claude/mcp

mcpctx init service1 prod       # writes ~/.claude/mcp/service1/prod/mcp.json and .env
$EDITOR ~/.claude/mcp/service1/prod/mcp.json
mcpctx doctor                   # checks every config
mcpctx prod -n                  # dry run: show what would start
mcpctx prod                     # start it
```

On Linux, install `jq` with your package manager. `install.sh` also writes `~/.claude/mcp/.gitignore` that tracks only `mcp.json` files and itself. The config dir can be a git repo, and `.env` and other files stay out of it.

zsh TAB completion: `mcpctx <TAB>` lists the commands, the envs, and the tools as `<tool>/`. `mcpctx <tool>/<TAB>` lists that tool's envs. After an env, TAB lists only tools that have that env. To turn it on, add `fpath=(~/.zsh/completions $fpath)` to `~/.zshrc` before `compinit` (or the oh-my-zsh source line).

## Usage

A **config** is one `mcp.json` at `<tool>/<env>`. A tool with only one setup uses the env `default`.

```bash
mcpctx <env>                    # every <tool>/<env> config in <env>
mcpctx <env> <tool> ...         # only these tools in <env>
mcpctx <tool>/<env> ...         # exact configs
mcpctx -k <env>                 # also load the agent's own MCP servers
mcpctx                          # pick from a menu (fzf if installed: TAB = several)
mcpctx continue                 # reopen the most recent saved session here, same configs
mcpctx resume [<id>]            # reopen a saved session (no id: pick)
mcpctx -p claude <env>          # pick the provider (default: claude)
```

- Env names match exactly: `mcpctx prod` never starts `prod-old` or `prod-new`. Globs apply only to the safe-env check (see Safety), never to which configs start.
- In `mcpctx <env> <tool>`, each named tool needs a `<tool>/<env>` config, or mcpctx stops.
- One env per run. For two, name the configs: `mcpctx <tool>/prod <tool>/stage`.
- Env names are never mcpctx command names (`init list ls doctor resume continue help version`).

## Update

`install.sh` symlinks `~/.local/bin/mcpctx` and `~/.zsh/completions/_mcpctx` to the files in this folder. mcpctx follows its symlink to find `providers/`. So:

- A change to `mcpctx` or `providers/` here is live at once. There is nothing to reinstall.
- A changed completion loads in a new shell: run `exec zsh` or open a new tab.
- After moving this folder, run `./install.sh` again from the new place.

## Layout

```
~/.claude/mcp/                  # MCPCTX_DIR
  <tool>/
    <env>/
      mcp.json                  # servers for this tool in this env
      .env                      # optional KEY=value secrets (mode 600)
      <other files>             # optional files the servers read (mode 600)
```

Only `<tool>/<env>/mcp.json` is a config. An `mcp.json` anywhere else is ignored by every command, `doctor` included.

`mcp.json` uses the common `mcpServers` format, and one set of configs works with every provider. `mcpctx init` writes this template; edit it to fill in the server.

```json
{
  "mcpServers": {
    "<tool>-<env>": {
      "command": "REPLACE_WITH_SERVER_BINARY",
      "args": [],
      "env": {}
    }
  }
}
```

- Replace a `REPLACE_WITH_SERVER_BINARY` placeholder with the server binary. `doctor` reports it until then.
- **Server names:** in `<tool>/<env>` every name ends in `-<env>`. mcpctx refuses to start otherwise, because permission rules and approval prompts rely on that name.
- `.env` is sourced **inside that tool's stdio server processes only** (servers with a `command`). http servers do not read it. Two envs of one tool can use the same variable name without clashing, and secrets never enter your shell.

Without `--keep`, sessions load only the picked servers. Servers from the agent's own config are left out ([Providers](#providers) says how).

With `-k` / `--keep`, the agent's own MCP servers load too: for claude, the claude.ai connectors, plugin servers, user-scope servers, and the project `.mcp.json`. Every mcpctx server outside the picked configs is denied by name, so envs still never mix. A server outside mcpctx that reaches prod loads as well, and it does not ask: keep env-specific servers in mcpctx.

## Commands

| Command | What it does |
|---|---|
| `mcpctx list` | env × tool matrix: one row per env, one column per tool |
| `mcpctx init <tool> <env>` | create `<tool>/<env>/` with the template `mcp.json` and a `.env` for secrets (mode 600). An existing `.env` is kept. Names start with a letter: `a-z`, then `a-z 0-9 _ -` |
| `mcpctx doctor` | errors (exit 1): `mcp.json` is not valid (`mcpServers`, each server, `env` and `headers` must be objects), server names, placeholder command, literal secrets in `mcp.json`, group or other access on any file next to `mcp.json` (want 600), an env named like a mcpctx command, a server name used by more than one config (`init` also refuses a new one). Warnings: group or other access on the config dir (want 700), claude not in `PATH`. Info: an `asks:` line lists the configs whose servers ask before each call (a config in an env that is not safe, with at least one server). A missing config dir stops it. |
| `mcpctx resume [<id>]` | reopen a saved session with its configs (see Sessions). No id: a menu of this directory's saved sessions, most recent first; without a terminal it prints them |
| `mcpctx continue` | reopen the most recent saved session in this directory |
| `mcpctx ... -p <name>` or `--provider <name>` | the agent to start; default `claude`. An unknown name stops mcpctx and lists the known ones |
| `mcpctx ... -k` or `--keep` | also load the agent's own MCP servers; mcpctx servers you did not pick stay off (see Layout). An unpicked config that cannot be listed, read or parsed stops mcpctx. Saved with the session; on `resume` or `continue` it turns `--keep` on for that session from then on |
| `mcpctx ... -n` or `--dry-run` | dry run: print the generated configs, any file the provider writes (see Providers), and the agent command |
| `mcpctx ... -- <agent args>` | pass extra args to the agent, e.g. `-- --help` for its own help |
| `mcpctx ... -h` or `--help` | mcpctx help, in any position |

Environment variables: `MCPCTX_DIR` (default `~/.claude/mcp`), `MCPCTX_SAFE_ENVS` (envs that do not ask, default `dev stage local default`; see Safety), `XDG_STATE_HOME` (sessions file location, see Sessions). Each provider adds its own (see Providers).

## Sessions

An agent that reopens a session on its own drops the configs and ask rules mcpctx passed ([Providers](#providers) says why for each). Reopen saved sessions through mcpctx instead.

- Each run starts the agent with a new session id and saves the session: one tab-separated line in `${XDG_STATE_HOME:-~/.local/state}/mcpctx/sessions` with id, time, provider, directory, `--keep` when the run used it, and configs.
- `mcpctx resume` and `mcpctx continue` rebuild those configs from today's `mcp.json` files, with today's ask rules and `--keep` deny list, and reopen the session in its directory. They save it again, so it becomes the most recent.
- A config deleted since then stops the resume. So does a gone directory, or a `-p` that differs from the session's provider.
- Flags after `--` that pick a session or open none (each provider lists its own, see Providers) turn saving off for that run: mcpctx passes no id. After `resume` or `continue`, such a flag stops mcpctx.
- The session starts unsaved, with a warning, when the sessions file cannot be written, when a directory or config name holds a tab or newline, or when neither `uuidgen` nor `/proc/sys/kernel/random/uuid` exists.
- The file is never pruned. A session closed before its first message stays listed, and the agent reports it as not found.

## Safety

The real boundary is the credentials: give each env's servers only the access that env allows.

Every env that is not safe asks. When a session loads servers from such an env, the provider makes the agent ask before every call from them ([Providers](#providers) says how). A config with no servers adds no rule. The run line marks the configs that ask: `mcpctx → <tool>/dev <tool>/prod (ask)`.

- **Safe envs** are set by `MCPCTX_SAFE_ENVS`: space-separated shell globs matched against the env name. The default is `dev stage local default`. So `prod`, `prod-old`, `prd`, `live`, and any env nobody listed all ask. The variable replaces the default list: `MCPCTX_SAFE_ENVS="dev* stage local default"` keeps it and makes `dev-eu` safe too. `MCPCTX_SAFE_ENVS=""` makes every env ask.
- Rules name each server: `<tool>-prod` and `<tool>-prod-old` are different servers, so a rule for one never covers the other.

## Providers

A provider connects mcpctx to one agent. It is one file, `providers/<name>.sh` (how to add one: see Development). Pick it with `-p <name>`.

### claude (default)

Starts [Claude Code](https://claude.com/claude-code). Binary: `MCPCTX_CLAUDE` (default `claude`).

| mcpctx needs | claude does it with |
|---|---|
| The picked configs | each generated `mcp.json` with `--mcp-config`. Claude Code expands `${VAR}` in it. |
| Only the picked servers | `--strict-mcp-config`: claude.ai connectors, plugin, user-scope and project `.mcp.json` servers are left out. |
| `--keep` | no `--strict-mcp-config`. The `settings.json` lists each unpicked mcpctx server in `deniedMcpServers`. |
| Ask before each call | a `settings.json` with an `ask` rule `mcp__<server>` for each server that asks, passed with `--settings`. |
| New session / reopen | `--session-id <id>` / `--resume <id>` |
| Session flags | `-c`, `-r`, `--session-id`, `--fork-session`, `--help` and others: `PROVIDER_SESSION_FLAGS` in `providers/claude.sh` |

- An `ask` rule beats an `allow` rule from any other settings file. It still asks in `bypassPermissions`. In a mode that cannot ask (`dontAsk`, `-p`) the call is denied.
- Claude Code does not keep `--mcp-config`, `--strict-mcp-config` or `--settings` with a session. A plain `claude --resume` reopens the conversation with your usual MCP servers and no ask rules.
- Your own `--settings` after `--` stops mcpctx when it passes a `settings.json`: a picked config asks, or `--keep` denies servers. The Claude Code docs do not say whether a second `--settings` merges with the first, so mcpctx passes only one. Put those settings in `~/.claude/settings.json` instead. When the clash is with ask rules only, marking the env safe in `MCPCTX_SAFE_ENVS` also works.
- A claude subcommand after `--` (`update`, `mcp`, `doctor` and others) opens no session but is still saved. Run it as plain `claude <subcommand>`.

## Development

- Run `bats tests`. It needs [bats-core](https://github.com/bats-core/bats-core) 1.4+ (`brew install bats-core`, or `bats` from apt).
- The tests cover the critical promises in this README. One file per area: `ask.bats` (Safety), `run.bats` (which servers load, `.env`), `sessions.bats` (Sessions), `init.bats`, `doctor.bats`, `cli.bats` (`list`, `install.sh`). A change to one of those promises gets a test in its file. `tests/helper.bash` sets up each test and holds the helpers.
- A change to a command, flag or argument also updates `usage()` in `mcpctx`, the usage block and Commands table here, and `completions/_mcpctx`. A new `MCPCTX_*` variable also goes in `usage()` and the environment-variables line here.
- A provider is one file, `providers/<name>.sh`. What it must set and define is the comment under `providers` in `mcpctx`.
- Pull request titles are [Conventional Commits](https://www.conventionalcommits.org/): `<type>(<scope>): <subject>`, scope optional and lowercase, `!` before the colon for a breaking change. Types: `feat fix perf revert refactor chore docs ci build test style`. `.github/workflows/pr-title.yml` fails any other title.
- Pull requests are squash-merged, and the squash commit message is the PR title as is. Repo settings: Settings → General → Pull Requests: allow squash merging only, default commit message "Pull request title". release-please skips any commit on `main` whose message is not a Conventional Commit.
- A pull request merges only when the checks `test` and `pr-title` pass. Release PRs get both as commit statuses (see `release.yml`).

## Releases

When a commit that belongs in the changelog (`feat`, `fix`, `perf`, `revert`, or any breaking change) lands on `main`, [release-please](https://github.com/googleapis/release-please) opens or updates a release pull request. It bumps `VERSION` in `mcpctx` and writes `CHANGELOG.md` from the commit messages. Merging it tags `v<version>` and publishes a GitHub release. `VERSION` is never edited by hand. `.github/workflows/release.yml` says how it runs.

## License

[MIT](LICENSE)
