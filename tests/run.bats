load helper

setup() {
  base_setup
  cfg alpha/dev alpha/prod alpha/prod-old beta/dev
}

generated() {  # generated FILE SERVER: SERVER's entry in the generated FILE the last dry run printed
  sed -n "/^--- $1\$/,/^--- /{/^---/d;p;}" <<<"$output" | jq -c ".mcpServers[\"$2\"]"
}

@test "an env starts every config in it, and only the picked servers" {
  run mcpctx dev
  expect 0 "mcpctx → alpha/dev beta/dev"
  expect 0 "--strict-mcp-config"
}

@test "an env matches exactly" {
  run mcpctx prod -n
  expect 0 "mcpctx → alpha/prod (ask)"$'\n'
  lacks prod-old
}

@test "env + tool starts only that tool" {
  run mcpctx dev alpha -n
  expect 0 "mcpctx → alpha/dev"$'\n'
}

@test ".env reaches only its own stdio servers, never claude" {
  servers alpha/dev '{"alpha-dev": {"command": "printenv", "args": ["SECRET"]}}'
  servers beta/dev '{"beta-dev": {"command": "printenv", "args": ["SECRET"]}}'
  echo SECRET=from-env > "$MCPCTX_DIR/alpha/dev/.env"
  rm "$MCPCTX_DIR/beta/dev/.env"
  run mcpctx alpha/dev beta/dev
  expect 0 "args: "
  lacks from-env
  # Start each server the way claude would, from the configs mcpctx generated.
  run mcpctx alpha/dev beta/dev -n
  local alpha beta
  alpha=$(generated 0-alpha-dev.json alpha-dev | jq -r '[.command] + .args | @sh')
  beta=$(generated 1-beta-dev.json beta-dev | jq -r '[.command] + .args | @sh')
  run eval "$alpha"
  expect 0 "from-env"
  run eval "$beta"
  expect 1 ""
  lacks from-env
}

@test "an http server is passed through unchanged" {
  servers web/dev '{"web-dev": {"type": "http", "url": "https://x.example.com/mcp"}}'
  echo SECRET=from-env > "$MCPCTX_DIR/web/dev/.env"
  run mcpctx web/dev -n
  [[ "$(generated 0-web-dev.json web-dev)" == '{"type":"http","url":"https://x.example.com/mcp"}' ]] || fail "the server changed"
}

@test "args after -- go to claude" {
  run mcpctx alpha/dev -- --model x
  expect 0 "--model x --strict-mcp-config"
}

@test "a server name that does not end in -<env> is refused" {
  servers beta/dev '{"wrong": {"command": "srv"}}'
  run mcpctx beta/dev -n
  expect 1 "must end in '-dev'"
}
