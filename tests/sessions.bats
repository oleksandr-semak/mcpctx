load helper

setup() {
  base_setup
  cfg alpha/dev alpha/prod
  mkdir work other
  cd work
  work=$PWD
}

start() {  # start ARG...: run mcpctx ARG... and set id to the session id claude got
  run mcpctx "$@"
  id=$(sed -n 's/.*--session-id \([0-9a-f-]*\) .*/\1/p' <<<"$output")
  [[ -n "$id" ]] || fail "no session id"
}

@test "continue reopens the most recent session with the same configs and ask rules" {
  start alpha/dev
  start alpha/dev alpha/prod
  run mcpctx continue
  expect 0 "--resume $id --mcp-config"
  expect 0 'ask: ["mcp__alpha-prod"]'
  expect 0 "mcpctx → alpha/dev alpha/prod (ask)"
}

@test "resume by id runs in the session's directory" {
  start alpha/dev
  cd ../other
  run mcpctx resume "$id"
  expect 0 "pwd: $work"
}

@test "resume without a terminal lists this directory's sessions" {
  start alpha/dev alpha/prod
  run mcpctx resume
  expect 0 "$id "
  expect 0 "alpha/dev alpha/prod"
}

@test "a session flag after -- turns saving off" {
  run mcpctx alpha/dev -- -c
  expect 0 "args: "
  lacks --session-id
  [[ ! -e "$XDG_STATE_HOME/mcpctx/sessions" ]] || fail "it saved a session"
}

@test "resume stops when a config is gone or the provider differs" {
  cfg gone/dev
  start gone/dev
  run mcpctx resume "$id" -p other
  expect 1 "was started with provider claude, not other"
  rm -rf "$MCPCTX_DIR/gone"
  run mcpctx continue
  expect 1 "no config for gone/dev"
}

@test "an unwritable sessions file still starts claude" {
  touch afile
  XDG_STATE_HOME="$PWD/afile" run mcpctx alpha/dev
  expect 0 "cannot write"
  expect 0 "args: "
}

@test "a --keep session reopens with --keep" {
  start alpha/dev -k
  run mcpctx continue
  expect 0 "--resume $id --mcp-config"
  expect 0 'deny: ["alpha-prod"]'
  lacks --strict-mcp-config
}

@test "-k on continue or resume turns --keep on for the session from then on" {
  start alpha/dev
  run mcpctx -k continue
  expect 0 "--resume $id --mcp-config"
  expect 0 'deny: ["alpha-prod"]'
  run mcpctx continue
  expect 0 "--resume $id --mcp-config"
  expect 0 'deny: ["alpha-prod"]'
  start alpha/dev
  run mcpctx resume "$id" -k
  expect 0 "--resume $id --mcp-config"
  expect 0 'deny: ["alpha-prod"]'
}
