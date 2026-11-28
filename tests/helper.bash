# Loaded by every tests/*.bats. Each test gets its own HOME, config, state and temp dirs under
# $BATS_TEST_TMPDIR, and runs mcpctx under /bin/bash: 3.2 on macOS, the oldest bash mcpctx supports.

ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"

base_setup() {
  export HOME="$BATS_TEST_TMPDIR/home" TMPDIR="$BATS_TEST_TMPDIR/tmp"
  export MCPCTX_DIR="$BATS_TEST_TMPDIR/mcp" XDG_STATE_HOME="$BATS_TEST_TMPDIR/state"
  export MCPCTX_CLAUDE="$ROOT/tests/fake-claude"
  unset MCPCTX_SAFE_ENVS SECRET
  mkdir -p "$HOME" "$TMPDIR"
  cd "$BATS_TEST_TMPDIR"
}

setup() { base_setup; }

teardown() {  # the generated configs can hold secrets; mcpctx must remove them on every exit
  local left
  left=$(ls -A "$BATS_TEST_TMPDIR/tmp" 2>/dev/null)
  [[ -z "$left" ]] || { echo "left in TMPDIR: $left"; return 1; }
}

mcpctx() { /bin/bash "$ROOT/mcpctx" "$@" </dev/null; }

cfg() {  # cfg <tool>/<env>...: create each config with mcpctx init
  local c
  for c in "$@"; do mcpctx init "${c%/*}" "${c#*/}" >/dev/null; done
}

servers() {  # servers <tool>/<env> JSON: write a config whose mcpServers is JSON
  mkdir -p "$MCPCTX_DIR/$1"
  printf '{"mcpServers": %s}\n' "$2" > "$MCPCTX_DIR/$1/mcp.json"
}

# A bare [[ ]] that fails mid-test passes silently on bash 3.2, so every check goes through these.

fail() {
  echo "$1"
  echo "status $status, output:"
  echo "$output" | sed 's/^/  /'
  return 1
}

expect() {  # expect STATUS TEXT: the last run exited STATUS and its output contains TEXT
  [[ "$status" == "$1" && "$output" == *"$2"* ]] || fail "want status $1 and output containing: $2"
}

lacks() {  # lacks TEXT: the last run's output does not contain TEXT
  [[ "$output" != *"$1"* ]] || fail "output contains: $1"
}
