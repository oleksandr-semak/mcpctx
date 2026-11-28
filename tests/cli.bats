load helper

@test "list shows envs as rows and tools as columns" {
  cfg alpha/dev alpha/prod beta/dev
  run mcpctx list
  expect 0 $'ENV   alpha  beta  \n'
  expect 0 $'\nprod  +      -     '
}

@test "install.sh links mcpctx, which still finds providers/" {
  cfg alpha/dev
  PREFIX="$PWD/bin" ZSH_COMPLETION_DIR="$PWD/comp" run /bin/bash "$ROOT/install.sh"
  expect 0 "Installed"
  [[ -L bin/mcpctx && -L comp/_mcpctx ]] || fail "missing symlink"
  run /bin/bash bin/mcpctx alpha/dev -n
  expect 0 "mcpctx → alpha/dev"
}
