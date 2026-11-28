load helper

setup() {
  base_setup
  cfg alpha/dev
}

@test "doctor reports an unfilled template" {
  run mcpctx doctor
  expect 1 "template not filled in"
}

@test "doctor reports a literal secret in mcp.json" {
  servers alpha/dev '{"alpha-dev": {"command": "srv", "env": {"API_KEY": "abc"}}}'
  run mcpctx doctor
  expect 1 "literal secret(s) in mcp.json: API_KEY"
}

@test "doctor reports a .env others can read" {
  chmod 644 "$MCPCTX_DIR/alpha/dev/.env"
  run mcpctx doctor
  expect 1 ".env is mode 644"
}

@test "doctor reports a server name used by two configs" {
  cfg alpha/prod-old
  servers alpha-prod/old '{"alpha-prod-old": {"command": "srv"}}'
  run mcpctx doctor
  expect 1 "server name(s) used by more than one config: alpha-prod-old"
}
