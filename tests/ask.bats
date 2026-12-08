load helper

# Every env outside MCPCTX_SAFE_ENVS asks. fake-claude prints the ask rules it gets as "ask: [...]".

setup() {
  base_setup
  cfg alpha/dev alpha/prod
}

@test "a safe env adds no ask rules" {
  run mcpctx alpha/dev
  expect 0 "args: "
  lacks --settings
}

@test "every env that is not safe asks" {
  local e
  for e in prod prod-old prd live; do
    [[ -e "$MCPCTX_DIR/alpha/$e" ]] || cfg "alpha/$e"
    run mcpctx "alpha/$e"
    expect 0 "ask: [\"mcp__alpha-$e\"]"
  done
}

@test "a mixed run asks for every prod server and only those" {
  cfg beta/dev beta/prod
  run mcpctx alpha/dev alpha/prod beta/dev beta/prod
  expect 0 'ask: ["mcp__alpha-prod","mcp__beta-prod"]'
  expect 0 "mcpctx → alpha/dev alpha/prod (ask) beta/dev beta/prod (ask)"$'\n'
}

@test "MCPCTX_SAFE_ENVS takes globs, and empty makes every env ask" {
  cfg alpha/dev-eu
  MCPCTX_SAFE_ENVS="dev*" run mcpctx alpha/dev-eu
  expect 0 "args: "
  lacks --settings
  MCPCTX_SAFE_ENVS="" run mcpctx alpha/dev
  expect 0 'ask: ["mcp__alpha-dev"]'
}

@test "rules use Claude Code's tool-name form of each server" {
  servers dot/prod '{"dot.io-prod": {"command": "srv"}, "😀-prod": {"command": "srv"}}'
  run mcpctx dot/prod
  expect 0 'ask: ["mcp__dot_io-prod","mcp____-prod"]'
}

@test "your own --settings stops mcpctx when a config asks" {
  run mcpctx alpha/prod -- --settings x
  expect 1 "--settings after -- clashes with the ask rules"
  expect 1 "or mark the env safe in MCPCTX_SAFE_ENVS"
  run mcpctx alpha/prod -- --settings=x
  expect 1 "--settings after -- clashes with the ask rules"
}

@test "doctor lists the configs that ask, as info" {
  servers alpha/dev '{"alpha-dev": {"command": "srv"}}'
  servers alpha/prod '{"alpha-prod": {"command": "srv"}}'
  run mcpctx doctor
  expect 0 $'\n  asks: alpha/prod\n'
}

@test "--keep puts the ask rules and the deny list in one settings file" {
  run mcpctx alpha/prod -k
  expect 0 'ask: ["mcp__alpha-prod"]'
  expect 0 'deny: ["alpha-dev"]'
  run mcpctx alpha/dev -k -- --settings x
  expect 1 "--settings after -- clashes with the --keep deny list"
  run mcpctx alpha/prod -k -- --settings x
  expect 1 "clashes with the ask rules for alpha/prod and the --keep deny list"
  lacks MCPCTX_SAFE_ENVS
}
