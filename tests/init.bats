load helper

@test "init writes mcp.json and a .env only you can read" {
  run mcpctx init alpha dev
  expect 0 "Created"
  jq -e '.mcpServers["alpha-dev"]' "$MCPCTX_DIR/alpha/dev/mcp.json" >/dev/null
  [[ "$(ls -l "$MCPCTX_DIR/alpha/dev/.env")" == -rw-------* ]] || fail ".env is not mode 600"
}

@test "init keeps an existing config and .env" {
  cfg alpha/dev
  run mcpctx init alpha dev
  expect 1 "already exists"
  mkdir -p "$MCPCTX_DIR/keep/dev"
  echo TOKEN=secret > "$MCPCTX_DIR/keep/dev/.env"
  run mcpctx init keep dev
  expect 0 "kept the existing file"
  [[ "$(cat "$MCPCTX_DIR/keep/dev/.env")" == TOKEN=secret ]] || fail ".env changed"
}

@test "init rejects bad names" {
  run mcpctx init 2024 dev
  expect 1 "must match"
  run mcpctx init alpha list
  expect 1 "'list' is a mcpctx command"
}

@test "init refuses a server name another config uses" {
  cfg alpha/prod-old
  run mcpctx init alpha-prod old
  expect 1 "server name 'alpha-prod-old' is already used"
}

@test "init sees the server names of a config whose name has a space" {
  servers "my tool/dev" '{"alpha-dev": {"command": "srv"}}'
  run mcpctx init alpha dev
  expect 1 "server name 'alpha-dev' is already used"
}
